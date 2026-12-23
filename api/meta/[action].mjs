import { createServerlessMetaHandler } from '../../server/serverless-meta.mjs'

let handlerPromise

function getHandler() {
  if (!handlerPromise) {
    handlerPromise = Promise.resolve().then(() => createServerlessMetaHandler())
  }
  return handlerPromise
}

export default async function handler(req, res) {
  const metaHandler = await getHandler()
  return metaHandler(req, res)
}
