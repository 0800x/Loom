import {it,expect} from 'vitest';
import {callCode,groupCode,nativeFrameMaterial} from '../src/lib/loom/callIdentity';

it('matches native raw PBKDF2 provider for non-ASCII MLS key material',async()=>{
  const raw=Uint8Array.from({length:32},(_,i)=>255-i);
  const material=await nativeFrameMaterial(raw);
  expect(material.algorithm.name).toBe('PBKDF2');
  expect(material.extractable).toBe(false);
  await expect(nativeFrameMaterial(raw.slice(1))).rejects.toThrow();
});
it('binds comparison codes to the two endpoints or the group call',()=>{
  const a='a=fingerprint:sha-256 01:AB', b='a=fingerprint:sha-256 01:CD';
  expect(callCode(a,b)).toBe(callCode(b.toLowerCase(),a));
  expect(callCode(a,b)).not.toBe(callCode(a,a));
  expect(callCode(a)).toBeUndefined();
  const raw=new Uint8Array(32).fill(42);
  expect(groupCode('one',raw)).not.toBe(groupCode('two',raw));
  expect(raw.every(x=>x===42)).toBe(true);
});

import {encryptMediaBytes,decryptMediaBytes} from '../src/lib/loom/crypto';
it.each(['audio/webm','video/mp4'])('round trips %s attachment bytes only with their media key',async type=>{
  const payload=new TextEncoder().encode(type+'\0sample');
  const sent=await encryptMediaBytes(payload);
  const other=await encryptMediaBytes(payload);
  expect(sent.bytes).not.toEqual(payload);
  expect(await decryptMediaBytes(sent.bytes,sent.key,payload.length)).toEqual(payload);
  await expect(decryptMediaBytes(sent.bytes,other.key,payload.length)).rejects.toThrow();
});
