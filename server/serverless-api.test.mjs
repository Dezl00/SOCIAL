import assert from 'node:assert/strict'
import { test } from 'node:test'
import { createServerlessApi } from './serverless-api.mjs'

function createMockSql() {
  const users = new Map()
  const sessions = new Map()
  const otps = new Map()
  const rates = new Map()

  const sql = async (strings, ...values) => {
    const query = strings.join(' ').replace(/\s+/g, ' ').trim()

    if (query.startsWith('CREATE TABLE IF NOT EXISTS')) {
      return []
    }
    if (query.includes('INSERT INTO rate_limits')) {
      const [key, , resetAt, t] = values
      const existing = rates.get(key)
      const next = !existing || existing.reset_at < t
        ? { count: 1, reset_at: resetAt }
        : { count: existing.count + 1, reset_at: existing.reset_at }
      rates.set(key, next)
      return [{ count: next.count }]
    }
    if (query.startsWith('SELECT sent FROM otp_challenges')) {
      const row = otps.get(values[0])
      return row ? [{ sent: row.sent }] : []
    }
    if (query.includes('INSERT INTO otp_challenges')) {
      const [phone, sent, expires] = values
      otps.set(phone, { phone, code_hash: null, sent, expires, attempts: 0 })
      return []
    }
    if (query.startsWith('DELETE FROM otp_challenges WHERE phone =') && values.length === 2) {
      const [phone, sent] = values
      if (otps.get(phone)?.sent === sent) otps.delete(phone)
      return []
    }
    if (query.startsWith('UPDATE otp_challenges SET code_hash =')) {
      const [codeHash, expires, phone, sent] = values
      const row = otps.get(phone)
      if (!row || row.sent !== sent) return []
      row.code_hash = codeHash
      row.expires = expires
      return [{ phone }]
    }
    if (query.startsWith('UPDATE otp_challenges SET attempts = attempts + 1')) {
      const [phone, t] = values
      const row = otps.get(phone)
      if (!row || !row.code_hash || row.expires <= t) return []
      row.attempts += 1
      return [{ code_hash: row.code_hash, attempts: row.attempts }]
    }
    if (query.startsWith('DELETE FROM otp_challenges WHERE phone =') && values.length === 1) {
      otps.delete(values[0])
      return []
    }
    if (query.startsWith('INSERT INTO sessions')) {
      const [id, phone, expires] = values
      sessions.set(id, { id, phone, expires })
      return []
    }
    if (query.startsWith('SELECT phone FROM sessions')) {
      const [id, t] = values
      const row = sessions.get(id)
      return row && row.expires > t ? [{ phone: row.phone }] : []
    }
    if (query.startsWith('DELETE FROM sessions')) {
      sessions.delete(values[0])
      return []
    }
    if (query.startsWith('SELECT name FROM users')) {
      const row = users.get(values[0])
      return row ? [{ name: row.name }] : []
    }
    if (query.includes('INSERT INTO users')) {
      const [phone, name] = values
      users.set(phone, { phone, name })
      return []
    }
    throw new Error(`Unhandled mock SQL query: ${query}`)
  }

  return sql
}

function createMockSpaces() {
  const store = new Map()
  return {
    async all() { return [...store.values()].map(v => structuredClone(v)) },
    async get(id) { return store.has(id) ? structuredClone(store.get(id)) : null },
    async put(w) { store.set(w.id, structuredClone(w)) },
  }
}

async function invoke(handler, route, body, { token = '' } = {}) {
  const headers = {
    'content-type': 'application/json',
    host: 'example.vercel.app',
    origin: 'https://example.vercel.app',
  }
  if (token) headers.authorization = `Bearer ${token}`
  let payload = ''
  const res = {
    statusCode: 200,
    headers: {},
    setHeader(k, v) { this.headers[k.toLowerCase()] = v },
    end(chunk) { payload = chunk },
  }
  await handler({ method: 'POST', url: `/api/${route}`, headers, body, socket: { remoteAddress: '1.2.3.4' } }, res)
  return { status: res.statusCode, body: JSON.parse(payload) }
}

test('serverless API handles OTP, verify, profile, create, and logout', async () => {
  let sentCode = ''
  let clock = 1_000_000
  const handler = createServerlessApi({
    sql: createMockSql(),
    spaces: createMockSpaces(),
    send: async (_phone, code) => { sentCode = code },
    now: () => clock,
  })

  const otpRes = await invoke(handler, 'otp', { phone: '+201001234567' })
  assert.equal(otpRes.status, 200)
  assert.equal(otpRes.body.ok, true)
  assert.match(sentCode, /^\d{6}$/)

  const badVerify = await invoke(handler, 'verify', { phone: '+201001234567', code: '000000' })
  assert.equal(badVerify.status, 400)
  assert.equal(badVerify.body.error, 'otp')

  const okVerify = await invoke(handler, 'verify', { phone: '+201001234567', code: sentCode })
  assert.equal(okVerify.status, 200)
  assert.ok(okVerify.body.token)
  const token = okVerify.body.token

  const profileRes = await invoke(handler, 'profile', { name: 'Ahmed' }, { token })
  assert.equal(profileRes.status, 200)
  assert.equal(profileRes.body.name, 'Ahmed')

  const createRes = await invoke(handler, 'create', { name: 'Nasaq Co' }, { token })
  assert.equal(createRes.status, 200)
  assert.equal(createRes.body.spaces.length, 1)
  assert.equal(createRes.body.spaces[0].name, 'Nasaq Co')

  const logoutRes = await invoke(handler, 'logout', {}, { token })
  assert.equal(logoutRes.status, 200)

  const afterLogout = await invoke(handler, 'state', {}, { token })
  assert.equal(afterLogout.status, 401)
  assert.equal(afterLogout.body.error, 'expired')
})
