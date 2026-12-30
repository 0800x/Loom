// Run from web/ with a local LiveKit binary. Uses ephemeral test credentials,
// synthetic capture and a fixture roster/key. No production Node or account.
import { randomBytes } from 'node:crypto';
import { spawn } from 'node:child_process';
import assert from 'node:assert/strict';
import { setTimeout as sleep } from 'node:timers/promises';
import { chromium } from '@playwright/test';
import { AccessToken } from 'livekit-server-sdk';
import { createServer } from 'vite';

const secret = randomBytes(32).toString('hex');
const sfu = spawn(process.env.LIVEKIT_BIN || 'livekit-server', [
  '--bind', '127.0.0.1', '--node-ip', '127.0.0.1', '--config-body',
  JSON.stringify({ port: 17880, keys: { testkey: secret },
    rtc: { use_external_ip: false, enable_loopback_candidate: true, udp_port: 17882, tcp_port: 17881 } }),
], { stdio: ['ignore', 'inherit', 'inherit'] });
let browser, server;
try {
  server = await createServer({ server: { host: '127.0.0.1', port: 17901, open: false } });
  await server.listen();
  browser = await chromium.launch({
    executablePath: process.env.PLAYWRIGHT_CHROMIUM_PATH || '/usr/bin/chromium',
    args: ['--use-fake-ui-for-media-stream', '--use-fake-device-for-media-stream',
      '--allow-loopback-in-peer-connection', '--autoplay-policy=no-user-gesture-required'],
  });
  const key = randomBytes(32);
  const pages = [];
  for (const id of ['left', 'right', 'different']) {
    if (sfu.exitCode !== null) throw Error('LiveKit exited before joining');
    const token = new AccessToken('testkey', secret, { identity: id, ttl: 60 });
    token.addGrant({ room: 'fixture', roomJoin: true, canPublish: id !== 'different', canSubscribe: true });
    const page = await browser.newPage();
    pages.push(page);
    page.on('pageerror', e => console.error(e.message));
    await page.goto('http://127.0.0.1:17901/web/offline.html');
    await page.evaluate(async ({ jwt, bytes, id }) => {
      const { encryptedRoom, frameProvider, enableFrames } = await import('/web/src/lib/loom/roomEncryption.ts');
      const { mediaPolicy, reconcileSubscriptions, roomMedia } = await import('/web/src/lib/loom/roomMedia.ts');
      const host = document.createElement('section');
      // A full-size local preview can push the other video outside the viewport.
      // LiveKit adaptive stream then correctly pauses the off-screen track.
      const css = document.createElement('style');
      css.textContent = 'section { display:grid; grid-template-columns:repeat(2, 360px) } video { width:100%; height:220px }';
      document.head.append(css);
      document.body.replaceChildren(host);
      const tracks = roomMedia(host);
      window.failed = false;
      // loadeddata also fires for silent audio. Measure rendered video and
      // actual samples continuously, including before a rejected peer leaves.
      const ctx = new AudioContext();
      await ctx.resume();
      const monitored = new WeakSet();
      let rendered = 0, peak = 0;
      function monitor() {
        for (const el of host.querySelectorAll('audio,video[data-source=camera]')) {
          if (!el.srcObject || monitored.has(el)) continue;
          monitored.add(el);
          if (el instanceof HTMLVideoElement) {
            el.requestVideoFrameCallback(() => rendered++);
          } else {
            const source = ctx.createMediaStreamSource(el.srcObject);
            const probe = ctx.createScriptProcessor(1024, 1, 1);
            probe.onaudioprocess = event => {
              for (const sample of event.inputBuffer.getChannelData(0))
                peak = Math.max(peak, Math.abs(sample));
            };
            source.connect(probe).connect(ctx.destination);
          }
        }
      }
      const { room } = encryptedRoom(await frameProvider(Uint8Array.from(bytes)), () => {
        window.failed = true;
        tracks.clear();
        void room.disconnect();
      });
      const roster = ['left', 'right', 'different'].map(id =>
        ({ id, state: 'connected', subscribe: true, microphone: true, camera: true }));
      const sync = () => {
        const allow = mediaPolicy(room, roster, id);
        reconcileSubscriptions(room, allow);
        tracks.sync(room, allow);
        monitor();
      };
      await enableFrames(room);
      await room.connect('ws://127.0.0.1:17880', jwt, { autoSubscribe: false });
      room.on('trackPublished', sync).on('trackSubscribed', sync);
      sync();
      await room.startAudio();
      if (id !== 'different') {
        await room.localParticipant.setMicrophoneEnabled(true);
        await room.localParticipant.setCameraEnabled(true);
      }
      window.sample = async () => {
        const video = host.querySelector('video[data-source=camera]');
        const audio = host.querySelector('audio');
        const initial = video?.getVideoPlaybackQuality().totalVideoFrames || 0;
        const result = { rendered, peak, failed: window.failed, frames: video?.getVideoPlaybackQuality().totalVideoFrames || 0,
          width: video?.videoWidth || 0, energy: 0, encrypted: room.isE2EEEnabled };
        if (audio?.srcObject) {
          const ctx = new AudioContext();
          const meter = ctx.createAnalyser();
          ctx.createMediaStreamSource(audio.srcObject).connect(meter);
          await ctx.resume();
          const buffer = new Float32Array(meter.fftSize);
          for (let n = 0; n < 30; n++) {
            await new Promise(r => setTimeout(r, 50));
            meter.getFloatTimeDomainData(buffer);
            result.energy = Math.max(result.energy, ...buffer);
          }
          await ctx.close();
        }
        result.advanced = (video?.getVideoPlaybackQuality().totalVideoFrames || 0) - initial;
        return result;
      };
    }, { id, jwt: await token.toJwt(), bytes: [...(id === 'different' ? randomBytes(32) : key)] });
  }
  await sleep(5000);
  const results = await Promise.all(pages.map(page => page.evaluate(() => window.sample())));
  console.log(results);
  for (const r of results.slice(0, 2)) {
    assert(r.rendered > 0 && r.peak > 0.001 && r.encrypted && !r.failed && r.advanced > 5 && r.frames > 5 && r.width > 0 && r.energy > 0.001);
  }
  assert(results[2].rendered === 0 && results[2].peak === 0 && results[2].failed && !results[2].frames && !results[2].energy);
} finally {
  await browser?.close();
  await server?.close();
  sfu.kill();
}
