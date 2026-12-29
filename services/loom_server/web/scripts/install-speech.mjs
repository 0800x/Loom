// Optional operator action before building. Never runs as a dependency hook.
import { createHash } from 'node:crypto';
import { mkdir, writeFile } from 'node:fs/promises';
import assets from '../src/speech/assets.json' with { type: 'json' };
const dir = new URL('../public/speech/', import.meta.url);
await mkdir(dir, {recursive:true});
for (const [file, [url, digest]] of Object.entries(assets)) {
  const response = await fetch(url, { signal: AbortSignal.timeout(180000) });
  if (!response.ok) throw Error(file + ' HTTP ' + response.status);
  const bytes = new Uint8Array(await response.arrayBuffer());
  if (createHash('sha256').update(bytes).digest('hex') !== digest) throw Error(file + ' integrity mismatch');
  await writeFile(new URL(file, dir), bytes);
  console.log('Verified', file);
}
