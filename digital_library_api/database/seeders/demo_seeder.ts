import { BaseSeeder } from '@adonisjs/lucid/seeders'
import User from '#models/user'

export default class DemoSeeder extends BaseSeeder {
  async run() {
    await User.updateOrCreate(
      { email: 'admin@library.test' },
      {
        fullName: 'Library Administrator',
        password: 'DemoAdmin123!',
        role: 'administrator',
      }
    )

    await User.updateOrCreate(
      { email: 'student@library.test' },
      {
        fullName: 'Demo Student',
        password: 'DemoStudent123!',
        role: 'student',
      }
    )
  }
}
