import { sha256 } from '@noble/hashes/sha256';
import { concatBytes, utf8 } from './encoding';

// Match LoomCallVerification in packages/loom_calls byte for byte.
const icons = Array.from('🐢🦊🐙🦉🐝🦋🐳🐋🦈🐬🦩🦔🌵🌲🍁🌻🍀🍄⚡🔥🌙💫🎈🎲🎧🎸🥁🎺⛵🚀🧭💎');
function display(input: Uint8Array) {
  const b = sha256(input);
  const number = ((b[0] << 16) | (b[1] << 8) | b[2]) % 10000;
  return String(number).padStart(4,'0')+' '+[b[3],b[4],b[5]].map(n=>icons[n & 31]).join(' ');
}
export function callCode(local?:string,remote?:string) {
  const fp=(s?:string)=>s?.match(/a=fingerprint:(?:sha-256|sha-384|sha-512)\s+([0-9A-Fa-f:]+)/)?.[1].toUpperCase().replaceAll(':','');
  const a=fp(local), b=fp(remote);
  return a && b ? display(utf8(['Loom-CallVerify-v1',a,b].sort().join('\n'))) : undefined;
}
export function groupCode(call:string,key:Uint8Array) {
  const transcript=concatBytes(utf8('Loom-GroupCallVerify-v1:'+call+'\n'),key);
  try {return display(transcript);} finally {transcript.fill(0);}
}

// Flutter LiveKit setRawKey passes the unmodified byte sequence to
// flutter_webrtc's default PBKDF2 provider. JS setKey(ArrayBuffer) selects
// HKDF, while setKey(string) would UTF-8 encode the random bytes again.
// Give LiveKit the same opaque input and leave frame encryption to the SDK.
export async function nativeFrameMaterial(bytes:Uint8Array<ArrayBuffer>) {
  if(bytes.length!==32) throw Error('Invalid group media key');
  return crypto.subtle.importKey('raw',bytes,'PBKDF2',false,['deriveBits','deriveKey']);
}
