import vine from '@vinejs/vine'

export const registerValidator = vine.compile(
  vine.object({
    fullName: vine.string().trim().minLength(2).maxLength(120),
    email: vine.string().trim().email().maxLength(254),
    password: vine.string().minLength(10).maxLength(128),
  })
)

export const loginValidator = vine.compile(
  vine.object({
    email: vine.string().trim().email().maxLength(254),
    password: vine.string().minLength(1).maxLength(128),
  })
)

export const createBookValidator = vine.compile(
  vine.object({
    title: vine.string().trim().minLength(1).maxLength(255),
    author: vine.string().trim().minLength(1).maxLength(255).optional(),
    isbn: vine.string().trim().maxLength(32).optional(),
    description: vine.string().trim().maxLength(10000).optional(),
    coverUrl: vine.string().trim().url().maxLength(2048).optional(),
    copies: vine.number().min(0).max(100000).withoutDecimals().optional(),
  })
)

export const updateBookValidator = vine.compile(
  vine.object({
    title: vine.string().trim().minLength(1).maxLength(255).optional(),
    author: vine.string().trim().minLength(1).maxLength(255).optional(),
    isbn: vine.string().trim().maxLength(32).nullable().optional(),
    description: vine.string().trim().maxLength(10000).nullable().optional(),
    coverUrl: vine.string().trim().url().maxLength(2048).nullable().optional(),
    copies: vine.number().min(0).max(100000).withoutDecimals().optional(),
  })
)

export const externalSearchValidator = vine.compile(
  vine.object({
    q: vine.string().trim().minLength(1).maxLength(200),
  })
)

export const importBookValidator = vine.compile(
  vine.object({
    externalKey: vine.string().trim().minLength(1).maxLength(255),
    copies: vine.number().min(0).max(100000).withoutDecimals().optional(),
  })
)

export const createLoanValidator = vine.compile(
  vine.object({
    bookId: vine.number().min(1).withoutDecimals(),
  })
)
