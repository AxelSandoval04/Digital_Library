import env from '#start/env'
import { defineConfig } from '@adonisjs/lucid'

const allowPublicKeyRetrieval = env.get('DB_ALLOW_PUBLIC_KEY_RETRIEVAL') ?? false
const isLocalDatabase = ['localhost', '127.0.0.1'].includes(env.get('DB_HOST'))

if (
  allowPublicKeyRetrieval &&
  (!['development', 'test'].includes(env.get('NODE_ENV')) || !isLocalDatabase)
) {
  throw new Error(
    'DB_ALLOW_PUBLIC_KEY_RETRIEVAL is only permitted for a local development or test database. Configure TLS or a trusted serverPublicKey for other environments.'
  )
}

const mysqlConnection = {
  host: env.get('DB_HOST'),
  port: env.get('DB_PORT'),
  user: env.get('DB_USER'),
  password: env.get('DB_PASSWORD'),
  database:
    env.get('NODE_ENV') === 'test'
      ? (env.get('DB_TEST_DATABASE') ?? `${env.get('DB_DATABASE')}_test`)
      : env.get('DB_DATABASE'),
  allowPublicKeyRetrieval,
}

const dbConfig = defineConfig({
  connection: 'mysql',
  connections: {
    mysql: {
      client: 'mysql2',
      connection: mysqlConnection,
      migrations: {
        naturalSort: true,
        paths: ['database/migrations'],
      },
    },
  },
})

export default dbConfig
