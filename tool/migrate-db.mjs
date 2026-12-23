import { readFile } from 'node:fs/promises'
import { neon } from '@neondatabase/serverless'

const url = process.env.DATABASE_URL
if (!url) throw new Error('DATABASE_URL is required')
const sql = neon(url)
const migration = await readFile(new URL('../server/migrations/001_initial.sql', import.meta.url), 'utf8')
for (const statement of migration.split(';').map(part => part.trim()).filter(Boolean)) {
  let done = false
  for (let attempt = 0; attempt < 4 && !done; attempt++) {
    try {
      await sql.query(statement)
      done = true
    } catch (error) {
      if (attempt === 3 || !String(error.sourceError || error).includes('fetch failed')) {
        throw new Error('Database migration failed. Check the database connection.')
      }
      await new Promise(resolve => setTimeout(resolve, 1000 * (attempt + 1)))
    }
  }
}
console.log('Project tables are ready.')
