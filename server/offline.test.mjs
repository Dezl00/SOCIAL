import test from 'node:test'
import assert from 'node:assert/strict'
import {readFileSync,statSync} from 'node:fs'
import {runInNewContext} from 'node:vm'
import {resolve} from 'node:path'
test('Web cache contains the built shell and never handles API or outbound requests', {skip:!process.env.TEST_BUILT_WEB},async()=>{
 const scope='https://preview.local/'
 const listeners={}
 const index=new Map()
 const store={
  addAll:async paths=>{for(const p of paths){
   assert.ok(statSync(resolve(import.meta.dirname,'../build/web',p)).size>0 || p==='./',p)
   index.set(new URL(p,scope).href,p)
  }},
  match:async key=>index.get(key)
 }
 const self={registration:{scope},skipWaiting:async()=>{},addEventListener:(t,f)=>listeners[t]=f}
 runInNewContext(readFileSync(resolve(import.meta.dirname,'../build/web/offline.js'),'utf8'),{self,URL,caches:{open:async()=>store},fetch:async()=>{throw Error('offline')}})
 let work
 listeners.install({waitUntil:p=>work=p});await work
 const handle=(path,method='GET',mode='cors')=>{
  let result
  listeners.fetch({request:{url:new URL(path,scope).href,method,mode},waitUntil:()=>{},respondWith:p=>result=p})
  return result
 }
 assert.equal(handle('api/state'),undefined)
 assert.equal(handle('api/otp','POST'),undefined)
 assert.equal(handle('https://api.example.com/main.dart.js'),undefined)
 assert.equal(await handle('?demo=1','GET','navigate'),'./')
 for(const asset of ['main.dart.js','assets/assets/photos/1.jpg','assets/assets/fonts/IBMPlexSansArabic-Bold.ttf','canvaskit/chromium/canvaskit.wasm']){
  assert.equal(await handle(asset),asset)
 }
})
