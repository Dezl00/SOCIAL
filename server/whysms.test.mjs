import test from 'node:test'
import assert from 'node:assert/strict'
import { once } from 'node:events'
import { mkdtemp, writeFile, rm } from 'node:fs/promises'
import { tmpdir } from 'node:os'
import { join } from 'node:path'
import { whySms, createDelivery } from './whysms.mjs'
import { api } from './api.mjs'

const env = {WHYSMS_TOKEN: 'fake-token-for-unit-tests', WHYSMS_SENDER_ID: 'TestApp'}
const phone = '+201555010101'
const accepted = {status:'success', data:{uid:'example-id', to:phone.slice(1), status:'Queued'}}
const response = value => Response.json(value)

test('WhySMS receives one recipient and a server-selected message over HTTPS', async () => {
  let requests=0
  const send=whySms({
    env,
    request: async (url,options) => {
      ++requests
      assert.equal(url,'https://bulk.whysms.com/api/http/sms/send')
      assert.equal(options.method,'POST')
      assert.equal(options.redirect,'error')
      assert.equal(options.headers.Authorization,undefined)
      assert.equal(options.headers.Accept,'application/json')
      assert.ok(!url.includes(env.WHYSMS_TOKEN))
      assert.equal(options.headers['Content-Type'],'application/json')
      const body=JSON.parse(options.body)
      assert.equal(body.recipient,phone.slice(1))
      assert.equal(body.sender_id,'TestApp')
      assert.equal(body.type,'plain')
      assert.ok(body.message.includes('781032') && body.message.length<=70)
      assert.equal(body.api_token,env.WHYSMS_TOKEN)
      assert.deepEqual(Object.keys(body).sort(),['api_token','message','recipient','sender_id','type'])
      return response({...accepted,data:{...accepted.data,message:body.message}})
    }
  })
  assert.deepEqual(await send(phone,'781032'),{id:'example-id'})
  assert.equal(requests,1)
})

test('OTP fails closed on invalid settings, missing sender or multiple destinations',async()=>{
  let count=0
  const request=async()=>{++count;return response(accepted)}
  for(const settings of [{},{...env,WHYSMS_SENDER_ID:''},{...env,WHYSMS_TOKEN:''},
    {...env,WHYSMS_SENDER_ID:'TwelveDigits'},{...env,WHYSMS_SENDER_ID:'Not,valid'},
    {...env,WHYSMS_OTP_TEMPLATE:'missing code'},{...env,WHYSMS_OTP_TEMPLATE:'{code} {code}'}]){
    await assert.rejects(whySms({env:settings,request})(phone,'555777'),/sms_unavailable/)
  }
  await assert.rejects(whySms({env,request})(phone+','+phone,'555777'))
  assert.equal(count,0)
})

test('HTTP errors, provider rejections, wrong numbers and ambiguous responses never count as accepted',async()=>{
  for(const request of [
    async()=>new Response('',{status:401}),
    async()=>new Response('',{status:429}),
    async()=>new Response('<html>login</html>'),
    async()=>response({status:'error',message:'bad sender'}),
    async()=>response({status:'success'}),
    async()=>response({status:'success',data:' '}),
    async()=>response({status:'success',data:[]}),
    async()=>response({status:'success',data:[{status:'rejected'}]}),
    async()=>response({status:'success',data:[accepted.data,accepted.data]}),
    async()=>response({status:'success',data:{uid:'x',status:'Failed'}}),
    async()=>response({status:'success',data:{uid:'x',to:'201000000000'}}),
    async()=>{throw new Error('private vendor details')}
  ]){
    await assert.rejects(whySms({env,request})(phone,'781032'),{message:'sms_failed'})
  }
})

test('Server only accepts an OTP after provider acceptance and only once',async t=>{
  const gate=Promise.withResolvers(), observed=Promise.withResolvers()
  let captured
  const send=whySms({env:{...env,WHYSMS_OTP_TEMPLATE:'Code {code}'},request:async (_,options)=>{
    const body=JSON.parse(options.body)
    captured=body.message.split(' ')[1]
    observed.resolve(body)
    await gate.promise
    return response(accepted)
  }})
  const server=api({send})
  server.listen(0,'127.0.0.1')
  await once(server,'listening')
  t.after(()=>server.close())
  const post=(route,body)=>fetch('http://127.0.0.1:'+server.address().port+'/api/'+route,{
    method:'POST',headers:{'Content-Type':'application/json'},body:JSON.stringify({phone,...body})
  })
  const pending=post('otp',{sender_id:'untrusted',message:'ignore me'})
  const body=await observed.promise
  assert.equal(body.sender_id,'TestApp')
  assert.match(body.message,/^Code \d{6}$/)
  assert.equal((await post('verify',{code:captured})).status,400)
  assert.equal((await post('otp',{})).status,429)
  gate.resolve()
  assert.deepEqual(await (await pending).json(),{ok:true})
  assert.equal((await post('verify',{code:captured})).status,200)
  assert.equal((await post('verify',{code:captured})).status,400)
})

test('A provider failure invalidates the challenge and omits vendor details',async t=>{
  let captured
  const send=whySms({env,request:async (_,opts)=>{
    captured=JSON.parse(opts.body).message.match(/\d{6}/)[0]
    return response({status:'error',message:'private vendor details'})
  }})
  const server=api({send})
  server.listen(0,'127.0.0.1')
  await once(server,'listening')
  t.after(()=>server.close())
  const post=(route,body)=>fetch('http://127.0.0.1:'+server.address().port+'/api/'+route,{
    method:'POST',headers:{'Content-Type':'application/json'},body:JSON.stringify({phone,...body})
  })
  const r=await post('otp',{})
  assert.equal(r.status,503)
  assert.deepEqual(await r.json(),{error:'sms_failed'})
  assert.equal((await post('verify',{code:captured})).status,400)
})

test('HTTP API accepts the documented text report without requiring a message ID',async()=>{
  for(const data of ['sms reports with all details',{status:'sent'},[{recipient:phone,status:'pending'}]]){
    let payload
    const send=whySms({
      env:{...env,WHYSMS_SENDER_ID:'201555010102', WHYSMS_DLT_TEMPLATE_ID:'12345'},
      request:async (_,opts)=>{
        payload=JSON.parse(opts.body)
        return response({status:'success',data})
      }
    })
    assert.deepEqual(await send(phone,'101010'),{})
    assert.equal(payload.dlt_template_id,'12345')
    assert.equal(payload.sender_id,'201555010102')
    assert.ok(!('schedule_time' in payload))
  }
})

test('A text receipt is sufficient for a single OTP, and the code expires',async t=>{
  let captured
  const send=whySms({env,request:async (_,opts)=>{
    captured=JSON.parse(opts.body).message.match(/\d{6}/)[0]
    return response({status:'success',data:'sms reports with all details'})
  }})
  const server=api({send,ttl:30})
  server.listen(0,'127.0.0.1')
  await once(server,'listening')
  t.after(()=>server.close())
  const post=(route,body)=>fetch('http://127.0.0.1:'+server.address().port+'/api/'+route,{
    method:'POST',headers:{'Content-Type':'application/json'},body:JSON.stringify({phone,...body})
  })
  assert.equal((await post('otp',{})).status,200)
  await new Promise(resolve=>setTimeout(resolve,60))
  assert.equal((await post('verify',{code:captured})).status,400)
})

test('The server reads rotated credentials on the next send and never enables local mode in production',async t=>{
  const dir=await mkdtemp(join(tmpdir(),'nasaq-sms-test-'))
  t.after(()=>rm(dir,{recursive:true,force:true}))
  const file=join(dir,'.env')
  const tokens=[]
  const send=createDelivery({file,env:{},request:async (_,opts)=>{
    tokens.push(JSON.parse(opts.body).api_token)
    return response(accepted)
  }})
  await assert.rejects(send(phone,'101010'),/sms_unavailable/)
  for (const token of ['testA','testB']) {
    await writeFile(file,'WHYSMS_SENDER_ID=TestApp\nWHYSMS_TOKEN='+token+'\nLOCAL_OTP=1\n')
    await send(phone,'101010')
  }
  assert.deepEqual(tokens,['testA','testB'])
  assert.throws(()=>createDelivery({local:true,env:{NODE_ENV:'production'}}),/sms_unavailable/)
})

test('Five incorrect codes exhaust the current challenge even if the next code is correct',async t=>{
  let captured
  const server=api({send:async (_,code)=>{captured=code}})
  server.listen(0,'127.0.0.1')
  await once(server,'listening')
  t.after(()=>server.close())
  const post=(route,body)=>fetch('http://127.0.0.1:'+server.address().port+'/api/'+route,{
    method:'POST',headers:{'Content-Type':'application/json'},body:JSON.stringify({phone,...body})
  })
  assert.equal((await post('otp',{})).status,200)
  assert.match(captured,/^\d{6}$/)
  for(let i=0;i<5;i++)assert.equal((await post('verify',{code:'000000'})).status,400)
  assert.equal((await post('verify',{code:captured})).status,400)
})

test('No settings means no HTTP request, no code and a distinct configuration error',async t=>{
  let calls=0
  const server=api({send:createDelivery({env:{},request:async()=>{calls++;return response(accepted)}})})
  server.listen(0,'127.0.0.1')
  await once(server,'listening')
  t.after(()=>server.close())
  const r=await fetch('http://127.0.0.1:'+server.address().port+'/api/otp',{
    method:'POST',headers:{'Content-Type':'application/json'},body:JSON.stringify({phone})
  })
  assert.equal(calls,0)
  assert.equal(r.status,503)
  assert.deepEqual(await r.json(),{error:'provider'})
  assert.equal(r.headers.get('cache-control'),'no-store')
})
