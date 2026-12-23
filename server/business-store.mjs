import { neon } from '@neondatabase/serverless'

// PostgreSQL storage for workspace records, including posts and media.
export function createBusinessStore(databaseUrl) {
  if (!databaseUrl) throw new Error('Database connection is required')
  const sql = neon(databaseUrl)
  const decode = row => row ? JSON.parse(row.payload) : null
  return {
    async all() {
      const rows = await sql`SELECT payload FROM spaces ORDER BY id`
      return rows.map(decode)
    },
    async get(id) {
      const rows = await sql`SELECT payload FROM spaces WHERE id = ${id}`
      return decode(rows[0])
    },
    async put(workspace) {
      await sql`INSERT INTO spaces (id, payload) VALUES (${workspace.id}, ${JSON.stringify(workspace)})
        ON CONFLICT (id) DO UPDATE SET payload = EXCLUDED.payload`
    },
  }
}
