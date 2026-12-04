import LibraryError from '#services/library_error'

export type ExternalBook = {
  externalKey: string
  title: string
  author: string
  coverUrl: string | null
}

type SearchDocument = {
  key?: unknown
  title?: unknown
  author_name?: unknown
  cover_i?: unknown
}

type SearchResponse = {
  docs?: SearchDocument[]
}

const API_URL = 'https://openlibrary.org/search.json'
const CACHE_TTL_MS = 5 * 60 * 1000
const REQUEST_INTERVAL_MS = 1100
const MAX_QUEUE_WAIT_MS = 5000

export default class OpenLibraryService {
  private readonly cache = new Map<string, { expiresAt: number; books: ExternalBook[] }>()
  private nextRequestAt = 0

  async search(query: string): Promise<ExternalBook[]> {
    const normalizedQuery = query.trim()
    const cacheKey = normalizedQuery.toLocaleLowerCase()
    const now = Date.now()
    for (const [key, entry] of this.cache) {
      if (entry.expiresAt <= now) {
        this.cache.delete(key)
      }
    }

    const cached = this.cache.get(cacheKey)

    if (cached && cached.expiresAt > Date.now()) {
      return cached.books
    }

    const docs = await this.fetchSearch(normalizedQuery)
    const books = docs
      .filter((doc) => typeof doc.key === 'string' && typeof doc.title === 'string')
      .map((doc) => this.mapDocument(doc))

    this.cache.set(cacheKey, { books, expiresAt: Date.now() + CACHE_TTL_MS })
    return books
  }

  async findByKey(externalKey: string): Promise<ExternalBook> {
    const key = externalKey.startsWith('/') ? externalKey : `/works/${externalKey}`
    const results = await this.search(`key:${key}`)
    const found = results.find((book) => book.externalKey === key)

    if (!found) {
      throw new LibraryError('NOT_FOUND', 'Open Library work was not found.')
    }

    return found
  }

  private async fetchSearch(query: string): Promise<SearchDocument[]> {
    await this.waitForSlot()
    const url = new URL(API_URL)
    url.searchParams.set('q', query)
    url.searchParams.set('fields', 'key,title,author_name,cover_i')
    url.searchParams.set('limit', '20')

    try {
      const response = await fetch(url, { signal: AbortSignal.timeout(8000) })
      if (!response.ok) {
        throw new Error(`Open Library returned ${response.status}`)
      }

      const payload = (await response.json()) as SearchResponse
      if (!Array.isArray(payload.docs)) {
        throw new Error('Open Library returned an invalid response')
      }

      return payload.docs
    } catch {
      throw new LibraryError(
        'OPEN_LIBRARY_UNAVAILABLE',
        'Open Library is temporarily unavailable. Please try again later.'
      )
    }
  }

  private async waitForSlot(): Promise<void> {
    const now = Date.now()
    const waitMs = Math.max(0, this.nextRequestAt - now)
    if (waitMs > MAX_QUEUE_WAIT_MS) {
      throw new LibraryError(
        'OPEN_LIBRARY_UNAVAILABLE',
        'Open Library is busy. Please retry your request shortly.'
      )
    }

    this.nextRequestAt = Math.max(now, this.nextRequestAt) + REQUEST_INTERVAL_MS
    if (waitMs > 0) {
      await new Promise((resolve) => setTimeout(resolve, waitMs))
    }
  }

  private mapDocument(doc: SearchDocument): ExternalBook {
    const externalKey = String(doc.key)
    const author = Array.isArray(doc.author_name)
      ? doc.author_name.find((name): name is string => typeof name === 'string')
      : undefined
    const coverId = typeof doc.cover_i === 'number' ? doc.cover_i : null

    return {
      externalKey,
      title: String(doc.title).slice(0, 255),
      author: author || 'Unknown author',
      coverUrl: coverId ? `https://covers.openlibrary.org/b/id/${coverId}-M.jpg` : null,
    }
  }
}
