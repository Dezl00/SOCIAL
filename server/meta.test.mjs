import { api } from './api.mjs'
import test from 'node:test'
import assert from 'node:assert/strict'
import { once } from 'node:events'
import { DatabaseSync } from 'node:sqlite'
import { mkdtempSync, rmSync } from 'node:fs'
import { tmpdir } from 'node:os'
import { join } from 'node:path'

const settings = {
  META_APP_ID: '123456789012345',
  META_APP_SECRET: 'test-secret-only',
  META_GRAPH_API_VERSION: 'v27.0',
  META_REDIRECT_URI: 'http://127.0.0.1:4173/meta/callback',
  SOCIAL_TOKEN_ENCRYPTION_KEY: 'a'.repeat(64),
}

test('Meta OAuth returns selectable Pages and stores tokens encrypted per workspace', async t => {
  const dir = mkdtempSync(join(tmpdir(), 'nasaq-meta-'))
  const dbPath = join(dir, 'test.sqlite')
  const calls = []
  let code = ''
  const metaFetch = async (url, options = {}) => {
    const target = new URL(url)
    calls.push({ url: target, options })
    let body
    if (target.hostname === 'graph.facebook.com' && target.pathname.endsWith('/oauth/access_token')) {
      body = target.searchParams.get('grant_type') === 'fb_exchange_token'
        ? { access_token: 'LONG_USER_TOKEN', expires_in: 5184000 }
        : { access_token: 'SHORT_USER_TOKEN', expires_in: 3600 }
    } else if (target.hostname === 'graph.facebook.com' && target.pathname.endsWith('/me/accounts')) {
      body = { data: [{
        id: '1234567890',
        name: 'صفحة شركة المقاولات',
        access_token: 'PAGE_ACCESS_TOKEN_SECRET',
        instagram_business_account: { id: '9876543210', username: 'build_company' },
      }] }
    } else {
      throw new Error('Unexpected Meta API call in test')
    }
    return new Response(JSON.stringify(body), { status: 200, headers: { 'Content-Type': 'application/json' } })
  }

  const server = api({
    path: dbPath,
    send: async (_phone, value) => { code = value },
    metaConfig: settings,
    metaFetch,
  })
  server.listen(0, '127.0.0.1')
  await once(server, 'listening')
  t.after(() => new Promise(resolve => server.close(resolve)).finally(() => rmSync(dir, { recursive: true, force: true })))

  const origin = `http://127.0.0.1:${server.address().port}`
  const post = async (route, data = {}, token = '', status = 200) => {
    const response = await fetch(`${origin}/api/${route}`, {
      method: 'POST',
      headers: { Authorization: `Bearer ${token}`, 'Content-Type': 'application/json' },
      body: JSON.stringify(data),
    })
    const body = await response.json()
    assert.equal(response.status, status, `${route}: ${JSON.stringify(body)}`)
    return body
  }

  const phone = '+201555009999'
  await post('otp', { phone })
  const { token } = await post('verify', { phone, code })
  await post('profile', { name: 'Owner' }, token)
  const { selected: workspaceId } = await post('create', { name: 'شركة الاختبار' }, token)
  const { authorizationUrl } = await post('meta_start', {
    id: workspaceId, rev: 1, platform: 'facebook',
  }, token)
  const authorize = new URL(authorizationUrl)
  assert.equal(authorize.searchParams.get('redirect_uri'), settings.META_REDIRECT_URI)
  assert.equal(authorize.searchParams.get('state').length, 43)
  assert.match(authorize.searchParams.get('scope'), /pages_manage_posts/)

  const callback = await fetch(`${origin}/meta/callback?code=ABCDEFGHIJKLMNOPQRSTUVWXYZ123456&state=${authorize.searchParams.get('state')}`)
  assert.equal(callback.status, 200)
  const selection = await callback.text()
  assert.match(selection, /صفحة شركة المقاولات/)
  assert.doesNotMatch(selection, /PAGE_ACCESS_TOKEN_SECRET|LONG_USER_TOKEN/)

  const selected = await fetch(`${origin}/meta/select`, {
    method: 'POST',
    headers: { 'Content-Type': 'application/x-www-form-urlencoded', Origin: origin },
    body: new URLSearchParams({ state: authorize.searchParams.get('state'), account: '1234567890' }),
  })
  assert.equal(selected.status, 200)
  assert.match(await selected.text(), /تم الربط بنجاح/)

  const state = await post('state', {}, token)
  const workspace = state.spaces.find(space => space.id === workspaceId)
  assert.deepEqual(workspace.accounts.map(account => account.type).sort(), ['facebook', 'instagram'])
  assert.deepEqual(workspace.accounts.map(account => account.name).sort(), ['@build_company', 'صفحة شركة المقاولات'])
  assert.equal(JSON.stringify(workspace).includes('ACCESS_TOKEN'), false)
  assert.equal(calls.length, 3)

  const db = new DatabaseSync(dbPath)
  const credential = db.prepare('SELECT cipher FROM social_credentials WHERE platform=?').get('facebook')
  assert.ok(credential?.cipher)
  assert.equal(credential.cipher.includes('PAGE_ACCESS_TOKEN_SECRET'), false)
  db.close()
})
