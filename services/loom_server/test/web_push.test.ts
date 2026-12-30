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
