// Optional operator action before building. Never runs as a dependency hook.
import { createHash } from 'node:crypto';
import { mkdir, readFile, writeFile } from 'node:fs/promises';
import assets from '../src/speech/assets.json' with { type: 'json' };
const dir = new URL(process.argv.includes('--dist') ? '../dist/speech/' : '../public/speech/', import.meta.url);
await mkdir(dir, {recursive:true});
for (const [file, [url, digest]] of Object.entries(assets)) {
  const target = new URL(file, dir);
  // A pre-seeded public/speech pack is copied by Vite. Validate it offline.
  const existing = await readFile(target).catch(error => {
    if (error.code !== 'ENOENT') throw error;
  });
  if (existing && createHash('sha256').update(existing).digest('hex') === digest) {
    console.log('Verified local', file);
    continue;
  }
  let response;
  for (let attempt=0;attempt<3;attempt++) {
    try {
      response=await fetch(url,{signal:AbortSignal.timeout(180000)});
      if (response.ok) break;
    } catch (e) { if (attempt===2) throw e; }
    await new Promise(resolve=>setTimeout(resolve,1500*(attempt+1)));
  }
  if (!response.ok) throw Error(file + ' HTTP ' + response.status);
  const bytes = new Uint8Array(await response.arrayBuffer());
  if (createHash('sha256').update(bytes).digest('hex') !== digest) throw Error(file + ' integrity mismatch');
  await writeFile(target, bytes);
  console.log('Verified', file);
}
