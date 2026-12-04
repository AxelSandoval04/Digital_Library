import router from '@adonisjs/core/services/router'
import { middleware } from '#start/kernel'

const LibraryController = () => import('#controllers/library_controller')

router
  .group(() => {
    router.post('/auth/register', [LibraryController, 'register'])
    router.post('/auth/login', [LibraryController, 'login'])

    router
      .group(() => {
        router.post('/auth/logout', [LibraryController, 'logout'])
        router.get('/users/me', [LibraryController, 'me'])
        router.get('/users', [LibraryController, 'users'])

        router.get('/books', [LibraryController, 'books'])
        router.get('/books/:id', [LibraryController, 'book'])
        router.post('/books', [LibraryController, 'createBook'])
        router.patch('/books/:id', [LibraryController, 'updateBook'])
        router.get('/external-books/search', [LibraryController, 'searchExternalBooks'])
        router.post('/books/import', [LibraryController, 'importBook'])

        router.post('/loans', [LibraryController, 'createLoan'])
        router.get('/loans/me', [LibraryController, 'myLoans'])
        router.get('/loans', [LibraryController, 'loans'])
        router.patch('/loans/:id/approve', [LibraryController, 'approveLoan'])
        router.patch('/loans/:id/reject', [LibraryController, 'rejectLoan'])
        router.post('/loans/:id/return', [LibraryController, 'returnLoan'])
        router.get('/dashboard', [LibraryController, 'dashboard'])
      })
      .use(middleware.auth())
  })
  .prefix('/api')
