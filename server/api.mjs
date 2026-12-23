import { createDelivery, readSettings, SmsUnavailable } from './whysms.mjs'
import { MetaOAuth } from './meta.mjs'
import { createBusinessStore, createLocalBusinessStore } from './business-store.mjs'
import { createServer } from 'node:http'
import { DatabaseSync } from 'node:sqlite'
import { randomInt, randomUUID, randomBytes, createHash } from 'node:crypto'
import { existsSync, statSync,createReadStream } from 'node:fs'
import { resolve, extname, sep } from 'node:path'
import { pathToFileURL } from 'node:url'
const hash=v=>createHash('sha256').update(v).digest('hex')
const fail=(status,reason)=>{throw Object.assign(new Error(reason),{status})}
const check=(v,code=400,err='invalid')=>{if(!v)fail(code,err)}
const valid=p=>typeof p==='string' && /^\+[1-9]\d{7,14}$/.test(p)
const title=s=>{check(typeof s==='string'&&s.trim().length>0&&s.length<81);return s.trim()}
const roles=['admin','editor','reviewer','support','viewer']
const now=Date.now
const web=resolve(import.meta.dirname,'../build/web')
const mime={'.html':'text/html; charset=utf-8','.js':'application/javascript','.mjs':'application/javascript','.json':'application/json','.wasm':'application/wasm','.ttf':'font/ttf','.jpg':'image/jpeg','.png':'image/png','.svg':'image/svg+xml'}
function serve(res,path){
 const file=resolve(web,'.'+(path==='/'?'/index.html':path))
 if(!file.startsWith(web+sep)||!existsSync(file)||!statSync(file).isFile())fail(404,'missing')
 res.writeHead(200,{'Content-Type':mime[extname(file)]||'application/octet-stream','Cache-Control':'no-cache'})
 createReadStream(file).pipe(res)
}
export function api({path=':memory:',send=createDelivery(),ttl=300000,metaConfig=process.env,metaFetch=globalThis.fetch,databaseUrl}={}){
 const db=new DatabaseSync(path)
 db.exec('PRAGMA journal_mode=WAL;CREATE TABLE IF NOT EXISTS spaces(id TEXT PRIMARY KEY,payload TEXT);CREATE TABLE IF NOT EXISTS sessions(id TEXT PRIMARY KEY,phone TEXT,expires INT);CREATE TABLE IF NOT EXISTS users(phone TEXT PRIMARY KEY,name TEXT);')
 const spaces=databaseUrl?createBusinessStore(databaseUrl):createLocalBusinessStore(db)
 const meta=new MetaOAuth({db,env:metaConfig,request:metaFetch})
 const otp=new Map(), counts=new Map()
 function rate(key,max){
 const t=now()
 let rec=counts.get(key)
 if(!rec||rec.reset<t){rec={n:0,reset:t+600000}; counts.set(key,rec)}
 check(++rec.n<=max,429,'rate')
 }
 const cleanup=setInterval(()=>{
 for(const [k,v] of counts)if(v.reset<now())counts.delete(k)
 for(const [k,v] of otp)if(v.exp<now())otp.delete(k)
 db.prepare('delete from sessions where expires<=?').run(now())
 },60000).unref()
 async function list(phone){
 const data={name:db.prepare('select name from users where phone=?').get(phone)?.name??'',spaces:[],invites:[]}
 for(const w of await spaces.all()){
 const member=w.members.find(m=>m.phone===phone)
 if(!member)continue
 if(member.pending){data.invites.push({id:w.id,name:w.name,role:member.role});continue}
 w.role=member.role
 if(!['owner','admin'].includes(w.role))w.members=w.members.filter(m=>!m.pending).map(m=>({...m,phone:m.phone===phone?phone:''}))
 data.spaces.push(w)
 }
 return data
 }
 const store=w=>spaces.put(w)
 async function run(route,p,req){
 const address=req.socket.remoteAddress
 if(route==='otp'){
 check(valid(p.phone))
 rate('ip'+address,40);rate(p.phone,5)
 const prev=otp.get(p.phone)
 check(!prev||prev.sent+45000<=now(),429,'rate')
 const code=String(randomInt(100000,1000000))
 const challenge = {sent:now(),exp:now()+ttl,n:0,code:null}
 otp.set(p.phone,challenge)
 try {
   await send(p.phone,code)
 } catch (error) {
   if (otp.get(p.phone)===challenge) otp.delete(p.phone)
   fail(503,error instanceof SmsUnavailable ? 'provider' : 'sms_failed')
 }
 check(otp.get(p.phone)===challenge,503,'sms_failed')
 challenge.code=hash(code)
 challenge.exp=now()+ttl
 return {ok:true}
 }
 if(route==='verify'){
 check(valid(p.phone)&&typeof p.code==='string')
 rate('check'+address,80)
 const e=otp.get(p.phone)
 check(e?.code && e.exp>now() && ++e.n<=5 && e.code===hash(p.code),400,'otp')
 otp.delete(p.phone)
 const token=randomBytes(32).toString('hex')
 db.prepare('insert into sessions values (?,?,?)').run(hash(token),p.phone,now()+30*86400000)
 return {token,...await list(p.phone)}
 }
 const id=hash((req.headers.authorization||'').replace(/^Bearer /,''))
 const phone=db.prepare('select phone from sessions where id=? and expires>?').get(id,now())?.phone
 check(phone,401,'expired')
 if(route==='logout'){db.prepare('delete from sessions where id=?').run(id);return {}}
 if(route==='state')return list(phone)
 if(route==='profile'){
 const name=title(p.name)
 db.prepare('insert or replace into users values(?,?)').run(phone,name)
 for(const w of await spaces.all()){
 const m=w.members.find(v=>v.phone===phone&&!v.pending)
 if(m){m.name=name;w.rev++;await store(w)}
 }
 return list(phone)
 }
 const name=db.prepare('select name from users where phone=?').get(phone)?.name
 check(name)
 if(route==='create'){
 const w={id:randomUUID(),rev:1,name:title(p.name),members:[{name,phone,role:'owner',pending:false}],accounts:[],chats:[],events:[],posts:[],media:[]}
 await store(w)
 return {...await list(phone),selected:w.id}
 }
 const record=typeof p.id==='string'&&await spaces.get(p.id)
 check(record,403,'denied')
 const w=record, me=w.members.find(m=>m.phone===phone)
 check(me,403,'denied')
 if(route==='accept'||route==='decline'){
 check(me.pending,403,'denied')
 if(route==='accept')Object.assign(me,{pending:false,name})
 else w.members=w.members.filter(m=>m!==me)
 }else{
 check(!me.pending,403,'denied')
 check(p.rev===w.rev,409,'conflict')
 const admin=['owner','admin'].includes(me.role)
  if(route==='meta_start'){
   check(admin,403,'denied')
   check(p.platform==='facebook'||p.platform==='instagram')
   rate('meta'+phone,10)
   return meta.start({phone,sessionId:id,space:w,platform:p.platform})
  }
 if(route==='disconnect'){
 check(admin,403,'denied')
 check(typeof p.accountId==='string'&&p.accountId.trim().length>0,400,'invalid')
 const acc=(w.accounts||[]).find(a=>a.id===p.accountId)
 check(acc,404,'missing')
 acc.active=false
 if(acc.type&&acc.remoteId)db.prepare('DELETE FROM social_credentials WHERE space_id=? AND platform=? AND account_id=?').run(w.id,acc.type,acc.remoteId)
 }else if(route==='chat_update'){
 check(typeof p.chatId==='string'&&p.chatId.length>0,400,'invalid')
 const chat=(w.chats||[]).find(c=>c.id===p.chatId)
 check(chat,404,'missing')
 const hasUnread=typeof p.unread==='boolean',hasDone=typeof p.done==='boolean'
 check(hasUnread||hasDone,400,'invalid')
 if(hasDone){check(admin||['editor','support'].includes(me.role),403,'denied');chat.done=p.done}
 if(hasUnread)chat.unread=p.unread
 }else if(route==='draft'){
 check(admin||me.role==='editor',403,'denied')
 check(Array.isArray(p.posts)&&p.posts.length<=300)
 // Only drafts can be committed until a provider confirms an external ID.
 const isLocalDraft=post=>post && typeof post.id==='string'&&typeof post.text==='string'&&post.text.length<=10000&&Number.isFinite(Date.parse(post.date))&&post.dest&&typeof post.dest==='object'&&Object.values(post.dest).every(s=>s==='draft'||s==='deleted')
 const serverPosts=(Array.isArray(w.posts)?w.posts:[]).filter(post=>!isLocalDraft(post))
 const serverIds=new Set(serverPosts.map(post=>post.id))
 const incomingDrafts=[]
 for(const post of p.posts){
 check(post&&typeof post.id==='string',400,'invalid')
 if(serverIds.has(post.id))continue
 check(isLocalDraft(post),400,'invalid')
 incomingDrafts.push({id:post.id,text:post.text,date:post.date,asset:typeof post.asset==='string'?post.asset:null,dest:{local:post.dest.local==='deleted'?'deleted':'draft'},versions:{}})
 }
 check(Array.isArray(p.media)&&p.media.every(m=>m&&typeof m.id==='string'&&typeof m.src==='string'&&/^data:image\/(jpeg|png|webp);base64,[a-zA-Z0-9+/=]+$/.test(m.src)&&typeof m.folder==='string'&&typeof m.name==='string'))
 w.posts=[...serverPosts,...incomingDrafts]
 w.media=p.media
 }else{
 check(admin,403,'denied')
 if(route==='rename')w.name=title(p.name)
 else{
 check(valid(p.phone)&&p.phone!==phone)
 const found=w.members.find(m=>m.phone===p.phone)
 check(found?.role!=='owner'&&(me.role==='owner'||(p.role!=='admin'&&found?.role!=='admin')),403,'denied')
 if(route==='remove'){check(found);w.members=w.members.filter(m=>m!==found)}
 else{
 check(roles.includes(p.role))
 if(route==='invite'){check(!found,409,'duplicate');w.members.push({name:p.phone,phone:p.phone,role:p.role,pending:true})}
 else if(route==='role'){check(found);found.role=p.role}
 else fail(404,'missing')
 }
 }
 }
 }
 w.rev++;await store(w)
 return {...await list(phone),...(route==='accept'?{selected:w.id}:{})}
 }
 const server=createServer(async(req,res)=>{
 res.setHeader('X-Content-Type-Options','nosniff')
 res.setHeader('Cache-Control','no-store')
 res.setHeader('Content-Type','application/json')
 try{
 const path=new URL(req.url,'http://localhost').pathname
 if(req.method==='GET'&&path==='/health')return res.end(JSON.stringify({ok:true}))
   if(req.method==='GET'&&path==='/meta/callback'){
    const result=await meta.callback(req.url)
    res.writeHead(result.status,{'Content-Type':'text/html; charset=utf-8','Cache-Control':'no-store','Referrer-Policy':'no-referrer','Content-Security-Policy':"default-src 'none'; style-src 'unsafe-inline'; form-action 'self'; base-uri 'none'; frame-ancestors 'none'"})
    return res.end(result.html)
   }
   if(req.method==='POST'&&path==='/meta/select'){
    check(req.headers['content-type']?.startsWith('application/x-www-form-urlencoded'),415,'invalid')
    if(req.headers.origin)check(new URL(req.headers.origin).host===req.headers.host,403,'denied')
    const chunks=[];let length=0
    for await(const chunk of req){length+=chunk.length;check(length<=8192,413,'large');chunks.push(chunk)}
    const form=new URLSearchParams(Buffer.concat(chunks).toString('utf8'))
    let result
    try{result=await meta.select({state:form.get('state')||'',accountId:form.get('account')||'',store,getWorkspace:id=>spaces.get(id)})}
    catch(error){
     const message=error.message==='meta_expired'?'انتهت محاولة الربط. ارجع للتطبيق وابدأ من جديد.':'تعذر حفظ الحساب المختار. ارجع للتطبيق وحاول مرة أخرى.'
     result={status:error.message==='meta_expired'?400:500,html:meta.messagePage('لم يكتمل الربط',message)}
    }
    res.writeHead(result.status,{'Content-Type':'text/html; charset=utf-8','Cache-Control':'no-store','Referrer-Policy':'no-referrer','Content-Security-Policy':"default-src 'none'; style-src 'unsafe-inline'; form-action 'self'; base-uri 'none'; frame-ancestors 'none'"})
    return res.end(result.html)
   }
 if(req.method==='GET'&&!path.startsWith('/api/'))return serve(res,path)
 check(req.method==='POST'&&path.startsWith('/api/')&&req.headers['content-type']?.startsWith('application/json'))
 if(req.headers.origin)check(new URL(req.headers.origin).host===req.headers.host,403,'denied')
 const chunks=[];let length=0
 for await(const chunk of req){length+=chunk.length;check(length<=7*1024*1024,413,'large');chunks.push(chunk)}
 let val
 try{val=JSON.parse(Buffer.concat(chunks))}catch{fail(400,'invalid')}
 check(val&&typeof val==='object')
 res.end(JSON.stringify(await run(path.slice(5),val,req)))
  }catch(e){
   if(e.message==='meta_config')e.status=503
   res.statusCode=e.status||500
   res.end(JSON.stringify({error:e.status?e.message:'internal'}))
  }
 })
 server.on('close',()=>{clearInterval(cleanup);db.close()})
 return server
}
if(process.argv[1]&&import.meta.url===pathToFileURL(process.argv[1]).href){
 const envPath=resolve(import.meta.dirname,'.env')
 const settings=await readSettings(envPath)
 const local=(process.env.LOCAL_OTP ?? settings.LOCAL_OTP)==='1'
 const production=[settings.NODE_ENV, process.env.NODE_ENV].includes('production')
 if (local && production) throw new SmsUnavailable()
 const port=Number(process.env.PORT || settings.PORT || 4173)
 const host=process.env.HOST || settings.HOST || '127.0.0.1'
 const database=process.env.DATABASE_PATH || settings.DATABASE_PATH || (local?'sandbox.sqlite':'local.sqlite')
 const token=process.env.WHYSMS_TOKEN ?? settings.WHYSMS_TOKEN
 const sender=process.env.WHYSMS_SENDER_ID ?? settings.WHYSMS_SENDER_ID
 if(production&&!local&&(!token?.trim()||!sender?.trim())) {
  throw new SmsUnavailable()
 }
 const send=createDelivery({file:envPath,local})
 const path=resolve(import.meta.dirname,database)
 api({path,send,databaseUrl:process.env.DATABASE_URL??settings.DATABASE_URL,metaConfig:{...settings,...process.env}}).listen(port,host,()=>console.log(`Nasaq listening on ${host}:${port}`))
}
