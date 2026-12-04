import { test } from '@japa/runner'
import LibraryError from '#services/library_error'
import OpenLibraryService from '#services/open_library_service'

test.group('Open Library service', () => {
  test('maps search results and serves repeated queries from cache', async ({ assert }) => {
    const originalFetch = globalThis.fetch
    let requestCount = 0
    globalThis.fetch = async (input) => {
      requestCount++
      const url = new URL(input.toString())
      assert.equal(url.searchParams.get('fields'), 'key,title,author_name,cover_i')
      return new Response(
        JSON.stringify({
          docs: [
            {
              key: '/works/OL123W',
              title: 'A'.repeat(260),
              author_name: [],
              cover_i: 42,
            },
          ],
        }),
        { status: 200, headers: { 'Content-Type': 'application/json' } }
      )
    }

    try {
      const service = new OpenLibraryService()
      const firstResult = await service.search('  robotics  ')
      const cachedResult = await service.search('robotics')

      assert.equal(requestCount, 1)
      assert.equal(firstResult[0].externalKey, '/works/OL123W')
      assert.equal(firstResult[0].title.length, 255)
      assert.equal(firstResult[0].author, 'Unknown author')
      assert.equal(firstResult[0].coverUrl, 'https://covers.openlibrary.org/b/id/42-M.jpg')
      assert.deepEqual(cachedResult, firstResult)
    } finally {
      globalThis.fetch = originalFetch
    }
  })

  test('maps provider failures to a controlled 503 error', async ({ assert }) => {
    const originalFetch = globalThis.fetch
    globalThis.fetch = async () => {
      throw new Error('provider details must not escape')
    }

    try {
      const service = new OpenLibraryService()
      await assert.rejects(() => service.search('network failure'), LibraryError)
    } finally {
      globalThis.fetch = originalFetch
    }
  })
})
