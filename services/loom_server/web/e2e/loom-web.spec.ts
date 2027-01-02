import { expect, test, type Browser, type BrowserContext, type Page } from '@playwright/test';
import { mkdirSync, readFileSync } from 'node:fs';
import { join } from 'node:path';
import { createServer } from "node:http";
import type { AddressInfo } from "node:net";

const SHOTS = process.env.LOOM_SCREENSHOT_DIR || '/tmp/loom-web-screenshots';
mkdirSync(SHOTS, { recursive: true });

function monitorPage(page: Page, baseURL: string, label: string, errors: string[]) {
  page.on('pageerror', (err) => errors.push(`${label} pageerror: ${err.message}`));
  page.on('console', (msg) => {
    if (msg.type() === 'error') errors.push(`${label} console.error: ${msg.text()}`);
  });
  page.on('request', (req) => {
    const origin = new URL(req.url()).origin;
    if (origin !== baseURL)
      errors.push(`${label} external request (must talk only to Loom Node): ${req.url()}`);
    if (/telegram|mtproto|gramjs/i.test(req.url()))
      errors.push(`${label} Telegram network dependency: ${req.url()}`);
  });
}

async function registerThroughUi(
  page: Page,
  username: string,
  displayName: string,
  password: string,
  remember = true,
): Promise<string> {
  await page.goto('/web/');
  await expect(page.getByRole('heading', { name: 'Sign in to Loom' })).toBeVisible();
  await page.getByRole('tab', { name: 'Create account' }).click();
  await page.getByLabel('Username (lowercase, 3–32 characters)').fill(username);
  await page.getByLabel('Display name', { exact: true }).fill(displayName);
  await page.getByLabel('Password (at least 12 characters)').fill(password);
  await page.getByLabel('Confirm password').fill(password);
  if (!remember) await page.getByLabel(/Remember keys on this browser/).uncheck();
  await page.getByRole('button', { name: 'Continue', exact: true }).click();
  await expect(page.locator('.mnemonic-word')).toHaveCount(24);
  const words = await page.locator('.mnemonic-word .word-text').allTextContents();
  return words.join(' ');
}

async function confirmBackupAndCreate(page: Page) {
  await page.getByText('I saved my recovery phrase in a safe place').click();
  await page.getByRole('button', { name: /Create Loom account/ }).click();
  await expect(page.locator('#LeftColumn .chat-list')).toBeVisible({ timeout: 45_000 });
}

async function openDirectChat(page: Page, peerUsername: string) {
  await page.getByRole('button', { name: 'New message' }).last().click();
  await expect(page.getByRole('heading', { name: 'New message or contact' })).toBeVisible();
  await page.getByLabel('Username or @user:domain').fill(peerUsername);
  await page.getByRole('button', { name: 'Add & message' }).click();
  await expect(page.getByRole('heading', { name: 'New message or contact' })).toBeHidden({ timeout: 30_000 });
  await expect(page.getByLabel('Message text')).toBeVisible();
}

test.describe.serial('Loom Web against a real Loom Node', () => {
  let aliceMnemonic = '';
  let bobMnemonic = '';

  test('login screen renders Loom branding, Telegram Web styling, and zero Telegram network calls', async ({
    page,
    baseURL,
  }) => {
    const errors: string[] = [];
    monitorPage(page, baseURL!, 'auth', errors);
    await page.goto('/web');
    await expect(page).toHaveURL(/\/web\//);
    await expect(page.getByRole('heading', { name: 'Sign in to Loom' })).toBeVisible();
    await expect(page.getByText('Verified Loom Node signature')).toBeVisible();
    await expect(page.locator('#logo')).toHaveAttribute('alt', 'Loom logo');
    await page.screenshot({ path: join(SHOTS, '01-login-desktop.png') });
    expect(errors).toEqual([]);
  });

  test('Alice and Bob register, exchange real E2EE messages, media and reactions across two browsers, and sync Saved Messages', async ({
    browser,
    baseURL,
  }) => {
    const errors: string[] = [];
    const ctxA: BrowserContext = await browser.newContext({ viewport: { width: 1440, height: 900 } });
    const ctxB: BrowserContext = await browser.newContext({ viewport: { width: 1440, height: 900 } });
    const a = await ctxA.newPage();
    const b = await ctxB.newPage();
    monitorPage(a, baseURL!, 'alice', errors);
    monitorPage(b, baseURL!, 'bob', errors);

    await a.goto('/web/');
    await a.getByRole('tab', { name: 'Create account' }).click();
    await a.getByLabel('Username (lowercase, 3–32 characters)').fill('alice_demo');
    await a.getByLabel('Display name', { exact: true }).fill('Alice Morgan');
    await a.getByLabel('Password (at least 12 characters)').fill('LoomDemoPassword!1');
    await a.getByLabel('Confirm password').fill('LoomDemoPassword!1');
    await a.getByRole('button', { name: 'Continue', exact: true }).click();
    await expect(a.locator('.mnemonic-word')).toHaveCount(24);
    aliceMnemonic = (await a.locator('.mnemonic-word .word-text').allTextContents()).join(' ');
    const truncatedWords = await a
      .locator('.mnemonic-word .word-text')
      .evaluateAll(
        (els) =>
          els.filter(
            (el) =>
              el.scrollWidth > el.clientWidth + 1 ||
              el.getBoundingClientRect().right >
                (el.closest('.mnemonic-word')?.getBoundingClientRect().right ?? 0) + 1,
          ).length,
      );
    expect(truncatedWords).toBe(0);
    expect(aliceMnemonic.split(' ').every((w) => w.length >= 3 && !w.includes('…'))).toBe(true);
    await a.waitForTimeout(350);
    await confirmBackupAndCreate(a);

    bobMnemonic = await registerThroughUi(b, 'bob_demo', 'Bob Rivera', 'LoomDemoPassword!2');
    await confirmBackupAndCreate(b);

    await openDirectChat(a, 'bob_demo');
    await openDirectChat(b, 'alice_demo');

    // Alice sends a direct message.
    await a
      .getByLabel('Message text')
      .fill('Hello Bob! This is real Loom-Direct-v1 encryption from a browser. 🌿');
    await a.getByRole('button', { name: 'Send message' }).click();
    await expect(a.locator('.bubble').filter({ hasText: 'real Loom-Direct-v1 encryption' })).toBeVisible({
      timeout: 30_000,
    });
    await expect(b.locator('.bubble').filter({ hasText: 'real Loom-Direct-v1 encryption' })).toBeVisible({
      timeout: 30_000,
    });

    // Bob replies and includes a link.
    await b.getByLabel('Message text').fill('Received loud and clear Alice — cross-browser E2EE works ✓');
    await b.getByLabel('Message text').press('Enter');
    await expect(a.locator('.bubble').filter({ hasText: 'cross-browser E2EE works' })).toBeVisible({
      timeout: 30_000,
    });

    // Encrypted file upload & download.
    const payload = 'Loom encrypted browser attachment payload\n';
    await a
      .locator('input[type="file"]')
      .first()
      .setInputFiles({ name: 'loom-note.txt', mimeType: 'text/plain', buffer: Buffer.from(payload) });
    await a.locator('.studio input[placeholder="Add a caption…"]').fill('Here is a file caption');
    await a.locator('.studio').getByRole('button', { name: 'Send', exact: true }).click();
    await expect(b.locator('.file-name').filter({ hasText: 'loom-note.txt' })).toBeVisible({
      timeout: 30_000,
    });

    // Reaction from Bob to Alice's message propagates via system control envelope.
    await b
      .locator('.bubble')
      .filter({ hasText: 'real Loom-Direct-v1 encryption' })
      .first()
      .click({ button: 'right' });
    await b.getByRole('button', { name: 'React 👍' }).click();
    await expect(a.locator('.reaction-chip').filter({ hasText: '👍' })).toBeVisible({ timeout: 30_000 });

    // Saved Messages sync with entropy-derived key.
    await a.getByRole('button', { name: 'Main menu' }).click();
    await a.locator('.menu-popover.left-menu').getByRole('button', { name: 'Saved Messages' }).click();
    await a.getByLabel('Message text').fill('My private Saved Messages note from Loom Web');
    await a.getByRole('button', { name: 'Send message' }).click();
    await expect(a.locator('.bubble').filter({ hasText: 'My private Saved Messages note' })).toBeVisible();

    // The pending bubble can appear before the list has reordered. Verify
    // acceptance and the new leading row before clicking the other chat.
    const saved = a.locator('.bubble').filter({ hasText: 'My private Saved Messages note' });
    await expect(saved.locator('.meta-tick')).toHaveAttribute(
      'title', /^(Accepted by Loom Node|Delivered to recipient device|Read by recipient)$/,
    );
    await expect(a.locator('.chat-list .chat-row').first()).toHaveAccessibleName('Open chat Saved Messages');
    await a.getByRole('button', { name: 'Open chat Bob Rivera', exact: true }).click();
    await expect(a.locator('.bubble').filter({ hasText: 'cross-browser E2EE works' })).toBeVisible();
    await a.getByRole('button', { name: 'Main menu' }).click();
    await a.waitForTimeout(300);
    await a.screenshot({ path: join(SHOTS, '03b-main-menu-light.png') });
    await a.keyboard.press('Escape');
    await a.locator('.chat-row').filter({ hasText: 'Bob Rivera' }).first().click();
    await a.waitForTimeout(800);
    await a.screenshot({ path: join(SHOTS, '03-conversation-light-desktop.png') });

    // Night mode via main menu (closes menu on selection).
    await a.getByRole('button', { name: 'Main menu' }).click();
    await a.getByRole('button', { name: /Night mode/ }).click();
    await a.waitForTimeout(700);
    await expect(a.locator('.menu-popover')).toHaveCount(0);
    await a.screenshot({ path: join(SHOTS, '04-conversation-dark-desktop.png') });
    await a.getByRole('button', { name: 'Main menu' }).click();
    await a.waitForTimeout(300);
    await a.screenshot({ path: join(SHOTS, '04b-main-menu-dark.png') });
    await a.getByRole('button', { name: /Light mode/ }).click();
    await a.waitForTimeout(400);

    // Mobile responsive layout + no horizontal overflow.
    await a.setViewportSize({ width: 390, height: 844 });
    await a.waitForTimeout(350);
    const overflow = await a.evaluate(() => document.documentElement.scrollWidth - window.innerWidth);
    expect(overflow).toBeLessThanOrEqual(0);
    await a.screenshot({ path: join(SHOTS, '05-mobile-conversation.png') });
    await a.getByRole('button', { name: 'Back to chats' }).click();
    await a.waitForTimeout(350);
    await a.screenshot({ path: join(SHOTS, '06-mobile-chat-list.png') });

    expect(aliceMnemonic.split(' ')).toHaveLength(24);
    expect(bobMnemonic.split(' ')).toHaveLength(24);
    await ctxA.close();
    await ctxB.close();
    expect(errors).toEqual([]);
  });

  test('signing in with the 24-word recovery phrase restores identity and Saved Messages on a fresh browser', async ({
    browser,
    baseURL,
  }) => {
    const errors: string[] = [];
    const ctx = await browser.newContext({ viewport: { width: 1365, height: 860 } });
    const page = await ctx.newPage();
    monitorPage(page, baseURL!, 'recovery', errors);
    await page.goto('/web/');
    await page.getByLabel('Username').fill('alice_demo');
    await page.getByLabel('Password', { exact: true }).fill('LoomDemoPassword!1');
    await page.getByLabel('24-word recovery phrase').fill(aliceMnemonic);
    await page.getByRole('button', { name: 'Sign in', exact: true }).click();
    await expect(page.getByRole('button', { name: 'New message' }).last()).toBeVisible({ timeout: 45_000 });

    await page.getByRole('button', { name: 'Main menu' }).click();
    await page.locator('.menu-popover.left-menu').getByRole('button', { name: 'Saved Messages' }).click();
    await expect(
      page.locator('.bubble').filter({ hasText: 'My private Saved Messages note from Loom Web' }),
    ).toBeVisible({ timeout: 30_000 });
    await page.waitForTimeout(450);
    await page.screenshot({ path: join(SHOTS, '07-recovery-signin-saved-messages.png') });
    await ctx.close();
    expect(errors).toEqual([]);
  });
});

async function createMlsPair(browser: Browser, suffix = '') {
  const a = await browser.newPage(),
    b = await browser.newPage();
  for (const [p, n] of [
    [a, 'amber_mls' + suffix],
    [b, 'azure_mls' + suffix],
  ] as const) {
    await registerThroughUi(p, n, n, 'LoomDemoPassword!2');
    const ready = p.waitForResponse(
      (r) => r.url().endsWith('/key-packages') && r.request().method() === 'POST' && r.ok(),
    );
    await confirmBackupAndCreate(p);
    await ready;
  }
  await a.getByLabel('Main menu').click();
  await a.getByText('New group', { exact: true }).click();
  await a.getByPlaceholder('Usernames, separated by commas').fill('azure_mls' + suffix);
  await a.getByLabel('Continue to group name').click();
  await a.getByPlaceholder('Group name').fill('Orbit test');
  await a.getByLabel('Create group', { exact: true }).click();
  await a.getByLabel('Group message', { exact: true }).fill('Hello from Amber', { timeout: 12000 });
  await a.getByLabel('Send group message').click();
  await expect(a.locator('.bubble-text')).toHaveText('Hello from Amber');
  await b.reload();
  await b.locator('.chat-list').getByText('Orbit test').click();
  await expect(b.locator('.bubble-text')).toHaveText('Hello from Amber');
  return { a, b };
}

test('OpenMLS Welcome and authenticated group round trip', async ({ browser }) => {
  const { a, b } = await createMlsPair(browser);
  await b.getByLabel('Group message', { exact: true }).fill('Got it');
  await b.getByLabel('Send group message').click();
  await expect(a.locator('.bubble-text').last()).toHaveText('Got it');
  await b.getByLabel('Group message', { exact: true }).fill('One more');
  await b.getByLabel('Send group message').click();
  await expect(a.locator('.sender-stack .bubble-text')).toHaveCount(2);
  await expect(a.locator('.sender-name')).toHaveCount(1);
  await a.locator('.composer input[type=file]').setInputFiles([
    'public/brand/icon-192.png', 'public/brand/icon-512.png', 'public/brand/favicon-32.png',
  ]);
  await a.getByRole('button', { name: 'Send 3', exact: true }).click();
  const tiles = b.locator('.sender-stack .loom-album.mosaic img.media-image');
  await expect(tiles).toHaveCount(3);
  await expect(tiles.first()).toBeVisible();
  await a.getByLabel('Open conversation info').click();
  await expect(a.locator('.group-settings .member-row')).toHaveCount(2);
  await a.screenshot({ path: join(SHOTS, 'group.jpg'), quality: 88 });
  a.once('dialog', (d) => d.accept());
  await a.getByText('Create invite link', { exact: true }).click();
  await expect(a.getByLabel('Group invite link')).toHaveValue(/\/g\//);
  await b.getByLabel('Open conversation info').click();
  await expect(b.locator('.group-settings .member-row')).toHaveCount(2);
  await expect(b.getByText('Create invite link', { exact: true })).toHaveCount(0);
  await a.close();
  await b.close();
});

// For loopback-only runners, point the test at a disposable local TURN server.
// Only the rtc-config response and display picker are replaced. Media travels
// between real peer connections using the app's signaling and playback code.
async function useTestRelay(page: Page) {
  const port = Number(process.env.LOOM_TEST_TURN_PORT);
  if (!Number.isInteger(port) || port < 1 || port > 65535) throw Error('Invalid test TURN port');
  await page.route('**/api/v1/calls/rtc-config', route => route.fulfill({ json: { iceServers: [{
    urls: 'turn:127.0.0.1:' + port, username: process.env.LOOM_TEST_TURN_USER, credential: process.env.LOOM_TEST_TURN_PASSWORD,
  }] } }));
  await page.addInitScript(() => {
    window.RTCPeerConnection = class extends RTCPeerConnection {
      constructor(config?: RTCConfiguration) {
        super({ ...config, iceTransportPolicy: 'relay' });
        Object.assign(window, { testCall: this });
      }
    };
    navigator.mediaDevices.getDisplayMedia = async () => {
      const canvas = document.createElement('canvas');
      canvas.width = 480;
      canvas.height = 240;
      const ctx = canvas.getContext('2d')!;
      const stream = canvas.captureStream(12);
      const timer = setInterval(() => {
        if (stream.active) {
          ctx.fillStyle = '#ff00ff';
          ctx.fillRect(0, 0, canvas.width, canvas.height);
        } else clearInterval(timer);
      }, 80);
      return stream;
    };
  });
}

async function expectAudio(page: Page) {
  await expect.poll(() => page.evaluate(async () => {
    const report = await (window as any).testCall.getStats();
    return [...report.values()].some(s => s.type === 'inbound-rtp' && s.kind === 'audio' && s.bytesReceived > 0);
  })).toBe(true);
}

if (process.env.LOOM_TEST_TURN_PORT) test('Two-way relayed video and share switch back to camera', async ({ browser }) => {
  const a = await browser.newPage(), b = await browser.newPage();
  for (const [page, name] of [[a, 'relay_video_a'], [b, 'relay_video_b']] as const) {
    await useTestRelay(page);
    await registerThroughUi(page, name, name, 'LoomDemoPassword!2');
    await confirmBackupAndCreate(page);
  }
  await openDirectChat(a, 'relay_video_b');
  await openDirectChat(b, 'relay_video_a');
  await a.getByLabel('Video call', {exact:true}).click();
  await b.getByText('Answer', {exact:true}).click();
  for (const page of [a,b]) {
    await expect(page.locator('.call-panel')).toContainText('Connected');
    await expectAudio(page);
    await expect.poll(() => page.locator('.call-panel video:not(.self-video)').evaluate((el: HTMLVideoElement) =>
      el.videoWidth > 0 && !el.paused && el.currentTime > 0)).toBe(true);
  }
  const remote = b.locator('.call-panel video:not(.self-video)');
  const shared = () => remote.evaluate((el: HTMLVideoElement) => {
    const canvas = document.createElement('canvas');
    const ctx = canvas.getContext('2d')!;
    ctx.drawImage(el, 0, 0, 1, 1);
    const [r,g,b] = ctx.getImageData(0,0,1,1).data;
    return r > 210 && g < 40 && b > 210;
  });
  await a.getByText('Share screen', {exact:true}).click();
  await expect.poll(shared).toBe(true);
  await a.getByText('Stop sharing', {exact:true}).click();
  await expect.poll(shared).toBe(false);
  await a.getByText('End', {exact:true}).click();
  await expect(b.locator('.call-panel')).toHaveCount(0);
  await a.close();
  await b.close();
});

test('WebRTC call and browser lock', async ({ browser }) => {
  const a = await browser.newPage(),
    b = await browser.newPage();
  if (process.env.LOOM_TEST_TURN_PORT) await Promise.all([a,b].map(useTestRelay));
  let answered = false;
  a.on('websocket', (ws) =>
    ws.on('framereceived', (frame) => {
      if (JSON.parse(String(frame.payload)).kind === 'call.answer') answered = true;
    }),
  );
  for (const [p, n] of [
    [a, 'jade_80'],
    [b, 'opal_80'],
  ] as const) {
    await registerThroughUi(p, n, n, 'LoomDemoPassword!2');
    await confirmBackupAndCreate(p);
  }
  await openDirectChat(a, 'opal_80');
  await openDirectChat(b, 'jade_80');
  await a.getByLabel('Voice call', { exact: true }).click();
  await b.getByText('Answer', { exact: true }).click({ timeout: 12000 });
  await expect.poll(() => answered).toBe(true);
  if (!process.env.LOOM_SIGNALING_ONLY) await expect(a.locator('.call-panel')).toContainText('Connected');
  if (process.env.LOOM_TEST_TURN_PORT) await Promise.all([a,b].map(expectAudio));
  await b.getByText('End', { exact: true }).click();
  await expect(a.locator('.call-panel')).toHaveCount(0);
  await a.getByLabel('Main menu').click();
  await a.getByText('Settings', { exact: true }).click();
  await a.getByText('Security & data', { exact: true }).click();
  await a.getByPlaceholder('New passcode · 6+ characters').fill('pencil908');
  await a.getByPlaceholder('Repeat new passcode').fill('pencil908');
  await a.getByText('Save and reload').click();
  await a.getByLabel('Passcode', { exact: true }).fill('wrong', { timeout: 10000 });
  await a.getByText('Unlock', { exact: true }).click();
  await expect(a.locator('[role=alert]')).toContainText('Could not unlock');
  await a.getByLabel('Passcode', { exact: true }).fill('pencil908');
  await a.getByText('Unlock', { exact: true }).click();
  await expect(a.locator('#LeftColumn')).toBeVisible();
  expect(await a.evaluate(async () => !!(await navigator.serviceWorker.ready))).toBe(true);
  await a.close();
  await b.close();
});

test('Glass panels, photo edits and encrypted audio across browsers', async ({ browser }) => {
  const a = await browser.newPage({ viewport: { width: 1895, height: 940 } }),
    b = await browser.newPage();
  for (const [p, n] of [
    [a, 'sky_test'],
    [b, 'violet_test'],
  ] as const) {
    await registerThroughUi(p, n, n, 'LoomDemoPassword!2');
    await confirmBackupAndCreate(p);
  }
  await openDirectChat(a, 'violet_test');
  await openDirectChat(b, 'sky_test');
  await a.getByLabel('Main menu').click();
  await a.getByRole('button', { name: 'Night mode' }).click();
  const snap = async (name: string) => {
    await a.waitForTimeout(380);
    await a.screenshot({ path: join(SHOTS, name + '.png') });
  };
  const input = a.getByLabel('Message text');
  await input.fill('تست قالب');
  await input.press('Control+a');
  await a.getByRole('button', { name: 'Bold', exact: true }).click({ timeout: 5000 });
  await expect(input).toHaveValue('**تست قالب**');
  await input.press('Enter');
  await expect(b.locator('.bubble-text b')).toHaveText('تست قالب');
  await input.fill('مخفی');
  await input.press('Control+a');
  await a.getByRole('button', { name: 'Spoiler', exact: true }).click({ timeout: 5000 });
  await input.press('Enter');
  await b.getByLabel('Reveal spoiler').click({ timeout: 5000 });
  await expect(b.locator('.bubble-text').last()).toHaveText('مخفی');
  for (const text of ['سلام، این یه پیامه', 'صدای آهنگ رو چک کن', 'منتظر جوابت هستم']) {
    await a.getByLabel('Message text').fill(text);
    await a.getByLabel('Message text').press('Enter');
    await expect(b.locator('.bubble-text').last()).toHaveText(text);
  }
  await b.getByLabel('Message text').fill('دارم گوش می‌دم');
  await b.getByLabel('Message text').press('Enter');
  await expect(a.locator('.bubble-text').last()).toHaveText('دارم گوش می‌دم');
  await a.locator('.bubble-text').first().click({ button: 'right' });
  await a.getByRole('button', { name: 'Pin', exact: true }).click();
  const rail = a.locator('#LeftColumn');
  const handle = a.locator('.resize-handle');
  const width = await rail.evaluate((el) => el.clientWidth);
  const grip = (await handle.boundingBox())!;
  await a.mouse.move(grip.x + 3, grip.y + 200);
  await a.mouse.down();
  await a.waitForTimeout(100);
  await a.mouse.move(grip.x - 57, grip.y + 200, { steps: 6 });
  await a.mouse.up();
  await expect.poll(() => rail.evaluate((el) => el.clientWidth), { timeout: 3000 }).toBe(width - 60);
  await handle.dblclick({ timeout: 3000 });
  await expect.poll(() => rail.evaluate((el) => el.clientWidth), { timeout: 3000 }).toBe(width);
  await a.getByLabel('Record voice message').press('Enter', { timeout: 4000 });
  await expect(a.locator('.web-a-levels span')).toHaveCount(3, { timeout: 4000 });
  await a.waitForTimeout(450);
  await a.getByLabel('Finish recording').click();
  await expect(a.getByLabel('Voice message preview')).toBeVisible({ timeout: 4000 });
  await expect(a.locator('.studio-shade')).toHaveCount(0);
  await a.getByLabel('Play preview').click();
  await expect(a.locator('.record-review audio')).not.toHaveAttribute('controls', '');
  await a.getByLabel('Cancel attachment').click();
  const folders = a.locator('.web-a-folders');
  await folders.getByRole('tab', { name: 'Groups' }).click();
  await expect(folders.getByRole('tab', { name: 'Groups' })).toHaveAttribute('aria-selected', 'true');
  await expect(a.locator('.chat-row')).toHaveCount(0);
  await folders.getByRole('tab', { name: 'All' }).press('Enter');
  await expect(a.locator('.Chat.selected .ListItem-button')).toBeVisible();
  await a.getByLabel('Open conversation info').click();
  const profile = a.locator('.web-a-profile');
  await profile.getByRole('tab', { name: 'Music' }).click();
  await expect(a.getByText('No music here yet')).toBeVisible();
  await profile.getByRole('tab', { name: 'Media' }).click();
  await a.getByLabel('Attach file or location').click();
  await snap('08-profile');
  await a.keyboard.press('Escape');
  await a.locator('.bubble-text').last().click({ button: 'right' });
  await snap('09-actions');
  await a.keyboard.press('Escape');
  await a.getByLabel('Close info panel').click({ timeout: 4000 });
  const wave = silentWave(10);
  await a
    .locator('.composer input[type=file]')
    .setInputFiles({ name: 'Artist - Midnight.wav', mimeType: 'application/octet-stream', buffer: wave });
  await a.getByLabel('Play attachment').click();
  await expect(a.getByLabel('Pause attachment')).toBeVisible();
  await a.locator('.studio').getByRole('button', { name: 'Send', exact: true }).click();
  await expect(b.locator('.Audio')).toContainText('Midnight');
  await expect(b.locator('.Audio')).toContainText('0:10');
  await b.getByLabel('Play music').click();
  await expect(b.locator('.track-title')).toContainText('0:10');
  await b.getByLabel('Close player').click();
  await a.getByLabel('Play music').click();
  await expect(a.locator('.track-title')).toContainText('0:10');
  await snap('10-player');
  await a.screenshot({ path: join(SHOTS, 'player.jpg'), quality: 88 });
  await a.getByLabel('Queue', { exact: true }).click();
  await expect(a.locator('.playlist')).toBeVisible();
  await a.keyboard.press('Escape');
  await expect(a.locator('.playlist')).toHaveCount(0);
  await a.getByLabel('Close player').click();
  const captureEdit = async (page: Page, step: number) => {
    if (!process.env.LOOM_REVIEW_SHOTS) return;
    await page.waitForTimeout(400);
    await page.screenshot({ path: join(SHOTS, `photo-edit-${step}.png`) });
  };
  await a.locator('.composer input[type=file]').setInputFiles('public/brand/icon-192.png');
  await captureEdit(a, 0);
  await a.getByRole('button', { name: 'Crop', exact: true }).click();
  await captureEdit(a, 1);
  await a.getByRole('button', { name: '16:9' }).click();
  await snap('11-editor');
  await captureEdit(a, 2);
  await a.getByRole('button', { name: 'Adjust', exact: true }).click();
  const exposure = a.getByRole('slider', { name: 'Exposure' });
  await exposure.press('ArrowRight');
  await expect(exposure).toHaveValue('1');
  await captureEdit(a, 3);
  await a.getByRole('button', { name: 'Draw', exact: true }).click();
  await a.getByRole('button', { name: 'Neon', exact: true }).click();
  await captureEdit(a, 4);
  const picture = a.locator('.studio canvas');
  const before = await picture.evaluate((el: HTMLCanvasElement) => el.toDataURL());
  await picture.click();
  await expect.poll(() => picture.evaluate((el: HTMLCanvasElement) => el.toDataURL()) !== before).toBe(true);
  await snap('11b-draw');
  await captureEdit(a, 5);
  await a.locator('.studio').getByRole('button', { name: 'Send', exact: true }).click();
  await expect(b.locator('.bubble img.media-image').last()).toBeVisible();
  await captureEdit(b, 6);
  await b.locator('.bubble img.media-image').last().click();
  const zoom = b.getByLabel('Toggle photo zoom');
  await zoom.click();
  await expect(zoom).toHaveText('3.0×');
  await captureEdit(b, 7);
  await b.keyboard.press('Escape');
  await expect(zoom).toHaveCount(0);
  await a.getByLabel('Main menu').click();
  await a.getByText('Settings', { exact: true }).click();
  await snap('12-settings');
  await a.getByText('Appearance', { exact: true }).click();
  await snap('13-appearance');
  await a.getByRole('button', { name: 'Lagoon', exact: true }).click();
  await expect(a.getByRole('button', { name: 'Lagoon', exact: true })).toHaveAttribute(
    'aria-pressed',
    'true',
  );
  const radius = a.getByRole('slider', { name: 'Message corners' });
  await radius.press('ArrowLeft');
  await expect.poll(() => a.evaluate(() => localStorage.getItem('loom.radius'))).toBe('13');
  await expect(a.locator('.web-a-switch input').last()).toHaveAccessibleName('Liquid Glass', {
    timeout: 3000,
  });
  await a.getByRole('checkbox', { name: 'Liquid Glass' }).press('Space', { timeout: 4000 });
  await expect(a.locator('body')).toHaveClass(/solid-ui/);
  await a.close();
  await b.close();
});

test('Switch between isolated remembered accounts without losing Saved Messages', async ({ page }) => {
  await registerThroughUi(page, 'slot_one', 'Slot One', 'LoomDemoPassword!2');
  await confirmBackupAndCreate(page);
  async function saved() {
    await page.getByLabel('Main menu').click();
    await page.locator('.left-menu').getByText('Saved Messages', { exact: true }).click();
    await expect(page.getByLabel('Message text')).toBeVisible();
  }
  await saved();
  await page.getByLabel('Message text').fill('Only in account one');
  await page.getByRole('button', { name: 'Send message' }).click();
  await expect(page.locator('.bubble-text')).toHaveText('Only in account one');
  await page.getByLabel('Main menu').click();
  await page.getByText('Add account', { exact: true }).click();
  await expect(page.getByRole('heading', { name: 'Sign in to Loom' })).toBeVisible();
  await registerThroughUi(page, 'slot_two', 'Slot Two', 'LoomDemoPassword!2');
  await confirmBackupAndCreate(page);
  await saved();
  await expect(page.locator('.bubble-text')).toHaveCount(0);
  await page.getByLabel('Main menu').click();
  await page.getByText('Switch to account 1').click();
  await expect(page.getByLabel('Main menu')).toBeVisible();
  await saved();
  await expect(page.locator('.bubble-text')).toHaveText('Only in account one');
});

test('Preserve contact focus and retry one encrypted message after losing connectivity', async ({
  browser,
}) => {
  const a = await browser.newPage(),
    b = await browser.newPage();
  for (const [p, n] of [
    [a, 'focus_a'],
    [b, 'focus_b'],
  ] as const) {
    await registerThroughUi(p, n, n, 'LoomDemoPassword!2');
    await confirmBackupAndCreate(p);
  }
  await openDirectChat(b, 'focus_a');
  await a.getByRole('button', { name: 'New message' }).last().click();
  const username = a.getByLabel('Username or @user:domain');
  await username.pressSequentially('focus_b', { delay: 90 });
  const alias = a.getByLabel('Contact name');
  await alias.fill('مخاطب');
  await b.getByLabel('Message text').fill('Test focus');
  await b.getByRole('button', { name: 'Send message' }).click();
  await expect(a.locator('.chat-list')).toContainText('Test focus');
  await expect(alias).toBeFocused();
  await expect(username).toHaveValue('focus_b');
  await a.getByRole('button', { name: 'Add & message' }).click();
  await expect(a.getByLabel('Message text')).toBeVisible();
  await a.context().setOffline(true);
  await a.getByLabel('Message text').fill('Recovered once');
  await a.getByRole('button', { name: 'Send message' }).click();
  await expect(a.locator('.bubble-text').last()).toHaveText('Recovered once');
  await a.context().setOffline(false);
  await expect(b.locator('.bubble-text').filter({ hasText: 'Recovered once' })).toHaveCount(1, {
    timeout: 15000,
  });
  await expect(a.locator('.middle-header')).not.toContainText('typing…');
  await a.close();
  await b.close();
});

test('Mobile back stack, Persian search, device theme and draft restoration', async ({ page }) => {
  await page.setViewportSize({ width: 390, height: 844 });
  await registerThroughUi(page, 'mira_lane_' + test.info().repeatEachIndex, 'Mira Lane', 'LoomDemoPassword!2');
  await confirmBackupAndCreate(page);
  const saved = page.getByRole('button', { name: 'Open chat Saved Messages' });
  await saved.click();
  const field = page.getByLabel('Message text');
  await field.fill('قرار فردا');
  await page.goBack();
  await expect(page.locator('#Main')).not.toHaveClass(/chat-open/);
  const search = page.getByLabel('Search chats and messages');
  await search.fill('قرار');
  await expect(search).toBeFocused();
  await search.fill('Saved');
  await search.press('ArrowDown');
  await expect(saved).toBeFocused();
  await page.getByLabel('Clear search').click();
  await page.getByLabel('Main menu').click();
  await page.getByText('Settings', { exact: true }).click();
  await page.getByText('Appearance', { exact: true }).click();
  await page.getByText('Use device theme').click();
  await page.emulateMedia({ colorScheme: 'dark' });
  await expect(page.locator('body')).toHaveClass(/theme-dark/);
  await page.goBack();
  await expect(page.getByPlaceholder('Search settings')).toBeVisible();
  await page.goBack();
  await expect(page.locator('.modal-card')).toHaveCount(0);
  await page.setViewportSize({ width: 844, height: 390 });
  await saved.click();
  await expect(field).toHaveValue('قرار فردا');
  const attach = page.getByLabel('Attach file or location');
  await attach.click();
  await expect(attach).toHaveAttribute('aria-expanded', 'true');
  await page.goBack();
  await expect(attach).toHaveAttribute('aria-expanded', 'false');
  await page.setViewportSize({ width: 390, height: 844 });
  await page.locator('.composer input[type=file]').setInputFiles('public/brand/icon-192.png');
  const caption = page.getByPlaceholder('Add a caption…');
  await caption.fill('تصویر');
  if (process.env.LOOM_REVIEW_SHOTS) { await page.waitForTimeout(300); await page.screenshot({path:'/tmp/review-photo.png'}); }
  const crop = page.getByRole('button', { name: 'Crop', exact: true });
  await crop.click();
  await expect(crop).toHaveAttribute('aria-pressed', 'true');
  await page.goBack();
  await expect(crop).toHaveAttribute('aria-pressed', 'false');
  await expect(caption).toHaveValue('تصویر');
  await page.goBack();
  await expect(caption).toHaveCount(0);
  await expect(field).toHaveValue('قرار فردا');
});

test('Mobile recording review and offline Persian read aloud', async ({page}) => {
  await page.setViewportSize({width: 360, height: 780});
  const requests: string[] = [];
  page.context().on('request', r => { if (r.url().includes('espeak-ng')) requests.push(r.url()); });
  await registerThroughUi(page, 'leila_r', 'Leila R', 'LoomDemoPassword!2');
  await confirmBackupAndCreate(page);
  await page.getByRole('button', {name:'Open chat Saved Messages'}).click();
  const mic = page.getByLabel('Record voice message');
  await mic.hover();
  await page.mouse.down();
  await expect(page.getByTestId('voice-record-bar')).toBeVisible();
  await page.waitForTimeout(900);
  await page.mouse.up();
  await expect(page.getByLabel('Play voice message')).toBeVisible();
  await expect(page.locator('.record-review')).toHaveCount(0);
  for (const kind of ['voice', 'video']) {
    if (kind === 'video') {
      await page.getByLabel('Record voice message').click();
      await expect(page.getByTestId('voice-record-bar')).toHaveCount(0);
    }
    const button = page.getByLabel('Record ' + kind + ' message');
    await button.hover();
    await page.mouse.down();
    await expect(page.getByTestId('voice-record-bar')).toBeVisible();
    await page.waitForTimeout(1200);
    const rect = (await page.getByLabel('Finish recording').boundingBox())!;
    await page.mouse.move(rect.x + 12, rect.y - 100);
    await page.mouse.up();
    await page.getByLabel('Finish recording').click();
    const review = page.locator('.record-review');
    await expect(review).toBeVisible();
    await expect(page.locator('.studio-shade')).toHaveCount(0);
    await expect(review.locator('[controls]')).toHaveCount(0);
    if (kind === 'video') await expect(review.locator('video')).toBeVisible();
    if (process.env.LOOM_REVIEW_SHOTS) await page.screenshot({path:'/tmp/review-'+kind+'.png'});
    const box = (await review.boundingBox())!;
    expect(box.x + box.width).toBeLessThanOrEqual(360);
    expect(box.height).toBeLessThan(kind === 'voice' ? 100 : 350);
    await review.getByLabel('Play preview').click();
    await expect(review.getByLabel('Pause preview')).toBeVisible();
    await review.getByLabel('Add caption').click();
    await review.getByLabel('Playback speed').click();
    await expect(review.getByLabel('Playback speed')).toHaveText('1.5×');
    await review.locator('input[placeholder]').fill('یادداشت');
    await review.getByLabel('Send', {exact:true}).click();
    await expect(page.locator('.bubble-text').filter({hasText:'یادداشت'})).toHaveCount(kind === 'voice' ? 1 : 2);
    await expect(review).toHaveCount(0);
  }
  await page.locator('.composer input[type=file]').setInputFiles(['one','two','three'].map(name =>
    ({name: name+'.txt', mimeType:'text/plain', buffer:Buffer.from(name)})));
  await page.getByLabel('Remove two.txt').click();
  await page.getByRole('button',{name:'Send 2',exact:true}).click();
  await expect(page.locator('.file-name').filter({hasText:'three.txt'})).toBeVisible();
  await expect(page.locator('.file-name').filter({hasText:'two.txt'})).toHaveCount(0);
  await expect(page.locator(".studio-shade")).toHaveCount(0);
  await expect.poll(() => page.evaluate(() => history.state.index)).toBe(1);
  await page.goBack();
  await page.getByLabel('Main menu').click();
  await page.getByText('Settings', {exact:true}).click();
  await page.getByText('Security & data', {exact:true}).click();
  await page.getByLabel('Read aloud on this device').selectOption('pack:fa');
  expect(requests).toHaveLength(0);
  await page.getByText('Test voice', {exact:true}).click();
  await expect(page.locator('.reading-control')).toContainText('Reading aloud');
  expect(requests.some(url => url.includes('.wasm'))).toBe(true);
  await page.locator('.reading-control').click();
  await expect(page.locator('.reading-control')).toHaveCount(0);
  await page.context().setOffline(true);
  try {
    await page.getByText('Test voice', {exact:true}).click();
    await expect(page.locator('.reading-control')).toContainText('Reading aloud');
    await page.locator('.reading-control').click();
    await page.getByText('Remove eSpeak NG voice pack').click();
    expect(await page.evaluate(() => caches.has('loom-espeak-1.0.2'))).toBe(false);
  } finally { await page.context().setOffline(false); }
});

test('Video stays visible when audio arrives on a separate stream', async ({ browser }) => {
  const a = await browser.newPage(), b = await browser.newPage();
  for (const [page,name] of [[a,'video_amber'],[b,'video_blue']] as const) {
    await registerThroughUi(page,name,name,'LoomDemoPassword!2');
    await confirmBackupAndCreate(page);
  }
  await openDirectChat(a,'video_blue');
  await openDirectChat(b,'video_amber');
  await a.evaluate(() => {
    const Native = window.RTCPeerConnection;
    window.RTCPeerConnection = class extends Native {
      constructor(config?: RTCConfiguration) {
        super(config);
        Object.assign(window,{testCall:this});
      }
    };
  });
  await a.getByLabel('Video call',{exact:true}).click();
  await b.getByText('Answer',{exact:true}).click();
  await expect.poll(() => a.evaluate(() => !!(window as any).testCall?.remoteDescription)).toBe(true);
  await a.evaluate(async () => {
    const pc = (window as any).testCall as RTCPeerConnection;
    const tracks = await navigator.mediaDevices.getUserMedia({video:true,audio:true});
    for (const track of [...tracks.getVideoTracks(), ...tracks.getAudioTracks()]) {
      pc.ontrack?.call(pc, {track, streams:[new MediaStream([track])]} as RTCTrackEvent);
    }
  });
  await expect.poll(() => a.locator('.call-panel video:not(.self-video)').evaluate((el: HTMLVideoElement) =>
    el.videoWidth > 0 && !el.paused && (el.srcObject as MediaStream).getTracks().length === 2)).toBe(true);
  await expect.poll(() => a.locator('.call-panel audio').evaluate((el: HTMLAudioElement) =>
    !el.paused && !el.muted)).toBe(true);
  await a.getByText('End',{exact:true}).click();
  await a.close();
  await b.close();
});

test('Locked recording streams into the inline transcript and inserts a draft with a simulated recognizer', async ({page}) => {
  await page.setViewportSize({width:360,height:780});
  await registerThroughUi(page,'speech_hold','Speech Hold','LoomDemoPassword!2');
  await confirmBackupAndCreate(page);
  await page.evaluate(() => {
    localStorage.setItem('loom.speech.0','fa');
    const original = Worker.prototype.postMessage;
    Worker.prototype.postMessage = function(data, ...args) {
      if (!data.live) return Reflect.apply(original,this,[data,...args]);
      if (data.live === 'push' && !(data.pcm instanceof Float32Array)) throw Error('Expected microphone PCM');
      const result = data.live === 'open' ? {ready:true} :
        data.live === 'push' ? {partial:'سلام'} : {text:'سلام دنیا'};
      queueMicrotask(() => this.dispatchEvent(new MessageEvent('message',{data:result})));
    };
  });
  await page.getByRole('button',{name:'Open chat Saved Messages'}).click();
  const button = page.getByLabel('Record voice message');
  await button.hover();
  const rect = (await button.boundingBox())!;
  await page.mouse.down();
  await expect(page.getByTestId('voice-record-bar')).toBeVisible();
  await page.mouse.move(rect.x+10,rect.y-85);
  await page.mouse.up();
  const field = page.locator('[data-live-speech]');
  await expect(field).toBeVisible();
  await expect(field).toContainText('سلام');
  await page.getByLabel('Pause recording').click();
  await expect(page.getByLabel('Resume recording')).toBeVisible();
  await field.getByText('Use text').click();
  await expect(page.getByLabel('Message text')).toHaveValue('سلام دنیا');
  await expect(page.getByTestId('voice-record-bar')).toHaveCount(0);
  await expect(page.locator('.record-review')).toHaveCount(0);
});

test('Hover symbols and reuse a saved GIF after reload', async ({page}) => {
  await registerThroughUi(page,'gif_owner','GIF owner','LoomDemoPassword!2');
  await confirmBackupAndCreate(page);
  await page.getByRole('button',{name:'Open chat Saved Messages'}).click();
  const trigger=page.getByLabel('Open emoji picker');
  await trigger.hover();
  const picker=page.getByRole('dialog',{name:'Emoji picker'});
  await expect(picker).toBeVisible();
  await picker.getByLabel('GIF',{exact:true}).click();
  await picker.locator('input[type=file]').setInputFiles({
    name:'small.gif',mimeType:'image/gif',
    buffer:Buffer.from('R0lGODlhAQABAIAAAAAAAP///ywAAAAAAQABAAACAUwAOw==','base64'),
  });
  const studio=page.locator('.studio');
  await expect(studio.getByText('Send GIF',{exact:true})).toBeVisible();
  await studio.getByRole('button',{name:'Send',exact:true}).click();
  await page.getByText('Add to GIFs',{exact:true}).click();
  await expect(page.getByText('Remove from GIFs',{exact:true})).toBeVisible();
  await page.reload();
  await page.getByRole('button',{name:'Open chat Saved Messages'}).click();
  await expect(page.getByText('Remove from GIFs',{exact:true})).toBeVisible();
  await trigger.hover();
  await picker.getByLabel('GIF',{exact:true}).click();
  await picker.getByLabel('Reuse GIF').click();
  await expect(studio.locator('img')).toBeVisible();
  await studio.getByRole('button',{name:'Send',exact:true}).click();
  await expect(page.locator('.media-image')).toHaveCount(2);
});

test('Touch symbols open by tap and allow category selection', async ({ browser }) => {
  const page = await browser.newPage({ viewport: { width: 360, height: 740 }, hasTouch: true, isMobile: true });
  await registerThroughUi(page,'emoji_mobile','Emoji Mobile','LoomDemoPassword!2');
  await confirmBackupAndCreate(page);
  await page.getByRole('button',{name:'Open chat Saved Messages'}).tap();
  const trigger = page.getByLabel('Open emoji picker');
  await trigger.tap();
  const picker = page.getByRole('dialog',{name:'Emoji picker'});
  await expect(picker).toBeVisible();
  await picker.getByLabel('Animals',{exact:true}).tap();
  await picker.getByLabel('Insert 🐱',{exact:true}).tap();
  await expect(page.getByLabel('Message text')).toHaveValue('🐱');
  await trigger.tap();
  await expect(picker).not.toBeVisible();
  await page.close();
});

test('Remembered account is sealed and map providers load only on request', async ({page})=>{
  const tiles:string[]=[];
  await page.route('**/tiles/**',route=>{
    tiles.push(new URL(route.request().url()).pathname);
    return route.fulfill({contentType:'image/gif',body:Buffer.from('R0lGODlhAQABAIAAAAAAAP///ywAAAAAAQABAAACAUwAOw==','base64')});
  });
  await page.context().grantPermissions(['geolocation']);
  await page.context().setGeolocation({latitude:35.72,longitude:51.41});
  await registerThroughUi(page,'map_reader','Map reader','LoomDemoPassword!2');
  await confirmBackupAndCreate(page);
  const sealed = await page.evaluate(async () => new Promise<boolean>((resolve,reject)=>{
    const req=indexedDB.open('loom-web-client-v1');
    req.onerror=()=>reject(req.error);
    req.onsuccess=()=>{
      const rows=req.result.transaction('vault').objectStore('vault').getAll();
      rows.onsuccess=()=>{
        const v=rows.result[0];
        resolve(v?.sealed instanceof ArrayBuffer && v.deviceKey?.extractable===false && !v.accessToken && !v.identityEntropy);
        req.result.close();
      };
    };
  }));
  expect(sealed).toBe(true);
  await page.reload();
  await page.getByRole('button',{name:'Open chat Saved Messages'}).click();
  await page.getByLabel('Attach file or location').click();
  await page.getByText('Share location',{exact:true}).click();
  await expect(page.getByLabel('Latitude')).toHaveValue('35.720000');
  expect(tiles).toHaveLength(0);
  await page.getByRole('button',{name:'Snapp Maps'}).click();
  await expect.poll(()=>tiles.some(path=>path.startsWith('/tiles/snapp/'))).toBe(true);
  await page.getByRole('button',{name:'Node / OSM'}).click();
  await expect.poll(()=>tiles.some(path=>path.startsWith('/tiles/14/'))).toBe(true);
  await page.getByRole('button',{name:'Send location'}).click();
  await expect(page.locator('.location-card')).toContainText('35.72000');
});

async function chooseAlbumPhotos(page: Page) {
  const files=await page.evaluate(()=>[ [80,140], [140,80], [100,100] ].map(([w,h],i)=>{
    const canvas=document.createElement('canvas');
    canvas.width=w; canvas.height=h;
    const ctx=canvas.getContext('2d')!;
    ctx.fillStyle=['#157ba8','#efbe54','#fb7058'][i];
    ctx.fillRect(0,0,w,h);
    return canvas.toDataURL().split(',')[1];
  }));
  await page.locator('.composer input[type=file]').setInputFiles(files.map((data,i)=>({
    name:'photo'+i+'.png',mimeType:'image/png',buffer:Buffer.from(data,'base64'),
  })));
}

test('Mobile album preserves independent edits, thumbnails and captions across cancellation',async ({page}, testInfo)=>{
  await page.setViewportSize({width:360,height:780});
  await registerThroughUi(page,'album_cancel_'+testInfo.repeatEachIndex,'Album Mobile','LoomDemoPassword!2');
  await confirmBackupAndCreate(page);
  await page.getByRole('button',{name:'Open chat Saved Messages'}).click();
  let requests=0;
  const blocked = Promise.withResolvers<void>();
  await page.route('**/api/v1/attachments',async route=>{
    requests++;
    if (requests !== 2) return route.continue();
    await blocked.promise;
    await route.abort();
  });
  await chooseAlbumPhotos(page);
  const tile = (index: number) => page.getByRole('button',{name:'Edit photo' + index + '.png',exact:true});
  const action = (name: string) => page.locator('.studio').getByRole('button',{name,exact:true});
  const caption = page.getByPlaceholder('Add a caption…');
  const shape = (index: number) => tile(index).locator('img').evaluate((el: HTMLImageElement) =>
    [el.naturalWidth, el.naturalHeight]);
  await tile(1).click();
  await caption.fill('تصویر دوم');
  await action('Crop').click();
  await action('Rotate').click();
  await expect.poll(() => shape(1)).toEqual([73,128]);
  await tile(2).click();
  await expect(action('Undo')).toBeDisabled();
  await expect(caption).toHaveValue('');
  await action('Crop').click();
  await action('16:9').click();
  await expect.poll(() => shape(2)).toEqual([100,56]);
  await action('Undo').click();
  await tile(1).click();
  await expect(caption).toHaveValue('تصویر دوم');
  await action('Undo').click();
  await expect.poll(() => shape(1)).toEqual([140,80]);
  await action('Redo').click();
  await tile(0).click();
  await expect(action('Undo')).toBeDisabled();
  await expect.poll(() => shape(1)).toEqual([73,128]);
  await page.getByRole('button',{name:'Send 3',exact:true}).click();
  try {
    await expect.poll(() => requests).toBe(2);
    await action('Cancel upload').click();
    await expect(page.locator('.studio [role=alert]')).toContainText('Sent 1 of 3. Upload cancelled.');
  } finally { blocked.resolve(); }
  await expect(caption).toHaveValue('تصویر دوم');
  await expect(action('Undo')).toBeEnabled();
  await tile(2).click();
  await action('Redo').click();
  await expect.poll(() => shape(2)).toEqual([100,56]);
  await page.getByRole('button',{name:'Send 2',exact:true}).click();
  const album=page.getByRole('group',{name:'Album of 3 items'});
  await expect(album.locator('img.media-image')).toHaveCount(3);
  expect(requests).toBe(4);
  await expect(page.locator('.message-row.own')).toHaveCount(3);
  await expect(page.locator('.message-row.own[data-message-id^="local:"]')).toHaveCount(0);
  await page.reload();
  await page.getByRole('button',{name:'Open chat Saved Messages'}).click();
  await expect(album.locator('img.media-image')).toHaveCount(3);
  await expect(album).toContainText('تصویر دوم');
  await expect.poll(() => album.locator('img.media-image').evaluateAll(nodes =>
    nodes.map(el => [(el as HTMLImageElement).naturalWidth, (el as HTMLImageElement).naturalHeight])))
    .toEqual([[80,140],[80,140],[100,56]]);
});

test('Mobile album keeps its identity after a partial upload and fits the chat after reload',async ({page}, testInfo)=>{
  await page.setViewportSize({width:360,height:780});
  await registerThroughUi(page,'album_mobile_'+testInfo.repeatEachIndex,'Album Mobile','LoomDemoPassword!2');
  await confirmBackupAndCreate(page);
  await page.getByRole('button',{name:'Open chat Saved Messages'}).click();
  let requests=0;
  await page.route('**/api/v1/attachments',route=>{
    requests++;
    return requests===2 ? route.fulfill({status:413,json:{error:'test_limit'}}) : route.continue();
  });
  await chooseAlbumPhotos(page);
  await page.getByRole('button',{name:'Send 3',exact:true}).click();
  await expect(page.locator('.studio [role=alert]')).toContainText('Sent 1 of 3');
  await page.getByRole('button',{name:'Send 2',exact:true}).click();
  const album=page.getByRole('group',{name:'Album of 3 items'});
  await expect(album.locator('.album-tile img.media-image')).toHaveCount(3);
  expect(requests).toBe(4);
  await expect(page.locator('.message-row.own')).toHaveCount(3);
  await expect(page.locator('.message-row.own[data-message-id^="local:"]')).toHaveCount(0);
  await page.reload();
  await page.getByRole('button',{name:'Open chat Saved Messages'}).click();
  await expect(album.locator('.album-tile img.media-image')).toHaveCount(3);
  // Image nodes mount during the mobile chat slide. Check the settled layout.
  await expect(async () => {
    const bounds = await album.boundingBox();
    expect(bounds).not.toBeNull();
    expect(bounds!.x).toBeGreaterThanOrEqual(0);
    expect(bounds!.x + bounds!.width).toBeLessThanOrEqual(360);
    expect(bounds!.height).toBeGreaterThan(100);
  }).toPass({ timeout: 3000 });
  await album.locator('img.media-image').nth(1).click();
  await expect(page.getByLabel('Next media')).toBeEnabled();
  await page.getByLabel('Next media').click();
  await expect(page.getByLabel('Next media')).toBeDisabled();
});

if (process.env.LOOM_TEST_MIC_WAV) test('Persian voice note uses the verified TinyASR pack locally', async ({page}) => {
  await page.setViewportSize({width: 360, height: 780});
  await registerThroughUi(page, 'persian_note', 'Persian note', 'LoomDemoPassword!2');
  await confirmBackupAndCreate(page);
  await page.getByRole('button', {name:'Open chat Saved Messages'}).click();
  await page.getByLabel('Record voice message').hover();
  await page.mouse.down();
  await expect(page.getByTestId('voice-record-bar')).toBeVisible();
  let frame = 0;
  async function capture() {
    if (process.env.LOOM_CAPTURE_SPEECH)
      await page.screenshot({path:join(SHOTS, 'speech-' + String(frame++).padStart(3, '0') + '.png')});
  }
  const start = Date.now();
  while (process.env.LOOM_CAPTURE_SPEECH && Date.now() - start < 5800) {
    await capture();
    await page.waitForTimeout(400);
  }
  await page.waitForTimeout(Math.max(0, 6200 - (Date.now() - start)));
  await page.mouse.up();
  const clip = page.locator('.voice-clip');
  const downloads: string[] = [];
  page.on('request', req => {
    if (req.url().includes('/web/speech/')) downloads.push(new URL(req.url()).pathname);
  });
  await clip.waitFor();
  await expect(clip.locator('.voice-bars i')).toHaveCount(32);
  await page.screenshot({path:join(SHOTS,'persian-closed.png')});
  await capture();
  await clip.getByRole('button', {name:'Transcribe', exact:true}).click();
  await capture();
  await clip.getByRole('button', {name:'فارسی'}).click();
  await capture();
  await expect(clip.locator('.asr-setup')).toHaveCount(0);
  expect(downloads.sort()).toEqual(['/web/speech/asr.wasm','/web/speech/en-fa.tzf.gz','/web/speech/silero_vad.onnx.gz']);
  await expect(clip.getByRole('status')).toHaveText(/[آ-ی]/, {timeout: 45000});
  expect(downloads).toHaveLength(3);
  const bars = clip.locator('.voice-bars i');
  await expect(bars).toHaveCount(32);
  expect(await bars.evaluateAll(nodes => nodes.every(node => node.getBoundingClientRect().width >= 1))).toBe(true);
  const meta = page.locator('.bubble:has(.voice-clip) .message-meta');
  const transcript = (await clip.getByRole('status').boundingBox())!;
  expect((await meta.boundingBox())!.y).toBeGreaterThanOrEqual(transcript.y + transcript.height - 1);
  const toggle = (await clip.locator('.asr-toggle').boundingBox())!;
  const menu = (await page.locator('.bubble:has(.voice-clip) .bubble-menu-trigger').boundingBox())!;
  expect(toggle.x + toggle.width).toBeLessThanOrEqual(menu.x);
  await capture();
  await page.screenshot({path:join(SHOTS,'persian-transcript.png')});
  await clip.getByRole('button', {name:'Hide transcript'}).click();
  await expect(clip.getByRole('status')).toBeEmpty();
  await clip.getByRole('button', {name:'Show transcript'}).click();
  await expect(clip.getByRole('status')).toHaveCSS('direction','rtl');
  expect(downloads).toHaveLength(3);
  await page.emulateMedia({ colorScheme: 'dark', reducedMotion: 'reduce' });
  await expect(page.locator('body')).toHaveClass(/theme-dark/);
  await page.screenshot({path:join(SHOTS,'persian-dark.png')});
  await page.evaluate(() => caches.delete('loom-speech-72d3693'));
  await page.reload();
  if (!await clip.isVisible()) await page.getByRole('button', {name:'Open chat Saved Messages'}).click();
  await clip.getByRole('button', {name:'Transcribe', exact:true}).click();
  await clip.getByRole('button', {name:'Repair speech pack'}).click();
  await expect(clip.getByRole('status')).toHaveText(/[آ-ی]/, {timeout: 45000});
  expect(downloads).toHaveLength(6);
});

test('Notification routing selects a ready account tab and cold links restore the chat', async ({ context, page }) => {
  await registerThroughUi(page, 'notify_one', 'Inbox One', 'LoomDemoPassword!2');
  const list = page.waitForResponse(r => r.url().endsWith('/api/v1/conversations') && r.ok());
  await confirmBackupAndCreate(page);
  const chat = (await (await list).json()).conversations.find((c: {kind:string}) => c.kind === 'self').id;
  await page.waitForFunction(() => !!navigator.serviceWorker.controller);
  const other = await context.newPage();
  await other.addInitScript(() => sessionStorage.setItem('loom.web.account', '1'));
  await registerThroughUi(other, 'notify_two', 'Inbox Two', 'LoomDemoPassword!2');
  await confirmBackupAndCreate(other);
  await other.waitForFunction(() => !!navigator.serviceWorker.controller);
  await other.bringToFront();

  // A synthetic click lacks OS activation. Stub the activation-gated
  // window methods. The worker, MessageChannels, tabs and Node are real.
  const worker = context.serviceWorkers().find(w => w.url().endsWith('/web/sw.js'))!;
  const notifications = await worker.evaluate(async () => {
    const sw = self as any;
    const show = sw.registration.showNotification;
    const shown: Array<{tag: string; body: string}> = [];
    try {
      sw.registration.showNotification = async (_: string, options: NotificationOptions) => {
        shown.push({tag: options.tag!, body: options.body!});
      };
      for (const slot of [0, 1, 4, '1']) {
        const tasks: Promise<unknown>[] = [];
        sw.dispatchEvent(Object.assign(new Event('push'), {
          data: { json: () => ({ slot, chat: 'opaque-id', text: 'private' }) },
          waitUntil: (task: Promise<unknown>) => tasks.push(task),
        }));
        await Promise.all(tasks);
      }
      return shown;
    } finally { sw.registration.showNotification = show; }
  });
  expect(notifications).toEqual([
    { tag: 'loom-inbox-0', body: 'New messages' },
    { tag: 'loom-inbox-1', body: 'New messages' },
  ]);
  const route = (slot: number, action = 'open', loseListener = false) => worker.evaluate(async ({ slot, chat, action, loseListener }) => {
    const sw = self as any;
    const proto = sw.WindowClient.prototype;
    const focus = proto.focus;
    const open = sw.clients.openWindow;
    let launched = '';
    try {
      proto.focus = async function () {
        // Simulate a tab losing its listener after the account probe.
        if (loseListener) this.postMessage = () => {};
        return this;
      };
      sw.clients.openWindow = async (url: string) => { launched = url; };
      const tasks: Promise<unknown>[] = [];
      sw.dispatchEvent(Object.assign(new Event('notificationclick'), {
        notification: { data: { slot, chat }, close() {} },
        action,
        waitUntil: (task: Promise<unknown>) => tasks.push(task),
      }));
      await Promise.all(tasks);
      return launched;
    } finally {
      proto.focus = focus;
      sw.clients.openWindow = open;
    }
  }, { slot, chat, action, loseListener });
  expect(await route(0, 'open', true)).toBe('/web/#' + new URLSearchParams({chat, slot: '0'}));
  await expect(page.getByLabel('Message text')).toHaveCount(0);
  expect(await route(0)).toBe('');
  await expect(page.getByLabel('Message text')).toBeVisible();
  await expect(other.getByLabel('Message text')).toHaveCount(0);
  // The pending bubble is optimistic. Closing this tab before the Node
  // accepts the note would turn the cold-link check into an outbox race.
  const accepted = page.waitForResponse(r => r.url().endsWith('/api/v1/messages')
    && r.request().method() === 'POST' && r.ok());
  await page.getByLabel('Message text').fill('Notification test note');
  await page.getByRole('button', { name: 'Send message' }).click();
  await accepted;
  await expect(page.locator('.bubble-text')).toHaveText('Notification test note');
  await expect(page.locator('.meta-tick[title="Sending"], .meta-tick[title="Queued on this device"]')).toHaveCount(0);
  await page.close();
  expect(await route(0, 'dismiss')).toBe('');
  const link = await route(0);
  expect(link).toBe('/web/#' + new URLSearchParams({chat, slot: '0'}));
  await other.close();
  const cold = await context.newPage();
  await cold.goto(link);
  await expect(cold.getByLabel('Message text')).toBeVisible();
  await expect(cold.locator('.bubble-text')).toHaveText('Notification test note');
  await expect.poll(() => cold.evaluate(() => location.hash)).toBe('');
});

test('Mobile layer controls target the touched sticker and keep handles out of the export', async ({ browser }, testInfo) => {
  const page = await browser.newPage({ viewport: {width: 360, height: 780}, hasTouch: true });
  await page.emulateMedia({colorScheme:'dark'});
  await registerThroughUi(page, 'layer_mob_' + testInfo.repeatEachIndex, 'Layer test', 'LoomDemoPassword!2');
  await confirmBackupAndCreate(page);
  await page.getByRole('button', {name:'Open chat Saved Messages'}).tap();
  const data = await page.evaluate(() => {
    const canvas = document.createElement('canvas');
    canvas.width = canvas.height = 600;
    const c = canvas.getContext('2d')!;
    c.fillStyle = '#354561';
    c.fillRect(0,0,600,600);
    return canvas.toDataURL().split(',')[1];
  });
  await page.locator('.composer input[type=file]').setInputFiles({
    name: 'test.png', mimeType: 'image/png', buffer: Buffer.from(data, 'base64'),
  });
  await page.getByRole('button', {name:'Layers',exact:true}).tap();
  await page.getByLabel('Sticker 🔥').tap();
  const boxes = page.locator('.studio-layer-box');
  await expect(boxes).toHaveCount(1);
  const cdp = await page.context().newCDPSession(page);
  async function drag(x: number, y: number, dx: number, dy: number) {
    await cdp.send('Input.dispatchTouchEvent', {type:'touchStart',touchPoints:[{x,y}]});
    for (let i=1;i<=5;i++) await cdp.send('Input.dispatchTouchEvent', {
      type:'touchMove', touchPoints:[{x:x+dx*i/5,y:y+dy*i/5}],
    });
    await cdp.send('Input.dispatchTouchEvent', {type:'touchEnd',touchPoints:[]});
  }
  const center = async (item: ReturnType<Page['locator']>) => {
    const r = (await item.boundingBox())!;
    return {x:r.x+r.width/2, y:r.y+r.height/2};
  };
  const initial = await center(boxes.first());
  await drag(initial.x,initial.y,-90,0);
  await expect.poll(async () => (await center(boxes.first())).x).toBeLessThan(initial.x-65);
  await page.getByLabel('Sticker 😎').click();
  await expect(boxes).toHaveCount(2);
  await boxes.first().tap();
  await expect(page.getByLabel('Layer text')).toHaveValue('🔥');
  const first = await center(boxes.first());
  const pinch = (distance: number) => [1,-1].map((sign,i) => ({
    id: i+1, x: first.x + sign * distance, y: first.y,
  }));
  await cdp.send('Input.dispatchTouchEvent', {type:'touchStart',touchPoints:pinch(18)});
  for (const distance of [21,24,27,30]) {
    await cdp.send('Input.dispatchTouchEvent', {type:'touchMove',touchPoints:pinch(distance)});
  }
  await cdp.send('Input.dispatchTouchEvent', {type:'touchEnd',touchPoints:[]});
  const size = page.getByRole('slider',{name:'Layer size'});
  await expect.poll(async () => Number(await size.inputValue())).toBeGreaterThan(140);
  if (process.env.LOOM_SCREENSHOT_DIR) {
    await page.screenshot({path:join(SHOTS, 'layers.jpg'),quality:92,animations:'disabled'});
  }
  await page.getByLabel('Undo', {exact:true}).click();
  await expect(size).toHaveValue('100');
  const handle = page.locator('.studio-layer-handle');
  const before = (await boxes.first().boundingBox())!.width;
  const corner = await center(handle);
  await drag(corner.x,corner.y,33,8);
  await expect.poll(async () => (await boxes.first().boundingBox())!.width).toBeGreaterThan(before+10);
  await page.getByLabel('Undo', {exact:true}).click();
  await expect.poll(async () => (await boxes.first().boundingBox())!.width).toBeCloseTo(before,0);
  await page.getByLabel('Delete selected layer').tap();
  await expect(boxes).toHaveCount(1);
  await expect(page.getByLabel('Layer text')).toHaveValue('😎');
  await page.getByRole('button',{name:'Duplicate',exact:true}).click();
  await page.getByLabel('Layer text').fill('سلام');
  await page.getByLabel('Text alignment').selectOption('right');
  await page.getByRole('button',{name:'Send to back',exact:true}).click();
  await expect(page.getByLabel('Layer', {exact:true}).locator('option').first()).toContainText('سلام');
  await page.getByLabel('Layer', {exact:true}).selectOption({index:1});
  await expect(page.getByLabel('Layer text')).toHaveValue('😎');
  await page.getByLabel('Delete selected layer').click();
  await expect(page.getByLabel('Text alignment')).toHaveValue('right');
  const pixels = await page.locator('.studio-frame canvas').evaluate((el: HTMLCanvasElement) => el.toDataURL());
  await page.locator('.studio .btn-primary').tap();
  const photo = page.locator('img.media-image').last();
  await expect(photo).toBeVisible();
  expect(await photo.evaluate(async (img: HTMLImageElement) => {
    await img.decode();
    const canvas = document.createElement('canvas');
    canvas.width = img.naturalWidth;
    canvas.height = img.naturalHeight;
    canvas.getContext('2d')!.drawImage(img,0,0);
    return canvas.toDataURL();
  }) === pixels).toBe(true);
  await page.close();
});

function silentWave(seconds: number) {
  const wave = Buffer.alloc(seconds * 8000 + 44, 128);
  wave.write('RIFF');
  wave.writeUInt32LE(wave.length - 8, 4);
  wave.write('WAVEfmt ', 8);
  wave.writeUInt32LE(16, 16);
  wave.writeUInt16LE(1, 20);
  wave.writeUInt16LE(1, 22);
  wave.writeUInt32LE(8000, 24);
  wave.writeUInt32LE(8000, 28);
  wave.writeUInt16LE(1, 32);
  wave.writeUInt16LE(8, 34);
  wave.write('data', 36);
  wave.writeUInt32LE(wave.length - 44, 40);
  return wave;
}

async function profileRows(page: Page) {
  return page.evaluate(() => new Promise<number>((resolve,reject) => {
    const req = indexedDB.open('loom-web-client-v1');
    req.onerror = () => reject(req.error);
    req.onsuccess = () => {
      const db = req.result;
      const tx = db.transaction(['vault','events','kv']);
      let total = 0;
      for (const name of ['vault','events','kv']) {
        const count = tx.objectStore(name).count();
        count.onsuccess = () => { total += count.result; };
      }
      tx.oncomplete = () => resolve(total);
      tx.onabort = () => reject(tx.error);
      db.close();
    };
  }));
}

test('Music queue changes, repeat, resume and account wipe', async ({page}, testInfo) => {
  await page.setViewportSize({width:360,height:780});
  await registerThroughUi(page,'music_mobile_'+testInfo.repeatEachIndex,'Music Mobile','LoomDemoPassword!2');
  await confirmBackupAndCreate(page);
  const saved = page.getByRole('button',{name:'Open chat Saved Messages'});
  await saved.click();
  const songs = ['Dawn','Noon','Dusk'];
  for (const [i,title] of songs.entries()) {
    await page.locator('.composer input[type=file]').setInputFiles({
      name:'Artist - '+title+'.wav', mimeType:'audio/wav', buffer:silentWave(22+i),
    });
    const accepted = page.waitForResponse(r => r.url().endsWith('/api/v1/messages')
      && r.request().method()==='POST' && r.ok());
    await page.locator('.studio').getByRole('button',{name:'Send',exact:true}).click();
    await accepted;
    await expect(page.locator('.Audio')).toHaveCount(i+1);
  }
  const first = page.locator('.Audio').filter({hasText:'Dawn'});
  const title = page.locator('.track-title');
  await first.getByLabel('Play music').click();
  await expect(title).toContainText('0:22');
  await first.getByLabel('Pause').click();
  const seek = page.getByLabel('Seek audio');
  await seek.fill('9');
  await expect(title).toContainText('0:09');
  await page.reload();
  await saved.click();
  await first.getByLabel('Play music').click();
  await expect.poll(async () => Number(await seek.inputValue())).toBeGreaterThanOrEqual(9);
  await page.getByLabel('Queue',{exact:true}).click();
  const rows = page.locator('.playlist-entry .menu-item-label');
  await expect(rows).toHaveText(songs);
  await page.getByLabel('Play next: Dusk').click();
  await expect(rows).toHaveText(['Dawn','Dusk','Noon']);
  await page.getByLabel('Next track').click();
  await expect(title).toContainText('Dusk');
  await expect(title).toContainText('0:24');
  await page.getByTitle('Shuffle',{exact:true}).click();
  await expect(rows.first()).toHaveText('Dusk');
  await page.getByLabel('Remove from queue: Noon').click();
  await expect(rows).toHaveText(['Dusk','Dawn']);
  await page.getByTitle('Repeat playlist',{exact:true}).click();
  await page.getByTitle('Repeat song',{exact:true}).click();
  await expect(page.getByTitle('Repeat playlist',{exact:true})).toHaveAttribute('aria-pressed','false');
  await page.getByLabel('Toggle playback').click();
  await seek.fill('23.6');
  await expect(seek).toHaveValue('23.6');
  await page.getByLabel('Toggle playback').click();
  await expect.poll(async () => Number(await seek.inputValue())).toBeLessThan(3);
  await expect(title).toContainText('Dusk');
  await expect.poll(async () => Number(await seek.inputValue())).toBeGreaterThan(0.5);
  await page.getByTitle('Repeat playlist',{exact:true}).click();
  await page.getByLabel('Next track').click();
  await expect(title).toContainText('Dawn');
  await expect.poll(async () => Number(await seek.inputValue())).toBeGreaterThanOrEqual(9);
  await page.getByLabel('Toggle playback').click();
  await seek.fill('21.6');
  await expect(seek).toHaveValue('21.6');
  await page.getByLabel('Toggle playback').click();
  await expect(title).toContainText('Dusk');
  await page.getByLabel('Close player').click();
  await expect(page.locator('.Audio')).toHaveCount(3);
  const historyCount = () => page.evaluate(() => Object.keys(localStorage).filter(k=>k.startsWith('loom.music.')).length);
  expect(await historyCount()).toBe(1);
  await page.getByLabel('Back to chats').click();
  await page.getByLabel('Main menu').click();
  await page.getByText('Log out',{exact:true}).click();
  await page.getByText('Log out & wipe keys',{exact:true}).click();
  await expect(page.getByRole('heading',{name:'Sign in to Loom'})).toBeVisible();
  expect(await historyCount()).toBe(0);
  expect(await profileRows(page)).toBe(0);
});

test('Music queue resumes within a temporary session without persistent bookmarks', async ({page}) => {
  await registerThroughUi(page,'music_temp','Session test','LoomDemoPassword!2',false);
  await confirmBackupAndCreate(page);
  await page.getByRole('button',{name:'Open chat Saved Messages'}).click();
  await page.locator('.composer input[type=file]').setInputFiles({
    name:'Private.wav',mimeType:'audio/wav',buffer:silentWave(22),
  });
  await page.locator('.studio').getByRole('button',{name:'Send',exact:true}).click();
  const play = page.getByLabel('Play music');
  await play.click();
  await expect(page.locator('.track-title')).toContainText('0:22');
  await page.getByLabel('Toggle playback').click();
  await page.getByLabel('Seek audio').fill('8');
  await expect(page.locator('.track-title')).toContainText('0:08');
  await page.getByLabel('Close player').click();
  await play.click();
  await expect.poll(async () => Number(await page.getByLabel('Seek audio').inputValue())).toBeGreaterThanOrEqual(8);
  await page.getByLabel('Close player').click();
  expect(await page.evaluate(() => Object.keys(localStorage).some(k => k.startsWith('loom.music.')))).toBe(false);
  expect(await profileRows(page)).toBe(0);
  await page.reload();
  await expect(page.getByRole('heading',{name:'Sign in to Loom'})).toBeVisible();
});

test('Legacy cache migration respects a concurrent contact wipe', async ({page}) => {
  await registerThroughUi(page,'cache_reader','Cache reader','LoomDemoPassword!2');
  await confirmBackupAndCreate(page);
  const ready = page.getByRole('button',{name:'Open chat Saved Messages'});
  await expect(ready).toBeVisible();
  const inspect = (seed: boolean) => page.evaluate(async (seed) => new Promise<{
    contacts: boolean; sealedPins: boolean;
  }>((resolve,reject) => {
    const req = indexedDB.open('loom-web-client-v1');
    req.onerror = () => reject(req.error);
    req.onsuccess = () => {
      const db = req.result;
      const tx = db.transaction(['vault','kv'], seed ? 'readwrite' : 'readonly');
      const accounts = tx.objectStore('vault').getAllKeys();
      const kv = tx.objectStore('kv');
      let contacts = false, sealedPins = false;
      accounts.onsuccess = () => {
        const id = accounts.result[0];
        if (seed) {
          kv.put({key:'contacts:'+id,value:[{address:'legacy',displayName:'Old'}]});
          kv.put({key:'pins:'+id,value:{}});
        }
        const rows = kv.getAll();
        rows.onsuccess = () => {
          contacts = rows.result.some(row => row.key === 'contacts:'+id);
          const pins = rows.result.find(row => row.key === 'pins:'+id)?.value;
          sealedPins = pins?.format === 'loom-local-v1' && pins.body instanceof ArrayBuffer;
        };
      };
      tx.oncomplete = () => resolve({contacts,sealedPins});
      tx.onabort = () => reject(tx.error);
      db.close();
    };
  }),seed);
  expect(await inspect(true)).toEqual({contacts:true,sealedPins:false});
  // Queue a second real transaction after the old row is read, before sealing.
  await page.addInitScript(() => {
    const get = IDBObjectStore.prototype.get;
    IDBObjectStore.prototype.get = function(key) {
      const request = get.call(this,key);
      if (this.name === 'kv' && String(key).startsWith('contacts:') && this.transaction.mode === 'readonly') {
        IDBObjectStore.prototype.get = get;
        const db = this.transaction.db;
        request.addEventListener('success',() => {
          db.transaction('kv','readwrite').objectStore('kv').delete(key);
        });
      }
      return request;
    };
  });
  await page.reload();
  await expect(ready).toBeVisible();
  expect(await inspect(false)).toEqual({contacts:false,sealedPins:true});
});

test('Legacy cache and vault survive an aborted logout transaction', async ({page}) => {
  await registerThroughUi(page,'abort_wipe','Wipe test','LoomDemoPassword!2');
  await confirmBackupAndCreate(page);
  const ready = page.getByRole('button',{name:'Open chat Saved Messages'});
  await expect(ready).toBeVisible();
  await page.evaluate(() => {
    const remove = IDBObjectStore.prototype.delete;
    IDBObjectStore.prototype.delete = function(key) {
      const request = remove.call(this,key);
      if (this.name === 'events' && this.transaction.objectStoreNames.contains('vault')) {
        const tx = this.transaction;
        request.addEventListener('success',() => tx.abort());
      }
      return request;
    };
  });
  await page.getByLabel('Main menu').click();
  await page.getByText('Log out',{exact:true}).click();
  await page.getByText('Log out & wipe keys',{exact:true}).click();
  await expect(page.getByText(/Local wipe could not be confirmed/)).toBeVisible();
  await page.reload();
  await expect(ready).toBeVisible();
});

if (process.env.LOOM_TEST_SFU_SECRET) for (const run of [1, 2]) test(`MLS group media through the Node gateway and removal ${run}`, async ({ browser }) => {
  const { a, b } = await createMlsPair(browser, '_call' + run);
  try {
    for (const page of [a, b]) await page.evaluate((delayMic) => {
      const connections = new Set<RTCPeerConnection>();
      const original = RTCPeerConnection.prototype.setLocalDescription;
      RTCPeerConnection.prototype.setLocalDescription = function (...args) {
        connections.add(this);
        return original.apply(this, args);
      };
      (window as any).sampleRoomStats = async () => Promise.all(
        [...connections].filter(pc => pc.connectionState !== 'closed').map(async pc => {
          const streams: object[] = [];
          (await pc.getStats()).forEach(stat => {
            if (stat.type !== 'inbound-rtp' && stat.type !== 'outbound-rtp') return;
            const { type, kind, packetsSent, packetsReceived, framesEncoded, framesDecoded, keyFramesDecoded } = stat;
            streams.push({ type, kind, packetsSent, packetsReceived, framesEncoded, framesDecoded, keyFramesDecoded });
          });
          return { state: pc.connectionState, ice: pc.iceConnectionState, gathering: pc.iceGatheringState, streams };
        }),
      );
      if (delayMic) {
        const devices = navigator.mediaDevices;
        const acquire = devices.getUserMedia.bind(devices);
        const permission = new Promise<void>(resolve => { (window as any).grantMic = resolve; });
        devices.getUserMedia = async constraints => {
          if (constraints?.audio) await permission;
          return acquire(constraints);
        };
      }
    }, run === 2);
    await a.locator('.room-strip button').click();
    await a.getByRole('button', { name: 'Start video chat' }).click();
    await expect(a.locator('.group-room')).toContainText('Media E2EE enabled');
    await b.evaluate(() => window.dispatchEvent(new Event('loom-room-refresh')));
    await b.locator('.room-strip button').click();
    await b.getByRole('button', { name: 'Join video chat' }).click();
    await expect(b.locator('.group-room')).toContainText('Media E2EE enabled');
    const code = (page: Page) => page.locator('.group-room small[title^="Compare"]');
    await expect(code(a)).toHaveText(/Compare · [0-9]{4}/);
    await expect(code(b)).toHaveText(await code(a).innerText());
    for (const page of [a, b]) {
      const room = page.locator('.group-room');
      await room.locator('button[title="Unmute"]').click({timeout: 20000});
      if (run === 2) {
        await expect(room.locator('button[title="Camera"]')).toBeDisabled();
        await page.evaluate(() => (window as any).grantMic());
      }
      await room.locator('button[title="Camera"]').click({timeout: 20000});
      await expect(room.locator('video[data-source=self]')).toBeVisible();
    }
    await Promise.all([a, b].map(async page => {
      const remote = page.locator('.room-video video[data-source=camera]');
      await expect(remote).toBeInViewport();
      await remote.evaluate(el => el.setAttribute('data-initial-camera', 'true'));
      const sample = () => remote.evaluate((v: HTMLVideoElement) => {
        const track = (v.srcObject as MediaStream | null)?.getVideoTracks()[0];
        return {
          initial: v.hasAttribute('data-initial-camera'),
          frames: v.getVideoPlaybackQuality().totalVideoFrames,
          time: v.currentTime,
          width: v.videoWidth,
          paused: v.paused,
          hidden: document.hidden,
          state: v.readyState,
          muted: track?.muted,
          live: track?.readyState,
        };
      });
      const first = await sample();
      const startup: Array<Awaited<ReturnType<typeof sample>>> = [];
      try {
        await expect.poll(async () => {
          const state = await sample();
          startup.push(state);
          return state;
        }, { message: 'Remote camera on ' + (page === a ? 'owner' : 'guest') })
          .toMatchObject({ live: 'live', muted: false, paused: false, width: expect.any(Number) });
      } catch (error) {
        // Only playback counters and flags. No SDP, participant or track identifiers.
        console.error('Remote camera startup', JSON.stringify(startup));
        console.error('RTP counters', JSON.stringify(await page.evaluate(() => (window as any).sampleRoomStats())));
        throw error;
      }
      await expect.poll(async () => {
        const now = await sample();
        return { ...now, advancing: now.width > 0 && now.time > first.time && now.frames > first.frames + 5 };
      }).toMatchObject({ advancing: true, paused: false, live: 'live', muted: false });
      const audio = page.locator('.room-video audio');
      await expect(audio).toHaveCount(1);
      const peak = await audio.evaluate(async (el: HTMLAudioElement) => {
        const ctx = new AudioContext();
        try {
          const meter = ctx.createAnalyser();
          ctx.createMediaStreamSource(el.srcObject as MediaStream).connect(meter);
          await ctx.resume();
          const buffer = new Float32Array(meter.fftSize);
          for (let i = 0; i < 80; i++) {
            await new Promise(resolve => setTimeout(resolve, 50));
            meter.getFloatTimeDomainData(buffer);
            if (Math.max(...buffer) > 0.001) return true;
          }
          return false;
        } finally { await ctx.close(); }
      });
      expect(peak).toBe(true);
    }));
    if (run === 2) {
      // Inject only the browser's stuck mute flag on the guest's first
      // receiver. Leave subscription, authorization and decoding on the SFU.
      const camera = b.locator('.room-video video[data-source=camera]');
      await camera.evaluate((el: HTMLVideoElement) => {
        const track = (el.srcObject as MediaStream).getVideoTracks()[0];
        el.dataset.stalled = 'true';
        const native = Object.getOwnPropertyDescriptor(MediaStreamTrack.prototype, 'muted')!.get!;
        Object.defineProperty(track, 'muted', {
          configurable: true,
          get() {
            if (el.isConnected) return true;
            Reflect.deleteProperty(track, 'muted');
            return native.call(track);
          },
        });
      });
      await expect(b.locator('video[data-stalled=true]')).toHaveCount(0, { timeout: 15000 });
      await expect(camera).toBeInViewport();
      await expect.poll(() => camera.evaluate((el: HTMLVideoElement) => {
        const track = (el.srcObject as MediaStream | null)?.getVideoTracks()[0];
        return track?.readyState === 'live' && !track.muted && el.videoWidth > 0 &&
          !el.paused && el.getVideoPlaybackQuality().totalVideoFrames > 5;
      })).toBe(true);
      await expect(b.locator('.room-video audio')).toHaveCount(1);
    }
    // Synthetic display input only. Publication, frame crypto, SFU and decoding
    // all use the same path as an interactive browser share.
    await b.evaluate(() => {
      let count = 0;
      navigator.mediaDevices.getDisplayMedia = async () => {
        if (++count === 2) await new Promise<void>(resolve => {
          Object.assign(window, { finishPicker: resolve });
        });
        const canvas = document.createElement('canvas');
        canvas.width = 480;
        canvas.height = 270;
        const ctx = canvas.getContext('2d')!;
        const stream = canvas.captureStream(12);
        Object.assign(window, { displayInput: stream });
        let frame = 0;
        const timer = setInterval(() => {
          if (!stream.active) return clearInterval(timer);
          ctx.fillStyle = '#ff00ff';
          ctx.fillRect(0, 0, canvas.width, canvas.height);
          ctx.fillStyle = '#000';
          ctx.fillRect((frame++ * 10) % 440, 0, 40, 40);
        }, 80);
        return stream;
      };
    });
    const display = a.locator('.room-video video[data-source=screen_share]');
    const start = b.getByRole('button', { name: 'Share screen', exact: true });
    const ended = () => b.evaluate(() => !(window as any).displayInput.active);
    await start.click();
    await expect(display).toBeInViewport();
    await expect.poll(() => display.evaluate((v: HTMLVideoElement) => {
      if (!v.videoWidth || v.getVideoPlaybackQuality().totalVideoFrames < 5) return false;
      const ctx = document.createElement('canvas').getContext('2d')!;
      ctx.drawImage(v, 0, 0, 1, 1);
      const [r, g, blue] = ctx.getImageData(0, 0, 1, 1).data;
      return r > 180 && g < 75 && blue > 180;
    }), { timeout: 20000 }).toBe(true);
    await expect(a.locator('.room-video video[data-source=camera]')).toHaveCount(1);
    if (run === 1) {
      await display.click();
      await expect(a.locator('video:fullscreen')).toHaveCount(1);
      await display.press('Enter');
      await expect(a.locator('video:fullscreen')).toHaveCount(0);
      await b.getByRole('button', { name: 'Stop sharing', exact: true }).click();
      await expect.poll(ended).toBe(true);
      await expect(display).toHaveCount(0);
      await start.click();
      await expect(start).toBeDisabled();
      await b.waitForFunction(() => !!(window as any).finishPicker);
    } else {
      // A pending camera prompt must not revive capture after removal.
      const guest = b.locator('.group-room');
      await guest.locator('button[title="Stop video"]').click();
      await expect(guest.locator('video[data-source=self]')).toHaveCount(0);
      await expect(a.locator('video[data-source=camera]')).toHaveCount(0);
      await expect(display).toBeInViewport();
      await b.evaluate(() => {
        const devices = navigator.mediaDevices;
        const acquire = devices.getUserMedia.bind(devices);
        devices.getUserMedia = async constraints => {
          if (!constraints?.video) return acquire(constraints);
          await new Promise<void>(resolve => { (window as any).finishCamera = resolve; });
          const stream = await acquire(constraints);
          (window as any).lateCamera = stream;
          return stream;
        };
      });
      await guest.locator('button[title="Camera"]').click();
      await b.waitForFunction(() => !!(window as any).finishCamera);
    }
    a.once('dialog', d => d.accept());
    const removed = a.waitForResponse(r => r.url().endsWith('/call/control') && r.ok());
    await a.locator('.speaker-row select').selectOption('remove');
    await removed;
    await expect(b.locator('.group-room')).toHaveCount(0);
    if (run === 1) await b.evaluate(() => {
      (window as any).displayInput = null;
      (window as any).finishPicker();
    });
    if (run === 2) {
      await b.evaluate(() => (window as any).finishCamera());
      await expect.poll(() => b.evaluate(() => (window as any).lateCamera?.active)).toBe(false);
    }
    await expect.poll(() => b.evaluate(() => (window as any).displayInput?.active)).toBe(false);
    await expect(display).toHaveCount(0);
    await expect(a.locator('.room-video audio, .room-video video[data-source=camera]')).toHaveCount(0);
    await expect(a.locator('.group-room')).toHaveCount(0);
    await expect(a.locator('.room-video')).toHaveCount(0);
  } finally {
    await Promise.all([a.close(), b.close()]);
  }
});

test('Round video touch release sends once, cancel discards, and the ring seeks', async ({browser}, testInfo) => {
  const page = await browser.newPage({viewport:{width:360,height:780},hasTouch:true});
  await registerThroughUi(page,'round_touch_'+testInfo.repeatEachIndex,'Round test','LoomDemoPassword!2');
  await confirmBackupAndCreate(page);
  await page.getByRole('button',{name:'Open chat Saved Messages'}).tap();
  await page.getByLabel('Record voice message').tap();
  const cdp = await page.context().newCDPSession(page);
  const touch = (type:'touchStart'|'touchMove'|'touchEnd',x=0,y=0) =>
    cdp.send('Input.dispatchTouchEvent',{type,touchPoints:type==='touchEnd'?[]:[{x,y}]});
  const button = page.getByLabel('Record video message');
  await expect(button).toBeVisible();
  for (const cancel of [true,false]) {
    const rect = (await button.boundingBox())!;
    const x = rect.x + rect.width/2, y = rect.y + rect.height/2;
    await touch('touchStart',x,y);
    await expect(page.getByTestId('voice-record-bar')).toBeVisible();
    await page.waitForTimeout(cancel ? 650 : 2400);
    if (cancel) await touch('touchMove',x-100,y);
    await touch('touchEnd');
    await expect(button).toBeVisible();
    await expect(page.locator('.record-review')).toHaveCount(0);
  }
  const load = page.getByRole('button',{name:/Load video/});
  await expect(load).toHaveCount(1);
  await load.tap();
  const ring = page.getByRole('slider',{name:'Seek video message'});
  await expect(ring).toBeVisible();
  const video = page.locator('.RoundVideo video');
  await expect(video).not.toHaveAttribute('controls','');
  await expect.poll(() => video.evaluate((v: HTMLVideoElement) => v.videoWidth)).toBeGreaterThan(0);
  await page.getByLabel('Pause video message').tap();
  const box = (await ring.boundingBox())!;
  await touch('touchStart',box.x+box.width*.975,box.y+box.height*.5);
  await touch('touchMove',box.x+box.width*.5,box.y+box.height*.975);
  await touch('touchEnd');
  const ratio = async () => Number(await ring.getAttribute('aria-valuenow')) / Number(await ring.getAttribute('aria-valuemax'));
  await expect.poll(ratio).toBeCloseTo(.5,1);
  const position = () => video.evaluate((v: HTMLVideoElement) => v.currentTime);
  await expect.poll(position).toBeGreaterThan(.8);
  await ring.press('Home');
  await expect.poll(ratio).toBe(0);
  await expect.poll(position).toBeLessThan(.05);
  await page.getByLabel('Play video message').tap();
  await expect.poll(() => video.evaluate((v: HTMLVideoElement) => v.currentTime)).toBeGreaterThan(.1);
  await page.close();
});

test('Mobile recording review retains a voice clip after a rejected upload', async ({page}) => {
  await page.setViewportSize({width:360,height:780});
  await registerThroughUi(page,'retry_clip','Retry clip','LoomDemoPassword!2');
  await confirmBackupAndCreate(page);
  await page.getByRole('button',{name:'Open chat Saved Messages'}).click();
  let attempts = 0;
  await page.route('**/api/v1/attachments', route => {
    attempts++;
    if (attempts === 1) return route.fulfill({status:503,json:{error:'temporary'}});
    return route.continue();
  });
  await page.getByLabel('Record voice message').hover();
  await page.mouse.down();
  await expect(page.getByTestId('voice-record-bar')).toBeVisible();
  await page.waitForTimeout(1000);
  await page.mouse.up();
  const review = page.getByLabel('Voice message preview');
  await expect(review).toBeVisible();
  expect(attempts).toBe(1);
  await expect(page.locator('.voice-clip')).toHaveCount(0);
  await review.getByLabel('Send',{exact:true}).click();
  await expect(review).toHaveCount(0);
  await expect(page.getByLabel('Play voice message')).toHaveCount(1);
  expect(attempts).toBe(2);
});

// Distinct fixtures let the gallery test detect reordered or duplicated photos.
async function landscape(page: Page, dusk: boolean, size = 224) {
  return page.evaluate(({dusk, size}) => {
    const canvas = document.createElement('canvas');
    canvas.width = size;
    canvas.height = size === 224 ? 144 : size;
    const c = canvas.getContext('2d')!;
    c.scale(size/224,canvas.height/144);
    const sky = c.createLinearGradient(0,0,0,100);
    sky.addColorStop(0,dusk ? '#30356f' : '#007a99');
    sky.addColorStop(1,dusk ? '#ff9364' : '#fee8a9');
    c.fillStyle = sky;
    c.fillRect(0,0,224,144);
    c.fillStyle = '#fff3bc';
    c.beginPath();
    c.arc(dusk ? 68 : 148,55,21,0,2*Math.PI);
    c.fill();
    const colors = dusk ? ['#a95873','#683968','#30214b'] : ['#429a9e','#12657b','#102f4c'];
    colors.forEach((color, i) => {
      c.fillStyle = color;
      c.beginPath();
      c.moveTo(0,144);
      for (let x=0;x<=224;x++) {
        const offset = (dusk ? -x : x) + i*60;
        c.lineTo(x, 81 + i*20 + 15*Math.sin(offset/24) + 4*Math.sin(offset/7));
      }
      c.lineTo(224,144);
      c.fill();
    });
    return canvas.toDataURL().split(',')[1];
  }, {dusk, size});
}

test('Mixed gallery loads encrypted WebM on demand and returns to a zoomable photo',async ({browser})=>{
  const page = await browser.newPage({viewport:{width:360,height:780},hasTouch:true});
  await registerThroughUi(page,'mixed_gallery','Gallery test','LoomDemoPassword!2');
  await confirmBackupAndCreate(page);
  await page.getByRole('button',{name:'Open chat Saved Messages'}).tap();
  const files = await page.evaluate(async () => {
    const canvas = document.createElement('canvas');
    canvas.width = 224;
    canvas.height = 144;
    const ctx = canvas.getContext('2d')!;
    ctx.fillStyle = '#224d75';
    ctx.fillRect(0,0,224,144);
    const stream = canvas.captureStream(12);
    const recorder = new MediaRecorder(stream,{mimeType:'video/webm;codecs=vp8'});
    const chunks: Blob[] = [];
    recorder.ondataavailable = event => chunks.push(event.data);
    const stopped = new Promise<void>(resolve => { recorder.onstop = () => resolve(); });
    recorder.start();
    for (let i=0;i<16;i++) {
      ctx.fillStyle = '#efbc41';
      ctx.fillRect(i*10,20,10,50);
      await new Promise(resolve => setTimeout(resolve,90));
    }
    recorder.stop();
    await stopped;
    stream.getTracks().forEach(track=>track.stop());
    return {video:Array.from(new Uint8Array(await new Blob(chunks).arrayBuffer()))};
  });
  const origin = Buffer.from(files.video);
  const start = await landscape(page,false);
  const end = await landscape(page,true);
  await page.locator('.composer input[type=file]').setInputFiles([
    {name:'start.png',mimeType:'image/png',buffer:Buffer.from(start,'base64')},
    {name:'middle.webm',mimeType:'video/webm',buffer:origin},
    {name:'end.png',mimeType:'image/png',buffer:Buffer.from(end,'base64')},
  ]);
  if (process.env.LOOM_SCREENSHOT_DIR) {
    await page.screenshot({path:join(SHOTS, 'album-preview.jpg'),quality:92,animations:'disabled'});
  }
  await page.getByRole('button',{name:'Send 3',exact:true}).click();
  const album = page.getByRole('group',{name:'Album of 3 items'});
  await expect(album.locator('.album-tile img.media-image')).toHaveCount(2);
  await expect(page.locator('.message-row.own[data-message-id^="local:"]')).toHaveCount(0);
  await page.reload();
  await page.getByRole('button',{name:'Open chat Saved Messages'}).tap();
  const photos = album.locator('.album-tile img.media-image');
  await expect(photos).toHaveCount(2);
  const skyColors = await photos.evaluateAll(async images => Promise.all(images.map(async image => {
    const img = image as HTMLImageElement;
    await img.decode();
    const c = document.createElement('canvas').getContext('2d')!;
    c.drawImage(img,0,0);
    const [red,green] = c.getImageData(5,5,1,1).data;
    return green - red;
  })));
  expect(skyColors[0]).toBeGreaterThan(70);
  expect(skyColors[1]).toBeLessThan(30);
  if (process.env.LOOM_SCREENSHOT_DIR) {
    await page.screenshot({path:join(SHOTS, 'album-sent.jpg'),quality:92,animations:'disabled'});
  }
  let downloads = 0;
  await page.route('**/api/v1/attachments/*',route=>{
    downloads++;
    return downloads === 1 ? route.fulfill({status:503,json:{error:'temporary'}}) : route.continue();
  });
  await photos.first().tap();
  await expect(page.locator('.viewer-slide img')).toBeVisible();
  expect(downloads).toBe(0);
  await page.getByLabel('Next media').tap();
  await page.getByRole('button',{name:'Retry',exact:true}).tap();
  const video = page.getByLabel('Gallery video');
  await expect.poll(()=>video.evaluate((v:HTMLVideoElement)=>v.videoWidth)).toBe(224);
  expect(downloads).toBe(2);
  if (process.env.LOOM_SCREENSHOT_DIR) {
    await page.screenshot({path:join(SHOTS, 'album-video.jpg'),quality:92,animations:'disabled'});
  }
  const saved = page.waitForEvent('download');
  await page.getByRole('button',{name:'Download original'}).tap();
  const download = await saved;
  expect(download.suggestedFilename()).toMatch(/\.webm$/);
  expect(readFileSync(await download.path()).equals(origin)).toBe(true);
  await download.delete();
  expect(downloads).toBe(2);
  await video.focus();
  await page.keyboard.press('ArrowRight');
  await expect(video).toBeVisible();
  const previous = await video.elementHandle();
  const bounds = (await video.boundingBox())!;
  const cdp = await page.context().newCDPSession(page);
  const x = bounds.x + bounds.width*.75, y = bounds.y + bounds.height*.45;
  await cdp.send('Input.dispatchTouchEvent',{type:'touchStart',touchPoints:[{x,y}]});
  await cdp.send('Input.dispatchTouchEvent',{type:'touchMove',touchPoints:[{x:x-120,y}]});
  await cdp.send('Input.dispatchTouchEvent',{type:'touchEnd',touchPoints:[]});
  await expect(page.getByLabel('Next media')).toBeDisabled();
  expect(await previous!.evaluate((v:HTMLVideoElement)=>v.paused)).toBe(true);
  await page.getByLabel('Toggle photo zoom').tap();
  await expect(page.getByLabel('Toggle photo zoom')).toHaveText('3.0×');
  await page.getByLabel('Toggle photo zoom').tap();
  await expect(page.getByLabel('Toggle photo zoom')).toHaveText('1.0×');
  await page.getByLabel('Close dialog').tap();
  await album.getByLabel('Open video').tap();
  await expect(video).toBeVisible();
  expect(downloads).toBe(2);
  await page.getByLabel('Previous media').tap();
  await expect(page.getByLabel('Previous media')).toBeDisabled();
  const originalPhoto = page.waitForEvent('download');
  await page.getByRole('button',{name:'Download original'}).tap();
  const photoDownload = await originalPhoto;
  expect(photoDownload.suggestedFilename()).toMatch(/\.png$/);
  expect(readFileSync(await photoDownload.path()).equals(Buffer.from(start,'base64'))).toBe(true);
  await photoDownload.delete();
  expect(downloads).toBe(2);
  await page.close();
});

function waveWithCover(png: Buffer) {
  function frame(name: string, data: Buffer) {
    const header = Buffer.alloc(10);
    header.write(name);
    header.writeUInt32BE(data.length, 4);
    return Buffer.concat([header, data]);
  }
  const frames = Buffer.concat([
    frame('TIT2', Buffer.from('\0Morning')),
    frame('TALB', Buffer.from('\0Daylight')),
    frame('TPE1', Buffer.from('\0Fixture')),
    frame('APIC', Buffer.concat([Buffer.from('\0image/png\0\x03\0'), png])),
  ]);
  const header = Buffer.alloc(18);
  header.write('id3 ');
  header.writeUInt32LE(frames.length + 10, 4);
  header.write('ID3\x03', 8);
  for (let i = 0; i < 4; i++) header[17 - i] = (frames.length >>> (i * 7)) & 127;
  const wave = Buffer.concat([silentWave(40), header, frames, Buffer.alloc(frames.length % 2)]);
  wave.writeUInt32LE(wave.length - 8, 4);
  return wave;
}

test('Music queue retains embedded album art until dismissal without leaking to the next track', async ({page}, testInfo) => {
  await page.setViewportSize({width:360,height:780});
  await registerThroughUi(page,'art_mobile_'+testInfo.repeatEachIndex,'Art Mobile','LoomDemoPassword!2');
  await confirmBackupAndCreate(page);
  await page.getByRole('button',{name:'Open chat Saved Messages'}).click();
  const png = await landscape(page,true,800);
  const files = [waveWithCover(Buffer.from(png,'base64')), silentWave(40)];
  for (const [i,buffer] of files.entries()) {
    await page.locator('.composer input[type=file]').setInputFiles({
      name:'Unknown - Track'+i+'.wav', mimeType:'audio/wav', buffer,
    });
    const sent = page.waitForResponse(r => r.url().endsWith('/api/v1/messages')
      && r.request().method()==='POST' && r.ok());
    await page.locator('.studio').getByRole('button',{name:'Send',exact:true}).click();
    await sent;
  }
  await page.reload();
  await page.getByRole('button',{name:'Open chat Saved Messages'}).click();
  await page.getByLabel('Play music').first().click();
  const strip = page.locator('.player-strip');
  await expect(strip).toContainText('Morning');
  const cover = strip.locator('img');
  await expect(cover).toBeInViewport();
  await expect.poll(() => cover.evaluate((img: HTMLImageElement) => img.naturalWidth)).toBe(512);
  const url = await cover.getAttribute('src');
  expect(url).toMatch(/^blob:/);
  await expect.poll(() => page.evaluate(() => {
    const meta = navigator.mediaSession.metadata;
    return [meta?.title,meta?.artist,meta?.album,meta?.artwork[0]?.src];
  })).toEqual(['Morning','Fixture','Daylight',url]);
  await page.getByLabel('Next track').click();
  await expect(strip).toContainText('Track1');
  await expect(cover).toHaveCount(0);
  await expect.poll(() => page.evaluate(() => navigator.mediaSession.metadata?.artwork.length)).toBe(0);
  await page.getByLabel('Queue',{exact:true}).click();
  const row = page.locator('.playlist-entry').filter({hasText:'Morning'});
  await expect(row.locator('img')).toHaveAttribute('src',url!);
  if (process.env.LOOM_SCREENSHOT_DIR) {
    await page.screenshot({path:join(SHOTS, 'music-list.jpg'),quality:92,animations:'disabled'});
  }
  await row.locator('.menu-item').click();
  await expect(cover).toHaveAttribute('src',url!);
  await page.getByLabel('Close player').click();
  await expect(strip).toHaveCount(0);
  await expect.poll(() => page.evaluate(() => navigator.mediaSession.metadata)).toBeNull();
  const available = (url: string) => page.evaluate(async src => {
    const image = new Image();
    image.src = src;
    try { await image.decode(); return true; } catch { return false; }
  }, url);
  expect(await available(url!)).toBe(false);
  await page.getByLabel('Play music').first().click();
  await expect(cover).toBeVisible();
  const nextURL = await cover.getAttribute('src');
  expect(nextURL).not.toBe(url);
  expect(await available(nextURL!)).toBe(true);
  await page.getByLabel('Back to chats').click();
  await expect(cover).toBeInViewport();
  await page.getByLabel('Main menu').click();
  await page.getByText('Log out',{exact:true}).click();
  await page.getByText('Log out & wipe keys',{exact:true}).click();
  await expect(page.getByRole('heading',{name:'Sign in to Loom'})).toBeVisible();
  await expect.poll(() => page.evaluate(() => navigator.mediaSession.metadata)).toBeNull();
  expect(await available(nextURL!)).toBe(false);
});

test('Contact directory supports Persian lookup, keyboard selection and mobile Back', async ({ browser }) => {
  const page = await browser.newPage();
  try {
    for (const [user, name] of [['index_kian', 'کیان'], ['index_anna', 'Anna']]) {
      const peer = await browser.newPage();
      await registerThroughUi(peer, user, name, 'LoomDemoPassword!2');
      await confirmBackupAndCreate(peer);
      await peer.close();
    }
    await registerThroughUi(page, 'index_reader', 'Reader', 'LoomDemoPassword!2');
    await confirmBackupAndCreate(page);
    for (const [user, alias] of [['index_kian', 'کیان'], ['index_anna', 'Anna']]) {
      await page.getByRole('button', { name: 'New message' }).last().click({timeout: 10000});
      await page.getByLabel('Username or @user:domain').fill(user);
      await page.getByLabel('Contact name').fill(alias);
      await page.getByRole('button', { name: 'Add & message' }).click();
      await expect(page.getByRole('dialog')).toHaveCount(0);
    }
    await page.getByLabel('Main menu').click();
    await page.getByRole('button', { name: 'Contacts', exact: true }).click();
    const modal = page.getByRole('dialog', { name: 'Contacts' });
    const search = modal.getByLabel('Filter contacts');
    const kian = modal.locator('.contact-info').filter({ hasText: 'کیان' });
    await expect(modal.locator('.contact-info')).toHaveCount(2);
    await expect(modal.getByRole('button', { name: 'Jump to ک' })).toBeVisible();
    await modal.getByRole('button', { name: 'Jump to ک' }).click();
    await expect(kian).toBeFocused();
    await search.fill('كِيان');
    await expect(modal.locator('.contact-info')).toHaveCount(1);
    await search.press('ArrowDown');
    await expect(kian).toBeFocused();
    await kian.press('ArrowUp');
    await expect(search).toBeFocused();
    await search.fill('@INDEX_ANNA');
    await search.press('Enter');
    await expect(modal.locator('.contact-info').filter({ hasText: 'Anna' })).toBeFocused();
    await search.fill('');
    await page.setViewportSize({ width: 360, height: 780 });
    await modal.getByLabel('Add contact').click();
    await expect(modal.getByLabel('Username or @user:domain')).toBeFocused();
    await page.goBack();
    await expect(search).toBeVisible();
    await expect(modal.locator('.contact-info')).toHaveCount(2);
    expect(await modal.evaluate(el => el.scrollWidth <= el.clientWidth)).toBe(true);
    await expect(modal).toHaveCSS("background-color", /^rgb\(/);
    await page.screenshot({ path: join(SHOTS, 'contacts-mobile.png') });
    await kian.click();
    await expect(modal).toBeHidden();
    await expect(page.locator('.middle-header')).toContainText('کیان');
  } finally {
    await page.close();
  }
});
test('Notification routing survives offline retry with a signed-out default account', async ({ context, page }, testInfo) => {
  await registerThroughUi(page,'cold_link_'+testInfo.repeatEachIndex,'Cold link','LoomDemoPassword!2');
  const list = page.waitForResponse(r => r.url().endsWith('/api/v1/conversations') && r.ok());
  await confirmBackupAndCreate(page);
  const chat = (await (await list).json()).conversations.find((c: {kind:string}) => c.kind === 'self').id;
  await page.waitForFunction(() => !!navigator.serviceWorker.controller &&
    localStorage.getItem('loom.web.account.0') === '1');
  const link = '/web/#' + new URLSearchParams({chat, slot: '0'});
  await page.evaluate(() => localStorage.setItem('loom.web.account', '3'));
  await page.close();

  const cold = await context.newPage();
  await cold.setViewportSize({width:360,height:780});
  // Chromium can keep an already-running service worker online when tabs
  // go offline. Fail the worker's network leg, leaving its cache intact.
  const worker = context.serviceWorkers().find(w => w.url().endsWith('/web/sw.js'))!;
  await worker.evaluate(() => {
    const original = self.fetch;
    self.fetch = (input, init) => {
      if (input instanceof Request && input.mode === 'navigate') {
        self.fetch = original;
        return Promise.reject(new TypeError('Simulated network loss'));
      }
      return original.call(self, input, init);
    };
  });
  await cold.goto(link);
  await expect(cold.getByText('Reconnect to your home node to open your chats.')).toBeVisible();
  expect(await cold.evaluate(() => location.hash)).toBe(link.slice(5));
  await cold.getByRole('link',{name:'Retry'}).click();
  const prompt = cold.getByRole('heading', {name:'Open chat in account 1?'});
  await expect(prompt).toBeVisible();
  await expect(cold.getByLabel('Message text')).toHaveCount(0);
  await cold.getByRole('button', {name:'Stay on current account'}).click();
  await expect(cold.getByRole('heading',{name:'Sign in to Loom'})).toBeVisible();
  expect(await cold.evaluate(() => location.hash)).toBe('');
  await cold.close();

  const accepted = await context.newPage();
  await accepted.goto(link);
  await accepted.getByRole('button', {name:'Open chat', exact:true}).click();
  await expect(accepted.getByLabel('Message text')).toBeVisible();
  expect(await accepted.evaluate(() => [
    location.hash, sessionStorage.getItem('loom.web.account'), localStorage.getItem('loom.web.account'),
  ])).toEqual(['', '0', '3']);
  await accepted.goto(link + '&slot=1');
  await expect.poll(() => accepted.evaluate(() => location.hash)).toBe('');
  expect(await accepted.evaluate(() => sessionStorage.getItem('loom.web.account'))).toBe('0');
});

test('Notification routing keeps the fragment while the origin listener is stopped', async ({ context, page }) => {
  // A separate loopback origin lets us shut down HTTP without killing the
  // shared Node fixture. Only the worker and its two offline assets are served.
  const hits: string[] = [];
  const server = createServer((req, res) => {
    const path = req.url!;
    hits.push(path);
    res.setHeader('Cache-Control', 'no-store');
    if (path === '/web/') {
      res.setHeader('Content-Type', 'text/html');
      res.end('<main>Online</main>');
    } else if (['/web/sw.js', '/web/offline.html', '/web/offline-retry.js'].includes(path)) {
      res.setHeader('Content-Type', path.endsWith('.js') ? 'text/javascript' : 'text/html');
      res.end(readFileSync(join('dist',path.slice(5))));
    } else res.writeHead(404).end();
  });
  const listen = (port: number) => new Promise<void>((resolve, reject) => {
    server.once('error', reject);
    server.listen(port, '127.0.0.1', () => { server.off('error', reject); resolve(); });
  });
  const stop = () => new Promise<void>(resolve => {
    server.close(() => resolve());
    server.closeAllConnections();
  });
  await listen(0);
  try {
    const port = (server.address() as AddressInfo).port;
    const origin = 'http://127.0.0.1:' + port;
    await page.goto(origin + '/web/');
    await page.evaluate(async () => {
      await navigator.serviceWorker.register('/web/sw.js');
      await navigator.serviceWorker.ready;
    });
    await page.waitForFunction(() => !!navigator.serviceWorker.controller);
    await page.close();
    await stop();
    const cold = await context.newPage();
    const target = origin + '/web/#chat=private-test-id&slot=2';
    await cold.goto(target);
    await expect(cold.getByRole('link',{name:'Retry'})).toBeVisible();
    await listen(port);
    await cold.getByRole('link',{name:'Retry'}).click();
    await expect(cold.getByText('Online')).toBeVisible();
    expect(cold.url()).toBe(target);
    expect(hits.every(path => !path.includes('private-test-id'))).toBe(true);
    const cached = await cold.evaluate(async () =>
      (await (await caches.open('loom-static-v1')).keys()).map(r => new URL(r.url).pathname).sort());
    expect(cached).toEqual(['/web/offline-retry.js','/web/offline.html']);
  } finally { if (server.listening) await stop(); }
});

test('Mobile recording review cancels a pending voice decode and ignores stale completion', async ({page}, testInfo) => {
  await page.setViewportSize({width:360,height:780});
  await registerThroughUi(page,'cancel_clip_'+testInfo.repeatEachIndex,'Clip cancellation','LoomDemoPassword!2');
  await confirmBackupAndCreate(page);
  await page.getByRole('button',{name:'Open chat Saved Messages'}).click();
  await page.getByLabel('Record voice message').hover();
  await page.mouse.down();
  await expect(page.getByTestId('voice-record-bar')).toBeVisible();
  await page.waitForTimeout(1100);
  await page.mouse.up();
  const clip = page.locator('.voice-clip');
  await expect(clip).toBeVisible();
  await page.evaluate(() => {
    localStorage.setItem('loom.speech.0', 'fa');
    window.dispatchEvent(new Event('loom-speech'));
    const pending: Array<(error: Error) => void> = [];
    Object.assign(window, { pending });
    OfflineAudioContext.prototype.decodeAudioData = () =>
      new Promise<AudioBuffer>((_, reject) => pending.push(reject));
  });
  const button = clip.locator('.asr-toggle');
  const status = clip.getByRole('status');
  await button.click();
  await expect.poll(() => page.evaluate(() => (window as any).pending.length)).toBe(1);
  await expect(button).toHaveAccessibleName('Cancel transcription');
  await button.click();
  await expect(status).toBeEmpty();
  await button.click();
  await expect.poll(() => page.evaluate(() => (window as any).pending.length)).toBe(2);
  await page.evaluate(() => {
    window.dispatchEvent(new StorageEvent('storage', {key:'loom.speech.1'}));
    (window as any).pending[0](new Error('stale result'));
  });
  await expect(status).toHaveText('Decoding…');
  await expect(button).toHaveAccessibleName('Cancel transcription');
  await page.evaluate(() => (window as any).pending[1](new Error('current failure')));
  await expect(status).toHaveText('current failure');
  await expect(button).toHaveAccessibleName('Transcribe');
  await page.evaluate(() => {
    const original = window.setTimeout.bind(window);
    window.setTimeout = ((fn: TimerHandler, delay?: number, ...args: unknown[]) => {
      if (delay === 45000 && typeof fn === 'function') {
        Object.assign(window, { expireDecode: fn });
      }
      return original(fn, delay, ...args);
    }) as typeof window.setTimeout;
  });
  await button.click();
  await expect.poll(() => page.evaluate(() => (window as any).pending.length)).toBe(3);
  await page.evaluate(() => (window as any).expireDecode());
  await expect(status).toHaveText('Loading audio timed out. Try again.');
  await expect(button).toHaveAccessibleName('Transcribe');
  await page.evaluate(() => (window as any).pending[2](new Error('late after timeout')));
  await expect(status).toHaveText('Loading audio timed out. Try again.');
});

test('Notification routing wakes a stopped worker with no Loom windows', async ({ context, page, browserName }) => {
  test.skip(browserName !== 'chromium', 'Push injection requires Chromium DevTools');
  // Observe from outside the application scope. No Loom page handles the push.
  const observer = await context.newPage();
  await observer.goto('/healthz');
  const origin = new URL(observer.url()).origin;
  await context.grantPermissions(['notifications'], {origin});
  expect(await observer.evaluate(() => Notification.permission)).toBe('granted');
  const cdp = await context.newCDPSession(observer);
  let registrationId = '', versionId = '', status = '';
  cdp.on('ServiceWorker.workerRegistrationUpdated', ({ registrations }) => {
    for (const reg of registrations) {
      if (reg.scopeURL === origin + '/web/') registrationId = reg.registrationId;
    }
  });
  cdp.on('ServiceWorker.workerVersionUpdated', ({ versions }) => {
    for (const version of versions) {
      if (version.scriptURL !== origin + '/web/sw.js') continue;
      versionId = version.versionId;
      status = version.runningStatus;
    }
  });
  await cdp.send('ServiceWorker.enable');
  await page.goto('/web/');
  await expect.poll(() => page.evaluate(() => !!navigator.serviceWorker.controller)).toBe(true);
  await expect.poll(() => Boolean(registrationId && versionId)).toBe(true);
  await page.close();
  expect(context.pages()).toEqual([observer]);
  await cdp.send('ServiceWorker.stopWorker', { versionId });
  await expect.poll(() => status).toBe('stopped');
  // Inject at the browser push boundary. No provider, OS click or hardware.
  await cdp.send('ServiceWorker.deliverPushMessage', {
    origin, registrationId, data: JSON.stringify({slot:2,chat:'opaque-id',text:'private'}),
  });
  await expect.poll(() => status).toBe('running');
  await expect.poll(() => observer.evaluate(async () => {
    const reg = await navigator.serviceWorker.getRegistration('/web/');
    const alerts = await reg!.getNotifications();
    return alerts.map(n => ({title:n.title,body:n.body,tag:n.tag,data:n.data}));
  })).toEqual([{title:'Loom',body:'New messages',tag:'loom-inbox-2',data:{slot:2,chat:'opaque-id'}}]);
  await observer.evaluate(async () => {
    const reg = await navigator.serviceWorker.getRegistration('/web/');
    for (const n of await reg!.getNotifications()) n.close();
  });
  await cdp.detach();
});

test('Mobile recording review stops background capture and discards late permission grants', async ({page}) => {
  await page.setViewportSize({width:360,height:780});
  await registerThroughUi(page,'background_clip','Background clip','LoomDemoPassword!2');
  await confirmBackupAndCreate(page);
  await page.getByRole('button',{name:'Open chat Saved Messages'}).click();
  const uploads: string[] = [];
  page.on('request', request => {
    if (request.method() === 'POST' && request.url().endsWith('/api/v1/attachments')) uploads.push(request.url());
  });
  // Delay delivery of a real browser stream. Only the permission timing
  // and lifecycle event are injected, not MediaRecorder or the review UI.
  await page.evaluate(() => {
    const devices = navigator.mediaDevices;
    const get = devices.getUserMedia.bind(devices);
    const streams: MediaStream[] = [];
    (window as any).captureStreams = streams;
    devices.getUserMedia = async constraints => {
      const stream = await get(constraints);
      streams.push(stream);
      if (streams.length <= 2) await new Promise(resolve => { (window as any).grant = resolve; });
      return stream;
    };
  });
  const mic = page.getByLabel('Record voice message');
  const bar = page.getByTestId('voice-record-bar');
  const stopped = () => page.evaluate(() => (window as any).captureStreams.every(
    (stream: MediaStream) => stream.getTracks().every(track => track.readyState === 'ended')));
  for (const hide of [false, true]) {
    await mic.hover();
    await page.mouse.down();
    await expect.poll(() => page.evaluate(() => typeof (window as any).grant)).toBe('function');
    if (hide) await page.evaluate(() => window.dispatchEvent(new PageTransitionEvent('pagehide')));
    await page.mouse.up();
    await page.evaluate(() => {
      (window as any).grant();
      delete (window as any).grant;
    });
    await expect.poll(stopped).toBe(true);
    await expect(bar).toHaveCount(0);
    await expect(page.locator('.record-review')).toHaveCount(0);
  }

  for (const kind of ['voice','video']) {
    if (kind === 'video') await mic.click();
    await page.getByLabel('Record ' + kind + ' message').hover();
    await page.mouse.down();
    await expect(bar).toBeVisible();
    await page.waitForTimeout(900);
    if (kind === 'video') {
      const box = (await page.getByLabel('Finish recording').boundingBox())!;
      await page.mouse.move(box.x + 12, box.y - 100);
      await page.mouse.up();
    }
    expect(await page.evaluate(() => {
      Object.defineProperty(document, 'hidden', {configurable:true, value:true});
      document.dispatchEvent(new Event('visibilitychange'));
      Reflect.deleteProperty(document, 'hidden');
      return (window as any).captureStreams.at(-1).getTracks().every(
        (track: MediaStreamTrack) => track.readyState === 'ended');
    })).toBe(true);
    if (kind === 'voice') await page.mouse.up();
    const review = page.locator('.record-review');
    await expect(review).toBeVisible();
    await review.getByLabel('Play preview').click();
    await expect(review.getByLabel('Pause preview')).toBeVisible();
    await review.getByLabel('Cancel attachment').click();
    await expect(review).toHaveCount(0);
  }
  expect(uploads).toEqual([]);
});

test('Notification routing removes only the signed-out account alerts', async ({ context, page, baseURL }) => {
  await context.grantPermissions(['notifications'], { origin: new URL(baseURL!).origin });
  await registerThroughUi(page, 'notify_logout', 'Alert cleanup', 'LoomDemoPassword!2');
  await confirmBackupAndCreate(page);
  await page.evaluate(async () => {
    const reg = await navigator.serviceWorker.ready;
    for (const slot of [0, 1]) for (const kind of ['inbox', 'unread']) {
      await reg.showNotification('Loom', { tag: 'loom-' + kind + '-' + slot });
    }
  });
  const tags = () => page.evaluate(async () =>
    (await (await navigator.serviceWorker.ready).getNotifications()).map(n => n.tag).sort());
  await expect.poll(tags).toEqual(['loom-inbox-0', 'loom-inbox-1', 'loom-unread-0', 'loom-unread-1']);
  await page.getByLabel('Main menu').click();
  await page.getByText('Log out', { exact: true }).click();
  await page.getByText('Log out & wipe keys', { exact: true }).click();
  await expect(page.getByRole('heading', { name: 'Sign in to Loom' })).toBeVisible();
  await expect.poll(tags).toEqual(['loom-inbox-1', 'loom-unread-1']);
});

test('Music queue stops on logout in a sibling tab without logging out another slot', async ({ context, page }) => {
  await page.setViewportSize({width:360,height:780});
  await registerThroughUi(page,'music_sibling','Sibling session','LoomDemoPassword!2');
  await confirmBackupAndCreate(page);
  await page.getByRole('button',{name:'Open chat Saved Messages'}).click();
  await page.locator('.composer input[type=file]').setInputFiles({
    name:'Resume.wav', mimeType:'audio/wav', buffer:silentWave(40),
  });
  const sent = page.waitForResponse(r => r.url().endsWith('/api/v1/messages')
    && r.request().method() === 'POST' && r.ok());
  await page.locator('.studio').getByRole('button',{name:'Send',exact:true}).click();
  await sent;
  const sibling = await context.newPage();
  await sibling.goto('/web/');
  await sibling.getByRole('button',{name:'Open chat Saved Messages'}).click();
  const other = await context.newPage();
  await other.addInitScript(() => sessionStorage.setItem('loom.web.account','1'));
  await registerThroughUi(other,'music_other','Other slot','LoomDemoPassword!2');
  await confirmBackupAndCreate(other);
  const ready = other.getByRole('button',{name:'Open chat Saved Messages'});
  await expect(ready).toBeVisible();
  await sibling.bringToFront();
  await sibling.getByLabel('Play music').click();
  await expect(sibling.locator('.track-title')).toContainText('0:40');
  await sibling.getByLabel('Seek audio').fill('12');
  const bookmarks = () => sibling.evaluate(() => Object.keys(localStorage).filter(k => k.startsWith('loom.music.')).length);
  await expect.poll(bookmarks).toBe(1);
  const audio = await sibling.locator('audio').evaluateHandle(el => el as HTMLAudioElement);
  expect(await audio.evaluate(el => el.paused)).toBe(false);
  await page.bringToFront();
  await page.getByLabel('Back to chats').click();
  await page.getByLabel('Main menu').click();
  await page.getByText('Log out',{exact:true}).click();
  await page.getByText('Log out & wipe keys',{exact:true}).click();
  await expect(sibling.getByRole('heading',{name:'Sign in to Loom'})).toBeVisible();
  expect(await audio.evaluate(el => el.paused && !el.hasAttribute('src'))).toBe(true);
  await expect(ready).toBeVisible();
  await sibling.reload();
  await expect(sibling.getByRole('heading',{name:'Sign in to Loom'})).toBeVisible();
  expect(await bookmarks()).toBe(0);
  expect(await profileRows(sibling)).toBe(0);
});

test('Legacy cache cannot be restored by a late token refresh after another tab wipes the vault', async ({ context, page }) => {
  await registerThroughUi(page,'late_rotation','Delayed refresh','LoomDemoPassword!2');
  await confirmBackupAndCreate(page);
  const stale = await context.newPage();
  // Model a suspended tab that misses the logout message. The storage
  // transaction must still reject a real rotation issued before the wipe.
  await stale.addInitScript(() => window.addEventListener('storage', event => {
    if (event.key === 'loom.web.account.0') event.stopImmediatePropagation();
  }, true));
  await stale.route('**/api/v1/profile', route => route.fulfill({ status: 401, json: { error: 'expired' } }), { times: 1 });
  const rotated = Promise.withResolvers<number>();
  const release = Promise.withResolvers<void>();
  await stale.route('**/api/v1/auth/refresh', async route => {
    const response = await route.fetch();
    rotated.resolve(response.status());
    await release.promise;
    await route.fulfill({response});
  });
  await stale.goto('/web/');
  try {
    expect(await rotated.promise).toBe(200);
    await page.getByLabel('Main menu').click();
    await page.getByText('Log out',{exact:true}).click();
    await page.getByText('Log out & wipe keys',{exact:true}).click();
    await expect(page.getByRole('heading',{name:'Sign in to Loom'})).toBeVisible();
    expect(await profileRows(page)).toBe(0);
  } finally { release.resolve(); }
  await expect(stale.getByRole('heading',{name:'Sign in to Loom'})).toBeVisible();
  expect(await profileRows(stale)).toBe(0);
  await stale.reload();
  await expect(stale.getByRole('heading',{name:'Sign in to Loom'})).toBeVisible();
});
