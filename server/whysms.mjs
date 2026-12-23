import { readFile } from 'node:fs/promises'
import { parseEnv } from 'node:util'

// Server only. Never redirect the POST body containing the API token.
const endpoint = 'https://bulk.whysms.com/api/http/sms/send'
const defaultText = 'رمز التحقق الخاص بك هو {code}. صالح لمدة 5 دقائق. لا تشاركه مع أحد.'
const accepted = new Set(['accepted', 'pending', 'queued', 'processing', 'sent', 'delivered', 'sending', 'success'])

export class SmsUnavailable extends Error {
  constructor() { super('sms_unavailable') }
}

function buildMessage(template, code) {
  if (typeof code !== 'string' || !/^\d{6}$/.test(code)) throw new SmsUnavailable()
  if (typeof template !== 'string' || template.split('{code}').length !== 2) {
    throw new SmsUnavailable()
  }
  return template.replace('{code}', code)
}

function receipt(body, recipient) {
  if (body?.status !== 'success' || body?.success === false) throw new Error()
  // WhySMS documents a text report. Some responses contain a structured receipt.
  const reports = Array.isArray(body.data) ? body.data : [body.data]
  if (reports.length !== 1) throw new Error()
  const report = reports[0]
  if (typeof report === 'string' && report.trim()) return {}
  if (!report || typeof report !== 'object' || Array.isArray(report) ||
      !Object.keys(report).length || report.success === false || report.error) throw new Error()
  const state = String(report.status ?? '').trim().toLowerCase()
  if (state && !accepted.has(state)) throw new Error()
  for (const destination of [report.to, report.recipient]) {
    if (destination != null && String(destination).replace(/^\+/, '') !== recipient) throw new Error()
  }
  return report.uid ? { id: String(report.uid) } : {}
}

export function whySms({ env = process.env, request = globalThis.fetch } = {}) {
  return async (phone, code) => {
    const token = env.WHYSMS_TOKEN?.trim()
    const sender = env.WHYSMS_SENDER_ID?.trim()
    const dlt = env.WHYSMS_DLT_TEMPLATE_ID?.trim()
    if (!token || /\s/.test(token) || !sender ||
        !(/^\+?[1-9]\d{7,14}$/.test(sender) || /^(?=.*[A-Za-z])[A-Za-z0-9]{1,11}$/.test(sender)) ||
        typeof phone !== 'string' || !/^\+[1-9]\d{7,14}$/.test(phone)) throw new SmsUnavailable()
    const message = buildMessage(env.WHYSMS_OTP_TEMPLATE || defaultText, code)
    const payload = {
      api_token: token,
      recipient: phone.slice(1),
      sender_id: sender,
      type: 'plain',
      message
    }
    if (dlt) payload.dlt_template_id = dlt
    try {
      const response = await request(endpoint, {
        method: 'POST',
        redirect: 'error',
        signal: AbortSignal.timeout(10000),
        headers: {
          Accept: 'application/json',
          'Content-Type': 'application/json'
        },
        body: JSON.stringify(payload)
      })
      if (!response.ok) throw new Error()
      return receipt(await response.json(), payload.recipient)
    } catch {
      // Never forward or log provider details, or retry an ambiguous send.
      throw new Error('sms_failed')
    }
  }
}

export async function readSettings(file) {
  if (!file) return {}
  try {
    return parseEnv(await readFile(file, 'utf8'))
  } catch (error) {
    if (error.code === 'ENOENT') return {}
    throw new SmsUnavailable()
  }
}

// Read SMS credentials at send time so a local rotation takes effect immediately.
// Demo mode and production guards are fixed at server startup.
export function createDelivery({ file, env = process.env, local = false, request } = {}) {
  if (local) {
    if (env.NODE_ENV === 'production') throw new SmsUnavailable()
    return async (phone, code) => { console.log('LOCAL ONLY', phone.slice(-3), code) }
  }
  return async (phone, code) => {
    const config = await readSettings(file)
    for (const key of ['WHYSMS_TOKEN', 'WHYSMS_SENDER_ID', 'WHYSMS_OTP_TEMPLATE', 'WHYSMS_DLT_TEMPLATE_ID']) {
      if (env[key] !== undefined) config[key] = env[key]
    }
    return whySms({ env: config, request })(phone, code)
  }
}
