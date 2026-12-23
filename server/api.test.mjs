import {api} from './api.mjs'
import test from 'node:test'
import assert from 'node:assert/strict'
import {once} from 'node:events'
test('Production health probe is public, read-only and does not use SMS',async t=>{
 let calls=0
 const server=api({send:async()=>{calls++}})
 server.listen(0,'127.0.0.1')
 await once(server,'listening')
 t.after(()=>server.close())
 const r=await fetch('http://127.0.0.1:'+server.address().port+'/health')
 assert.equal(r.status,200)
 assert.deepEqual(await r.json(),{ok:true})
 assert.equal(r.headers.get('cache-control'),'no-store')
 assert.equal(calls,0)
})
test('OTP and authenticated workspaces isolate users, roles, and revisions',async(t)=>{
 const sms=new Map()
 const server=api({send:async(p,c)=>sms.set(p,c)})
 await new Promise(resolve=>server.listen(0,'127.0.0.1',resolve))
 t.after(()=>server.close())
 const post=async(path,data={},token='',status=200)=>{
 const r=await fetch('http://127.0.0.1:'+server.address().port+'/api/'+path,{method:'POST',headers:{Authorization:'Bearer '+token,'Content-Type':'application/json'},body:JSON.stringify(data)})
 const response=await r.json()
 assert.equal(r.status,status,path+' '+JSON.stringify(response))
 return response
 }
 const user=async(phone,name)=>{
 await post('otp',{phone})
 await post('otp',{phone},'',429)
 await post('verify',{phone,code:'000000'},'',400)
 const {token}=await post('verify',{phone,code:sms.get(phone)})
 await post('verify',{phone,code:sms.get(phone)},'',400)
 await post('profile',{name},token)
 return token
 }
 const owner=await user('+201555001111','Owner')
 const phone='+201555002222',editor=await user(phone,'Editor')
 const {selected:id}=await post('create',{name:'Org A'},owner)
 await post('create',{name:'Org B'},owner)
 await post('rename',{id,name:'broken',rev:1},editor,403)
 await post('invite',{id,phone,role:'editor',rev:1},owner)
 const invited=await post('state',{},editor)
 assert.equal(invited.spaces.length,0);assert.equal(invited.invites.length,1)
 const member=await post('accept',{id},editor)
 assert.equal(member.spaces.length,1)
 await post('rename',{id,rev:3,name:'x'},editor,403)
 const data={id,rev:3,posts:[{id:'1',date:new Date().toISOString(),text:'draft text',dest:{local:'draft'}}],media:[]}
 await post('draft',data,editor)
 await post('draft',data,owner,409)
 const latest=await post('state',{},owner)
 assert.equal(latest.spaces.find(s=>s.id===id).posts[0].text,'draft text')
 await post('role',{id,phone,rev:4,role:'viewer'},owner)
 await post('draft',{...data,rev:5},editor,403)
 await post('remove',{id,phone,rev:5},owner)
 assert.deepEqual((await post('state',{},editor)).spaces,[])
 await post('logout',{},editor);await post('state',{},editor,401)
})
test('Unconfigured messaging never silently verifies a phone',async t=>{
 const server=api({send:async()=>{throw Error('offline')}})
 await new Promise(done=>server.listen(0,'127.0.0.1',done));t.after(()=>server.close())
 const r=await fetch('http://127.0.0.1:'+server.address().port+'/api/otp',{method:'POST',headers:{'Content-Type':'application/json'},body:JSON.stringify({phone:'+201111111111'})})
 assert.equal(r.status,503)
})
