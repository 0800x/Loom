import { LoomApiError } from './api';
import { ed25519 } from '@noble/curves/ed25519';
import { fromBase64 as un64, toBase64 as b64, utf8, fromUtf8, randomBytes, toHex } from './encoding';
import { sha256Hex, type MessageContentDocument } from './crypto';
import type { LoomSession } from './session';

type Member = {
  accountId: string;
  identityId: string;
  deviceId: string;
  mlsSignatureKey: string;
  mlsSignature: string;
  role: string;
};
type Group = { id: string; epoch: number; revision: number; sequence: number; members: Member[]; title: string };
type Entry = { seq: number; name: string; own: boolean; doc: MessageContentDocument; date: string };
type Journal = {
  state: number[];
  generation: number;
  groups: Record<string, Group>;
  log: Record<string, Entry[]>;
  own?: Member;
  pending?: { path: string; body: any; id: string; doc?: MessageContentDocument };
  echo: Record<string, { doc: MessageContentDocument; seq: number; ciphertext: string }>;
};
const base = '/api/v1/groups';
const id = () => 'mls_' + toHex(randomBytes(24));
const bytes = (s: string) => Array.from(utf8(s));
const pack = (a: number[]) => b64(Uint8Array.from(a));
const pin = (m: Member) => ({ device_id: bytes(m.deviceId), signature_key: Array.from(un64(m.mlsSignatureKey)) });
const binding = ({ identityId, deviceId, mlsSignatureKey }: Member) =>
  utf8(JSON.stringify({ protocol: 'Loom-MLSDevice-v1', identityId, deviceId, mlsSignatureKey }));
const packageBytes = (m: Member, p: any) =>
  utf8(
    JSON.stringify({
      protocol: 'Loom-MLS-v1',
      identityId: m.identityId,
      deviceId: m.deviceId,
      id: p.id,
      sha256: sha256Hex(un64(p.serialized)),
      expiresAt: p.expiresAt,
    }),
  );
function check(ok: unknown, reason = 'Group verification failed'): asserts ok {
  if (!ok) throw Error(reason);
}
let modulePromise: Promise<(input: Uint8Array) => string> | undefined;
async function load() {
  const url = '/web/mls/loom_mls.js?v=' + __LOOM_VERSION__;
  const mod = await import(/* @vite-ignore */ url);
  await mod.default({ module_or_path: '/web/mls/loom_mls_bg.wasm?v=' + __LOOM_VERSION__ });
  return mod.browser_request;
}
export async function withMLS<T>(session: LoomSession, work: (m: MLS) => Promise<T>) {
  const v = session.vault;
  check(v);
  return navigator.locks.request('loom-mls-' + v.deviceId, async () => {
    check(session.vault === v);
    const call = await (modulePromise ??= load().catch((e) => {
      modulePromise = undefined;
      throw e;
    }));
    const secret = un64(v.agreementSecret);
    let root: CryptoKey;
    try {
      root = await crypto.subtle.importKey('raw', secret, 'HKDF', false, ['deriveBits']);
    } finally {
      secret.fill(0);
    }
    const derive = (info: string) =>
      crypto.subtle.deriveBits(
        { name: 'HKDF', salt: utf8(v.deviceId), hash: 'SHA-256', info: utf8(info) },
        root,
        256,
      );
    const material = new Uint8Array(await derive('Loom Web group journal v1'));
    let key: CryptoKey;
    try {
      key = await crypto.subtle.importKey('raw', material, 'AES-GCM', false, ['encrypt', 'decrypt']);
    } finally {
      material.fill(0);
    }
    const name = 'mls1:' + v.deviceId;
    const saved = await session.store.kvGet<{ iv: Uint8Array<ArrayBuffer>; data: ArrayBuffer }>(name);
    const j: Journal = saved
      ? JSON.parse(
          fromUtf8(new Uint8Array(await crypto.subtle.decrypt({ name: 'AES-GCM', iv: saved.iv }, key, saved.data))),
        )
      : { generation: 0, state: [], groups: {}, log: {}, echo: {} };
    const save = async () => {
      const iv = randomBytes(12);
      const data = await crypto.subtle.encrypt({ name: 'AES-GCM', iv }, key, utf8(JSON.stringify(j)));
      check(session.vault === v);
      await session.store.kvSet(name, { iv, data });
    };
    const raw = new Uint8Array(await derive('Loom Web MLS snapshot v1'));
    const snapshot = Array.from(raw);
    raw.fill(0);
    try {
      const m = new MLS(session, j, save, call, snapshot);
      await m.flush();
      return await work(m);
    } finally {
      snapshot.fill(0);
    }
  });
}
class MLS {
  constructor(
    private s: LoomSession,
    private j: Journal,
    private save: () => Promise<void>,
    private call: (input: Uint8Array) => string,
    private key: number[],
  ) {}
  private get v() {
    return this.s.vault!;
  }
  private run(operation: string, group = '', args: object = {}) {
    const { state, generation } = this.j;
    const input = utf8(JSON.stringify({
      operation, group: bytes(group), device: bytes(this.v.deviceId),
      key: this.key, state, generation, ...args,
    }));
    let response;
    try {
      response = JSON.parse(this.call(input));
    } finally {
      input.fill(0);
    }
    this.j.state = response.state;
    this.j.generation = response.generation;
    return response.result;
  }
  private get(path: string) {
    return this.s.api.request<any>('GET', base + path);
  }
  private post(path: string, body: object) {
    return this.s.api.request<any>('POST', base + path, body);
  }
  private sign(data: Uint8Array) {
    return b64(ed25519.sign(data, un64(this.v.signingSeed)));
  }
  async provision() {
    const { deviceId, identityId, accountId } = this.v;
    if (!this.j.own) {
      const key = this.run('new').pin.signature_key;
      const member = {
        deviceId,
        identityId,
        accountId,
        role: 'member',
        mlsSignatureKey: pack(key),
        mlsSignature: '',
      };
      member.mlsSignature = this.sign(binding(member));
      this.j.own = member;
      await this.save();
    }
    await this.post('/devices/' + encodeURIComponent(deviceId) + '/credential', this.j.own);
    const stock = await this.get('/key-packages');
    for (let i = Number(stock.available); i < 3; i++) {
      const body = {
        id: id(),
        serialized: pack(this.run('keyPackage').bytes),
        expiresAt: new Date(Date.now() + 6 * 86400000).toISOString(),
        signature: '',
      };
      body.signature = this.sign(packageBytes(this.j.own, body));
      await this.save();
      await this.post('/key-packages', body);
    }
  }
  async flush() {
    const p = this.j.pending;
    if (!p) return;
    const r = await this.post(p.path, p.body).catch(async (error) => {
      // A rejected operation must not block other groups. Never rewind MLS
      // sender state. Retain the same operation for uncertain network outcomes.
      if (error instanceof LoomApiError && [400, 403, 404, 409, 410, 413, 422].includes(error.status)) {
        delete this.j.pending;
        await this.save();
      }
      throw error;
    });
    if (p.doc) {
      check(r.groupId === p.id && r.operationId === p.body.operationId && Number.isSafeInteger(r.sequence));
      this.j.echo[r.operationId] = { doc: p.doc, seq: r.sequence, ciphertext: p.body.ciphertext };
    } else {
      check(
        r.id === p.id &&
          r.epoch === p.body.epoch &&
          r.title === p.body.title &&
          r.members.length === p.body.members.length,
      );
      for (const m of p.body.members)
        check(r.members.some((n: Member) => Object.keys(m).every((k) => m[k] === n[k as keyof Member])));
      check(this.run('acceptPending', p.id, { pins: r.members.map(pin) }).epoch === r.epoch);
      this.j.groups[p.id] = r;
      this.j.log[p.id] = [];
    }
    delete this.j.pending;
    await this.save();
  }
  private async verify(m: Member) {
    const profile = await this.get('/devices/' + encodeURIComponent(m.deviceId) + '/profile');
    check(profile.accountId === m.accountId && profile.identityId === m.identityId);
    const peer = await this.s.resolvePeer(profile.username);
    const device = peer.devices.find((d) => d.deviceId === m.deviceId);
    check(peer.identityId === m.identityId && device);
    const key = un64(device.signingPublicKey);
    check(ed25519.verify(un64(m.mlsSignature), binding(m), key));
    return { key, name: peer.address };
  }
  async create(title: string, addresses: string[]) {
    if (!this.j.own) await this.provision();
    const members: Member[] = [{ ...this.j.own!, role: 'owner' }],
      packages: unknown[] = [],
      claims: Record<string, string> = {};
    for (const address of addresses) {
      const peer = await this.s.resolvePeer(address, true);
      if (members.some((m) => m.identityId === peer.identityId)) continue;
      let added = false;
      for (const device of peer.devices) {
        const path = encodeURIComponent(device.deviceId);
        let m: Member;
        try {
          m = await this.get('/devices/' + path + '/credential');
        } catch (e) {
          if ((e as any).status === 404) continue;
          throw e;
        }
        check(m.deviceId === device.deviceId && m.identityId === peer.identityId);
        const { key } = await this.verify(m);
        const p = await this.post('/key-packages/' + path + '/claim', {});
        check(
          p.deviceId === m.deviceId &&
            p.identityId === m.identityId &&
            p.accountId === m.accountId &&
            Date.parse(p.expiresAt) > Date.now(),
        );
        check(ed25519.verify(un64(p.signature), packageBytes(m, p), key));
        claims[m.deviceId] = p.claimId;
        packages.push([Array.from(un64(p.serialized)), pin(m)]);
        members.push({ ...m, role: 'member' });
        added = true;
      }
      check(added, 'No MLS device available for ' + address);
    }
    const group = id();
    this.run('create', group);
    const r = this.run(packages.length ? 'add' : 'rotate', group, { packages });
    const body = {
      title: title.trim(),
      operationId: id(),
      members,
      claims,
      epoch: r.epoch,
      commit: pack(r.commit),
      welcomes: Object.fromEntries(members.slice(1).map((m) => [m.deviceId, pack(r.welcome)])),
    };
    this.j.pending = { path: '/' + group, id: group, body };
    await this.save();
    await this.flush();
    return group;
  }
  async sync(group: string) {
    check(/^[-a-zA-Z0-9_]{3,200}$/.test(group));
    const names = new Map<string, string>();
    for (let page = 0; page < 50; page++) {
      const after = this.j.groups[group]?.sequence || 0;
      const { events, hasMore } = await this.get('/' + group + '/inbox?after=' + after);
      for (const e of events) {
        const old = this.j.groups[group];
        check(
          e.groupId === group &&
            Number.isSafeInteger(e.sequence) &&
            (old ? e.sequence === old.sequence + 1 : e.kind === 'welcome'),
        );
        const g: Group = e.kind === 'message' ? old : e.state;
        check(
          g &&
            g.id === group &&
            g.members.some((m) => m.deviceId === this.v.deviceId && m.accountId === this.v.accountId),
          'This device needs an MLS invitation.',
        );
        if (e.kind === 'welcome' || e.kind === 'commit') {
          check(e.kind === 'welcome' ? !old : old && g.epoch === old.epoch + 1 && g.revision === old.revision + 1);
          for (const m of g.members) names.set(m.deviceId, (await this.verify(m)).name);
          const r = this.run(e.kind === 'welcome' ? 'join' : 'receive', group, {
            pins: g.members.map(pin),
            bytes: Array.from(un64(e.welcome || e.commit)),
          });
          check((e.kind === 'welcome' ? r.epoch : r.Commit?.epoch) === g.epoch);
        } else {
          check(e.kind === 'message' && g.epoch === e.epoch);
          const m = g.members.find((n) => n.deviceId === e.senderDeviceId && n.accountId === e.senderAccountId);
          check(m);
          const own = m.deviceId === this.v.deviceId;
          let doc: MessageContentDocument;
          if (own) {
            const echo = this.j.echo[e.operationId];
            check(echo && echo.seq === e.sequence && echo.ciphertext === e.ciphertext);
            doc = echo.doc;
            delete this.j.echo[e.operationId];
          } else {
            const r = this.run('receive', group, {
              pins: g.members.map(pin),
              bytes: Array.from(un64(e.ciphertext)),
            }).Application;
            check(r && fromUtf8(new Uint8Array(r.sender)) === m.deviceId);
            try {
              doc = JSON.parse(fromUtf8(new Uint8Array(r.plaintext)));
            } catch {
              doc = { text: '' };
            }
          }
          if(!own && doc)this.s.groupActivity(group,m.deviceId,e.createdAt,doc.control?.op==='typing');
          if (doc && typeof doc.text === 'string' && (doc.text || doc.attachment)) {
            if (!names.has(m.deviceId)) names.set(m.deviceId, (await this.verify(m)).name);
            const log = (this.j.log[group] ??= []);
            log.push({ seq: e.sequence, name: names.get(m.deviceId)!, own, doc, date: e.createdAt });
            if (log.length > 500) log.shift();
          }
        }
        this.j.groups[group] = { ...g, sequence: e.sequence };
      }
      if (events.length) await this.save();
      if (!hasMore) break;
    }
    check(this.j.groups[group], 'This browser needs an MLS Welcome. Ask an admin to add this device.');
    return this.j.log[group] || [];
  }
  async callMaterial(group: string, call: string, epoch: number) {
    await this.sync(group);
    check(this.j.groups[group].epoch === epoch && /^[0-9a-f-]{36}$/.test(call), 'Group call changed');
    const members = this.j.groups[group].members.map(({ accountId, deviceId }) => ({ accountId, deviceId }));
    const result = this.run('exportCallKey', group, { epoch, bytes: bytes('Loom-GroupCall-v1:' + call) });
    const exported: number[] = result.bytes;
    try {
      check(exported.length === 32);
      return { key: Uint8Array.from(exported), members };
    } finally {
      exported.fill(0);
    }
  }
  async send(group: string, doc: MessageContentDocument) {
    await this.sync(group);
    const plaintext = bytes(JSON.stringify(doc));
    check(plaintext.length <= 32000, 'Message too long');
    const r = this.run('encrypt', group, { bytes: plaintext });
    this.j.pending = {
      id: group,
      path: '/' + group + '/messages',
      body: { operationId: id(), epoch: r.epoch, ciphertext: pack(r.bytes) },
      doc,
    };
    await this.save();
    await this.flush();
  }
}
