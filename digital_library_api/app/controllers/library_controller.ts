import db from '@adonisjs/lucid/services/db'
import type { HttpContext } from '@adonisjs/core/http'
import Book from '#models/book'
import Loan from '#models/loan'
import User from '#models/user'
import LibraryError from '#services/library_error'
import LoanService from '#services/loan_service'
import OpenLibraryService from '#services/open_library_service'
import {
  createBookValidator,
  createLoanValidator,
  externalSearchValidator,
  importBookValidator,
  loginValidator,
  registerValidator,
  updateBookValidator,
} from '#validators/library'
import {
  findBook,
  getDashboard,
  listBooks,
  listLoans,
  listUserLoans,
  listUsers,
} from '#queries/library_queries'

const openLibrary = new OpenLibraryService()
const loanService = new LoanService()

function currentUser(ctx: HttpContext): User {
  const user = ctx.auth.user
  if (!user) {
    throw new Error('Authenticated user is unavailable')
  }
  return user
}

function requireRole(user: User, role: 'administrator' | 'student'): void {
  if (user.role !== role) {
    throw new LibraryError('FORBIDDEN', 'You do not have permission to perform this action.')
  }
}

export default class LibraryController {
  async register({ request, response }: HttpContext) {
    const payload = await request.validateUsing(registerValidator)
    const user = await User.create({
      fullName: payload.fullName,
      email: payload.email.toLowerCase(),
      password: payload.password,
      role: 'student',
    }).catch((error: unknown) => {
      if (isDuplicateEntry(error)) {
        throw new LibraryError('CONFLICT', 'An account with this email already exists.')
      }
      throw error
    })
    const token = await User.accessTokens.create(user, ['*'], { name: 'mobile-or-web' })
    if (!token.value) {
      throw new Error('Access token value was not generated')
    }

    return response.created({
      user: user.serialize(),
      token: token.value.release(),
    })
  }

  async login({ request, response }: HttpContext) {
    const payload = await request.validateUsing(loginValidator)
    const user = await User.findBy('email', payload.email.toLowerCase())
    if (!user || !(await user.verifyPassword(payload.password))) {
      return response.unauthorized({
        error: { code: 'INVALID_CREDENTIALS', message: 'Invalid email or password.' },
      })
    }

    const token = await User.accessTokens.create(user, ['*'], { name: 'mobile-or-web' })
    if (!token.value) {
      throw new Error('Access token value was not generated')
    }

    return response.ok({ user: user.serialize(), token: token.value.release() })
  }

  async logout(ctx: HttpContext) {
    await ctx.auth.use('api').invalidateToken()
    return ctx.response.ok({ message: 'Logged out successfully.' })
  }

  async me(ctx: HttpContext) {
    return ctx.response.ok({ user: currentUser(ctx).serialize() })
  }

  async users(ctx: HttpContext) {
    requireRole(currentUser(ctx), 'administrator')
    return ctx.response.ok({ data: await listUsers() })
  }

  async books(ctx: HttpContext) {
    return ctx.response.ok({ data: await listBooks() })
  }

  async book(ctx: HttpContext) {
    const book = await findBook(Number(ctx.params.id))
    if (!book) {
      throw new LibraryError('NOT_FOUND', 'Book was not found.')
    }
    return ctx.response.ok({ data: book })
  }

  async createBook(ctx: HttpContext) {
    requireRole(currentUser(ctx), 'administrator')
    const payload = await ctx.request.validateUsing(createBookValidator)
    const book = await Book.create({
      title: payload.title,
      author: payload.author || 'Unknown author',
      isbn: payload.isbn || null,
      description: payload.description || null,
      coverUrl: payload.coverUrl || null,
      copies: payload.copies ?? 1,
    })
    return ctx.response.created({ data: book })
  }

  async updateBook(ctx: HttpContext) {
    requireRole(currentUser(ctx), 'administrator')
    const payload = await ctx.request.validateUsing(updateBookValidator)
    const book = await db.transaction(async (trx) => {
      const lockedBook = await Book.query({ client: trx })
        .where('id', Number(ctx.params.id))
        .forUpdate()
        .first()
      if (!lockedBook) {
        throw new LibraryError('NOT_FOUND', 'Book was not found.')
      }

      if (payload.copies !== undefined) {
        const activeLoans = await Loan.query({ client: trx })
          .where('bookId', lockedBook.id)
          .where('status', 'approved')
          .forUpdate()

        if (payload.copies < activeLoans.length) {
          throw new LibraryError(
            'CONFLICT',
            'Copies cannot be reduced below the number of active loans.'
          )
        }
      }

      lockedBook.useTransaction(trx)
      lockedBook.merge(payload)
      await lockedBook.save()
      return lockedBook
    })

    return ctx.response.ok({ data: book })
  }

  async searchExternalBooks(ctx: HttpContext) {
    const { q } = await ctx.request.validateUsing(externalSearchValidator)
    return ctx.response.ok({ data: await openLibrary.search(q) })
  }

  async importBook(ctx: HttpContext) {
    requireRole(currentUser(ctx), 'administrator')
    const payload = await ctx.request.validateUsing(importBookValidator)
    const externalBook = await openLibrary.findByKey(payload.externalKey)
    const book = await Book.create({
      title: externalBook.title,
      author: externalBook.author,
      coverUrl: externalBook.coverUrl,
      externalKey: externalBook.externalKey,
      copies: payload.copies ?? 1,
    }).catch((error: unknown) => {
      if (isDuplicateEntry(error)) {
        throw new LibraryError('CONFLICT', 'This Open Library work is already in the catalog.')
      }
      throw error
    })

    return ctx.response.created({ data: book })
  }

  async createLoan(ctx: HttpContext) {
    requireRole(currentUser(ctx), 'student')
    const payload = await ctx.request.validateUsing(createLoanValidator)
    const loan = await loanService.requestLoan(currentUser(ctx).id, payload.bookId)
    return ctx.response.created({ data: loan })
  }

  async myLoans(ctx: HttpContext) {
    requireRole(currentUser(ctx), 'student')
    return ctx.response.ok({ data: await listUserLoans(currentUser(ctx).id) })
  }

  async loans(ctx: HttpContext) {
    requireRole(currentUser(ctx), 'administrator')
    return ctx.response.ok({ data: await listLoans() })
  }

  async approveLoan(ctx: HttpContext) {
    requireRole(currentUser(ctx), 'administrator')
    const loan = await loanService.approveLoan(Number(ctx.params.id))
    return ctx.response.ok({ data: loan })
  }

  async rejectLoan(ctx: HttpContext) {
    requireRole(currentUser(ctx), 'administrator')
    const loan = await loanService.rejectLoan(Number(ctx.params.id))
    return ctx.response.ok({ data: loan })
  }

  async returnLoan(ctx: HttpContext) {
    requireRole(currentUser(ctx), 'administrator')
    const loan = await loanService.returnLoan(Number(ctx.params.id))
    return ctx.response.ok({ data: loan })
  }

  async dashboard(ctx: HttpContext) {
    requireRole(currentUser(ctx), 'administrator')
    return ctx.response.ok({ data: await getDashboard() })
  }
}

function isDuplicateEntry(error: unknown): boolean {
  return (
    typeof error === 'object' &&
    error !== null &&
    'code' in error &&
    (error.code === 'ER_DUP_ENTRY' || error.code === 'SQLITE_CONSTRAINT')
  )
}
