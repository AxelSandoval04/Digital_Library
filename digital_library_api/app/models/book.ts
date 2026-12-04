import { DateTime } from 'luxon'
import { BaseModel, column, hasMany } from '@adonisjs/lucid/orm'
import type { HasMany } from '@adonisjs/lucid/types/relations'
import Loan from '#models/loan'

export default class Book extends BaseModel {
  @column({ isPrimary: true })
  declare id: number

  @column()
  declare title: string

  @column()
  declare author: string

  @column()
  declare isbn: string | null

  @column()
  declare description: string | null

  @column()
  declare coverUrl: string | null

  @column()
  declare externalKey: string | null

  @column()
  declare copies: number

  @column.dateTime({ autoCreate: true })
  declare createdAt: DateTime

  @column.dateTime({ autoCreate: true, autoUpdate: true })
  declare updatedAt: DateTime | null

  @hasMany(() => Loan)
  declare loans: HasMany<typeof Loan>
}
