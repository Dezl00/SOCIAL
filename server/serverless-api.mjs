import { createDecipheriv, createHash, randomBytes, randomInt, randomUUID } from 'node:crypto'
import { neon } from '@neondatabase/serverless'
import { createBusinessStore } from './business-store.mjs'
import { SmsUnavailable, whySms } from './whysms.mjs'

const hash = value => createHash('sha256').update(value).digest('hex')
const fail = (status, reason) => { throw Object.assign(new Error(reason), { status }) }
const check = (value, code = 400, err = 'invalid') => { if (!value) fail(code, err) }
const valid = phone => typeof phone === 'string' && /^\+[1-9]\d{7,14}$/.test(phone)
const title = value => { check(typeof value === 'string' && value.trim().length > 0 && value.length < 81); return value.trim() }
const roles = ['admin', 'editor', 'reviewer', 'support', 'viewer']

function openCipher(value, keyHex) {
  if (!keyHex) fail(503, 'meta_config')
  const key = Buffer.from(keyHex.trim(), 'hex')
  if (key.length !== 32) fail(503, 'meta_config')
  const [iv, tag, data] = value.split('.')
  const decipher = createDecipheriv('aes-256-gcm', key, Buffer.from(iv, 'base64url'))
  decipher.setAuthTag(Buffer.from(tag, 'base64url'))
  return Buffer.concat([decipher.update(Buffer.from(data, 'base64url')), decipher.final()]).toString('utf8')
}

function clientAddress(req) {
  const forwarded = req.headers['x-forwarded-for']
  if (typeof forwarded === 'string' && forwarded.trim()) {
    return forwarded.split(',')[0].trim()
  }
  const realIp = req.headers['x-real-ip']
  if (typeof realIp === 'string' && realIp.trim()) return realIp.trim()
  return req.socket?.remoteAddress || 'unknown'
}

async function readJsonBody(req) {
  if (req.body !== undefined) {
    if (typeof req.body === 'string') {
      try { return JSON.parse(req.body) } catch { fail(400, 'invalid') }
    }
    if (req.body && typeof req.body === 'object' && !Buffer.isBuffer(req.body)) {
      return req.body
    }
  }
  const chunks = []
  let length = 0
  for await (const chunk of req) {
    length += chunk.length
    check(length <= 7 * 1024 * 1024, 413, 'large')
    chunks.push(chunk)
  }
  try { return JSON.parse(Buffer.concat(chunks).toString('utf8')) } catch { fail(400, 'invalid') }
}

export function createServerlessApi({
  databaseUrl = process.env.DATABASE_URL,
  sql = databaseUrl ? neon(databaseUrl) : null,
  spaces = databaseUrl ? createBusinessStore(databaseUrl) : null,
  send = whySms({ env: process.env }),
  request = globalThis.fetch,
  ttl = 300000,
  now = Date.now,
  env = process.env,
} = {}) {
  if (!sql || !spaces) {
    throw new Error('DATABASE_URL is required')
  }

  let schemaPromise
  function ensureSchema() {
    if (!schemaPromise) {
      schemaPromise = Promise.all([
        sql`CREATE TABLE IF NOT EXISTS spaces (id TEXT PRIMARY KEY, payload TEXT NOT NULL)`,
        sql`CREATE TABLE IF NOT EXISTS users (phone TEXT PRIMARY KEY, name TEXT)`,
        sql`CREATE TABLE IF NOT EXISTS sessions (id TEXT PRIMARY KEY, phone TEXT, expires BIGINT)`,
        sql`CREATE TABLE IF NOT EXISTS meta_flows (state_hash TEXT PRIMARY KEY, phone TEXT, session_id TEXT, space_id TEXT, platform TEXT, expires BIGINT, candidates TEXT)`,
        sql`CREATE TABLE IF NOT EXISTS social_credentials (space_id TEXT, platform TEXT, account_id TEXT, cipher TEXT, expires BIGINT, PRIMARY KEY (space_id, platform, account_id))`,
        sql`CREATE TABLE IF NOT EXISTS otp_challenges (phone TEXT PRIMARY KEY, code_hash TEXT, sent BIGINT NOT NULL, expires BIGINT NOT NULL, attempts INT NOT NULL DEFAULT 0)`,
        sql`CREATE TABLE IF NOT EXISTS rate_limits (key TEXT PRIMARY KEY, count INT NOT NULL, reset_at BIGINT NOT NULL)`,
      ]).catch(err => {
        schemaPromise = null
        throw err
      })
    }
    return schemaPromise
  }

  async function rate(key, max) {
    const t = now()
    const resetAt = t + 600000
    const rows = await sql`
      INSERT INTO rate_limits (key, count, reset_at)
      VALUES (${key}, 1, ${resetAt})
      ON CONFLICT (key) DO UPDATE
      SET count = CASE WHEN rate_limits.reset_at < ${t} THEN 1 ELSE rate_limits.count + 1 END,
          reset_at = CASE WHEN rate_limits.reset_at < ${t} THEN ${resetAt} ELSE rate_limits.reset_at END
      RETURNING count
    `
    check(Number(rows[0]?.count) <= max, 429, 'rate')
  }

  async function list(phone) {
    const userRows = await sql`SELECT name FROM users WHERE phone = ${phone}`
    const data = { name: userRows[0]?.name ?? '', spaces: [], invites: [] }
    for (const w of await spaces.all()) {
      const member = w.members.find(m => m.phone === phone)
      if (!member) continue
      if (member.pending) {
        data.invites.push({ id: w.id, name: w.name, role: member.role })
        continue
      }
      w.role = member.role
      if (!['owner', 'admin'].includes(w.role)) {
        w.members = w.members
          .filter(m => !m.pending)
          .map(m => ({ ...m, phone: m.phone === phone ? phone : '' }))
      }
      data.spaces.push(w)
    }
    return data
  }

  const store = w => spaces.put(w)

  async function run(route, p, req) {
    const address = clientAddress(req)
    if (route === 'otp') {
      check(valid(p.phone))
      await rate('ip' + address, 40)
      await rate(p.phone, 5)
      const prevRows = await sql`SELECT sent FROM otp_challenges WHERE phone = ${p.phone}`
      const prev = prevRows[0]
      const t = now()
      check(!prev || Number(prev.sent) + 45000 <= t, 429, 'rate')

      const code = String(randomInt(100000, 1000000))
      const exp = t + ttl
      await sql`
        INSERT INTO otp_challenges (phone, code_hash, sent, expires, attempts)
        VALUES (${p.phone}, NULL, ${t}, ${exp}, 0)
        ON CONFLICT (phone) DO UPDATE
        SET code_hash = NULL, sent = EXCLUDED.sent, expires = EXCLUDED.expires, attempts = 0
      `
      try {
        await send(p.phone, code)
      } catch (error) {
        await sql`DELETE FROM otp_challenges WHERE phone = ${p.phone} AND sent = ${t}`
        fail(503, error instanceof SmsUnavailable ? 'provider' : 'sms_failed')
      }
      const updated = await sql`
        UPDATE otp_challenges
        SET code_hash = ${hash(code)}, expires = ${now() + ttl}
        WHERE phone = ${p.phone} AND sent = ${t}
        RETURNING phone
      `
      check(updated.length > 0, 503, 'sms_failed')
      return { ok: true }
    }

    if (route === 'verify') {
      check(valid(p.phone) && typeof p.code === 'string')
      await rate('check' + address, 80)
      const t = now()
      const rows = await sql`
        UPDATE otp_challenges
        SET attempts = attempts + 1
        WHERE phone = ${p.phone} AND code_hash IS NOT NULL AND expires > ${t}
        RETURNING code_hash, attempts
      `
      const e = rows[0]
      check(e?.code_hash && Number(e.attempts) <= 5 && e.code_hash === hash(p.code), 400, 'otp')
      await sql`DELETE FROM otp_challenges WHERE phone = ${p.phone}`
      const token = randomBytes(32).toString('hex')
      await sql`
        INSERT INTO sessions (id, phone, expires)
        VALUES (${hash(token)}, ${p.phone}, ${now() + 30 * 86400000})
      `
      return { token, ...await list(p.phone) }
    }

    const id = hash((req.headers.authorization || '').replace(/^Bearer /, ''))
    const sessionRows = await sql`SELECT phone FROM sessions WHERE id = ${id} AND expires > ${now()}`
    const phone = sessionRows[0]?.phone
    check(phone, 401, 'expired')

    if (route === 'logout') {
      await sql`DELETE FROM sessions WHERE id = ${id}`
      return {}
    }
    if (route === 'state') return list(phone)

    if (route === 'profile') {
      const name = title(p.name)
      await sql`
        INSERT INTO users (phone, name)
        VALUES (${phone}, ${name})
        ON CONFLICT (phone) DO UPDATE SET name = EXCLUDED.name
      `
      for (const w of await spaces.all()) {
        const m = w.members.find(v => v.phone === phone && !v.pending)
        if (m) {
          m.name = name
          w.rev++
          await store(w)
        }
      }
      return list(phone)
    }

    const userRows = await sql`SELECT name FROM users WHERE phone = ${phone}`
    const name = userRows[0]?.name
    check(name)

    if (route === 'create') {
      const w = {
        id: randomUUID(),
        rev: 1,
        name: title(p.name),
        members: [{ name, phone, role: 'owner', pending: false }],
        accounts: [],
        chats: [],
        events: [],
        posts: [],
        media: [],
      }
      await store(w)
      return { ...await list(phone), selected: w.id }
    }

    const record = typeof p.id === 'string' && await spaces.get(p.id)
    check(record, 403, 'denied')
    const w = record
    const me = w.members.find(m => m.phone === phone)
    check(me, 403, 'denied')

    if (route === 'accept' || route === 'decline') {
      check(me.pending, 403, 'denied')
      if (route === 'accept') Object.assign(me, { pending: false, name })
      else w.members = w.members.filter(m => m !== me)
    } else {
      check(!me.pending, 403, 'denied')
      check(p.rev === w.rev, 409, 'conflict')
      const admin = ['owner', 'admin'].includes(me.role)
      if (route === 'meta_start') {
        check(admin, 403, 'denied')
        check(p.platform === 'facebook' || p.platform === 'instagram')
        await rate('meta' + phone, 10)
        const appId = env.META_APP_ID?.trim()
        const secret = env.META_APP_SECRET?.trim()
        const keyHex = env.SOCIAL_TOKEN_ENCRYPTION_KEY?.trim()
        const version = env.META_GRAPH_API_VERSION?.trim() || 'v27.0'
        const host = req.headers?.host
        const defaultRedirect = host ? `https://${host}/meta/callback` : ''
        const redirect = env.META_REDIRECT_URI?.trim() || defaultRedirect
        if (!appId || !secret || !keyHex || !redirect || !/^v\d+\.0$/.test(version)) {
          throw new Error('meta_config')
        }
        let encryptionKey
        try { encryptionKey = Buffer.from(keyHex, 'hex') } catch { throw new Error('meta_config') }
        if (encryptionKey.length !== 32) throw new Error('meta_config')
        const redirectUrl = new URL(redirect)
        if (!['http:', 'https:'].includes(redirectUrl.protocol)) throw new Error('meta_config')
        const state = randomBytes(32).toString('base64url')
        const stateHash = createHash('sha256').update(state).digest('hex')
        await sql`
          INSERT INTO meta_flows (state_hash, phone, session_id, space_id, platform, expires, candidates)
          VALUES (${stateHash}, ${phone}, ${id}, ${w.id}, ${p.platform}, ${now() + 600000}, NULL)
        `
        const authorize = p.platform === 'instagram'
          ? 'https://www.instagram.com/oauth/authorize'
          : `https://www.facebook.com/${version}/dialog/oauth`
        const url = new URL(authorize)
        url.searchParams.set('client_id', appId)
        url.searchParams.set('redirect_uri', redirectUrl.href)
        url.searchParams.set('response_type', 'code')
        url.searchParams.set('state', state)
        url.searchParams.set('scope', p.platform === 'instagram'
          ? 'instagram_business_basic,instagram_business_content_publishing'
          : 'pages_show_list,pages_read_engagement,pages_manage_posts,pages_manage_engagement,pages_messaging,instagram_basic,instagram_content_publish')
        return { authorizationUrl: url.href, redirectUri: redirectUrl.href, expiresIn: 600 }
      }

      if (route === 'disconnect') {
        check(admin, 403, 'denied')
        check(typeof p.accountId === 'string' && p.accountId.trim().length > 0, 400, 'invalid')
        const acc = (w.accounts || []).find(a => a.id === p.accountId)
        check(acc, 404, 'missing')
        acc.active = false
        if (acc.type && acc.remoteId) {
          await sql`
            DELETE FROM social_credentials
            WHERE space_id = ${w.id} AND platform = ${acc.type} AND account_id = ${acc.remoteId}
          `
        }
      } else if (route === 'publish') {
        check(admin || me.role === 'editor', 403, 'denied')
        check(typeof p.text === 'string' && p.text.trim().length > 0 && p.text.length <= 10000)
        check(Array.isArray(p.accountIds) && p.accountIds.length > 0 && p.accountIds.length <= 20)
        const version = env.META_GRAPH_API_VERSION?.trim() || 'v27.0'
        const message = p.text.trim()
        let isScheduled = false
        let scheduledMs = NaN
        if (p.scheduledTime !== undefined && p.scheduledTime !== null && p.scheduledTime !== '') {
          scheduledMs = Date.parse(p.scheduledTime)
          check(Number.isFinite(scheduledMs), 400, 'invalid')
          check(scheduledMs > now() + 600000, 400, 'schedule_too_soon')
          isScheduled = true
        }
        const dest = {}
        const externalIds = {}

        for (const accountId of p.accountIds) {
          const acc = (w.accounts || []).find(a => a.id === accountId && a.active)
          check(acc && acc.provider === 'meta' && acc.type === 'facebook' && acc.remoteId, 400, 'invalid')
          const credRows = await sql`
            SELECT cipher FROM social_credentials
            WHERE space_id = ${w.id} AND platform = ${acc.type} AND account_id = ${acc.remoteId}
          `
          check(credRows.length > 0, 403, 'denied')
          const accessToken = openCipher(credRows[0].cipher, env.SOCIAL_TOKEN_ENCRYPTION_KEY)
          const body = new URLSearchParams({ message, access_token: accessToken })
          if (isScheduled) {
            body.set('published', 'false')
            body.set('scheduled_publish_time', String(Math.floor(scheduledMs / 1000)))
          }
          const response = await request(`https://graph.facebook.com/${version}/${acc.remoteId}/feed`, {
            method: 'POST',
            headers: { 'Content-Type': 'application/x-www-form-urlencoded', Accept: 'application/json' },
            body,
          })
          let result = null
          try { result = await response.json() } catch {}
          if (!response.ok || !result?.id) {
            fail(502, 'publish_failed')
          }
          dest[acc.id] = isScheduled ? 'scheduled' : 'live'
          externalIds[acc.id] = String(result.id)
        }

        w.posts = Array.isArray(w.posts) ? w.posts : []
        w.posts.unshift({
          id: randomUUID(),
          text: message,
          date: isScheduled ? new Date(scheduledMs).toISOString() : new Date(now()).toISOString(),
          asset: null,
          dest,
          versions: {},
          externalIds,
        })
      } else if (route === 'inbox_sync') {
        const version = env.META_GRAPH_API_VERSION?.trim() || 'v27.0'
        const fbAccounts = (w.accounts || []).filter(a => a.active && a.provider === 'meta' && a.type === 'facebook' && a.remoteId)
        const prevById = new Map((w.chats || []).map(c => [c.id, c]))
        const synced = []
        let attemptedCalls = 0
        let failedCalls = 0
        const syncWarnings = []

        for (const acc of fbAccounts) {
          const credRows = await sql`
            SELECT cipher FROM social_credentials
            WHERE space_id = ${w.id} AND platform = ${acc.type} AND account_id = ${acc.remoteId}
          `
          if (!credRows.length) {
            syncWarnings.push(`${acc.id}:missing_credentials`)
            continue
          }
          const accessToken = openCipher(credRows[0].cipher, env.SOCIAL_TOKEN_ENCRYPTION_KEY)

          attemptedCalls++
          try {
            const postsUrl = new URL(`https://graph.facebook.com/${version}/${acc.remoteId}/published_posts`)
            postsUrl.searchParams.set('fields', 'id,message,comments.limit(20){id,from,message,created_time}')
            postsUrl.searchParams.set('limit', '10')
            const postsRes = await request(postsUrl.href, { headers: { Authorization: `Bearer ${accessToken}` } })
            if (postsRes.ok) {
              const postsData = await postsRes.json()
              for (const post of postsData?.data || []) {
                for (const cm of post?.comments?.data || []) {
                  if (!cm?.id || !cm?.message) continue
                  const chatId = `comment:${cm.id}`
                  const prev = prevById.get(chatId)
                  synced.push({
                    id: chatId,
                    name: cm.from?.name || 'معلّق فيسبوك',
                    account: acc.id,
                    comment: true,
                    unread: prev ? prev.unread : true,
                    done: prev ? prev.done : false,
                    remoteId: cm.id,
                    postId: post.id,
                    messages: prev?.messages?.length
                      ? prev.messages
                      : [{ id: cm.id, own: false, body: cm.message, at: cm.created_time || new Date(now()).toISOString() }],
                  })
                }
              }
            } else {
              failedCalls++
              syncWarnings.push(`${acc.id}:comments_failed`)
            }
          } catch {
            failedCalls++
            syncWarnings.push(`${acc.id}:comments_failed`)
          }

          attemptedCalls++
          try {
            const convUrl = new URL(`https://graph.facebook.com/${version}/${acc.remoteId}/conversations`)
            convUrl.searchParams.set('fields', 'id,participants,messages.limit(15){id,from,message,created_time}')
            convUrl.searchParams.set('limit', '15')
            const convRes = await request(convUrl.href, { headers: { Authorization: `Bearer ${accessToken}` } })
            if (convRes.ok) {
              const convData = await convRes.json()
              for (const conv of convData?.data || []) {
                const msgs = (conv?.messages?.data || [])
                  .filter(m => m?.message)
                  .reverse()
                  .map(m => ({
                    id: m.id,
                    own: String(m.from?.id || '') === String(acc.remoteId),
                    body: m.message,
                    at: m.created_time || new Date(now()).toISOString(),
                  }))
                if (!msgs.length) continue
                const participant = (conv.participants?.data || []).find(part => String(part.id) !== String(acc.remoteId))
                const chatId = `dm:${conv.id}`
                const prev = prevById.get(chatId)
                synced.push({
                  id: chatId,
                  name: participant?.name || 'مراسل فيسبوك',
                  account: acc.id,
                  comment: false,
                  unread: prev ? prev.unread : !msgs[msgs.length - 1].own,
                  done: prev ? prev.done : false,
                  remoteId: conv.id,
                  recipientId: participant?.id || null,
                  messages: msgs,
                })
              }
            } else {
              failedCalls++
              syncWarnings.push(`${acc.id}:messages_failed`)
            }
          } catch {
            failedCalls++
            syncWarnings.push(`${acc.id}:messages_failed`)
          }
        }

        if (attemptedCalls > 0 && failedCalls === attemptedCalls) {
          fail(502, 'sync_failed')
        }

        const syncedIds = new Set(synced.map(c => c.id))
        const remaining = (w.chats || []).filter(c => !syncedIds.has(c.id))
        w.chats = [...synced, ...remaining]
        w.rev++
        await store(w)
        return { ...await list(phone), ...(syncWarnings.length ? { warnings: syncWarnings } : {}) }
      } else if (route === 'chat_update') {
        check(typeof p.chatId === 'string' && p.chatId.length > 0, 400, 'invalid')
        const chat = (w.chats || []).find(c => c.id === p.chatId)
        check(chat, 404, 'missing')
        const hasUnread = typeof p.unread === 'boolean'
        const hasDone = typeof p.done === 'boolean'
        check(hasUnread || hasDone, 400, 'invalid')
        if (hasDone) {
          check(admin || ['editor', 'support'].includes(me.role), 403, 'denied')
          chat.done = p.done
        }
        if (hasUnread) {
          chat.unread = p.unread
        }
      } else if (route === 'reply') {
        check(admin || ['editor', 'support'].includes(me.role), 403, 'denied')
        check(typeof p.chatId === 'string' && typeof p.text === 'string' && p.text.trim().length > 0 && p.text.length <= 5000)
        const chat = (w.chats || []).find(c => c.id === p.chatId)
        check(chat, 404, 'missing')
        const acc = (w.accounts || []).find(a => a.id === chat.account && a.active)
        check(acc && acc.provider === 'meta' && acc.type === 'facebook' && acc.remoteId, 400, 'invalid')
        const credRows = await sql`
          SELECT cipher FROM social_credentials
          WHERE space_id = ${w.id} AND platform = ${acc.type} AND account_id = ${acc.remoteId}
        `
        check(credRows.length > 0, 403, 'denied')
        const accessToken = openCipher(credRows[0].cipher, env.SOCIAL_TOKEN_ENCRYPTION_KEY)
        const version = env.META_GRAPH_API_VERSION?.trim() || 'v27.0'
        const replyText = p.text.trim()

        if (chat.comment && chat.remoteId) {
          const response = await request(`https://graph.facebook.com/${version}/${chat.remoteId}/comments`, {
            method: 'POST',
            headers: { 'Content-Type': 'application/x-www-form-urlencoded', Accept: 'application/json' },
            body: new URLSearchParams({ message: replyText, access_token: accessToken }),
          })
          if (!response.ok) fail(502, 'publish_failed')
        } else if (!chat.comment && chat.recipientId) {
          const response = await request(`https://graph.facebook.com/${version}/${acc.remoteId}/messages`, {
            method: 'POST',
            headers: { 'Content-Type': 'application/json', Accept: 'application/json' },
            body: JSON.stringify({
              recipient: { id: chat.recipientId },
              message: { text: replyText },
              access_token: accessToken,
            }),
          })
          if (!response.ok) fail(502, 'publish_failed')
        } else {
          fail(400, 'invalid')
        }

        chat.messages = Array.isArray(chat.messages) ? chat.messages : []
        chat.messages.push({ id: randomUUID(), own: true, body: replyText, at: new Date(now()).toISOString() })
        chat.unread = false
        chat.done = false
      } else if (route === 'draft') {
        check(admin || me.role === 'editor', 403, 'denied')
        check(Array.isArray(p.posts) && p.posts.length <= 300)
        // Only drafts can be modified here; server-published/scheduled posts are always preserved.
        const isLocalDraft = post =>
          post &&
          typeof post.id === 'string' &&
          typeof post.text === 'string' &&
          post.text.length <= 10000 &&
          Number.isFinite(Date.parse(post.date)) &&
          post.dest &&
          typeof post.dest === 'object' &&
          Object.values(post.dest).every(s => s === 'draft' || s === 'deleted')
        const serverPosts = (Array.isArray(w.posts) ? w.posts : []).filter(post => !isLocalDraft(post))
        const serverIds = new Set(serverPosts.map(post => post.id))
        const incomingDrafts = []
        for (const post of p.posts) {
          check(post && typeof post.id === 'string', 400, 'invalid')
          if (serverIds.has(post.id)) continue
          check(isLocalDraft(post), 400, 'invalid')
          incomingDrafts.push({
            id: post.id,
            text: post.text,
            date: post.date,
            asset: typeof post.asset === 'string' ? post.asset : null,
            dest: { local: post.dest.local === 'deleted' ? 'deleted' : 'draft' },
            versions: {},
          })
        }
        check(
          Array.isArray(p.media) &&
          p.media.every(m =>
            m &&
            typeof m.id === 'string' &&
            typeof m.src === 'string' &&
            /^data:image\/(jpeg|png|webp);base64,[a-zA-Z0-9+/=]+$/.test(m.src) &&
            typeof m.folder === 'string' &&
            typeof m.name === 'string'
          )
        )
        w.posts = [...serverPosts, ...incomingDrafts]
        w.media = p.media
      } else {
        check(admin, 403, 'denied')
        if (route === 'rename') w.name = title(p.name)
        else {
          check(valid(p.phone) && p.phone !== phone)
          const found = w.members.find(m => m.phone === p.phone)
          check(found?.role !== 'owner' && (me.role === 'owner' || (p.role !== 'admin' && found?.role !== 'admin')), 403, 'denied')
          if (route === 'remove') {
            check(found)
            w.members = w.members.filter(m => m !== found)
          } else {
            check(roles.includes(p.role))
            if (route === 'invite') {
              check(!found, 409, 'duplicate')
              w.members.push({ name: p.phone, phone: p.phone, role: p.role, pending: true })
            } else if (route === 'role') {
              check(found)
              found.role = p.role
            } else fail(404, 'missing')
          }
        }
      }
    }

    w.rev++
    await store(w)
    return { ...await list(phone), ...(route === 'accept' ? { selected: w.id } : {}) }
  }

  return async function handler(req, res) {
    res.setHeader('X-Content-Type-Options', 'nosniff')
    res.setHeader('Cache-Control', 'no-store')
    res.setHeader('Content-Type', 'application/json')
    try {
      const path = new URL(req.url, 'http://localhost').pathname
      check(req.method === 'POST' && path.startsWith('/api/') && req.headers['content-type']?.startsWith('application/json'))
      if (req.headers.origin) {
        check(new URL(req.headers.origin).host === req.headers.host, 403, 'denied')
      }
      const val = await readJsonBody(req)
      check(val && typeof val === 'object' && !Array.isArray(val))
      await ensureSchema()
      const route = path.slice(5)
      const result = await run(route, val, req)
      res.statusCode = 200
      res.end(JSON.stringify(result))
    } catch (e) {
      if (e.message === 'meta_config') e.status = 503
      res.statusCode = e.status || 500
      res.end(JSON.stringify({ error: e.status ? e.message : 'internal' }))
    }
  }
}
