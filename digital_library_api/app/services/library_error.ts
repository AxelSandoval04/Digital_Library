export type LibraryErrorCode = 'FORBIDDEN' | 'NOT_FOUND' | 'CONFLICT' | 'OPEN_LIBRARY_UNAVAILABLE'

const statusByCode: Record<LibraryErrorCode, number> = {
  FORBIDDEN: 403,
  NOT_FOUND: 404,
  CONFLICT: 409,
  OPEN_LIBRARY_UNAVAILABLE: 503,
}

export default class LibraryError extends Error {
  readonly status: number

  constructor(
    readonly code: LibraryErrorCode,
    message: string
  ) {
    super(message)
    this.name = 'LibraryError'
    this.status = statusByCode[code]
  }
}
