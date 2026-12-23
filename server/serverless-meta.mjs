import { createCipheriv, createDecipheriv, createHash, randomBytes } from 'node:crypto'
import { neon } from '@neondatabase/serverless'
import { createBusinessStore } from './business-store.mjs'

const digest = value => createHash('sha256').update(value).digest()
const escape = value => String(value).replace(/[&<>"']/g, ch => ({ '&': '&amp;', '<': '&lt;', '>': '&gt;', '"': '&quot;', "'": '&#39;' }[ch]))

function page(title, body) {
  return `<!doctype html>
<html lang="ar" dir="rtl">
<head>
<meta charset="utf-8">
<meta name="viewport" content="width=device-width,initial-scale=1">
<title>${escape(title)} · نسق</title>
<style>
  :root {
    --paper: #ffffff;
    --ink: #142132;
    --muted: #637083;
    --line: #e3e7eb;
    --brand: #00765e;
    --brand-tint: rgba(0, 118, 94, 0.085);
    --red: #c43646;
    --red-tint: rgba(196, 54, 70, 0.085);
    --on-brand: #ffffff;
  }
  @media (prefers-color-scheme: dark) {
    :root {
      --paper: #000000;
      --ink: #f4f7fa;
      --muted: #a7b2bf;
      --line: #292e33;
      --brand: #5cdfba;
      --brand-tint: rgba(92, 223, 186, 0.17);
      --red: #ff8389;
      --red-tint: rgba(255, 131, 137, 0.17);
      --on-brand: #000000;
    }
  }
  * { box-sizing: border-box; }
  body {
    margin: 0;
    min-height: 100dvh;
    display: flex;
    align-items: center;
    justify-content: center;
    padding: 24px;
    background: var(--paper);
    color: var(--ink);
    font-family: 'IBM Plex Sans Arabic', 'Segoe UI', Tahoma, system-ui, -apple-system, sans-serif;
    line-height: 1.65;
  }
  main {
    width: 100%;
    max-width: 480px;
    border: 1px solid var(--line);
    border-radius: 18px;
    padding: 28px 24px;
    background: var(--paper);
    box-shadow: 0 8px 30px rgba(20, 33, 50, 0.04);
  }
  .top-row {
    display: flex;
    align-items: center;
    justify-content: space-between;
    margin-bottom: 20px;
    padding-bottom: 14px;
    border-bottom: 1px solid var(--line);
  }
  .brand {
    display: flex;
    align-items: center;
    gap: 8px;
    font-weight: 700;
    font-size: 15px;
    color: var(--ink);
  }
  .brand-dot {
    width: 10px;
    height: 10px;
    border-radius: 999px;
    background: var(--brand);
  }
  .pill {
    font-size: 12px;
    font-weight: 600;
    color: var(--brand);
    background: var(--brand-tint);
    padding: 4px 10px;
    border-radius: 999px;
  }
  .badge {
    width: 48px;
    height: 48px;
    border-radius: 14px;
    display: flex;
    align-items: center;
    justify-content: center;
    margin-bottom: 14px;
  }
  .badge.ok { background: var(--brand-tint); color: var(--brand); }
  .badge.err { background: var(--red-tint); color: var(--red); }
  h1 {
    margin: 0 0 6px;
    font-size: 20px;
    font-weight: 700;
    color: var(--ink);
    text-align: right;
  }
  p {
    margin: 0 0 20px;
    font-size: 14px;
    color: var(--muted);
    text-align: right;
  }
  .btn {
    display: flex;
    align-items: center;
    justify-content: center;
    width: 100%;
    padding: 13px 18px;
    border-radius: 12px;
    font: inherit;
    font-size: 14px;
    font-weight: 600;
    text-decoration: none;
    cursor: pointer;
    border: 1px solid transparent;
    transition: opacity .15s ease, background .15s ease;
  }
  .btn-primary {
    background: var(--brand);
    color: var(--on-brand);
  }
  .btn-primary:hover { opacity: .92; }
  .choices {
    display: flex;
    flex-direction: column;
    gap: 10px;
    max-height: 52vh;
    overflow-y: auto;
    padding: 2px;
  }
  .choice {
    display: flex;
    align-items: center;
    justify-content: space-between;
    gap: 12px;
    width: 100%;
    padding: 13px 14px;
    border: 1px solid var(--line);
    background: var(--paper);
    color: var(--ink);
    border-radius: 14px;
    font: inherit;
    font-size: 14px;
    font-weight: 600;
    cursor: pointer;
    text-align: right;
    transition: border-color .15s ease, background .15s ease, transform .12s ease;
  }
  .choice:hover {
    background: var(--brand-tint);
    border-color: var(--brand);
    transform: translateY(-1px);
  }
  .choice-main {
    display: flex;
    align-items: center;
    gap: 12px;
    min-width: 0;
  }
  .choice-icon {
    width: 40px;
    height: 40px;
    border-radius: 11px;
    flex-shrink: 0;
    display: flex;
    align-items: center;
    justify-content: center;
    background: var(--brand-tint);
    color: var(--brand);
  }
  .choice-meta {
    display: flex;
    flex-direction: column;
    gap: 2px;
    min-width: 0;
  }
  .choice-title {
    font-size: 14px;
    font-weight: 700;
    color: var(--ink);
    white-space: nowrap;
    overflow: hidden;
    text-overflow: ellipsis;
  }
  .choice-sub {
    font-size: 12px;
    font-weight: 400;
    color: var(--muted);
  }
  .footer-link {
    display: block;
    text-align: center;
    margin-top: 18px;
    font-size: 13px;
    font-weight: 600;
    color: var(--muted);
    text-decoration: none;
  }
  .footer-link:hover { color: var(--ink); }
</style>
</head>
<body><main><div class="top-row"><div class="brand"><span class="brand-dot"></span><span>نسق</span></div><span class="pill">ربط الحسابات</span></div>${body}</main></body>
</html>`
}

function messagePage(title, message, href = '/', ok = false) {
  const icon = ok
    ? '<svg width="24" height="24" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2.2" stroke-linecap="round" stroke-linejoin="round"><path d="M20 6 9 17l-5-5"/></svg>'
    : '<svg width="24" height="24" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2.2" stroke-linecap="round" stroke-linejoin="round"><circle cx="12" cy="12" r="10"/><line x1="15" y1="9" x2="9" y2="15"/><line x1="9" y1="9" x2="15" y2="15"/></svg>'
  return page(
    title,
    `<div class="badge ${ok ? 'ok' : 'err'}">${icon}</div><h1>${escape(title)}</h1><p>${escape(message)}</p><a class="btn btn-primary" href="${escape(href)}">العودة إلى نسق</a>`
  )
}

function selectionPage(state, candidates, platform) {
  const fbIcon = '<svg width="20" height="20" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round" stroke-linejoin="round"><path d="M18 2h-3a5 5 0 0 0-5 5v3H7v4h3v8h4v-8h3l1-4h-4V7a1 1 0 0 1 1-1h3z"/></svg>'
  const igIcon = '<svg width="20" height="20" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round" stroke-linejoin="round"><rect width="20" height="20" x="2" y="2" rx="5" ry="5"/><path d="M16 11.37A4 4 0 1 1 12.63 8 4 4 0 0 1 16 11.37z"/><line x1="17.5" x2="17.51" y1="6.5" y2="6.5"/></svg>'
  const arrowIcon = '<svg width="18" height="18" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round" stroke-linejoin="round" style="color:var(--brand);flex-shrink:0"><path d="m15 18-6-6 6-6"/></svg>'
  const choices = candidates.map(item => {
    const titleText = platform === 'instagram'
      ? `@${item.username || item.name}`
      : item.name
    const subText = platform === 'instagram'
      ? 'حساب إنستجرام احترافي'
      : (item.instagram ? `صفحة فيسبوك · @${item.instagram.username || 'Instagram'}` : 'صفحة فيسبوك')
    const platIcon = platform === 'instagram' ? igIcon : fbIcon
    return `<button class="choice" name="account" value="${escape(item.id)}" type="submit"><span class="choice-main"><span class="choice-icon">${platIcon}</span><span class="choice-meta"><span class="choice-title">${escape(titleText)}</span><span class="choice-sub">${escape(subText)}</span></span></span>${arrowIcon}</button>`
  }).join('')
  return page(
    'اختيار الحساب',
    `<h1>اختر الحساب الذي تريد ربطه</h1><p>اضغط على الصفحة أو الحساب لحفظه داخل مساحة الشركة الحالية.</p><form method="post" action="/meta/select"><input type="hidden" name="state" value="${escape(state)}"><div class="choices">${choices}</div></form><a class="footer-link" href="/">إلغاء والعودة إلى نسق</a>`
  )
}

function readConfig(env, req) {
  const id = env.META_APP_ID?.trim()
  const secret = env.META_APP_SECRET?.trim()
  const key = env.SOCIAL_TOKEN_ENCRYPTION_KEY?.trim()
  const version = env.META_GRAPH_API_VERSION?.trim() || 'v27.0'
  const host = req?.headers?.host
  const defaultRedirect = host ? `https://${host}/meta/callback` : ''
  const redirect = env.META_REDIRECT_URI?.trim() || defaultRedirect
  if (!id || !secret || !key || !redirect || !/^v\d+\.0$/.test(version)) throw new Error('meta_config')
  let encryptionKey
  try { encryptionKey = Buffer.from(key, 'hex') } catch { throw new Error('meta_config') }
  if (encryptionKey.length !== 32) throw new Error('meta_config')
  const url = new URL(redirect)
  if (!['http:', 'https:'].includes(url.protocol) || url.username || url.password || url.search || url.hash) {
    throw new Error('meta_config')
  }
  return { id, secret, key: encryptionKey, version, redirect: url.href }
}

function seal(text, key) {
  const iv = randomBytes(12)
  const cipher = createCipheriv('aes-256-gcm', key, iv)
  const data = Buffer.concat([cipher.update(text, 'utf8'), cipher.final()])
  return [iv.toString('base64url'), cipher.getAuthTag().toString('base64url'), data.toString('base64url')].join('.')
}

function open(value, key) {
  const [iv, tag, data] = value.split('.')
  const decipher = createDecipheriv('aes-256-gcm', key, Buffer.from(iv, 'base64url'))
  decipher.setAuthTag(Buffer.from(tag, 'base64url'))
  return Buffer.concat([decipher.update(Buffer.from(data, 'base64url')), decipher.final()]).toString('utf8')
}

async function getJson(request, url, options) {
  const response = await request(url, options)
  let body
  try { body = await response.json() } catch { throw new Error('meta_exchange_failed') }
  if (!response.ok || body?.error || body?.error_type || body?.error_message) throw new Error('meta_exchange_failed')
  return body
}

async function exchangeFacebook(request, code, c) {
  const tokenUrl = new URL(`https://graph.facebook.com/${c.version}/oauth/access_token`)
  for (const [k, v] of Object.entries({ client_id: c.id, client_secret: c.secret, redirect_uri: c.redirect, code })) {
    tokenUrl.searchParams.set(k, v)
  }
  const short = await getJson(request, tokenUrl.href)
  if (typeof short.access_token !== 'string') throw new Error('meta_exchange_failed')
  const longUrl = new URL(`https://graph.facebook.com/${c.version}/oauth/access_token`)
  for (const [k, v] of Object.entries({ grant_type: 'fb_exchange_token', client_id: c.id, client_secret: c.secret, fb_exchange_token: short.access_token })) {
    longUrl.searchParams.set(k, v)
  }
  let token = short.access_token
  let expires = short.expires_in || 3600
  try {
    const long = await getJson(request, longUrl.href)
    if (long.access_token) {
      token = long.access_token
      expires = long.expires_in || 5184000
    }
  } catch {}
  const accountsUrl = new URL(`https://graph.facebook.com/${c.version}/me/accounts`)
  accountsUrl.searchParams.set('fields', 'id,name,access_token,instagram_business_account{id,username}')
  accountsUrl.searchParams.set('limit', '100')
  const result = await getJson(request, accountsUrl.href, { headers: { Authorization: `Bearer ${token}` } })
  return (Array.isArray(result.data) ? result.data : [])
    .filter(p => typeof p.id === 'string' && typeof p.name === 'string' && typeof p.access_token === 'string')
    .map(p => ({
      id: p.id,
      name: p.name,
      accessToken: p.access_token,
      expiresIn: expires,
      instagram: p.instagram_business_account && typeof p.instagram_business_account.id === 'string'
        ? { id: p.instagram_business_account.id, username: p.instagram_business_account.username || '' }
        : null,
    }))
}

async function exchangeInstagram(request, code, c) {
  const form = new URLSearchParams({
    client_id: c.id,
    client_secret: c.secret,
    grant_type: 'authorization_code',
    redirect_uri: c.redirect,
    code,
  })
  const token = await getJson(request, 'https://api.instagram.com/oauth/access_token', {
    method: 'POST',
    headers: { 'Content-Type': 'application/x-www-form-urlencoded', Accept: 'application/json' },
    body: form,
  })
  if (typeof token.access_token !== 'string') throw new Error('meta_exchange_failed')
  const profileUrl = new URL('https://graph.instagram.com/me')
  profileUrl.searchParams.set('fields', 'user_id,username,account_type')
  const profile = await getJson(request, profileUrl.href, { headers: { Authorization: `Bearer ${token.access_token}` } })
  const id = String(profile.user_id || profile.id || token.user_id || '')
  if (!id || !/^\d+$/.test(id)) throw new Error('meta_exchange_failed')
  let accessToken = token.access_token
  let expiresIn = token.expires_in || 3600
  try {
    const longUrl = new URL('https://graph.instagram.com/access_token')
    longUrl.searchParams.set('grant_type', 'ig_exchange_token')
    longUrl.searchParams.set('client_secret', c.secret)
    longUrl.searchParams.set('access_token', token.access_token)
    const long = await getJson(request, longUrl.href)
    if (long.access_token) {
      accessToken = long.access_token
      expiresIn = long.expires_in || 5184000
    }
  } catch {}
  return [{ id, username: String(profile.username || ''), name: String(profile.username || 'Instagram'), accessToken, expiresIn }]
}

async function readFormBody(req) {
  if (req.body !== undefined) {
    if (typeof req.body === 'string') return new URLSearchParams(req.body)
    if (req.body && typeof req.body === 'object' && !Buffer.isBuffer(req.body)) {
      const form = new URLSearchParams()
      for (const [k, v] of Object.entries(req.body)) form.set(k, String(v ?? ''))
      return form
    }
  }
  const chunks = []
  let length = 0
  for await (const chunk of req) {
    length += chunk.length
    if (length > 8192) throw Object.assign(new Error('large'), { status: 413 })
    chunks.push(chunk)
  }
  return new URLSearchParams(Buffer.concat(chunks).toString('utf8'))
}

function sendHtml(res, status, html) {
  res.writeHead(status, {
    'Content-Type': 'text/html; charset=utf-8',
    'Cache-Control': 'no-store',
    'Referrer-Policy': 'same-origin',
    'Content-Security-Policy': "default-src 'none'; style-src 'unsafe-inline'; form-action 'self'; base-uri 'none'; frame-ancestors 'none'",
  })
  res.end(html)
}

export function createServerlessMetaHandler({
  databaseUrl = process.env.DATABASE_URL,
  sql = databaseUrl ? neon(databaseUrl) : null,
  spaces = databaseUrl ? createBusinessStore(databaseUrl) : null,
  env = process.env,
  request = globalThis.fetch,
  now = Date.now,
} = {}) {
  if (!sql || !spaces) throw new Error('DATABASE_URL is required')

  return async function handler(req, res) {
    const pathname = new URL(req.url, 'http://localhost').pathname
    if (req.method === 'GET' && pathname.endsWith('/callback')) {
      try {
        const c = readConfig(env, req)
        const u = new URL(req.url, 'http://localhost')
        const state = u.searchParams.get('state') || ''
        const code = (u.searchParams.get('code') || '').replace(/#_$/, '')
        if (u.searchParams.has('error') || !code || !/^[A-Za-z0-9._-]{20,2000}$/.test(state)) {
          throw new Error('meta_denied')
        }
        const stateHash = digest(state).toString('hex')
        const flowRows = await sql`SELECT * FROM meta_flows WHERE state_hash = ${stateHash} AND expires > ${now()}`
        const flow = flowRows[0]
        if (!flow) throw new Error('meta_expired')
        const sessionRows = await sql`SELECT 1 FROM sessions WHERE id = ${flow.session_id} AND phone = ${flow.phone} AND expires > ${now()}`
        if (!sessionRows.length) throw new Error('meta_expired')
        const candidates = flow.platform === 'instagram'
          ? await exchangeInstagram(request, code, c)
          : await exchangeFacebook(request, code, c)
        if (!candidates.length) throw new Error('meta_no_accounts')
        const encrypted = seal(JSON.stringify(candidates), c.key)
        await sql`UPDATE meta_flows SET candidates = ${encrypted} WHERE state_hash = ${stateHash}`
        return sendHtml(res, 200, selectionPage(state, candidates, flow.platform))
      } catch (error) {
        const key = error?.message
        const message = key === 'meta_no_accounts'
          ? 'لم يعثر Meta على حساب مؤهل يملكه هذا المستخدم. تأكد من صلاحيات الصفحات وحساب إنستجرام الاحترافي المرتبط.'
          : key === 'meta_expired'
            ? 'انتهت محاولة الربط. ارجع إلى التطبيق وابدأ من جديد.'
            : key === 'meta_config'
              ? 'إعدادات Meta أو مفتاح تشفير الرموز ناقص على الخادم.'
              : key === 'meta_denied'
                ? 'تم إلغاء التفويض أو رفضته المنصة. ارجع للتطبيق وأعد المحاولة.'
                : 'تعذر إكمال الربط مع Meta. راجع حالة التطبيق والأذونات ثم حاول مجددًا.'
        return sendHtml(res, 400, messagePage('لم يكتمل الربط', message))
      }
    }

    if (req.method === 'POST' && pathname.endsWith('/select')) {
      try {
        if (!req.headers['content-type']?.startsWith('application/x-www-form-urlencoded')) {
          return sendHtml(res, 415, messagePage('طلب غير صالح', 'نوع الطلب غير مدعوم.'))
        }
        const origin = req.headers.origin
        if (origin && origin !== 'null') {
          if (new URL(origin).host !== req.headers.host) {
            return sendHtml(res, 403, messagePage('طلب مرفوض', 'مصدر الطلب غير مصرح به.'))
          }
        } else if (origin === 'null' && req.headers['sec-fetch-site'] && req.headers['sec-fetch-site'] !== 'same-origin') {
          return sendHtml(res, 403, messagePage('طلب مرفوض', 'مصدر الطلب غير مصرح به.'))
        }
        const c = readConfig(env, req)
        const form = await readFormBody(req)
        const state = form.get('state') || ''
        const accountId = form.get('account') || ''
        const stateHash = digest(state).toString('hex')
        const flowRows = await sql`
          SELECT * FROM meta_flows
          WHERE state_hash = ${stateHash} AND expires > ${now()} AND candidates IS NOT NULL
        `
        const flow = flowRows[0]
        if (!flow) throw new Error('meta_expired')
        const sessionRows = await sql`SELECT 1 FROM sessions WHERE id = ${flow.session_id} AND phone = ${flow.phone} AND expires > ${now()}`
        if (!sessionRows.length) throw new Error('meta_expired')
        const workspace = await spaces.get(flow.space_id)
        if (!workspace) throw new Error('meta_expired')
        const member = workspace.members.find(item => item.phone === flow.phone && !item.pending)
        if (!member || !['owner', 'admin'].includes(member.role)) throw new Error('meta_denied')
        if (!/^\d{1,32}$/.test(accountId)) throw new Error('invalid')
        const candidates = JSON.parse(open(flow.candidates, c.key))
        const candidate = candidates.find(item => item.id === accountId)
        if (!candidate) throw new Error('invalid')

        const expiry = now() + Math.max(3600, candidate.expiresIn || 3600) * 1000
        const accounts = []
        if (flow.platform === 'instagram') {
          accounts.push({ id: 'instagram:' + candidate.id, type: 'instagram', name: '@' + candidate.username, active: true, provider: 'meta', remoteId: candidate.id })
        } else {
          accounts.push({ id: 'facebook:' + candidate.id, type: 'facebook', name: candidate.name, active: true, provider: 'meta', remoteId: candidate.id })
          if (candidate.instagram) {
            accounts.push({ id: 'instagram:' + candidate.instagram.id, type: 'instagram', name: '@' + candidate.instagram.username, active: true, provider: 'meta', remoteId: candidate.instagram.id, pageId: candidate.id })
          }
        }
        const platforms = [...new Set(accounts.map(a => a.type))]
        workspace.accounts = Array.isArray(workspace.accounts)
          ? workspace.accounts.filter(a => !platforms.includes(a.type))
          : []
        workspace.accounts.push(...accounts)
        workspace.rev++
        await spaces.put(workspace)
        for (const platform of platforms) {
          await sql`DELETE FROM social_credentials WHERE space_id = ${workspace.id} AND platform = ${platform}`
        }
        for (const account of accounts) {
          await sql`
            INSERT INTO social_credentials (space_id, platform, account_id, cipher, expires)
            VALUES (${workspace.id}, ${account.type}, ${account.remoteId}, ${seal(candidate.accessToken, c.key)}, ${expiry})
            ON CONFLICT (space_id, platform, account_id) DO UPDATE
            SET cipher = EXCLUDED.cipher, expires = EXCLUDED.expires
          `
        }
        await sql`DELETE FROM meta_flows WHERE state_hash = ${stateHash}`
        return sendHtml(res, 200, messagePage('تم الربط بنجاح', 'اتصل الحساب. ارجع إلى نسق لمتابعة إعداد مساحة الشركة.', '/?meta=connected', true))
      } catch (error) {
        console.error('meta_select_error', error?.message || error, error?.code || '')
        const message = error.message === 'meta_expired'
          ? 'انتهت محاولة الربط. ارجع للتطبيق وابدأ من جديد.'
          : error.message === 'conflict'
            ? 'تغيّرت بيانات مساحة الشركة أثناء الربط. ارجع للتطبيق وحدّث البيانات ثم أعد المحاولة.'
            : 'تعذر حفظ الحساب المختار. ارجع للتطبيق وحاول مرة أخرى.'
        return sendHtml(res, error.message === 'meta_expired' ? 400 : 500, messagePage('لم يكتمل الربط', message))
      }
    }

    return sendHtml(res, 404, messagePage('غير موجود', 'المسار غير موجود.'))
  }
}
