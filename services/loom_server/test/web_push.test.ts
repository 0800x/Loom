import { test } from 'node:test';
import assert from 'node:assert/strict';
import { mkdtempSync, rmSync } from 'node:fs';
import { tmpdir } from 'node:os';
import { join } from 'node:path';
import { SqliteStore } from '../src/storage/sqlite_store.ts';
import { InboxPush, subscription } from '../src/web/push.ts';

const sub = {endpoint:'https://fcm.googleapis.com/fcm/send/ABC12345',keys:{auth:'a'.repeat(22),p256dh:'b'.repeat(87)}};
test('push endpoints are restricted to browser providers',()=>{
  for (const endpoint of ['http://fcm.googleapis.com/test/path','https://fcm.googleapis.com.example.org/test/path','https://localhost/abc12345','https://user@web.push.apple.com/test/path']) {
    assert.equal(subscription({...sub,endpoint}),undefined);
  }
  assert.deepEqual(subscription(sub),sub);
});
test('push skips history, does not send message content and respects device revocation',async()=>{
  const dir=mkdtempSync(join(tmpdir(),'loom-inbox-'));
  const store=new SqliteStore(dir);
  const push=new InboxPush(store,dir,'node.example');
  try {
    store.db.exec(`INSERT INTO accounts VALUES('a','alice','Alice','i','p','f','s','h','now');
      INSERT INTO devices VALUES('d','a','test',NULL,'now');
      INSERT INTO sessions VALUES('t','r','a','d','2099','2099','now');`);
    const emit=(i:number)=>store.db.prepare("INSERT INTO events VALUES(?,'a','message.created',?,?,'now')").run(String(i),i,
      JSON.stringify({senderAddress:'@bob:node.example',conversationId:'conv1',ciphertext:'private'}));
    emit(1);
    const session={accountId:'a',deviceId:'d',identityId:'i',username:'alice'};
    await push.register(session,sub,2);
    const sent:string[]=[];
    const send=async (_:unknown,data:string)=>sent.push(data);
    await push.flush(send);
    assert.deepEqual(sent,[]);
    emit(2);
    await push.flush(send);
    await push.flush(send);
    store.db.exec("UPDATE devices SET revoked_at='now'");
    emit(3);
    await push.flush(send);
    assert.deepEqual(sent,[JSON.stringify({chat:'conv1',slot:2})]);
  } finally {push.close();store.close();rmSync(dir,{recursive:true,force:true});}
});

test('temporary delivery failures preserve incoming messages and expired subscriptions are removed',async t=>{
  t.mock.timers.enable({apis:['Date'],now:Date.now()});
  const dir=mkdtempSync(join(tmpdir(),'loom-retry-'));
  const store=new SqliteStore(dir);
  const push=new InboxPush(store,dir,'node.example');
  try {
    store.db.exec(`INSERT INTO accounts VALUES('a','alice','Alice','i','p','f','s','h','now');
      INSERT INTO devices VALUES('d','a','test',NULL,'now');
      INSERT INTO sessions VALUES('t','r','a','d','2099','2099','now');`);
    await push.register({accountId:'a',deviceId:'d',identityId:'i',username:'alice'},sub,1);
    const emit=(order:number,from:string)=>store.db.prepare("INSERT INTO events VALUES(?,'a','message.created',?,?,'now')")
      .run(String(order),order,JSON.stringify({senderAddress:'@'+from+':node.example',conversationId:'chat'+order}));
    const attempts:string[]=[];
    const send=async (_:unknown,data:string)=>{
      attempts.push(data);
      if(attempts.length===1) throw Error('offline');
      if(attempts.length===2) throw {statusCode:429,headers:{'retry-after':'60'}};
      if(attempts.length===4) throw {statusCode:410};
    };
    emit(1,'bob');
    await push.flush(send);
    emit(2,'alice');
    await push.flush(send);
    assert.equal(attempts.length,1);
    t.mock.timers.tick(10000);
    await push.flush(send);
    assert.equal(attempts.length,2);
    emit(3,'bob');
    emit(4,'alice');
    t.mock.timers.tick(59000);
    await push.flush(send);
    assert.equal(attempts.length,2);
    t.mock.timers.tick(1000);
    await push.flush(send);
    await push.flush(send);
    assert.deepEqual(attempts.map(data=>JSON.parse(data).chat),['chat1','chat1','chat3']);
    emit(5,'bob');
    await push.flush(send);
    assert.equal(store.db.prepare('SELECT * FROM web_push').get(),undefined);
  } finally {push.close();store.close();rmSync(dir,{recursive:true,force:true});}
});

test('unreachable devices cannot starve the next page of push recipients',async()=>{
  const dir=mkdtempSync(join(tmpdir(),'loom-pages-'));
  const store=new SqliteStore(dir);
  const push=new InboxPush(store,dir,'node.example');
  try {
    store.db.exec("INSERT INTO accounts VALUES('a','alice','Alice','i','p','f','s','h','now')");
    for(let i=0;i<33;i++){
      const deviceId='d'+String(i).padStart(2,'0');
      store.db.prepare("INSERT INTO devices VALUES(?,'a','test',NULL,'now')").run(deviceId);
      store.db.prepare("INSERT INTO sessions VALUES(?,?,'a',?,'2099','2099','now')").run('t'+i,'r'+i,deviceId);
      await push.register({accountId:'a',deviceId,identityId:'i',username:'alice'},
        {...sub,endpoint:sub.endpoint+deviceId},0);
    }
    store.db.prepare("INSERT INTO events VALUES('e','a','message.created',1,?,'now')")
      .run(JSON.stringify({senderAddress:'@bob:node.example',conversationId:'conv1'}));
    let delivered=0;
    const send=async (target:typeof sub)=>{
      if(!target.endpoint.endsWith('d32'))throw {statusCode:503};
      delivered++;
    };
    await push.flush(send);
    assert.equal(delivered,0);
    await push.flush(send);
    assert.equal(delivered,1);
  } finally {push.close();store.close();rmSync(dir,{recursive:true,force:true});}
});
