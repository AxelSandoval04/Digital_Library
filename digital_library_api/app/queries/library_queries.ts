import Book from '#models/book'
import Loan from '#models/loan'
import User from '#models/user'

function serializeBook(book: Book) {
  const activeLoans = Number(book.$extras.loans_count ?? 0)
  return {
    ...book.serialize(),
    availableCopies: Math.max(book.copies - activeLoans, 0),
  }
}

export const listBooks = async () => {
  const books = await Book.query()
    .withCount('loans', (loanQuery) => loanQuery.where('status', 'approved'))
    .orderBy('title', 'asc')
  return books.map(serializeBook)
}

export const findBook = async (id: number) => {
  const book = await Book.query()
    .withCount('loans', (loanQuery) => loanQuery.where('status', 'approved'))
    .where('id', id)
    .first()
  return book ? serializeBook(book) : null
}

export const listUsers = () =>
  User.query().select('id', 'fullName', 'email', 'role', 'createdAt').orderBy('createdAt', 'desc')

export const listUserLoans = (userId: number) =>
  Loan.query().where('userId', userId).preload('book').orderBy('requestedAt', 'desc')

export const listLoans = () =>
  Loan.query().preload('book').preload('user').orderBy('requestedAt', 'desc')

export const getDashboard = async () => {
  const [bookCount, userCount, pendingCount, activeLoanCount] = await Promise.all([
    Book.query().count('* as total'),
    User.query().count('* as total'),
    Loan.query().where('status', 'pending').count('* as total'),
    Loan.query().where('status', 'approved').count('* as total'),
  ])

  return {
    books: Number(bookCount[0].$extras.total),
    users: Number(userCount[0].$extras.total),
    pendingLoans: Number(pendingCount[0].$extras.total),
    activeLoans: Number(activeLoanCount[0].$extras.total),
  }
}
