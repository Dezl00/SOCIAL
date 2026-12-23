import { createServerlessMetaHandler } from '../../server/serverless-meta.mjs'

let handlerPromise

function getHandler() {
  if (!handlerPromise) {
    handlerPromise = Promise.resolve().then(() => createServerlessMetaHandler())
  }
  return handlerPromise
}

export default async function handler(req, res) {
  try {
    const metaHandler = await getHandler()
    return await metaHandler(req, res)
  } catch (error) {
    res.setHeader('X-Content-Type-Options', 'nosniff')
    res.setHeader('Cache-Control', 'no-store')
    res.setHeader('Content-Type', 'application/json')
    res.statusCode = error.message === 'DATABASE_URL is required' ? 503 : 500
    res.end(JSON.stringify({ error: error.message === 'DATABASE_URL is required' ? 'provider' : 'internal' }))
  }
}
