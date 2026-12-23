import assert from 'node:assert/strict'
import { test } from 'node:test'
import { createServerlessApi } from './serverless-api.mjs'
import { createServerlessMetaHandler } from './serverless-meta.mjs'
import metaApiHandler from '../api/meta/[action].mjs'

function createMockSql() {
  const users = new Map()
  const sessions = new Map()
  const otps = new Map()
  const rates = new Map()
  const metaFlows = new Map()
  const creds = new Map()
  const ops = []

  const sql = async (strings, ...values) => {
    const query = strings.join(' ').replace(/\s+/g, ' ').trim()

    if (query.startsWith('CREATE TABLE IF NOT EXISTS')) return []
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
    if (query.startsWith('SELECT 1 FROM sessions')) {
      const [id, phone, t] = values
      const row = sessions.get(id)
      return row && row.phone === phone && row.expires > t ? [{ ok: 1 }] : []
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
    if (query.startsWith('INSERT INTO meta_flows')) {
      const [state_hash, phone, session_id, space_id, platform, expires] = values
      metaFlows.set(state_hash, { state_hash, phone, session_id, space_id, platform, expires, candidates: null })
      return []
    }
    if (query.startsWith('SELECT * FROM meta_flows')) {
      const [state_hash, t] = values
      const row = metaFlows.get(state_hash)
      if (!row || row.expires <= t) return []
      if (query.includes('candidates IS NOT NULL') && !row.candidates) return []
      return [row]
    }
    if (query.startsWith('UPDATE meta_flows SET candidates =')) {
      const [candidates, state_hash] = values
      const row = metaFlows.get(state_hash)
      if (row) row.candidates = candidates
      return []
    }
    if (query.startsWith('DELETE FROM meta_flows')) {
      ops.push('delete_meta_flow')
      metaFlows.delete(values[0])
      return []
    }
    if (query.startsWith('DELETE FROM social_credentials WHERE space_id =') && values.length === 2) {
      ops.push('delete_creds_platform')
      for (const [k, v] of creds) {
        if (v.space_id === values[0] && v.platform === values[1]) creds.delete(k)
      }
      return []
    }
    if (query.startsWith('DELETE FROM social_credentials WHERE space_id =') && values.length === 3) {
      ops.push('delete_cred_account')
      creds.delete(`${values[0]}:${values[1]}:${values[2]}`)
      return []
    }
    if (query.includes('INSERT INTO social_credentials')) {
      ops.push('upsert_cred')
      const [space_id, platform, account_id, cipher, expires] = values
      creds.set(`${space_id}:${platform}:${account_id}`, { space_id, platform, account_id, cipher, expires })
      return []
    }
    if (query.startsWith('SELECT cipher FROM social_credentials')) {
      const [space_id, platform, account_id] = values
      const row = creds.get(`${space_id}:${platform}:${account_id}`)
      return row ? [{ cipher: row.cipher }] : []
    }
    throw new Error(`Unhandled mock SQL query: ${query}`)
  }

  return { sql, creds, ops }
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

async function invokeMeta(handler, method, url, headers = {}, body) {
  let status = 200
  let html = ''
  const res = {
    writeHead(s) { status = s },
    end(chunk) { html = chunk },
  }
  await handler({ method, url, headers: { host: 'example.vercel.app', ...headers }, body }, res)
  return { status, html }
}

test('serverless API handles OTP, verify, profile, create, and logout', async () => {
  let sentCode = ''
  const db = createMockSql()
  const handler = createServerlessApi({
    sql: db.sql,
    spaces: createMockSpaces(),
    send: async (_phone, code) => { sentCode = code },
    now: () => 1_000_000,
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

test('Meta scopes, redirect fallback, draft preservation, schedule guard, inbox_sync errors, chat_update, and disconnect', async () => {
  const db = createMockSql()
  const spaces = createMockSpaces()
  let code = ''
  const clock = 1_700_000_000_000
  let failSync = false
  const env = {
    META_APP_ID: '12345',
    META_APP_SECRET: 'secret',
    SOCIAL_TOKEN_ENCRYPTION_KEY: 'b'.repeat(64),
    META_GRAPH_API_VERSION: 'v27.0',
  }
  const request = async url => {
    const u = new URL(url)
    if (u.pathname.endsWith('/oauth/access_token')) {
      return new Response(JSON.stringify({ access_token: 'TOK', expires_in: 3600 }))
    }
    if (u.pathname.endsWith('/me/accounts')) {
      return new Response(JSON.stringify({
        data: [{ id: '111', name: 'Test Page', access_token: 'PAGE_TOK' }],
      }))
    }
    if (u.pathname.endsWith('/111/feed')) {
      return new Response(JSON.stringify({ id: '111_999' }))
    }
    if (u.pathname.endsWith('/111/published_posts')) {
      if (failSync) return new Response(JSON.stringify({ error: { message: 'denied' } }), { status: 403 })
      return new Response(JSON.stringify({
        data: [{ id: '111_999', message: 'Hi', comments: { data: [{ id: 'c1', from: { name: 'Sara' }, message: 'Price?', created_time: new Date(clock).toISOString() }] } }],
      }))
    }
    if (u.pathname.endsWith('/111/conversations')) {
      if (failSync) return new Response(JSON.stringify({ error: { message: 'denied' } }), { status: 403 })
      return new Response(JSON.stringify({ data: [] }))
    }
    throw new Error(`Unexpected fetch: ${url}`)
  }

  const handler = createServerlessApi({ sql: db.sql, spaces, send: async (_p, c) => { code = c }, request, env, now: () => clock })
  const metaHandler = createServerlessMetaHandler({ sql: db.sql, spaces, request, env, now: () => clock })

  await invoke(handler, 'otp', { phone: '+201001234567' })
  const { body: { token } } = await invoke(handler, 'verify', { phone: '+201001234567', code })
  await invoke(handler, 'profile', { name: 'Owner' }, { token })
  const { body: { selected: id } } = await invoke(handler, 'create', { name: 'Org' }, { token })

  // meta_start falls back to host callback and includes comment/message scopes
  const ms = await invoke(handler, 'meta_start', { id, rev: 1, platform: 'facebook' }, { token })
  assert.equal(ms.status, 200)
  assert.equal(ms.body.redirectUri, 'https://example.vercel.app/meta/callback')
  const authUrl = new URL(ms.body.authorizationUrl)
  const scope = authUrl.searchParams.get('scope')
  assert.match(scope, /pages_manage_engagement/)
  assert.match(scope, /pages_messaging/)
  const state = authUrl.searchParams.get('state')

  const cb = await invokeMeta(metaHandler, 'GET', `/meta/callback?code=CODE123&state=${state}`)
  assert.equal(cb.status, 200)
  const sel = await invokeMeta(
    metaHandler,
    'POST',
    '/meta/select',
    { 'content-type': 'application/x-www-form-urlencoded', origin: 'https://example.vercel.app' },
    `state=${encodeURIComponent(state)}&account=111`,
  )
  assert.equal(sel.status, 200)
  assert.equal(db.creds.size, 1)

  // Schedule under 10 minutes is rejected instead of publishing live
  let w = (await invoke(handler, 'state', {}, { token })).body.spaces[0]
  const soon = await invoke(handler, 'publish', {
    id, rev: w.rev, text: 'Too soon', accountIds: ['facebook:111'],
    scheduledTime: new Date(clock + 120_000).toISOString(),
  }, { token })
  assert.equal(soon.status, 400)
  assert.equal(soon.body.error, 'schedule_too_soon')

  // Publish live Facebook post
  const pub = await invoke(handler, 'publish', { id, rev: w.rev, text: 'Hello FB', accountIds: ['facebook:111'] }, { token })
  assert.equal(pub.status, 200)
  w = pub.body.spaces[0]
  const livePost = w.posts[0]
  assert.equal(livePost.dest['facebook:111'], 'live')

  // Saving a draft preserves the live Facebook post instead of returning 400 or wiping it
  const draftRes = await invoke(handler, 'draft', {
    id, rev: w.rev,
    posts: [livePost, { id: 'd1', text: 'Draft note', date: new Date(clock).toISOString(), dest: { local: 'draft' } }],
    media: [],
  }, { token })
  assert.equal(draftRes.status, 200)
  w = draftRes.body.spaces[0]
  assert.equal(w.posts.length, 2)
  assert.ok(w.posts.some(p => p.id === livePost.id && p.dest['facebook:111'] === 'live'))
  assert.ok(w.posts.some(p => p.id === 'd1' && p.dest.local === 'draft'))

  // inbox_sync returns 502 sync_failed when all Graph API requests fail
  failSync = true
  const failedSync = await invoke(handler, 'inbox_sync', { id, rev: w.rev }, { token })
  assert.equal(failedSync.status, 502)
  assert.equal(failedSync.body.error, 'sync_failed')

  // inbox_sync succeeds and chat_update persists unread/done
  failSync = false
  const okSync = await invoke(handler, 'inbox_sync', { id, rev: w.rev }, { token })
  assert.equal(okSync.status, 200)
  w = okSync.body.spaces[0]
  assert.equal(w.chats[0].id, 'comment:c1')
  const updated = await invoke(handler, 'chat_update', { id, rev: w.rev, chatId: 'comment:c1', unread: false, done: true }, { token })
  assert.equal(updated.status, 200)
  w = updated.body.spaces[0]
  assert.equal(w.chats[0].unread, false)
  assert.equal(w.chats[0].done, true)

  // disconnect marks account inactive and deletes credentials
  const disc = await invoke(handler, 'disconnect', { id, rev: w.rev, accountId: 'facebook:111' }, { token })
  assert.equal(disc.status, 200)
  w = disc.body.spaces[0]
  assert.equal(w.accounts[0].active, false)
  assert.equal(db.creds.size, 0)
})

test('serverless-meta does not delete credentials when spaces.put throws conflict', async () => {
  const db = createMockSql()
  db.creds.set('ws1:facebook:111', { space_id: 'ws1', platform: 'facebook', account_id: '111', cipher: 'keep', expires: 999 })
  const conflictSpaces = {
    async get() {
      return { id: 'ws1', rev: 1, name: 'WS', members: [{ phone: '+201001234567', role: 'owner', pending: false }], accounts: [] }
    },
    async put() {
      throw Object.assign(new Error('conflict'), { status: 409 })
    },
  }
  const env = {
    META_APP_ID: '12345',
    META_APP_SECRET: 'secret',
    SOCIAL_TOKEN_ENCRYPTION_KEY: 'b'.repeat(64),
  }
  const request = async url => {
    const u = new URL(url)
    if (u.pathname.endsWith('/oauth/access_token')) return new Response(JSON.stringify({ access_token: 'TOK', expires_in: 3600 }))
    if (u.pathname.endsWith('/me/accounts')) return new Response(JSON.stringify({ data: [{ id: '111', name: 'Page', access_token: 'NEW_TOK' }] }))
    throw new Error(url)
  }
  const apiHandler = createServerlessApi({ sql: db.sql, spaces: conflictSpaces, send: async () => {}, request, env, now: () => 1000 })
  const metaHandler = createServerlessMetaHandler({ sql: db.sql, spaces: conflictSpaces, request, env, now: () => 1000 })

  // Seed session and flow directly via sql
  await db.sql`INSERT INTO sessions (id, phone, expires) VALUES (${'sess'}, ${'+201001234567'}, ${9999999})`
  const { createHash } = await import('node:crypto')
  const state = 'a'.repeat(43)
  const stateHash = createHash('sha256').update(state).digest('hex')
  await db.sql`INSERT INTO meta_flows (state_hash, phone, session_id, space_id, platform, expires, candidates) VALUES (${stateHash}, ${'+201001234567'}, ${'sess'}, ${'ws1'}, ${'facebook'}, ${9999999}, NULL)`

  const cb = await invokeMeta(metaHandler, 'GET', `/meta/callback?code=CODE123&state=${state}`)
  assert.equal(cb.status, 200)
  const sel = await invokeMeta(
    metaHandler,
    'POST',
    '/meta/select',
    { 'content-type': 'application/x-www-form-urlencoded', origin: 'https://example.vercel.app' },
    `state=${encodeURIComponent(state)}&account=111`,
  )
  assert.equal(sel.status, 500)
  assert.equal(db.creds.get('ws1:facebook:111')?.cipher, 'keep')
  assert.ok(apiHandler)
})

test('api/meta/[action].mjs returns clean 503 JSON when DATABASE_URL is missing', async () => {
  const prev = process.env.DATABASE_URL
  delete process.env.DATABASE_URL
  let payload = ''
  const res = {
    statusCode: 200,
    headers: {},
    setHeader(k, v) { this.headers[k.toLowerCase()] = v },
    end(chunk) { payload = chunk },
  }
  await metaApiHandler({ method: 'GET', url: '/meta/callback', headers: {} }, res)
  if (prev !== undefined) process.env.DATABASE_URL = prev
  assert.equal(res.statusCode, 503)
  assert.deepEqual(JSON.parse(payload), { error: 'provider' })
})
