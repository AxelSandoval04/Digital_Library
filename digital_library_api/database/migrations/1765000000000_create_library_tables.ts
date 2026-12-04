import { BaseSchema } from '@adonisjs/lucid/schema'

export default class extends BaseSchema {
  protected booksTable = 'books'
  protected loansTable = 'loans'

  async up() {
    this.schema.createTable(this.booksTable, (table) => {
      table.increments('id').unsigned().primary()
      table.string('title', 255).notNullable()
      table.string('author', 255).notNullable().defaultTo('Unknown author')
      table.string('isbn', 32).nullable()
      table.text('description').nullable()
      table.string('cover_url', 2048).nullable()
      table.string('external_key', 255).nullable().unique()
      table.integer('copies').unsigned().notNullable().defaultTo(1)
      table.timestamp('created_at').notNullable()
      table.timestamp('updated_at').nullable()
    })

    this.schema.createTable(this.loansTable, (table) => {
      table.increments('id').unsigned().primary()
      table
        .integer('user_id')
        .unsigned()
        .notNullable()
        .references('id')
        .inTable('users')
        .onDelete('CASCADE')
      table
        .integer('book_id')
        .unsigned()
        .notNullable()
        .references('id')
        .inTable(this.booksTable)
        .onDelete('RESTRICT')
      table
        .enum('status', ['pending', 'approved', 'rejected', 'returned'])
        .notNullable()
        .defaultTo('pending')
      table.timestamp('requested_at').notNullable()
      table.timestamp('decided_at').nullable()
      table.timestamp('returned_at').nullable()
      table.timestamp('created_at').notNullable()
      table.timestamp('updated_at').nullable()
      table.index(['user_id', 'book_id', 'status'])
      table.index(['book_id', 'status'])
    })
  }

  async down() {
    this.schema.dropTable(this.loansTable)
    this.schema.dropTable(this.booksTable)
  }
}
