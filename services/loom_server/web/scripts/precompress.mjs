import { createHash } from 'node:crypto';
import { readdir, readFile, stat, writeFile } from 'node:fs/promises';
import { join } from 'node:path';
import { fileURLToPath } from 'node:url';
import { gzipSync } from 'node:zlib';

const dist = fileURLToPath(new URL('../dist/', import.meta.url));

async function walk(dir) {
  for (const entry of await readdir(dir, { withFileTypes: true })) {
    const path = join(dir, entry.name);
    if (entry.isDirectory()) await walk(path);
    else if (/\.(?:js|css|html|json|webmanifest|svg)$/.test(entry.name) && (await stat(path)).size > 512) {
      const bytes = await readFile(path);
      await writeFile(`${path}.gz`, gzipSync(bytes, { level: 9 }));
    }
  }
}

// The HTML contains Vite's hashed entry points. Let the browser detect
// a changed application even when the worker logic itself is unchanged.
const build = createHash('sha256').update(await readFile(join(dist, 'index.html'))).digest('hex');
const sw = join(dist, 'sw.js');
const source = (await readFile(sw, 'utf8')).replace(/^\/\/ Loom build [a-f0-9]+\n/, '');
await writeFile(sw, '// Loom build ' + build + '\n' + source);
// Prebuilt Node packages include the pinned offline recognizer. An ordinary
// local web build can stay offline or opt into the same packaging step.
if (process.env.GITHUB_WORKFLOW === 'Desktop and Node packages' || process.env.LOOM_BUNDLE_SPEECH === '1') {
  const {execFileSync} = await import('node:child_process');
  execFileSync(process.execPath,[fileURLToPath(new URL('./install-speech.mjs',import.meta.url)),'--dist'],{stdio:'inherit'});
}
await walk(dist);
