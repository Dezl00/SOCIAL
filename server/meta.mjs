import { createCipheriv, createDecipheriv, createHash, randomBytes } from 'node:crypto'

const digest=value=>createHash('sha256').update(value).digest()
const escape=value=>String(value).replace(/[&<>"']/g,ch=>({'&':'&amp;','<':'&lt;','>':'&gt;','"':'&quot;',"'":'&#39;'}[ch]))

export class MetaOAuth {
 constructor({db,env=process.env,request=globalThis.fetch,now=Date.now}={}) {
  this.db=db;this.env=env;this.request=request;this.now=now
  db.exec('CREATE TABLE IF NOT EXISTS meta_flows(state_hash TEXT PRIMARY KEY,phone TEXT,session_id TEXT,space_id TEXT,platform TEXT,expires INT,candidates TEXT);CREATE TABLE IF NOT EXISTS social_credentials(space_id TEXT,platform TEXT,account_id TEXT,cipher TEXT,expires INT,PRIMARY KEY(space_id,platform,account_id));')
 }
 config() {
  const id=this.env.META_APP_ID?.trim(),secret=this.env.META_APP_SECRET?.trim()
  const key=this.env.SOCIAL_TOKEN_ENCRYPTION_KEY?.trim()
  const version=this.env.META_GRAPH_API_VERSION?.trim()||'v27.0'
  const redirect=this.env.META_REDIRECT_URI?.trim()||'http://127.0.0.1:4173/meta/callback'
  if(!id||!secret||!key||!/^v\d+\.0$/.test(version))throw new Error('meta_config')
  let encryptionKey
  try{encryptionKey=Buffer.from(key,'hex')}catch{throw new Error('meta_config')}
  if(encryptionKey.length!==32)throw new Error('meta_config')
  const url=new URL(redirect)
  if(!['http:','https:'].includes(url.protocol)||url.username||url.password||url.search||url.hash)throw new Error('meta_config')
  return {id,secret,key:encryptionKey,version,redirect:url.href}
 }
 seal(text) {
  const {key}=this.config(),iv=randomBytes(12),cipher=createCipheriv('aes-256-gcm',key,iv)
  const data=Buffer.concat([cipher.update(text,'utf8'),cipher.final()])
  return [iv.toString('base64url'),cipher.getAuthTag().toString('base64url'),data.toString('base64url')].join('.')
 }
 open(value) {
  const {key}=this.config(),[iv,tag,data]=value.split('.'),decipher=createDecipheriv('aes-256-gcm',key,Buffer.from(iv,'base64url'))
  decipher.setAuthTag(Buffer.from(tag,'base64url'))
  return Buffer.concat([decipher.update(Buffer.from(data,'base64url')),decipher.final()]).toString('utf8')
 }
 async start({phone,sessionId,space,platform}) {
  const c=this.config()
  if(!['facebook','instagram'].includes(platform))throw new Error('provider')
  const state=randomBytes(32).toString('base64url'),expires=this.now()+600000
  this.db.prepare('INSERT INTO meta_flows(state_hash,phone,session_id,space_id,platform,expires,candidates) VALUES(?,?,?,?,?,?,NULL)')
    .run(digest(state).toString('hex'),phone,sessionId,space.id,platform,expires)
  const authorize=platform==='instagram'?'https://www.instagram.com/oauth/authorize':`https://www.facebook.com/${c.version}/dialog/oauth`
  const url=new URL(authorize)
  url.searchParams.set('client_id',c.id)
  url.searchParams.set('redirect_uri',c.redirect)
  url.searchParams.set('response_type','code')
  url.searchParams.set('state',state)
  url.searchParams.set('scope',platform==='instagram'
    ?'instagram_business_basic,instagram_business_content_publishing'
    :'pages_show_list,pages_read_engagement,pages_manage_posts,pages_manage_engagement,pages_messaging,instagram_basic,instagram_content_publish')
  return {authorizationUrl:url.href,redirectUri:c.redirect,expiresIn:600}
 }
 async getJson(url,options) {
  const response=await this.request(url,options)
  let body
  try{body=await response.json()}catch{throw new Error('meta_exchange_failed')}
  if(!response.ok||body?.error||body?.error_type||body?.error_message)throw new Error('meta_exchange_failed')
  return body
 }
 async callback(url) {
  try {
   const c=this.config(),u=new URL(url,'http://localhost'),state=u.searchParams.get('state')||'',code=(u.searchParams.get('code')||'').replace(/#_$/,'')
   if(u.searchParams.has('error')||!code||!/^[A-Za-z0-9._-]{20,2000}$/.test(state))throw new Error('meta_denied')
   const flow=this.db.prepare('SELECT * FROM meta_flows WHERE state_hash=? AND expires>?').get(digest(state).toString('hex'),this.now())
   if(!flow)throw new Error('meta_expired')
   if(this.db.prepare('SELECT 1 FROM sessions WHERE id=? AND phone=? AND expires>?').get(flow.session_id,flow.phone,this.now())==null)throw new Error('meta_expired')
   let candidates
   if(flow.platform==='instagram')candidates=await this.instagram(code,c)
   else candidates=await this.facebook(code,c)
   if(!candidates.length)throw new Error('meta_no_accounts')
   const encrypted=this.seal(JSON.stringify(candidates))
   this.db.prepare('UPDATE meta_flows SET candidates=? WHERE state_hash=?').run(encrypted,digest(state).toString('hex'))
   return {status:200,html:this.selectionPage(state,candidates,flow.platform)}
  } catch(error) {
   const key=error?.message
   const message=key==='meta_no_accounts'?'لم يعثر Meta على حساب مؤهل يملكه هذا المستخدم. تأكد من صلاحيات الصفحات وحساب إنستجرام الاحترافي المرتبط.':
    key==='meta_expired'?'انتهت محاولة الربط. ارجع إلى التطبيق وابدأ من جديد.':
    key==='meta_config'?'إعدادات Meta أو مفتاح تشفير الرموز ناقص على الخادم.':
    key==='meta_denied'?'تم إلغاء التفويض أو رفضته المنصة. ارجع للتطبيق وأعد المحاولة.':
    'تعذر إكمال الربط مع Meta. راجع حالة التطبيق والأذونات ثم حاول مجددًا.'
   return {status:400,html:this.messagePage('لم يكتمل الربط',message)}
  }
 }
 async facebook(code,c) {
  const tokenUrl=new URL(`https://graph.facebook.com/${c.version}/oauth/access_token`)
  for(const [key,value] of Object.entries({client_id:c.id,client_secret:c.secret,redirect_uri:c.redirect,code}))tokenUrl.searchParams.set(key,value)
  const short=await this.getJson(tokenUrl.href)
  if(typeof short.access_token!=='string')throw new Error('meta_exchange_failed')
  const longUrl=new URL(`https://graph.facebook.com/${c.version}/oauth/access_token`)
  for(const [key,value] of Object.entries({grant_type:'fb_exchange_token',client_id:c.id,client_secret:c.secret,fb_exchange_token:short.access_token}))longUrl.searchParams.set(key,value)
  let token=short.access_token,expires=short.expires_in||3600
  try{const long=await this.getJson(longUrl.href);if(long.access_token){token=long.access_token;expires=long.expires_in||5184000}}catch{}
  const accountsUrl=new URL(`https://graph.facebook.com/${c.version}/me/accounts`)
  accountsUrl.searchParams.set('fields','id,name,access_token,instagram_business_account{id,username}')
  accountsUrl.searchParams.set('limit','100')
  const result=await this.getJson(accountsUrl.href,{headers:{Authorization:'Bearer '+token}})
  return (Array.isArray(result.data)?result.data:[]).filter(page=>typeof page.id==='string'&&typeof page.name==='string'&&typeof page.access_token==='string')
   .map(page=>({id:page.id,name:page.name,accessToken:page.access_token,expiresIn:expires,instagram:page.instagram_business_account&&typeof page.instagram_business_account.id==='string'?{id:page.instagram_business_account.id,username:page.instagram_business_account.username||''}:null}))
 }
 async instagram(code,c) {
  const form=new URLSearchParams({client_id:c.id,client_secret:c.secret,grant_type:'authorization_code',redirect_uri:c.redirect,code})
  const token=await this.getJson('https://api.instagram.com/oauth/access_token',{method:'POST',headers:{'Content-Type':'application/x-www-form-urlencoded','Accept':'application/json'},body:form})
  if(typeof token.access_token!=='string')throw new Error('meta_exchange_failed')
  const profileUrl=new URL('https://graph.instagram.com/me')
  profileUrl.searchParams.set('fields','user_id,username,account_type')
  const profile=await this.getJson(profileUrl.href,{headers:{Authorization:'Bearer '+token.access_token}})
  const id=String(profile.user_id||profile.id||token.user_id||'')
  if(!id||!/^\d+$/.test(id))throw new Error('meta_exchange_failed')
  let accessToken=token.access_token,expiresIn=token.expires_in||3600
  try{
   const longUrl=new URL('https://graph.instagram.com/access_token')
   longUrl.searchParams.set('grant_type','ig_exchange_token')
   longUrl.searchParams.set('client_secret',c.secret)
   longUrl.searchParams.set('access_token',token.access_token)
   const long=await this.getJson(longUrl.href)
   if(long.access_token){accessToken=long.access_token;expiresIn=long.expires_in||5184000}
  }catch{}
  return [{id,username:String(profile.username||''),name:String(profile.username||'Instagram'),accessToken,expiresIn}]
 }
 selectionPage(state,candidates,platform) {
  const choices=candidates.map(item=>{
   const label=platform==='instagram'?`@${item.username||item.name}`:`${item.name}${item.instagram?` · @${item.instagram.username||'Instagram'}`:''}`
   return `<button name="account" value="${escape(item.id)}" type="submit">${escape(label)}</button>`
  }).join('')
  return this.page('اختيار الحساب',`<h1>اختار الحساب الذي تريد ربطه</h1><p>سيُحفظ ربط المنصة داخل مساحة الشركة الحالية فقط.</p><form method="post" action="/meta/select"><input type="hidden" name="state" value="${escape(state)}">${choices}</form>`)
 }
 messagePage(title,message,href='/') {return this.page(title,`<h1>${escape(title)}</h1><p>${escape(message)}</p><a href="${escape(href)}">العودة إلى نسق</a>`)}
 page(title,body) {return `<!doctype html><html lang="ar" dir="rtl"><meta charset="utf-8"><meta name="viewport" content="width=device-width"><title>${escape(title)} · نسق</title><style>body{font-family:Arial,sans-serif;max-width:560px;margin:12vh auto;padding:24px;color:#151515;background:#fff}button{display:block;width:100%;margin:12px 0;padding:16px;border:1px solid #ddd;background:#fff;border-radius:12px;font:inherit;cursor:pointer}a{color:#006a52}</style><main>${body}</main></html>`}
 async select({state,accountId,store,getWorkspace}) {
  const flow=this.db.prepare('SELECT * FROM meta_flows WHERE state_hash=? AND expires>? AND candidates IS NOT NULL').get(digest(state).toString('hex'),this.now())
  if(!flow||this.db.prepare('SELECT 1 FROM sessions WHERE id=? AND phone=? AND expires>?').get(flow.session_id,flow.phone,this.now())==null)throw new Error('meta_expired')
  const workspace=await getWorkspace(flow.space_id)
  if(!workspace)throw new Error('meta_expired')
  const member=workspace.members.find(item=>item.phone===flow.phone&&!item.pending)
  if(!member||!['owner','admin'].includes(member.role))throw new Error('meta_denied')
  if(!/^\d{1,32}$/.test(accountId))throw new Error('invalid')
  const candidates=JSON.parse(this.open(flow.candidates))
  const candidate=candidates.find(item=>item.id===accountId)
  if(!candidate)throw new Error('invalid')
  const expiry=this.now()+Math.max(3600,candidate.expiresIn||3600)*1000
  const accounts=[]
  if(flow.platform==='instagram') accounts.push({id:'instagram:'+candidate.id,type:'instagram',name:'@'+candidate.username,active:true,provider:'meta',remoteId:candidate.id})
  else {
   accounts.push({id:'facebook:'+candidate.id,type:'facebook',name:candidate.name,active:true,provider:'meta',remoteId:candidate.id})
   if(candidate.instagram)accounts.push({id:'instagram:'+candidate.instagram.id,type:'instagram',name:'@'+candidate.instagram.username,active:true,provider:'meta',remoteId:candidate.instagram.id,pageId:candidate.id})
  }
  const platforms=[...new Set(accounts.map(a=>a.type))]
  this.db.exec('BEGIN IMMEDIATE')
  try {
   for(const platform of platforms)this.db.prepare('DELETE FROM social_credentials WHERE space_id=? AND platform=?').run(workspace.id,platform)
  workspace.accounts=Array.isArray(workspace.accounts)?workspace.accounts.filter(a=>!platforms.includes(a.type)):[]
  workspace.accounts.push(...accounts)
  for(const account of accounts) {
   const accessToken=candidate.accessToken
   this.db.prepare('INSERT OR REPLACE INTO social_credentials(space_id,platform,account_id,cipher,expires) VALUES(?,?,?,?,?)')
    .run(workspace.id,account.type,account.remoteId,this.seal(accessToken),expiry)
  }
  workspace.rev++
  await store(workspace)
  this.db.prepare('DELETE FROM meta_flows WHERE state_hash=?').run(flow.state_hash)
   this.db.exec('COMMIT')
  } catch(error) {
   this.db.exec('ROLLBACK')
   throw error
  }
  return {status:200,html:this.messagePage('تم الربط بنجاح','اتصل الحساب. ارجع إلى نسق لمتابعة إعداد مساحة الشركة.','/?meta=connected')}
 }
}
