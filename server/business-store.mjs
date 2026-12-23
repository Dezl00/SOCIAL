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
      const rows = await sql`INSERT INTO spaces (id, payload) VALUES (${workspace.id}, ${JSON.stringify(workspace)})
        ON CONFLICT (id) DO UPDATE SET payload = EXCLUDED.payload
        WHERE (spaces.payload::jsonb->>'rev')::bigint = ${workspace.rev - 1}
        RETURNING id`
      if (!rows.length) throw Object.assign(new Error('conflict'), { status: 409 })
    },
  }
}

export function createLocalBusinessStore(db) {
  return {
    async all() {
      return db.prepare('SELECT payload FROM spaces').all().map(row => JSON.parse(row.payload))
    },
    async get(id) {
      const row = db.prepare('SELECT payload FROM spaces WHERE id=?').get(id)
      return row ? JSON.parse(row.payload) : null
    },
    async put(workspace) {
      db.prepare('INSERT OR REPLACE INTO spaces VALUES (?,?)').run(workspace.id, JSON.stringify(workspace))
    },
  }
}
