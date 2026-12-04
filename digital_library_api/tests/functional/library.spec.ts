import { test } from '@japa/runner'
import testUtils from '@adonisjs/core/services/test_utils'
import Book from '#models/book'
import User, { type UserRole } from '#models/user'

test.group('Digital Library API', (group) => {
  group.setup(() => testUtils.db().migrate())
  group.each.setup(() => testUtils.db().withGlobalTransaction())

  test('logs in and returns a usable token and user profile', async ({ client, assert }) => {
    const user = await User.create({
      fullName: 'Login Student',
      email: 'login-student@library.test',
      password: 'TestPassword123!',
      role: 'student',
    })

    const response = await client.post('/api/auth/login').json({
      email: user.email,
      password: 'TestPassword123!',
    })
    response.assertStatus(200)
    assert.isString(response.body().token)
    assert.equal(response.body().user.email, user.email)
    assert.equal(response.body().user.role, 'student')

    const profile = await client.get('/api/users/me').bearerToken(response.body().token as string)
    profile.assertStatus(200)
    assert.equal(profile.body().user.id, user.id)
  })

  test('registers a student account and authenticates its access token', async ({
    client,
    assert,
  }) => {
    const response = await client.post('/api/auth/register').json({
      fullName: 'Test Student',
      email: 'registration@library.test',
      password: 'TestPassword123!',
    })

    response.assertStatus(201)
    const body = response.body()
    assert.equal(body.user.role, 'student')
    assert.isUndefined(body.user.password)
    assert.isString(body.token)

    const me = await client.get('/api/users/me').bearerToken(body.token)
    me.assertStatus(200)
    assert.equal(me.body().user.email, 'registration@library.test')

    const login = await client.post('/api/auth/login').json({
      email: 'registration@library.test',
      password: 'TestPassword123!',
    })
    login.assertStatus(200)
    assert.equal(login.body().user.email, 'registration@library.test')
  })

  test('denies administrator-only access to a student', async ({ client }) => {
    const token = await createToken('role-check@library.test', 'student')
    const createBook = await client
      .post('/api/books')
      .bearerToken(token)
      .json({ title: 'Forbidden Book', copies: 1 })
    createBook.assertStatus(403)

    const listLoans = await client.get('/api/loans').bearerToken(token)
    listLoans.assertStatus(403)

    const response = await client.get('/api/users').bearerToken(token)

    response.assertStatus(403)
  })

  test('searches normalized Open Library metadata and returns a controlled 503 on provider failure', async ({
    client,
    assert,
  }) => {
    const token = await createToken('open-library@library.test', 'student')
    const originalFetch = globalThis.fetch

    try {
      globalThis.fetch = async (input) => {
        const url = new URL(input.toString())
        assert.equal(url.searchParams.get('q'), 'the hobbit')
        assert.equal(url.searchParams.get('fields'), 'key,title,author_name,cover_i')
        return new Response(
          JSON.stringify({
            docs: [
              {
                key: '/works/OL27448W',
                title: 'The Hobbit',
                author_name: ['J. R. R. Tolkien'],
                cover_i: 123,
              },
            ],
          }),
          { status: 200, headers: { 'Content-Type': 'application/json' } }
        )
      }

      const search = await client
        .get('/api/external-books/search?q=the%20hobbit')
        .bearerToken(token)
      search.assertStatus(200)
      assert.deepEqual(search.body().data[0], {
        externalKey: '/works/OL27448W',
        title: 'The Hobbit',
        author: 'J. R. R. Tolkien',
        coverUrl: 'https://covers.openlibrary.org/b/id/123-M.jpg',
      })

      globalThis.fetch = async () => {
        throw new Error('simulated provider timeout')
      }
      const failedSearch = await client
        .get('/api/external-books/search?q=provider%20failure')
        .bearerToken(token)
      failedSearch.assertStatus(503)
      assert.equal(failedSearch.body().error.code, 'OPEN_LIBRARY_UNAVAILABLE')
    } finally {
      globalThis.fetch = originalFetch
    }
  })

  test('rejects duplicate loans, prevents overbooking, and frees inventory on return', async ({
    client,
    assert,
  }) => {
    const studentOne = await createToken('student-one@library.test', 'student')
    const studentTwo = await createToken('student-two@library.test', 'student')
    const administrator = await createToken('admin-loans@library.test', 'administrator')
    const book = await Book.create({
      title: 'Transactional Systems',
      author: 'A. Writer',
      copies: 1,
    })

    const catalog = await client.get('/api/books').bearerToken(studentOne)
    catalog.assertStatus(200)
    assert.equal(
      catalog.body().data.find((item: { id: number }) => item.id === book.id).availableCopies,
      1
    )

    const firstRequest = await client.post('/api/loans').bearerToken(studentOne).json({
      bookId: book.id,
    })
    firstRequest.assertStatus(201)
    const firstLoanId = firstRequest.body().data.id as number

    const duplicateRequest = await client.post('/api/loans').bearerToken(studentOne).json({
      bookId: book.id,
    })
    duplicateRequest.assertStatus(409)

    const secondRequest = await client.post('/api/loans').bearerToken(studentTwo).json({
      bookId: book.id,
    })
    secondRequest.assertStatus(201)
    const secondLoanId = secondRequest.body().data.id as number

    const approvedFirst = await client
      .patch(`/api/loans/${firstLoanId}/approve`)
      .bearerToken(administrator)
    approvedFirst.assertStatus(200)

    const unavailableCatalog = await client.get('/api/books').bearerToken(studentOne)
    assert.equal(
      unavailableCatalog.body().data.find((item: { id: number }) => item.id === book.id)
        .availableCopies,
      0
    )

    const overbooked = await client
      .patch(`/api/loans/${secondLoanId}/approve`)
      .bearerToken(administrator)
    overbooked.assertStatus(409)

    const returned = await client
      .post(`/api/loans/${firstLoanId}/return`)
      .bearerToken(administrator)
    returned.assertStatus(200)
    assert.equal(returned.body().data.status, 'returned')
    assert.isNotNull(returned.body().data.returnedAt)

    const availableAgain = await client.get('/api/books').bearerToken(studentTwo)
    assert.equal(
      availableAgain.body().data.find((item: { id: number }) => item.id === book.id)
        .availableCopies,
      1
    )

    const approvedSecond = await client
      .patch(`/api/loans/${secondLoanId}/approve`)
      .bearerToken(administrator)
    approvedSecond.assertStatus(200)
    assert.isNotNull(approvedSecond.body().data.dueAt)
  })
})

async function createToken(email: string, role: UserRole): Promise<string> {
  const user = await User.create({
    fullName: 'API Test User',
    email,
    password: 'TestPassword123!',
    role,
  })
  const token = await User.accessTokens.create(user, ['*'], { name: 'functional-test' })
  if (!token.value) {
    throw new Error('Access token value was not generated')
  }
  return String(token.value)
}
