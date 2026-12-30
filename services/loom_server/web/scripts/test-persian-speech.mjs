// Feed a known, synthetic Persian sentence to Chromium. No user audio or network TTS.
import { mkdtemp, readFile, rm, writeFile } from 'node:fs/promises';
import { execFileSync } from 'node:child_process';
import { tmpdir } from 'node:os';
import { join } from 'node:path';
import { fileURLToPath } from 'node:url';
import run from '../node_modules/espeak-ng/dist/espeak-ng.js';

const root = fileURLToPath(new URL('../', import.meta.url));
const dir = await mkdtemp(join(tmpdir(), 'loom-speech-'));
try {
  const wasmBinary = await readFile(join(root, 'node_modules/espeak-ng/dist/espeak-ng.wasm'));
  const sentence = 'سلام، امروز هوا خیلی خوب است.';
  const engine = await run({wasmBinary, arguments: ['-v', 'fa', '-s', '145', '-w', 'out.wav', '--', sentence + ' ' + sentence]});
  const wav = join(dir, 'voice.wav');
  await writeFile(wav, engine.FS.readFile('out.wav'));
  execFileSync(process.execPath, [join(root, 'node_modules/@playwright/test/cli.js'), 'test',
    '--trace', 'off', '-g', 'Persian voice note'], {
    env: {...process.env, LOOM_TEST_MIC_WAV: wav}, cwd: root, stdio: 'inherit',
  });
} finally {
  await rm(dir, {recursive:true, force:true});
}
