import {
  deviceProofHeaders, sha256Hex, verifyDeviceBundle, verifyIdentityPublic, verifyNodeChallenge,
  type DeviceBundle, type IdentityPublic,
} from './crypto';
import { sha256 } from '@noble/hashes/sha256';
import { concatBytes, fromBase64, randomBytes, toBase64Url, utf8 } from './encoding';

export interface ApiAuthState {
  accountId: string;
  deviceId: string;
  accessToken: string;
  refreshToken: string;
  accessTokenExpiresAtMs: number;
  signingSeed: Uint8Array;
  onTokensUpdated?: (tokens: { accessToken: string; refreshToken: string; accessTokenExpiresAtMs: number }) => void | Promise<void>;
}

export interface ServerInfo {
  schemaVersion: number;
  serverVersion: string;
  protocolVersion: string;
  nodeId: string;
  name: string;
  domain: string;
  endpoint: string;
  publicKey: string;
  fingerprint: string;
  limits: { maxAttachmentBytes: number; maxMediaBytes: number; maxRequestBytes: number };
  registration: 'open' | 'approval' | 'closed' | string;
  federationMode: string;
  capabilities: string[];
  protocol: string[];
}

export interface ConversationRecord {
  id: string;
  kind: 'self' | 'direct' | 'group' | string;
  title: string | null;
  peerAddress: string | null;
  updatedOrder: number;
  unreadCount: number;
  isMuted: boolean;
  isPinned: boolean;
}

export interface SyncEventPayload {
  id?: string;
  clientId?: string;
  conversationId?: string;
  senderAddress?: string;
  type?: string;
  ciphertext?: string;
  protocolVersion?: string;
  replyToMessageId?: string | null;
  metadata?: Record<string, unknown>;
  serverOrder?: number;
  createdAt?: string;
  messageId?: string;
  [key: string]: unknown;
}

export interface SyncPage {
  events: Array<{ eventId: string; kind: string; order: number; payload: SyncEventPayload }>;
  nextCursor: string;
  hasMore: boolean;
}

export interface ResolvedPeer {
  address: string;
  displayName: string;
  identityId: string;
  identityPublicKey: string;
  identityFingerprint: string;
  devices: DeviceBundle[];
  avatar?: { png: string | null; color: number } | null;
}

export interface UserProfile {
  address: string;
  displayName: string;
  avatar: { png: string | null; color: number };
  revision?: string | null;
}

export class LoomApiError extends Error {
  status: number;
  code: string;
  constructor(status: number, code: string) {
    super(code);
    this.name = 'LoomApiError';
    this.status = status;
    this.code = code;
  }
}

export function normalizeLoomAddress(input: string, localDomain: string): string {
  const cleaned = input.trim().toLowerCase();
  if (!cleaned) throw new Error('Enter a Loom username or address');
  let candidate = cleaned;
  if (candidate.startsWith('@')) {
    if (!candidate.includes(':')) candidate = `${candidate}:${localDomain}`;
  } else if (candidate.includes('@') && !candidate.includes(':')) {
    const [user, domain] = candidate.split('@');
    candidate = `@${user}:${domain || localDomain}`;
  } else if (!candidate.includes(':')) {
    candidate = `@${candidate}:${localDomain}`;
  } else {
    candidate = `@${candidate}`;
  }
  const match = /^@([a-z0-9_][a-z0-9_.-]{2,31}):([a-z0-9.-]+(?::\d+)?)$/i.exec(candidate);
  if (!match) throw new Error('Address must look like @username:node-domain (or just username on this Node)');
  return `@${match[1].toLowerCase()}:${match[2].toLowerCase()}`;
}

export async function hashBodyHex(body: Uint8Array): Promise<string> {
  if (body.length <= 4 * 1024 * 1024) return sha256Hex(body);
  const hasher = sha256.create();
  for (let offset = 0; offset < body.length; offset += 4 * 1024 * 1024) {
    hasher.update(body.subarray(offset, offset + 4 * 1024 * 1024));
    await new Promise((resolve) => setTimeout(resolve, 0));
  }
  return Array.from(hasher.digest()).map((b) => b.toString(16).padStart(2, '0')).join('');
}

export class LoomApi {
  auth: ApiAuthState | null = null;
  baseUrl = ''; // Empty in browser (same-origin relative URLs); set in Node integration tests.
  private refreshPromise: Promise<void> | null = null;

  setAuth(auth: ApiAuthState | null) {
    this.auth = auth;
  }

  private url(path: string): string {
    return this.baseUrl ? `${this.baseUrl.replace(/\/+$/, '')}${path}` : path;
  }

  private async fetchJson<T>(method: string, path: string, init: { body?: string; headers?: Record<string, string>; timeoutMs?: number; fetchImpl?: typeof fetch }): Promise<T> {
    const f = init.fetchImpl ?? globalThis.fetch.bind(globalThis);
    const response = await f(this.url(path), {
      method,
      headers: init.headers,
      body: init.body,
      redirect: 'error',
      signal: AbortSignal.timeout(init.timeoutMs ?? 20_000),
    });
    const text = await response.text();
    let data: Record<string, unknown> = {};
    try { data = text ? JSON.parse(text) as Record<string, unknown> : {}; } catch { data = { error: text.slice(0, 200) || 'invalid_response' }; }
    if (!response.ok) throw new LoomApiError(response.status, String(data.error ?? `http_${response.status}`));
    return data as T;
  }

  async fetchServerInfo(fetchImpl?: typeof fetch): Promise<{ info: ServerInfo; nodeVerified: boolean }> {
    const f = fetchImpl ?? globalThis.fetch.bind(globalThis);
    const info = await this.fetchJson<ServerInfo>('GET', '/api/v1/server/info', { headers: { accept: 'application/json' }, fetchImpl: f });
    const challenge = toBase64Url(randomBytes(24));
    let nodeVerified = false;
    try {
      const signed = await this.fetchJson<{ nodeId?: string; signature?: string }>('POST', '/api/v1/server/challenge', {
        headers: { 'content-type': 'application/json', accept: 'application/json' },
        body: JSON.stringify({ challenge }),
        fetchImpl: f,
      });
      nodeVerified = signed.nodeId === info.nodeId && typeof signed.signature === 'string' && await verifyNodeChallenge(info.publicKey, challenge, signed.signature);
    } catch {
      nodeVerified = false;
    }
    return { info, nodeVerified };
  }

  register(input: { username: string; displayName: string; password: string; deviceName: string; identity: IdentityPublic }) {
    return this.fetchJson<Record<string, unknown>>('POST', '/api/v1/auth/register', {
      headers: { 'content-type': 'application/json', accept: 'application/json' },
      body: JSON.stringify({
        username: input.username, displayName: input.displayName, password: input.password,
        deviceName: input.deviceName, identity: input.identity, protocolVersion: 'Loom-Identity-v1',
      }),
    });
  }

  registrationStatus(requestId: string) {
    return this.fetchJson<{ requestId: string; username: string; status: 'pending' | 'approved' | 'rejected'; reason?: string; address?: string }>(
      'GET', `/api/v1/auth/registrations/${encodeURIComponent(requestId)}`, { headers: { accept: 'application/json' } },
    );
  }

  login(input: { username: string; password: string; deviceName: string }) {
    return this.fetchJson<{ accountId: string; deviceId: string; username: string; identityId: string; address: string; accessToken: string; refreshToken: string; accessTokenExpiresInSeconds: number }>(
      'POST', '/api/v1/auth/login', {
        headers: { 'content-type': 'application/json', accept: 'application/json' },
        body: JSON.stringify({ username: input.username.trim().toLowerCase(), password: input.password, deviceName: input.deviceName }),
      },
    );
  }

  redeemDeviceLink(accessToken: string, linkId: string, token: string) {
    return this.fetchJson<{ linkId: string; payload: string; identityId: string; sourceDeviceId: string; expiresAt: string }>(
      'POST', '/api/v1/device-links/redeem', {
        headers: { authorization: `Bearer ${accessToken}`, 'content-type': 'application/json', accept: 'application/json' },
        body: JSON.stringify({ linkId, token }),
      },
    );
  }

  private async ensureFreshToken(): Promise<ApiAuthState> {
    if (!this.auth) throw new LoomApiError(401, 'unauthorized');
    if (this.auth.accessTokenExpiresAtMs - Date.now() < 20_000) {
      if (!this.refreshPromise) {
        this.refreshPromise = this.refreshTokens().finally(() => { this.refreshPromise = null; });
      }
      await this.refreshPromise;
    }
    return this.auth!;
  }

  async refreshTokens(): Promise<void> {
    const auth = this.auth;
    if (!auth) throw new LoomApiError(401, 'unauthorized');
    const path = '/api/v1/auth/refresh';
    const body = JSON.stringify({ refreshToken: auth.refreshToken });
    const proof = await deviceProofHeaders({
      deviceId: auth.deviceId, signingSeed: auth.signingSeed, method: 'POST', target: path, credential: auth.refreshToken, body,
    });
    const result = await this.fetchJson<{ accessToken: string; refreshToken: string; accessTokenExpiresInSeconds: number }>('POST', path, {
      headers: { ...proof, 'content-type': 'application/json', accept: 'application/json' }, body, timeoutMs: 15_000,
    });
    auth.accessToken = result.accessToken;
    auth.refreshToken = result.refreshToken;
    auth.accessTokenExpiresAtMs = Date.now() + result.accessTokenExpiresInSeconds * 1000;
    await auth.onTokensUpdated?.({ accessToken: auth.accessToken, refreshToken: auth.refreshToken, accessTokenExpiresAtMs: auth.accessTokenExpiresAtMs });
  }

  async request<T>(method: string, path: string, body?: unknown, options?: {
    signal?: AbortSignal; rawBody?: Uint8Array; contentType?: string; extraHeaders?: Record<string, string>; bodySha256Hex?: string; timeoutMs?: number; skipRetry?: boolean;
  }): Promise<T> {
    const auth = await this.ensureFreshToken();
    const bodyBytes: Uint8Array = options?.rawBody ? options.rawBody : body !== undefined ? utf8(JSON.stringify(body)) : new Uint8Array(0);
    const proof = await deviceProofHeaders({
      deviceId: auth.deviceId, signingSeed: auth.signingSeed, method, target: path,
      credential: auth.accessToken, bodySha256Hex: options?.bodySha256Hex ?? sha256Hex(bodyBytes),
    });
    const headers: Record<string, string> = {
      ...proof, authorization: `Bearer ${auth.accessToken}`, accept: 'application/json', ...options?.extraHeaders,
    };
    if (options?.rawBody || body !== undefined) headers['content-type'] = options?.contentType ?? 'application/json';

    const f = globalThis.fetch.bind(globalThis);
    const response = await f(this.url(path), {
      method,
      headers,
      body: method === 'GET' || method === 'HEAD' ? undefined : new Uint8Array(bodyBytes),
      redirect: 'error',
      signal: options?.signal ? AbortSignal.any([AbortSignal.timeout(options.timeoutMs ?? 20_000), options.signal]) : AbortSignal.timeout(options?.timeoutMs ?? 20_000),
    });
    if (response.status === 401 && !options?.skipRetry) {
      if (!this.refreshPromise) {
        this.refreshPromise = this.refreshTokens().finally(() => { this.refreshPromise = null; });
      }
      await this.refreshPromise;
      return this.request<T>(method, path, body, { ...options, skipRetry: true });
    }
    const text = await response.text();
    let data: Record<string, unknown> = {};
    try { data = text ? JSON.parse(text) as Record<string, unknown> : {}; } catch { data = { error: text.slice(0, 200) }; }
    if (!response.ok) throw new LoomApiError(response.status, String(data.error ?? `http_${response.status}`));
    return data as T;
  }

  async publishDeviceBundle(bundle: DeviceBundle, accessToken: string, deviceId: string, signingSeed: Uint8Array): Promise<void> {
    const target = `/api/v1/devices/${encodeURIComponent(deviceId)}/key-bundle`;
    const body = JSON.stringify(bundle);
    const proof = await deviceProofHeaders({ deviceId, signingSeed, method: 'PUT', target, credential: accessToken, body });
    const response = await fetch(this.url(target), {
      method: 'PUT', headers: { ...proof, authorization: `Bearer ${accessToken}`, 'content-type': 'application/json', accept: 'application/json' },
      body, redirect: 'error', signal: AbortSignal.timeout(15_000),
    });
    if (!response.ok) {
      const parsed = await response.json().catch(() => ({})) as { error?: string };
      throw new LoomApiError(response.status, parsed.error ?? `http_${response.status}`);
    }
  }

  async listConversations(): Promise<ConversationRecord[]> {
    const result = await this.request<{ conversations: ConversationRecord[] }>('GET', '/api/v1/conversations');
    if (!Array.isArray(result.conversations)) throw new LoomApiError(502, 'invalid_conversations_payload');
    return result.conversations;
  }

  async resolveUser(address: string): Promise<ResolvedPeer> {
    const result = await this.request<{
      address: string; displayName: string;
      identity: { identityId: string; publicKey: string; fingerprint: string };
      devices: DeviceBundle[]; avatar?: { png: string | null; color: number } | null;
    }>('POST', '/api/v1/users/resolve', { address });
    if (result.address.toLowerCase() !== address.toLowerCase()) throw new Error('Resolved user address mismatch');
    verifyIdentityPublic(result.identity);
    if (!Array.isArray(result.devices) || result.devices.length > 64) throw new Error('Invalid resolved device list');
    const seen = new Set<string>();
    for (const bundle of result.devices) {
      verifyDeviceBundle(bundle, result.identity.identityId, result.identity.publicKey);
      if (seen.has(bundle.deviceId)) throw new Error('Duplicate device bundle');
      seen.add(bundle.deviceId);
    }
    return {
      address: result.address, displayName: result.displayName, identityId: result.identity.identityId,
      identityPublicKey: result.identity.publicKey, identityFingerprint: result.identity.fingerprint,
      devices: result.devices, avatar: result.avatar,
    };
  }

  createDirectConversation(address: string) {
    return this.request<{ conversationId: string; peerAddress: string; profile?: unknown }>('POST', '/api/v1/conversations', { address });
  }

  listIdentityDevices(identityId: string) {
    return this.request<{ devices: DeviceBundle[] }>('GET', `/api/v1/identities/${encodeURIComponent(identityId)}/devices`);
  }

  revokeDevice(deviceId: string) {
    return this.request<{ revoked: boolean }>('POST', `/api/v1/devices/${encodeURIComponent(deviceId)}/revoke`, {});
  }

  getProfile() { return this.request<UserProfile>('GET', '/api/v1/profile'); }
  updateProfile(input: { displayName: string; avatar: { png: string | null; color: number } }) {
    return this.request<UserProfile>('PUT', '/api/v1/profile', input);
  }

  getPresence(conversationId: string) {
    return this.request<{ available: boolean; online: boolean; lastSeenAt: string | null }>('GET', `/api/v1/conversations/${encodeURIComponent(conversationId)}/presence`);
  }

  sync(cursor: string | null, limit = 200): Promise<SyncPage> {
    const params = new URLSearchParams({ limit: String(limit) });
    if (cursor) params.set('cursor', cursor);
    const target = `/api/v1/sync?${params.toString()}`;
    return this.request<SyncPage>('GET', target);
  }

  sendOpaqueMessage(input: { conversationId: string; clientId: string; type: string; ciphertext: string; protocolVersion: string; replyToMessageId?: string | null; metadata?: Record<string, unknown> }) {
    return this.request<{ messageId: string; clientId: string; serverOrder: number; createdAt: string }>('POST', '/api/v1/messages', input);
  }

  markRead(conversationId: string, throughOrder: number) {
    return this.request<{ ok: boolean }>('POST', `/api/v1/conversations/${encodeURIComponent(conversationId)}/read`, { throughOrder });
  }

  acknowledgeReceived(clientIds: string[]) {
    return this.request<{ ok: boolean }>('POST', '/api/v1/messages/received', { clientIds });
  }

  mintRealtimeTicket() {
    return this.request<{ ticket: string; expiresAt: string }>('POST', '/api/v1/realtime/tickets', {});
  }

  listGroups() { return this.request<{ groupIds: string[] }>('GET', '/api/v1/groups'); }
  getGroup(groupId: string) {
    return this.request<{ id: string; title: string; epoch: number; revision: number; sequence: number; members: Array<{ accountId: string; deviceId: string; identityId: string; role?: string }> }>(
      'GET', `/api/v1/groups/${encodeURIComponent(groupId)}`,
    );
  }

  completeDeviceLink(linkId: string) {
    return this.request<{ completed: boolean }>('POST', '/api/v1/device-links/complete', { linkId });
  }

  createDeviceLinkInvitation(input: { linkId: string; tokenHash: string; payload: string }) {
    return this.request<{ linkId: string; expiresAt: string; sourceDeviceId: string }>('POST', '/api/v1/device-links/invitations', input);
  }

  uploadEncryptedAttachment(input: { encryptedBytes: Uint8Array; conversationId: string; contentType: string; signal?: AbortSignal; onProgress?: (fraction: number) => void }): Promise<{ attachmentId: string; sizeBytes: number; contentType: string; sha256: string }> {
    return this.hashAndUpload(input);
  }

  private async hashAndUpload(input: { encryptedBytes: Uint8Array; conversationId: string; contentType: string; signal?: AbortSignal; onProgress?: (fraction: number) => void }): Promise<{ attachmentId: string; sizeBytes: number; contentType: string; sha256: string }> {
    const auth = await this.ensureFreshToken();
    input.signal?.throwIfAborted();
    const bodySha256 = await hashBodyHex(input.encryptedBytes);
    const target = '/api/v1/attachments';
    const proof = await deviceProofHeaders({ deviceId: auth.deviceId, signingSeed: auth.signingSeed, method: 'POST', target, credential: auth.accessToken, bodySha256Hex: bodySha256 });
    const headers: Record<string, string> = {
      ...proof, authorization: `Bearer ${auth.accessToken}`, accept: 'application/json',
      'X-Loom-Conversation': input.conversationId, 'Content-Type': 'application/octet-stream', 'X-Loom-Encrypted-Content-Type': input.contentType,
    };
    input.signal?.throwIfAborted();
    if (typeof XMLHttpRequest !== 'undefined') {
      return new Promise((resolve, reject) => {
        const xhr = new XMLHttpRequest();
        xhr.open('POST', this.url(target));
        xhr.timeout = 300_000;
        for (const [k, v] of Object.entries(headers)) xhr.setRequestHeader(k, v);
        xhr.upload.onprogress = (event) => { if (event.lengthComputable) input.onProgress?.(event.loaded / event.total); };
        xhr.onload = () => {
          try {
            const data = JSON.parse(xhr.responseText || '{}') as Record<string, unknown>;
            if (xhr.status < 200 || xhr.status >= 300) reject(new LoomApiError(xhr.status, String(data.error ?? `http_${xhr.status}`)));
            else resolve(data as unknown as { attachmentId: string; sizeBytes: number; contentType: string; sha256: string });
          } catch { reject(new LoomApiError(xhr.status, 'invalid_upload_response')); }
        };
        xhr.onerror = () => reject(new Error('network_error'));
        xhr.ontimeout = () => reject(new Error('upload_timeout'));
        const abort = () => xhr.abort();
        xhr.onabort = () => reject(new DOMException('Upload cancelled', 'AbortError'));
        xhr.onloadend = () => input.signal?.removeEventListener('abort', abort);
        input.signal?.addEventListener('abort', abort, { once: true });
        xhr.send(new Uint8Array(input.encryptedBytes));
      });
    }
    // Node test runtime fallback without XHR.
    const result = await this.request<{ attachmentId: string; sizeBytes: number; contentType: string; sha256: string }>('POST', target, undefined, {
      signal: input.signal, rawBody: input.encryptedBytes, contentType: 'application/octet-stream',
      extraHeaders: { 'X-Loom-Conversation': input.conversationId, 'X-Loom-Encrypted-Content-Type': input.contentType }, bodySha256Hex: bodySha256, timeoutMs: 300_000,
    });
    return result;
  }

  async downloadAttachment(attachmentId: string): Promise<Uint8Array<ArrayBuffer>> {
    if (!/^att_[a-f0-9]{64}$/.test(attachmentId)) throw new Error('Invalid attachment id');
    const response = await fetch(this.url(`/api/v1/attachments/${attachmentId}`), { redirect: 'error', signal: AbortSignal.timeout(120_000) });
    if (!response.ok) throw new LoomApiError(response.status, 'attachment_not_found');
    return new Uint8Array(await response.arrayBuffer());
  }
}
