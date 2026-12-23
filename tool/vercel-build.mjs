import { access } from 'node:fs/promises'
import { constants } from 'node:fs'

// Vercel serves the version of the Flutter web build committed in vercel-web.
for (const file of ['index.html', 'main.dart.js', 'flutter_bootstrap.js']) {
  await access(new URL(`../vercel-web/${file}`, import.meta.url), constants.R_OK)
}
console.log('Flutter web output is ready in vercel-web.')
