// Cache only packaged application assets. Never cache API or authenticated traffic.
const version='nasaq-shell-v7'
const root=new URL('./',self.registration.scope)
const precache=['./','index.html','flutter_bootstrap.js','main.dart.js','assets/FontManifest.json','assets/AssetManifest.bin.json',
'canvaskit/canvaskit.js','canvaskit/canvaskit.wasm','canvaskit/chromium/canvaskit.js','canvaskit/chromium/canvaskit.wasm',
'assets/fonts/MaterialIcons-Regular.otf','assets/fonts/fallback/Roboto-Regular.ttf','assets/packages/lucide_icons_flutter/assets/lucide.ttf',
'assets/packages/font_awesome_flutter/lib/fonts/Font-Awesome-7-Brands-Regular-400.otf',
...['Regular','Medium','SemiBold','Bold'].map(w=>'assets/assets/fonts/IBMPlexSansArabic-'+w+'.ttf'),
...[0,1,2,3,4,5].map(n=>'assets/assets/photos/'+n+'.jpg')]
self.addEventListener('install',e=>e.waitUntil((async()=>{
 const cache=await caches.open(version)
 await cache.addAll(precache)
 await self.skipWaiting()
})()))
self.addEventListener('activate',e=>e.waitUntil((async()=>{
 for(const k of await caches.keys())if(k.startsWith('nasaq-shell-')&&k!==version)await caches.delete(k)
 await self.clients.claim()
})()))
self.addEventListener('fetch',e=>{
 const u=new URL(e.request.url)
 if(u.origin!==root.origin||e.request.method!=='GET'||!u.pathname.startsWith(root.pathname))return
 const relative=u.pathname.slice(root.pathname.length)||'./'
 if(relative.startsWith('api/')||(!precache.includes(relative)&&!relative.startsWith('canvaskit/')&&!relative.startsWith('assets/')))return
 const key=e.request.mode==='navigate'?root.href:u.origin+u.pathname
 const cache=caches.open(version)
 const fresh=fetch(e.request).then(async res=>{
 if(res.status===200)await (await cache).put(key,res.clone()).catch(()=>{})
 return res
 })
 e.waitUntil(fresh.catch(()=>{}))
 e.respondWith(cache.then(async c=>(await c.match(key))||fresh))
})


