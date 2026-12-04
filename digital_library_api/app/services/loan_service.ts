import { DateTime } from 'luxon'
import db from '@adonisjs/lucid/services/db'
import Book from '#models/book'
import Loan from '#models/loan'
import LibraryError from '#services/library_error'

export default class LoanService {
  async requestLoan(userId: number, bookId: number): Promise<Loan> {
    return db.transaction(async (trx) => {
      const book = await Book.query({ client: trx }).where('id', bookId).forUpdate().first()
      if (!book) {
        throw new LibraryError('NOT_FOUND', 'Book was not found.')
      }

      const existing = await Loan.query({ client: trx })
        .where('userId', userId)
        .where('bookId', bookId)
        .whereIn('status', ['pending', 'approved'])
        .first()

      if (existing) {
        throw new LibraryError(
          'CONFLICT',
          'You already have a pending or active loan for this book.'
        )
      }

      const loan = new Loan()
      loan.useTransaction(trx)
      loan.userId = userId
      loan.bookId = bookId
      loan.status = 'pending'
      loan.requestedAt = DateTime.now()
      await loan.save()
      return loan
    })
  }

  async approveLoan(loanId: number): Promise<Loan> {
    return db.transaction(async (trx) => {
      const initialLoan = await Loan.query({ client: trx }).where('id', loanId).first()
      if (!initialLoan) {
        throw new LibraryError('NOT_FOUND', 'Loan was not found.')
      }

      const book = await Book.query({ client: trx })
        .where('id', initialLoan.bookId)
        .forUpdate()
        .first()
      if (!book) {
        throw new LibraryError('NOT_FOUND', 'Book was not found.')
      }

      const loan = await Loan.query({ client: trx }).where('id', loanId).forUpdate().firstOrFail()

      if (loan.status !== 'pending') {
        throw new LibraryError('CONFLICT', 'Only pending loans can be approved.')
      }

      const activeLoans = await Loan.query({ client: trx })
        .where('bookId', book.id)
        .where('status', 'approved')
        .forUpdate()

      if (activeLoans.length >= book.copies) {
        throw new LibraryError('CONFLICT', 'No copies are currently available.')
      }

      if (activeLoans.some((activeLoan) => activeLoan.userId === loan.userId)) {
        throw new LibraryError('CONFLICT', 'The student already has an active loan for this book.')
      }

      loan.status = 'approved'
      loan.decidedAt = DateTime.now()
      loan.dueAt = DateTime.now().plus({ days: 14 })
      await loan.save()
      return loan
    })
  }

  async rejectLoan(loanId: number): Promise<Loan> {
    const loan = await Loan.find(loanId)
    if (!loan) {
      throw new LibraryError('NOT_FOUND', 'Loan was not found.')
    }
    if (loan.status !== 'pending') {
      throw new LibraryError('CONFLICT', 'Only pending loans can be rejected.')
    }

    loan.status = 'rejected'
    loan.decidedAt = DateTime.now()
    await loan.save()
    return loan
  }

  async returnLoan(loanId: number): Promise<Loan> {
    return db.transaction(async (trx) => {
      const loan = await Loan.query({ client: trx }).where('id', loanId).forUpdate().first()
      if (!loan) {
        throw new LibraryError('NOT_FOUND', 'Loan was not found.')
      }
      if (loan.status !== 'approved') {
        throw new LibraryError('CONFLICT', 'Only approved loans can be returned.')
      }

      loan.useTransaction(trx)
      loan.status = 'returned'
      loan.returnedAt = DateTime.now()
      await loan.save()
      return loan
    })
  }
}
