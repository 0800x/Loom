import { clearMusicHistory } from './playback';
import { PrivateCache } from './privateCache';
import { currentSlot as pushSlot, dismissAlerts } from './accounts';
import {mediaKind,isMusic,inspectMedia,voiceBars,recordingPeaks,recordingDuration,audioDuration} from './media';
import {
  DIRECT_PROTOCOL, SELF_PROTOCOL, createDeviceBundle, createDeviceLinkIds,
  createDeviceKeyMaterial, createNewIdentity, decodeMessageContent, decryptDirectEnvelope, decryptMediaBytes,
  decryptSelfEnvelope, deriveIdentityFromEntropy, deviceLinkTokenHash, encodeMessageContent,
  encryptDirectEnvelope, encryptMediaBytes, encryptSelfEnvelope, formatDeviceLinkQr, identityFromMnemonic,
  inspectDirectEnvelope, mnemonicForEntropy, openDeviceLinkPackage, parseDeviceLinkQr, sealDeviceLinkPackage,
  verifyDeviceBundle, type DeviceBundle, type DeviceKeyMaterial, type MessageContentDocument,
} from './crypto';
import {
  LoomApi, LoomApiError, normalizeLoomAddress, type ConversationRecord, type ResolvedPeer, type ServerInfo, type SyncEventPayload, type UserProfile,
} from './api';
import {
  createBrowserStore, MemoryStore, VaultRemovedError, type LoomBrowserStore, type OutboxItem, type StoredContact, type StoredSyncEvent, type StoredVault,
} from './storage';
import { fromBase64, randomBytes, toBase64, toBase64Url, utf8 } from './encoding';

export interface ReactionSummary {
  emoji: string;
  count: number;
  own: boolean;
}

export interface VisibleMessage {
  id: string;
  clientId: string;
  conversationId: string;
  senderAddress: string;
  serverOrder: number;
  sortTime: number;
  createdAt: string;
  type: string;
  replyToMessageId: string | null;
  content: MessageContentDocument;
  readable: boolean;
  outgoing: boolean;
  delivery: 'queued' | 'sending' | 'sent' | 'delivered' | 'read' | 'failed';
  reactions: ReactionSummary[];
  ownReaction: string | null;
  edited: boolean;
  error?: string;
  pending?: boolean;
}

export interface ChatListItem {
  id: string;
  kind: 'self' | 'direct' | 'group';
  title: string;
  peerAddress: string | null;
  unreadCount: number;
  isMuted: boolean;
  isPinned: boolean;
  updatedAt: number;
  preview: string;
  previewSender?: string;
  outgoing: boolean;
  lastDelivery?: VisibleMessage['delivery'];
  online: boolean;
  avatarColor: number;
  avatarPng: string | null;
}

export interface GroupDetail {
  id: string;
  title: string;
  epoch: number;
  revision: number;
  sequence: number;
  members: Array<{ accountId: string; deviceId: string; identityId: string; role?: string }>;
}

export interface PresenceInfo { online: boolean; lastSeenAt: string | null }

interface FoldState {
  edits: Map<string, { text: string; senderAddress: string; order: number }>;
  deletes: Map<string, { senderAddress: string; order: number }>;
  reactions: Map<string, Map<string, { emoji: string; order: number }>>;
  typing: Map<string, number>; // senderAddress -> last seen ms
}

interface BaseRecord {
  message: VisibleMessage;
}

const EMPTY_FOLD = (): FoldState => ({ edits: new Map(), deletes: new Map(), reactions: new Map(), typing: new Map() });

export function avatarPaletteIndex(seed: string): number {
  let hash = 0;
  for (let i = 0; i < seed.length; i++) hash = (hash * 31 + seed.charCodeAt(i)) | 0;
  return Math.abs(hash) % 8;
}

export function messagePreview(content: MessageContentDocument, readable = true): string {
  if (!readable) return 'Encrypted message';
  if (content.text.trim()) return content.text;
  const media = content.attachment;
  if (media) {
    switch (mediaKind(media)) {
      case 'image': return media.mime==='image/gif'?'GIF':content.attachment?.sticker ? 'Sticker' : 'Photo';
      case 'video': return media.loopVideo === true ? 'GIF' : 'Video';
      case 'video_note': return 'Video message';
      case 'audio': return isMusic(media) ? String(media.name || 'Audio') : 'Voice message';
      case 'file': return String(media.name || 'File');
      default: return 'Attachment';
    }
  }
  if (content.location) return 'Location';
  return content.control ? 'Message control' : '';
}

export class LoomSession {
  private privateCache?: PrivateCache;
  readonly api = new LoomApi();
  private readonly profileStore: LoomBrowserStore;
  private temporaryStore?: MemoryStore;
  get store(): LoomBrowserStore { return this.temporaryStore ?? this.profileStore; }

  phase: 'loading' | 'auth' | 'approval_pending' | 'ready' = 'loading';
  serverInfo: ServerInfo | null = null;
  nodeVerified = false;
  busy = false;
  busyLabel = '';
  error: string | null = null;
  notice: string | null = null;
  approvalRequest: { requestId: string; username: string; status: string; reason?: string } | null = null;

  vault: StoredVault | null = null;
  get savedSession(){return this.rememberSession;}
  private rememberSession = true;
  selfProfile: UserProfile | null = null;
  conversations: ConversationRecord[] = [];
  contacts: StoredContact[] = [];
  activeConversationId: string | null = null;
  presence: Record<string, PresenceInfo> = {};
  private groupPreviews = new Map<string,VisibleMessage>();
  previewGroup(id:string,last?:VisibleMessage){
    if(!this.vault||this.closed||this.groupPreviews.get(id)?.clientId===last?.clientId)return;
    if(last)this.groupPreviews.set(id,last);else this.groupPreviews.delete(id);
    this.emit();
  }
  groupDetails: Record<string, GroupDetail> = {};
  syncStatus: 'idle' | 'syncing' | 'realtime' | 'reconnecting' | 'offline' = 'idle';
  outboxCount = 0;

  private baseMessages = new Map<string, Map<string, VisibleMessage>>();
  private folds = new Map<string, FoldState>();
  private outbox: OutboxItem[] = [];
  // Plaintext previews live only in memory until the encrypted queue takes over.
  private preparing = new Map<string, VisibleMessage>();
  private prepareTail = Promise.resolve();
  private pendingContent = new Map<string, MessageContentDocument>();
  private deliveryByClient = new Map<string, VisibleMessage['delivery']>();
  private bundleCache = new Map<string, DeviceBundle>();
  private ownDevicesCache: DeviceBundle[] | null = null;
  private ownDevicesFetchedAt = 0;
  private peerCache = new Map<string, { value: ResolvedPeer; expiresAt: number }>();
  private peerNames = new Map<string, string>();
  private pins: Record<string, { identityId: string; publicKey: string }> = {};

  private cursor: string | null = null;
  private lastEventOrder = 0;
  private processedEventIds = new Set<string>();
  private syncPromise: Promise<void> | null = null;
  private syncAgain = false;
  private outboxPromise: Promise<void> | null = null;
  private ws: WebSocket | null = null;
  private wsOpen = false;
  private reconnectTimer: ReturnType<typeof setTimeout> | null = null;
  private reconnectAttempt = 0;
  private presenceTimer: ReturnType<typeof setInterval> | null = null;
  private typingCleanupTimer: ReturnType<typeof setInterval> | null = null;
  private lastTypingSent = new Map<string, number>();
  private ackedClients = new Set<string>();
  private closed = false;
  private initStarted = false;
  private listeners = new Set<() => void>();

  constructor(store?: LoomBrowserStore) {
    this.profileStore = store ?? createBrowserStore();
    this.api.auth = null;
  }

  subscribe(listener: () => void): () => void {
    this.listeners.add(listener);
    return () => this.listeners.delete(listener);
  }

  emit(): void {
    for (const listener of this.listeners) listener();
  }

  private setBusy(busy: boolean, label = ''): void {
    this.busy = busy;
    this.busyLabel = label;
    this.emit();
  }

  setError(message: string | null): void {
    this.error = message;
    this.emit();
  }

  setNotice(message: string | null): void {
    this.notice = message;
    if (message) setTimeout(() => { if (this.notice === message) { this.notice = null; this.emit(); } }, 5000);
    this.emit();
  }

  async init(): Promise<void> {
    if (this.initStarted) return;
    this.initStarted = true;
    try {
      const { info, nodeVerified } = await this.api.fetchServerInfo();
      this.serverInfo = info;
      this.nodeVerified = nodeVerified;
      this.emit();
    } catch (err) {
      this.error = `Cannot reach Loom Node: ${errorText(err)}`;
      this.phase = 'auth';
      this.emit();
      return;
    }
    const vault = await this.store.getVault();
    if (!vault) {
      this.phase = 'auth';
      this.emit();
      return;
    }
    try {
      this.setBusy(true, 'Restoring encrypted session…');
      await this.openVault(vault, true);
    } catch (err) {
      this.error = `Session could not be restored (${errorText(err)}). Sign in again.`;
      this.phase = 'auth';
      this.emit();
    } finally {
      this.setBusy(false);
    }
  }

  private async refreshPublicServerInfo(): Promise<void> {
    const { info, nodeVerified } = await this.api.fetchServerInfo();
    this.serverInfo = info;
    this.nodeVerified = nodeVerified;
  }

  private runtimeOrigin(): string {
    if (typeof window !== 'undefined' && window.location?.origin) return window.location.origin;
    return (this.serverInfo?.endpoint || this.api.baseUrl || 'http://localhost:7483').replace(/\/+$/, '');
  }

  private localDomain(): string {
    return this.serverInfo?.domain || window.location.host;
  }

  async prepareRegistration(username: string, displayName: string, password: string) {
    validateAccountFields(username, displayName, password);
    return createNewIdentity();
  }

  async completeRegistration(input: {
    username: string; displayName: string; password: string; deviceName?: string;
    material: { entropy: Uint8Array<ArrayBuffer>; identity: { identityId: string; publicKey: string; fingerprint: string } };
    mnemonic: string; remember: boolean;
  }): Promise<void> {
    if (!this.nodeVerified) throw new Error('Loom Node signature is not verified. Refusing to send credentials.');
    this.setBusy(true, 'Registering Loom identity…');
    try {
      const username = input.username.trim().toLowerCase();
      const deviceName = (input.deviceName?.trim() || defaultDeviceName()).slice(0, 100);
      const result = await this.api.register({ username, displayName: input.displayName.trim(), password: input.password, deviceName, identity: input.material.identity });
      if (result.requestId && !result.accessToken) {
        // Approval policy: identity is NOT registered on the Node until operator approves.
        this.approvalRequest = { requestId: String(result.requestId), username, status: 'pending' };
        this.phase = 'approval_pending';
        // Keep the derived identity only in module memory via closure callback in UI.
        this.setBusy(false);
        this.emit();
        return;
      }
      const identity = deriveIdentityFromEntropy(input.material.entropy);
      if (!result.accessToken || !result.refreshToken || !result.deviceId) throw new Error('Invalid registration response from Node');
      await this.activateSession({
        accountId: String(result.accountId), deviceId: String(result.deviceId), username,
        address: String(result.address || `@${username}:${this.localDomain()}`), identityEntropy: identity.entropy,
        accessToken: String(result.accessToken), refreshToken: String(result.refreshToken),
        expiresInSeconds: Number(result.accessTokenExpiresInSeconds || 900), deviceName, remember: input.remember,
      });
    } finally {
      this.setBusy(false);
    }
  }

  async checkRegistrationStatus(): Promise<string> {
    if (!this.approvalRequest) return 'unknown';
    const status = await this.api.registrationStatus(this.approvalRequest.requestId);
    this.approvalRequest = { ...this.approvalRequest, status: status.status, reason: status.reason };
    this.emit();
    return status.status;
  }

  backToAuth(message?: string): void {
    this.stopRuntime();
    this.phase = 'auth';
    this.approvalRequest = null;
    if (message !== undefined) this.error = message || null;
    this.emit();
  }

  async loginWithRecovery(input: { username: string; password: string; mnemonic: string; remember: boolean }): Promise<void> {
    if (!this.nodeVerified) throw new Error('Loom Node signature is not verified. Refusing to send credentials.');
    const identity = identityFromMnemonic(input.mnemonic);
    this.setBusy(true, 'Signing in and publishing device keys…');
    try {
      const deviceName = defaultDeviceName();
      const login = await this.api.login({ username: input.username, password: input.password, deviceName });
      if (login.identityId !== identity.identity.identityId) {
        throw new Error('This recovery phrase belongs to a different Loom identity than this account. Nothing was overwritten.');
      }
      await this.activateSession({
        accountId: login.accountId, deviceId: login.deviceId, username: login.username,
        address: login.address, identityEntropy: identity.entropy, accessToken: login.accessToken,
        refreshToken: login.refreshToken, expiresInSeconds: login.accessTokenExpiresInSeconds,
        deviceName, remember: input.remember,
      });
    } finally {
      this.setBusy(false);
    }
  }

  async loginWithDeviceLink(input: { username: string; password: string; qrPayload: string; remember: boolean }): Promise<void> {
    if (!this.nodeVerified) throw new Error('Loom Node signature is not verified. Refusing to send credentials.');
    const qr = parseDeviceLinkQr(input.qrPayload);
    const localDomain = this.localDomain().toLowerCase();
    const endpointHost = this.serverInfo ? new URL(this.serverInfo.endpoint).host.toLowerCase() : window.location.host.toLowerCase();
    if (qr.homeNode !== localDomain && qr.homeNode !== endpointHost) {
      throw new Error(`This link QR belongs to ${qr.homeNode}, not this Home Node (${localDomain}).`);
    }
    this.setBusy(true, 'Linking this browser to your Loom identity…');
    try {
      const login = await this.api.login({ username: input.username, password: input.password, deviceName: defaultDeviceName() });
      const redemption = await this.api.redeemDeviceLink(login.accessToken, qr.linkId, qr.token);
      if (redemption.identityId !== login.identityId) throw new Error('Linked identity does not match the signed-in account');
      const pkg = await openDeviceLinkPackage({
        envelope: redemption.payload, linkId: qr.linkId, encryptionSecret: qr.encryptionSecret,
        expectedIdentityId: login.identityId, sourceDeviceId: redemption.sourceDeviceId,
      });
      const identity = deriveIdentityFromEntropy(pkg.recoveryEntropy);
      if (identity.identity.identityId !== login.identityId) throw new Error('Transferred recovery key does not match account identity');
      await this.activateSession({
        accountId: login.accountId, deviceId: login.deviceId, username: login.username,
        address: login.address, identityEntropy: identity.entropy, accessToken: login.accessToken,
        refreshToken: login.refreshToken, expiresInSeconds: login.accessTokenExpiresInSeconds,
        deviceName: defaultDeviceName(), remember: input.remember,
        historicalDevices: { [redemption.sourceDeviceId]: toBase64(pkg.sourceAgreementSecret) },
      });
      try { await this.api.completeDeviceLink(qr.linkId); } catch { /* link already active and usable */ }
    } finally {
      this.setBusy(false);
    }
  }

  private async activateSession(input: {
    accountId: string; deviceId: string; username: string; address: string; identityEntropy: Uint8Array;
    accessToken: string; refreshToken: string; expiresInSeconds: number; deviceName: string; remember: boolean;
    historicalDevices?: Record<string, string>;
  }): Promise<void> {
    const identity = deriveIdentityFromEntropy(input.identityEntropy);
    const device = createDeviceKeyMaterial();
    const bundle = createDeviceBundle({
      identityEntropy: identity.entropy, identityId: identity.identity.identityId,
      deviceId: input.deviceId, deviceName: input.deviceName, device,
    });
    await this.api.publishDeviceBundle(bundle, input.accessToken, input.deviceId, device.signingSeed);

    const vault: StoredVault = {
      accountId: input.accountId, deviceId: input.deviceId, username: input.username.toLowerCase(),
      address: input.address, homeNode: this.localDomain(), identityId: identity.identity.identityId,
      identityEntropy: toBase64(identity.entropy), signingSeed: toBase64(device.signingSeed),
      agreementSecret: toBase64(device.agreementSecret), bundle,
      accessToken: input.accessToken, refreshToken: input.refreshToken,
      accessTokenExpiresAtMs: Date.now() + input.expiresInSeconds * 1000,
      historicalDevices: input.historicalDevices,
    };
    // A temporary login must not reset a remembered cursor or persist a new
    // device journal, sync history, contact cache or outbox in the profile.
    this.temporaryStore = input.remember ? undefined : new MemoryStore();
    this.rememberSession = input.remember;
    if (input.remember) {
      await this.store.clearEvents(input.accountId);
      await this.store.kvDelete(`cursor:${input.accountId}`);
      await this.store.setVault(vault);
    }

    await this.openVault(vault, input.remember, true);
  }

  private async openVault(vault: StoredVault, remember: boolean, resetRuntime = false): Promise<void> {
    this.stopRuntime();
    this.vault = vault;
    this.rememberSession = remember;
    this.closed = false;
    const historical = Object.entries(vault.historicalDevices ?? {}).map(([deviceId, secret]) => ({ deviceId, agreementSecret: fromBase64(secret) }));
    this.historicalKeys = historical;

    this.api.setAuth({
      accountId: vault.accountId, deviceId: vault.deviceId, accessToken: vault.accessToken, refreshToken: vault.refreshToken,
      accessTokenExpiresAtMs: vault.accessTokenExpiresAtMs, signingSeed: fromBase64(vault.signingSeed),
      onTokensUpdated: async (tokens) => {
        if (this.vault !== vault) return;
        if (this.rememberSession) {
          try {
            await this.store.updateVaultTokens(vault, tokens);
          } catch (error) {
            if (error instanceof VaultRemovedError && this.vault === vault) this.onAccountWiped();
            throw error;
          }
        }
        if (this.vault === vault) Object.assign(vault, tokens);
      },
    });

    this.resetInMemoryState();
    const cache = this.privateCache = new PrivateCache(this.store, vault, () => !this.closed && this.vault === vault);
    this.contacts = (await cache.read<StoredContact[]>('contacts')) ?? [];
    this.pins = (await cache.read<Record<string, { identityId: string; publicKey: string }>>('pins')) ?? {};
    const cachedBundles = (await cache.read<DeviceBundle[]>('bundles')) ?? [];
    for (const b of cachedBundles) this.bundleCache.set(b.deviceId, b);
    this.outbox = (await this.store.kvGet<OutboxItem[]>(`outbox:${vault.accountId}`)) ?? [];
    this.outboxCount = this.outbox.filter((item) => !item.permanentError).length;
    const names = (await cache.read<Record<string, string>>('names')) ?? {};
    this.peerNames = new Map(Object.entries(names));
    for (const contact of this.contacts) this.peerNames.set(contact.address.toLowerCase(), contact.displayName);
    this.cursor = await this.store.kvGet<string>(`cursor:${vault.accountId}`);

    if (this.closed || this.vault !== vault) return;
    this.phase = 'ready';
    this.syncStatus = 'syncing';
    this.emit();

    // Rebuild plaintext views in memory from stored ciphertext events only.
    const stored = await this.store.getEvents(vault.accountId);
    for (const event of stored) {
      if (this.closed || this.vault !== vault) return;
      await this.applyStoredEvent(event,true);
    }
    if (this.closed || this.vault !== vault) return;
    this.emit();

    const profile = await this.api.getProfile().catch(() => null);
    if (this.closed || this.vault !== vault) return;
    this.selfProfile = profile;
    await this.syncNow();
    if (this.closed || this.vault !== vault) return;
    void this.loadOwnDevices(true);
    await this.flushOutbox();
    if (this.closed || this.vault !== vault) return;
    this.connectRealtime();
    if(typeof window!=='undefined'){
      window.addEventListener('online',this.resume);
      document.addEventListener('visibilitychange',this.resume);
    }
    this.presenceTimer = setInterval(() => {
      if(!this.wsOpen)void this.syncNow();
      if (this.activeConversationId && (typeof document === 'undefined' || document.visibilityState !== 'hidden')) void this.refreshPresence(this.activeConversationId);
    }, 30_000);
    this.typingCleanupTimer = setInterval(() => {
      const now = Date.now();
      let changed=false;
      for(const fold of this.folds.values()){
        for(const [sender,at] of fold.typing)if(now-at>=6000){fold.typing.delete(sender);changed=true;}
      }
      if(changed)this.emit();
    }, 750);
  }

  private historicalKeys: Array<{ deviceId: string; agreementSecret: Uint8Array }> = [];

  private resetInMemoryState(): void {
    this.groupPreviews.clear();
    this.groupDetails = {};
    this.preparing.clear();
    this.prepareTail = Promise.resolve();
    this.pendingContent.clear();
    this.peerNames.clear();
    this.peerCache.clear();
    this.bundleCache.clear();
    this.ownDevicesCache = null;
    this.presence = {};
    this.ackedClients.clear();
    this.pins = {};
    if (this.ackTimer) clearTimeout(this.ackTimer);
    this.ackTimer = null;
    this.pendingAck = null;
    this.baseMessages = new Map();
    this.folds = new Map();
    this.deliveryByClient.clear();
    this.processedEventIds.clear();
    this.lastEventOrder = 0;
  }

  async logout(wipeLocalData = true): Promise<void> {
    if (typeof localStorage !== 'undefined') {
      const slot = pushSlot();
      const pushKey = 'loom.web.'+slot+'.push';
      if (localStorage.getItem(pushKey) === '1') {
        await this.api.request('POST','/api/v1/web/push',{subscription:null},{timeoutMs:4000}).catch(()=>{});
        localStorage.removeItem(pushKey);
      }
      void dismissAlerts(slot);
    }
    const departing = this.vault;
    this.clearLocalSession();
    if (wipeLocalData && departing) {
      await this.store.wipeAccount(departing.accountId, departing.deviceId);
      if (this.rememberSession) clearMusicHistory(departing.accountId);
    }
    this.phase = 'auth';
    await this.refreshPublicServerInfo().catch(() => {});
    this.emit();
  }

  // Other tabs have already lost their persisted session. Drop playback
  // and in-memory credentials without issuing a second wipe or network call.
  onAccountWiped() {
    if (!this.rememberSession || !this.vault) return;
    const accountId = this.vault.accountId;
    this.clearLocalSession();
    clearMusicHistory(accountId);
    this.phase = 'auth';
    this.emit();
  }

  private clearLocalSession() {
    this.error = null;
    this.stopRuntime();
    this.api.setAuth(null);
    this.vault = null;
    this.privateCache = undefined;
    if (typeof window !== 'undefined') window.dispatchEvent(new Event('loom-session-cleared'));
    this.historicalKeys = [];
    this.selfProfile = null;
    this.contacts = [];
    this.conversations = [];
    this.activeConversationId = null;
    this.outbox = [];
    this.outboxCount = 0;
    this.resetInMemoryState();
  }

  private retryTimer?:ReturnType<typeof setTimeout>;
  private resume=()=>{
    if(this.closed||!this.vault||document.hidden||!navigator.onLine)return;
    if(this.retryTimer)clearTimeout(this.retryTimer);
    this.retryTimer=undefined;
    void this.syncNow();
    this.scheduleOutboxFlush();
    if(!this.ws)this.connectRealtime();
  };

  private stopRuntime(): void {
    if(typeof window!=='undefined'){
      window.removeEventListener('online',this.resume);
      document.removeEventListener('visibilitychange',this.resume);
    }
    if(this.retryTimer)clearTimeout(this.retryTimer);
    this.retryTimer=undefined;
    this.lastTypingSent.clear();
    this.closed = true;
    this.syncPromise = this.outboxPromise = null;
    this.syncAgain = false;
    if (this.ws) { try { this.ws.close(1000, 'session closed'); } catch { /* ignore */ } this.ws = null; }
    this.wsOpen = false;
    if (this.reconnectTimer) clearTimeout(this.reconnectTimer);
    if (this.presenceTimer) clearInterval(this.presenceTimer);
    if (this.typingCleanupTimer) clearInterval(this.typingCleanupTimer);
    this.reconnectTimer = this.presenceTimer = this.typingCleanupTimer = null;
  }

  async resyncHistory(): Promise<void> {
    if (!this.vault) return;
    this.setBusy(true, 'Re-downloading and decrypting encrypted history…');
    try {
      this.baseMessages.clear();
      this.folds.clear();
      this.processedEventIds.clear();
      this.deliveryByClient.clear();
      this.lastEventOrder = 0;
      this.cursor = null;
      await this.store.clearEvents(this.vault.accountId);
      await this.store.kvSet(`cursor:${this.vault.accountId}`, '');
      await this.syncNow();
      this.setNotice('History resynced from your Loom Node');
    } finally {
      this.setBusy(false);
    }
  }

  async syncNow(): Promise<void> {
    if (!this.vault || this.closed || this.phase !== 'ready') return;
    if (this.syncPromise) {
      this.syncAgain = true;
      return this.syncPromise;
    }
    const promise = this.runSyncLoop();
    this.syncPromise = promise;
    try { await promise; } finally { if (this.syncPromise === promise) this.syncPromise = null; }
  }

  private async runSyncLoop(): Promise<void> {
    const owner = this.vault;
    if (!owner) return;
    const stale = () => this.closed || owner !== this.vault;
    this.syncStatus = 'syncing';
    this.emit();
    let pages = 0;
    try {
      do {
        this.syncAgain = false;
        let hasMore = false;
        do {
          const page = await this.api.sync(this.cursor, 200);
          if (stale()) return;
          hasMore = page.hasMore;
          const stored: StoredSyncEvent[] = page.events.map((ev) => ({
            accountId: this.vault!.accountId, order: ev.order, eventId: ev.eventId, kind: ev.kind, payload: ev.payload,
          }));
          await this.store.putEvents(this.vault!.accountId, stored);
          if (stale()) return;
          for (const item of stored) {
            if (item.order <= this.lastEventOrder || this.processedEventIds.has(item.eventId)) continue;
            await this.applyStoredEvent(item);
            if (stale()) return;
          }
          this.cursor = page.nextCursor || null;
          if (this.vault) await this.store.kvSet(`cursor:${this.vault.accountId}`, this.cursor ?? '');
          if (stale()) return;
          if (++pages >= 100) break; // Bound single foreground pass; schedule another if still behind.
        } while (hasMore);
        if (pages >= 100) {
          this.syncAgain ||= hasMore;
          break;
        }
      } while (this.syncAgain && !this.closed);

      const list = await this.api.listConversations();
      if (stale()) return;
      this.conversations = list;
      void this.resolveConversationNames();
      this.scheduleOutboxFlush();
      this.syncStatus = this.wsOpen ? 'realtime' : 'idle';
      this.emit();
      // Also catch notifications that arrived during listConversations().
      if (this.syncAgain) setTimeout(() => { if (!stale()) void this.syncNow(); }, 100);
    } catch (err) {
      if (stale()) return;
      this.syncStatus = this.wsOpen ? 'realtime' : 'offline';
      if (err instanceof LoomApiError && err.status === 401) {
        this.setError('Session expired and could not be refreshed. Your encrypted local cache is unchanged; please sign in again.');
      }
      this.emit();
    }
  }

  private async applyStoredEvent(event: StoredSyncEvent, replay=false): Promise<void> {
    if (event.order <= this.lastEventOrder || this.processedEventIds.has(event.eventId)) return;
    this.processedEventIds.add(event.eventId);
    if (this.processedEventIds.size > 50_000) {
      const first = this.processedEventIds.values().next().value as string | undefined;
      if (first) this.processedEventIds.delete(first);
    }
    if (event.kind === 'message.created') await this.applyIncomingMessage(event.payload, event.order,replay);
    else if (event.kind === 'message.delivered' || event.kind === 'message.read') {
      const clientId = String(event.payload.clientId ?? '');
      const target = this.findMessageByClientId(String(event.payload.conversationId ?? ''), clientId);
      if (target) {
        const next = event.kind === 'message.read' ? 'read' : target.delivery === 'read' ? 'read' : 'delivered';
        this.deliveryByClient.set(clientId, next);
        target.delivery = next;
      }
    }
    if (event.order > this.lastEventOrder) this.lastEventOrder = event.order;
  }

  private findMessageByClientId(conversationId: string, clientId: string): VisibleMessage | undefined {
    if (conversationId) return this.baseMessages.get(conversationId)?.get(clientId);
    for (const map of this.baseMessages.values()) { const found = map.get(clientId); if (found) return found; }
    return undefined;
  }

  private conversationKind(conversationId: string, protocolVersion?: string): 'self' | 'direct' | 'group' {
    if (protocolVersion === SELF_PROTOCOL) return 'self';
    const found = this.conversations.find((c) => c.id === conversationId);
    if (found?.kind === 'self' || found?.kind === 'group') return found.kind;
    return 'direct';
  }

  private async applyIncomingMessage(payload: SyncEventPayload, eventOrder: number,replay:boolean): Promise<void> {
    const conversationId = String(payload.conversationId ?? '');
    const clientId = String(payload.clientId ?? '');
    const senderAddress = String(payload.senderAddress ?? '');
    const id = String(payload.id ?? clientId);
    if (!conversationId || !clientId || !payload.ciphertext || !payload.protocolVersion) return;

    const owner = this.vault;
    const own = this.vault != null && senderAddress.toLowerCase() === this.vault.address.toLowerCase();
    this.foldFor(conversationId).typing.delete(senderAddress.toLowerCase());
    const base: VisibleMessage = {
      id, clientId, conversationId, senderAddress,
      serverOrder: Number(payload.serverOrder ?? 0),
      sortTime: Date.parse(String(payload.createdAt ?? '')) || eventOrder,
      createdAt: String(payload.createdAt ?? new Date().toISOString()),
      type: String(payload.type ?? 'text'), replyToMessageId: payload.replyToMessageId ?? null,
      content: { text: '' }, rawText: '', readable: true, outgoing: own,
      delivery: this.deliveryByClient.get(clientId) ?? (own ? 'sent' : 'delivered'),
      reactions: [], ownReaction: null, edited: false,
    } as VisibleMessage & { rawText: string };

    try {
      const kind = this.conversationKind(conversationId, payload.protocolVersion);
      let plaintext: string;
      if (kind === 'self' && payload.protocolVersion === SELF_PROTOCOL) {
        plaintext = await decryptSelfEnvelope({
          entropy: fromBase64(this.vault!.identityEntropy), identityId: this.vault!.identityId,
          conversationId, envelope: payload.ciphertext,
        });
      } else if (payload.protocolVersion === DIRECT_PROTOCOL) {
        const header = inspectDirectEnvelope(payload.ciphertext);
        const senderBundle = await this.findSenderBundle(senderAddress, header.senderIdentityId, header.senderDeviceId);
        if (!senderBundle) throw new Error('Sender device key unavailable');
        const opened = await decryptDirectEnvelope({
          envelope: payload.ciphertext, expectedSenderAddress: senderAddress, expectedReplyToMessageId: payload.replyToMessageId ?? null,
          localIdentityId: this.vault!.identityId, localDeviceId: this.vault!.deviceId,
          agreementSecret: fromBase64(this.vault!.agreementSecret), historicalDevices: this.historicalKeys,
          senderSigningPublicKeyBase64: senderBundle.signingPublicKey,
        });
        plaintext = opened.text;
      } else {
        throw new Error('Unsupported protocol version');
      }
      base.content = decodeMessageContent(plaintext);
      base.readable = true;
    } catch (err) {
      base.content = { text: 'Unable to decrypt on this device' };
      base.readable = false;
      base.error = errorText(err);
    }

    if (this.closed || owner !== this.vault) return;
    if (base.type === 'system' || base.content.control) {
      const control = base.content.control;
      if(control?.op==='typing'){
        const at=Date.parse(String(payload.createdAt));
        const elapsed=Date.now()-at;
        if(!replay&&!own&&elapsed>=-1000&&elapsed<6000){
          this.foldFor(conversationId).typing.set(senderAddress.toLowerCase(),Math.min(at,Date.now()));
          this.emit();
        }
        return;
      }
      if (control && base.readable) this.applyControl(conversationId, senderAddress, control, eventOrder);
      return;
    }
    if (!this.baseMessages.has(conversationId)) this.baseMessages.set(conversationId, new Map());
    this.baseMessages.get(conversationId)!.set(clientId, base);

    if (!own) {
      this.ackedClients.add(clientId);
      if (!this.pendingAck) this.pendingAck = [];
      this.pendingAck.push(clientId);
      this.scheduleAckFlush();
    }
  }

  private pendingAck: string[] | null = null;
  private ackTimer: ReturnType<typeof setTimeout> | null = null;

  private scheduleAckFlush(): void {
    if (this.ackTimer) return;
    this.ackTimer = setTimeout(() => {
      this.ackTimer = null;
      const ids = (this.pendingAck ?? []).splice(0, 50);
      if (!ids.length) return;
      this.api.acknowledgeReceived(ids).catch(() => {});
      if ((this.pendingAck?.length ?? 0) > 0) this.scheduleAckFlush();
    }, 400);
  }

  private applyControl(conversationId: string, senderAddress: string, control: Record<string, unknown>, order: number): void {
    const op = control.op;
    const target = control.target;
    if (typeof target !== 'string' || !target) return;
    const fold = this.foldFor(conversationId);
    if (op === 'react' && typeof control.emoji === 'string' && control.emoji.length <= 24 && !/[\s<>]/.test(control.emoji)) {
      let map = fold.reactions.get(target);
      if (!map) fold.reactions.set(target, map = new Map());
      const prev = map.get(senderAddress.toLowerCase());
      if (!prev || order >= prev.order) map.set(senderAddress.toLowerCase(), { emoji: control.emoji, order });
    } else if (op === 'edit' && typeof control.text === 'string' && control.text.trim() && control.text.length <= 32_000) {
      const prev = fold.edits.get(target);
      if (!prev || order >= prev.order) fold.edits.set(target, { text: control.text.trim(), senderAddress: senderAddress.toLowerCase(), order });
    } else if (op === 'delete') {
      const prev = fold.deletes.get(target);
      if (!prev || order >= prev.order) fold.deletes.set(target, { senderAddress: senderAddress.toLowerCase(), order });
    }
    this.emit();
  }

  private foldFor(conversationId: string): FoldState {
    let fold = this.folds.get(conversationId);
    if (!fold) this.folds.set(conversationId, fold = EMPTY_FOLD());
    return fold;
  }

  private async findSenderBundle(senderAddress: string, senderIdentityId: string, senderDeviceId: string): Promise<DeviceBundle | null> {
    if (senderIdentityId === this.vault?.identityId) {
      const own = await this.loadOwnDevices(false);
      const match = own.find((d) => d.deviceId === senderDeviceId);
      if (match) return match;
    }
    const cached = this.bundleCache.get(senderDeviceId);
    if (cached && cached.identityId === senderIdentityId) return cached;
    try {
      const peer = await this.resolvePeer(senderAddress, true);
      return peer.devices.find((d) => d.deviceId === senderDeviceId) ?? null;
    } catch {
      return null;
    }
  }

  async loadOwnDevices(force = false): Promise<DeviceBundle[]> {
    if (!this.vault) return [];
    if (!force && this.ownDevicesCache && Date.now() - this.ownDevicesFetchedAt < 120_000) return this.ownDevicesCache;
    const result = await this.api.listIdentityDevices(this.vault.identityId);
    for (const bundle of result.devices) verifyDeviceBundle(bundle, this.vault.identityId, this.ownIdentityPublicKey());
    this.ownDevicesCache = result.devices;
    this.ownDevicesFetchedAt = Date.now();
    for (const b of result.devices) this.bundleCache.set(b.deviceId, b);
    await this.persistBundleCache();
    return result.devices;
  }

  private ownIdentityPublicKey(): string {
    // Bundle's identitySignature was verified against this identity at creation; public key derived from entropy.
    return toBase64(deriveIdentityFromEntropy(fromBase64(this.vault!.identityEntropy)).publicKey);
  }

  peerPhoto(address?:string|null){
    const png=address&&this.peerCache.get(address.toLowerCase())?.value.avatar?.png;
    return png?'data:image/png;base64,'+png:null;
  }

  async resolvePeer(addressInput: string, force = false): Promise<ResolvedPeer> {
    const address = normalizeLoomAddress(addressInput, this.localDomain());
    const key = address.toLowerCase();
    const cached = this.peerCache.get(key);
    if (!force && cached && cached.expiresAt > Date.now()) return cached.value;
    const resolved = await this.api.resolveUser(address);
    const pin = this.pins[key];
    if (pin && (pin.identityId !== resolved.identityId || pin.publicKey !== resolved.identityPublicKey)) {
      throw new Error(`Security warning: Loom identity key for ${resolved.address} changed. Sending is blocked until you verify this contact.`);
    }
    if (!pin) {
      this.pins[key] = { identityId: resolved.identityId, publicKey: resolved.identityPublicKey };
      if (this.vault) await this.privateCache!.write('pins', this.pins);
    }
    this.peerCache.set(key, { value: resolved, expiresAt: Date.now() + 120_000 });
    this.peerNames.set(key, resolved.displayName);
    if (this.vault) await this.privateCache!.write('names', Object.fromEntries(this.peerNames));
    for (const b of resolved.devices) this.bundleCache.set(b.deviceId, b);
    await this.persistBundleCache();
    return resolved;
  }

  private async persistBundleCache(): Promise<void> {
    if (!this.vault) return;
    const all = [...this.bundleCache.values()].slice(-512);
    await this.privateCache!.write('bundles', all);
  }

  private async resolveConversationNames(): Promise<void> {
    const missing = this.conversations
      .filter((c) => c.kind === 'direct' && c.peerAddress && !this.peerNames.has(c.peerAddress.toLowerCase()) && !this.contacts.some((ct) => ct.address.toLowerCase() === c.peerAddress!.toLowerCase()))
      .slice(0, 12);
    await Promise.all(missing.map(async (c) => {
      try { await this.resolvePeer(c.peerAddress!); } catch { /* keep address label */ }
    }));
    if (missing.length) this.emit();
  }

  // --- Outbox, encryption and sending ---------------------------------------

  private async buildEnvelope(conversationId: string, plaintext: string, replyToMessageId?: string | null): Promise<{ ciphertext: string; protocolVersion: string }> {
    if (!this.vault) throw new Error('Not signed in');
    const kind = this.conversationKind(conversationId);
    if (kind === 'group') throw new Error('MLS group encryption is not yet available in Loom Web.');
    if (kind === 'self') {
      return { ciphertext: await encryptSelfEnvelope({ entropy: fromBase64(this.vault.identityEntropy), identityId: this.vault.identityId, conversationId, plaintext }), protocolVersion: SELF_PROTOCOL };
    }
    const conversation = this.conversations.find((c) => c.id === conversationId);
    const peerAddress = conversation?.peerAddress ?? this.peerAddressForConversation(conversationId);
    if (!peerAddress) throw new Error('Conversation peer address is unavailable');
    const peer = await this.resolvePeer(peerAddress);
    if (!peer.devices.length) throw new Error('Recipient has no active Loom devices');
    const own = await this.loadOwnDevices(false);
    const ciphertext = await encryptDirectEnvelope({
      plaintext, senderAddress: this.vault.address, senderIdentityId: this.vault.identityId, senderDeviceId: this.vault.deviceId,
      senderSigningSeed: fromBase64(this.vault.signingSeed), recipientDevices: [...peer.devices, ...own],
      replyToMessageId: replyToMessageId ?? null,
    });
    return { ciphertext, protocolVersion: DIRECT_PROTOCOL };
  }

  private peerAddressForConversation(conversationId: string): string | null {
    const base = this.baseMessages.get(conversationId);
    if (base) {
      for (const m of base.values()) {
        if (m.senderAddress.toLowerCase() !== this.vault?.address.toLowerCase()) return m.senderAddress;
      }
    }
    return null;
  }

  private async enqueue(conversationId: string, plaintext: string, type: 'text' | 'system', replyToMessageId: string | null, previewDoc: MessageContentDocument): Promise<string> {
    if (!this.vault) throw new Error('Not signed in');
    if (type !== 'system' && !plaintext.trim()) throw new Error('Message cannot be empty');
    if (this.conversationKind(conversationId) === 'group') throw new Error('MLS group messaging is not yet supported in Loom Web.');
    const owner = this.vault;
    const queuedAt = Date.now();
    const clientId = `c-${queuedAt}-${toBase64Url(randomBytes(12))}`;
    this.lastTypingSent.delete(conversationId);
    if (type !== 'system') {
      this.preparing.set(clientId, {
        id: 'local:' + clientId, clientId, conversationId, senderAddress: owner.address,
        serverOrder: 0, sortTime: queuedAt, createdAt: new Date(queuedAt).toISOString(),
        type, replyToMessageId, content: previewDoc, readable: true, outgoing: true,
        delivery: 'queued', reactions: [], ownReaction: null, edited: false, pending: true,
      });
    }
    // Preserve submission order even when peer resolution takes a network round trip.
    const prepare = this.prepareTail.then(async () => {
      if (this.closed || owner !== this.vault) throw new Error('Session changed');
      const envelope = await this.buildEnvelope(conversationId, plaintext, replyToMessageId);
      if (this.closed || owner !== this.vault) throw new Error('Session changed');
      const item: OutboxItem = {
        conversationId, clientId, type, ...envelope, replyToMessageId,
        metadata: {}, queuedAt, attempts: 0,
      };
      this.outbox.push(item);
      if (type !== 'system') this.pendingContent.set(clientId, previewDoc);
      this.deliveryByClient.set(clientId, 'queued');
      this.preparing.delete(clientId);
      try {
        await this.persistOutbox();
      } catch (err) {
        this.outbox = this.outbox.filter(entry => entry !== item);
        this.outboxCount = this.outbox.filter(entry => !entry.permanentError).length;
        this.pendingContent.delete(clientId);
        this.deliveryByClient.delete(clientId);
        throw err;
      }
    });
    this.prepareTail = prepare.catch(() => {});
    this.emit();
    try {
      await prepare;
    } finally {
      this.preparing.delete(clientId);
      this.emit();
    }
    if (owner === this.vault) this.scheduleOutboxFlush();
    return clientId;
  }

  async sendText(conversationId: string, text: string, reply?: VisibleMessage | null): Promise<void> {
    const trimmed = text.trim();
    if (!trimmed || trimmed.length > 32_000) throw new Error('Message must be 1–32,000 characters');
    const quote = reply ? { clientId: reply.clientId, text: messagePreview(reply.content, reply.readable).slice(0, 1024), sender: reply.senderAddress } : undefined;
    const doc: MessageContentDocument = quote ? { text: trimmed, reply: quote } : { text: trimmed };
    const plaintext = quote ? encodeMessageContent(doc) : trimmed;
    const replyId = reply && !reply.id.startsWith('local:') ? reply.id : null;
    await this.enqueue(conversationId, plaintext, 'text', replyId, doc);
  }

  async sendFile(conversationId: string, file: File, caption: string, reply?: VisibleMessage | null, onProgress?: (fraction: number) => void,
    signal?: AbortSignal, album?: { albumId: string; albumIndex: number; albumCount: number }): Promise<void> {
    signal?.throwIfAborted();
    if (!this.serverInfo) throw new Error('Server info unavailable');
    const maxMedia = Math.min(128 * 1024 * 1024, this.serverInfo.limits.maxMediaBytes || 32 * 1024 * 1024);
    if (file.size < 1 || file.size > maxMedia) throw new Error(`File size must be between 1 byte and ${(maxMedia / 1048576).toFixed(1)} MiB`);
    const {mime,kind,music}=await inspectMedia(file);
    const duration = recordingDuration(file) ?? (kind === "audio" ? audioDuration(file,mime) : undefined);
    const dimensions = kind === 'image' ? await imageDimensions(file).catch(() => ({})) : {};
    signal?.throwIfAborted();
    const encrypted = await encryptMediaBytes(new Uint8Array(await file.arrayBuffer()));
    signal?.throwIfAborted();
    const receipt = await this.api.uploadEncryptedAttachment({
      signal, encryptedBytes: encrypted.bytes, conversationId, contentType: mime || 'application/octet-stream', onProgress,
    });
    signal?.throwIfAborted();
    const media: Record<string, unknown> = {
      kind, ...album,
      ...(kind === 'audio' && !music && recordingPeaks.has(file)
        ? { waveform: voiceBars(recordingPeaks.get(file), 32) } : {}),
      url: new URL(`/api/v1/attachments/${receipt.attachmentId}`, this.serverInfo.endpoint).href,
      key: encrypted.key,
      bytes: file.size,
      ...(kind==='audio'?{music,durationMs:await duration}:{}),
      ...(kind==='video_note'?{durationMs:await duration}:{}),
      ...((kind === 'video' || kind === 'video_note') && ['video/mp4','video/webm','video/quicktime','video/x-matroska'].includes(mime) ? {videoMime:mime} : {}),
      ...dimensions,
      ...(kind === 'file' || kind === 'audio' ? { name: file.name.slice(0, 200) } : {}),
      ...((kind === 'image' && ['image/gif', 'image/webp', 'image/png', 'image/jpeg'].includes(mime)) ? { mime } : {}),
    };
    signal?.throwIfAborted();
    const quote = reply ? { clientId: reply.clientId, text: messagePreview(reply.content, reply.readable).slice(0, 1024), sender: reply.senderAddress } : undefined;
    const doc: MessageContentDocument = { text: caption.trim(), ...(quote ? { reply: quote } : {}), attachment: media };
    if(this.conversationKind(conversationId)==='group'){
      const {withMLS}=await import('./mls');
      return withMLS(this,m=>m.send(conversationId,doc));
    }
    await this.enqueue(conversationId, encodeMessageContent(doc), 'text', reply && !reply.id.startsWith('local:') ? reply.id : null, doc);
  }

  async sendLocation(conversationId: string, lat: number, lon: number): Promise<void> {
    if (!Number.isFinite(lat) || !Number.isFinite(lon) || Math.abs(lat) > 90 || Math.abs(lon) > 180) throw new Error('Invalid location coordinates');
    const doc: MessageContentDocument = { text: '', location: { lat, lon, at: Date.now() } };
    await this.enqueue(conversationId, encodeMessageContent(doc), 'text', null, doc);
  }

  async sendControl(conversationId: string, control: Record<string, unknown>): Promise<void> {
    const doc: MessageContentDocument = { text: '', control };
    await this.enqueue(conversationId, encodeMessageContent(doc), 'system', null, doc);
  }

  async reactToMessage(message: VisibleMessage, emoji: string): Promise<void> {
    const current = message.ownReaction;
    const next = current === emoji ? '' : emoji;
    this.applyControlOptimistic(message.conversationId, controlReact(message.clientId, next));
    await this.sendControl(message.conversationId, controlReact(message.clientId, next));
  }

  private applyControlOptimistic(conversationId: string, control: Record<string, unknown>): void {
    if (this.vault) this.applyControl(conversationId, this.vault.address, control, Date.now());
  }

  async editMessage(message: VisibleMessage, newText: string): Promise<void> {
    if (!message.outgoing) throw new Error('Only your own messages can be edited');
    const text = newText.trim();
    if (!text || text.length > 32_000) throw new Error('Edited text must be 1–32,000 characters');
    this.applyControlOptimistic(message.conversationId, { op: 'edit', target: message.clientId, text });
    await this.sendControl(message.conversationId, { op: 'edit', target: message.clientId, text });
  }

  async deleteMessage(message: VisibleMessage): Promise<void> {
    if (!message.outgoing) throw new Error('Only your own messages can be deleted for everyone');
    this.applyControlOptimistic(message.conversationId, { op: 'delete', target: message.clientId });
    await this.sendControl(message.conversationId, { op: 'delete', target: message.clientId });
  }

  async sendTyping(conversationId: string): Promise<void> {
    if (!this.vault || !this.wsOpen || this.outboxCount || this.preparing.size ||
        this.activeConversationId !== conversationId || this.conversationKind(conversationId) !== 'direct' ||
        (typeof document !== 'undefined' && document.hidden)) return;
    const last = this.lastTypingSent.get(conversationId) ?? 0;
    if (Date.now() - last < 3_500) return;
    const started=Date.now();this.lastTypingSent.set(conversationId, started);

    const generation=this.vault;
    try {
      // Typing indicators expire before an offline queue could deliver them.
      const envelope=await this.buildEnvelope(conversationId,encodeMessageContent({text:'',control:{op:'typing'}}),null);
      if(this.activeConversationId!==conversationId||(typeof document!=='undefined'&&document.hidden)||!this.wsOpen||generation!==this.vault||this.outboxCount||Date.now()-started>1200||this.lastTypingSent.get(conversationId)!==started)return;
      await this.api.sendOpaqueMessage({...envelope,conversationId,clientId:'c-'+started+'-'+toBase64Url(randomBytes(12)),type:'system',replyToMessageId:null,metadata:{}});
    } catch { /* ephemeral */ }
  }

  async retryOutboxItem(clientId: string): Promise<void> {
    const item = this.outbox.find((entry) => entry.clientId === clientId);
    if (item) { item.permanentError = false; item.attempts = 0; item.lastError = undefined; await this.persistOutbox(); }
    await this.flushOutbox();
  }

  async discardOutboxItem(clientId: string): Promise<void> {
    this.pendingContent.delete(clientId);
    this.deliveryByClient.delete(clientId);
    this.outbox = this.outbox.filter((entry) => entry.clientId !== clientId);
    await this.persistOutbox();
    this.emit();
  }

  private scheduleOutboxFlush(): void {
    if (!this.retryTimer && this.outbox.some((item) => !item.permanentError)) void this.flushOutbox();
  }

  async flushOutbox(): Promise<void> {
    if (this.closed||!this.vault) return;
    if (this.outboxPromise) return this.outboxPromise;
    if(this.retryTimer)clearTimeout(this.retryTimer);
    this.retryTimer=undefined;
    const run = this.runOutboxLoop();
    this.outboxPromise = run;
    try { await run; } finally { if (this.outboxPromise === run) this.outboxPromise = null; }
  }

  private async runOutboxLoop(): Promise<void> {
    const owner=this.vault;
    let sent=false;
    for (let i = 0; i < this.outbox.length; i++) {
      const item = this.outbox[i];
      if (item.permanentError || !this.vault) continue;
      item.attempts += 1;
      this.deliveryByClient.set(item.clientId, 'sending');
      this.emit();
      try {
        const receipt = await this.api.sendOpaqueMessage({
          conversationId: item.conversationId, clientId: item.clientId, type: item.type,
          ciphertext: item.ciphertext, protocolVersion: item.protocolVersion,
          replyToMessageId: item.replyToMessageId, metadata: item.metadata ?? {},
        });
        if(this.closed||owner!==this.vault)return;
        sent=true;
        const content = this.pendingContent.get(item.clientId);
        this.pendingContent.delete(item.clientId);
        const current = this.deliveryByClient.get(item.clientId);
        if (current !== 'read' && current !== 'delivered') this.deliveryByClient.set(item.clientId, 'sent');
        // Keep the bubble visible while waiting for the authoritative sync echo.
        const awaitingEcho = item.type !== 'system' && !this.baseMessages.get(item.conversationId)?.has(item.clientId);
        if (awaitingEcho && content && receipt.messageId && owner) {
          const messages = this.baseMessages.get(item.conversationId) ?? new Map<string, VisibleMessage>();
          messages.set(item.clientId, {
            id: receipt.messageId, clientId: item.clientId, conversationId: item.conversationId,
            senderAddress: owner.address, serverOrder: receipt.serverOrder, createdAt: receipt.createdAt,
            sortTime: Date.parse(receipt.createdAt) || item.queuedAt, type: item.type,
            replyToMessageId: item.replyToMessageId, content, readable: true, outgoing: true,
            delivery: 'sent', reactions: [], ownReaction: null, edited: false,
          });
          this.baseMessages.set(item.conversationId, messages);
        }
        const provisional = this.baseMessages.get(item.conversationId)?.get(item.clientId);
        this.outbox=this.outbox.filter(entry=>entry!==item);
        i -= 1;
        await this.persistOutbox();
        if(awaitingEcho && receipt.serverOrder){
          // A half-open socket may miss its own delivery notification.
          setTimeout(()=>{
            if(this.vault===owner&&!this.closed&&this.baseMessages.get(item.conversationId)?.get(item.clientId)===provisional)void this.syncNow();
          },1500);
        }
      } catch (err) {
        if(this.closed||owner!==this.vault)return;
        item.lastError = errorText(err);
        const status = err instanceof LoomApiError ? err.status : 0;
        if (status >= 400 && status < 500 && ![408,425,429].includes(status)) item.permanentError = true;
        this.deliveryByClient.set(item.clientId, item.permanentError ? 'failed' : 'queued');
        await this.persistOutbox();
        if (item.permanentError) continue;
        break; // Preserve FIFO order while offline; reconnect/timer retries later.
      }
    }
    this.outboxCount = this.outbox.filter((item) => !item.permanentError).length;
    this.emit();
    if(sent&&!this.wsOpen)void this.syncNow();
    const pending=this.outbox.find(item=>!item.permanentError);
    if(pending&&!this.closed){
      const delay=Math.min(30000,800*2**Math.min(6,pending.attempts-1));
      this.retryTimer=setTimeout(()=>{this.retryTimer=undefined;void this.flushOutbox()},delay+Math.random()*delay/4);
    }
  }

  private async persistOutbox(): Promise<void> {
    if (!this.vault) return;
    this.outboxCount = this.outbox.filter((item) => !item.permanentError).length;
    await this.store.kvSet(`outbox:${this.vault.accountId}`, this.outbox);
  }

  // --- Views and conversation actions ----------------------------------------

  visibleMessages(conversationId: string | null): VisibleMessage[] {
    if (!conversationId) return [];
    const base = this.baseMessages.get(conversationId);
    const fold = this.foldFor(conversationId);
    const out: VisibleMessage[] = [];
    if (base) {
      for (const msg of base.values()) {
        const del = fold.deletes.get(msg.clientId);
        if (del && del.senderAddress.toLowerCase() === msg.senderAddress.toLowerCase()) continue;
        const edit = fold.edits.get(msg.clientId);
        let content = msg.content;
        let edited = false;
        if (edit && edit.senderAddress.toLowerCase() === msg.senderAddress.toLowerCase()) {
          content = { ...content, text: edit.text };
          edited = true;
        }
        const reactions: ReactionSummary[] = [];
        const reactionMap = fold.reactions.get(msg.clientId);
        if (reactionMap) {
          const counts = new Map<string, { count: number; own: boolean }>();
          for (const [reactor, entry] of reactionMap) {
            if (!entry.emoji) continue;
            const current = counts.get(entry.emoji) ?? { count: 0, own: false };
            current.count += 1;
            if (reactor.toLowerCase() === this.vault?.address.toLowerCase()) current.own = true;
            counts.set(entry.emoji, current);
          }
          for (const [emoji, info] of counts) reactions.push({ emoji, ...info });
        }
        const ownReaction = reactionMap?.get(this.vault?.address.toLowerCase() ?? '')?.emoji || null;
        out.push({ ...msg, content, reactions, ownReaction, edited, delivery: this.deliveryByClient.get(msg.clientId) ?? msg.delivery });
      }
    }
    const knownIds = new Set(out.map((m) => m.clientId));
    for (const item of this.outbox) {
      if (item.conversationId !== conversationId || item.type === 'system' || knownIds.has(item.clientId)) continue;
      out.push({
        id: `local:${item.clientId}`, clientId: item.clientId, conversationId, senderAddress: this.vault?.address ?? '',
        serverOrder: 0, sortTime: item.queuedAt, createdAt: new Date(item.queuedAt).toISOString(), type: 'text',
        replyToMessageId: item.replyToMessageId, content: this.pendingContent.get(item.clientId) ?? { text: 'Queued encrypted message' },
        readable: true, outgoing: true, delivery: this.deliveryByClient.get(item.clientId) ?? (item.permanentError ? 'failed' : 'queued'),
        reactions: [], ownReaction: null, edited: false, pending: true, error: item.lastError,
      });
    }
    for (const msg of this.preparing.values()) {
      if (msg.conversationId === conversationId) out.push(msg);
    }
    out.sort((a, b) => (a.serverOrder || Number.MAX_SAFE_INTEGER) - (b.serverOrder || Number.MAX_SAFE_INTEGER) || a.sortTime - b.sortTime);
    return out;
  }

  chatList(search = '', filter: 'all' | 'unread' = 'all'): ChatListItem[] {
    const items: ChatListItem[] = [];
    for (const conv of this.conversations) {
      const kind: ChatListItem['kind'] = conv.kind === 'self' ? 'self' : conv.kind === 'group' ? 'group' : 'direct';
      const peerKey = conv.peerAddress?.toLowerCase() ?? '';
      const contact = this.contacts.find((c) => c.address.toLowerCase() === peerKey);
      const title = kind === 'self' ? 'Saved Messages' : contact?.displayName || (kind === 'direct' ? this.peerNames.get(peerKey) : null) || conv.title || (kind === 'group' ? `Group ${conv.id.slice(0, 8)}` : conv.peerAddress || conv.id);
      const visible = this.visibleMessages(conv.id);
      const last = kind==='group'?this.groupPreviews.get(conv.id):visible[visible.length-1];
      const fold = this.folds.get(conv.id);
      let typingName = false;
      if (fold) {
        for (const at of fold.typing.values()) if (Date.now() - at < 6_000) typingName = true;
      }
      const preview = typingName ? 'typing…' : last ? (kind==='group'&&!last.outgoing?last.senderAddress.split(':')[0]+': ':'')+messagePreview(last.content, last.readable) : kind === 'group' ? 'MLS encrypted group' : '';
      const updatedAt = last ? last.sortTime : conv.updatedOrder ? conv.updatedOrder * 1000 : 0;
      if (search.trim()) {
        const q = search.trim().replace(/^@/,'').toLowerCase();
        if (!title.toLowerCase().includes(q) && !preview.toLowerCase().includes(q) && !(conv.peerAddress ?? '').toLowerCase().includes(q)) continue;
      }
      if (filter === 'unread' && conv.unreadCount < 1) continue;
      items.push({
        id: conv.id, kind, title, peerAddress: conv.peerAddress, unreadCount: conv.unreadCount,
        isMuted: conv.isMuted, isPinned: conv.isPinned, updatedAt,
        preview, outgoing: last?.outgoing ?? false, lastDelivery: last?.delivery,
        online: Boolean(peerKey && this.presenceForConversation(conv.id)?.online),
        avatarColor: avatarPaletteIndex(kind === 'self' ? 'self' : peerKey || conv.id),
        avatarPng: contact ? null : this.avatarPngForAddress(peerKey),
      });
    }
    items.sort((a, b) => Number(b.isPinned) - Number(a.isPinned) || b.updatedAt - a.updatedAt);
    return items;
  }

  private avatarPngForAddress(key: string): string | null {
    return null; // Avatar blobs fetched lazily in peer panel; keep chat list allocation free.
  }

  private presenceByAddress = new Map<string, PresenceInfo>();
  presenceForConversation(conversationId: string): PresenceInfo | null {
    const conv = this.conversations.find((c) => c.id === conversationId);
    if (!conv?.peerAddress) return null;
    return this.presenceByAddress.get(conv.peerAddress.toLowerCase()) ?? null;
  }

  displayNameForAddress(address: string): string {
    const key = address.toLowerCase();
    if (key === this.vault?.address.toLowerCase()) return this.selfProfile?.displayName || this.vault?.address || address;
    return this.contacts.find((c) => c.address.toLowerCase() === key)?.displayName || this.peerNames.get(key) || address;
  }

  peerFingerprintForConversation(conversationId: string): string | null {
    const conv = this.conversations.find((c) => c.id === conversationId);
    const key = conv?.peerAddress?.toLowerCase();
    if (!key) return null;
    return this.contacts.find((c) => c.address.toLowerCase() === key)?.fingerprint || null;
  }

  groupActivity(group:string, device:string, at:string, typing:boolean){
    const peers=this.foldFor(group).typing;
    const time=Date.parse(at),age=Date.now()-time;
    if(typing&&age>=-1000&&age<6000){
      peers.set(device,Math.min(time,Date.now()));this.emit();
    }else if(!typing&&peers.delete(device))this.emit();
  }

  isTypingIn(conversationId: string): boolean {
    const fold = this.folds.get(conversationId);
    if (!fold) return false;
    for (const at of fold.typing.values()) if (Date.now() - at < 6_000) return true;
    return false;
  }

  async selectConversation(conversationId: string | null): Promise<void> {
    if (this.activeConversationId !== conversationId) this.lastTypingSent.clear();
    this.activeConversationId = conversationId;
    this.emit();
    if (!conversationId) return;
    const visible = this.visibleMessages(conversationId);
    const maxOrder = visible.reduce((max, m) => Math.max(max, m.serverOrder), 0);
    const conv = this.conversations.find((c) => c.id === conversationId);
    if (conv && conv.kind !== 'group' && maxOrder > 0) {
      try { await this.api.markRead(conversationId, maxOrder); conv.unreadCount = 0; } catch { /* sync later */ }
    }
    if (conv && conv.kind === 'group') {
      if (!this.groupDetails[conv.id]) {
        try { this.groupDetails[conv.id] = await this.api.getGroup(conv.id) as GroupDetail; } catch { /* keep header fallback */ }
      }
    }
    await this.refreshPresence(conversationId);
    this.emit();
  }

  async refreshPresence(conversationId: string): Promise<void> {
    const conv = this.conversations.find((c) => c.id === conversationId);
    if (!conv || conv.kind !== 'direct') return;
    try {
      const p = await this.api.getPresence(conversationId);
      this.presence[conversationId] = { online: p.online, lastSeenAt: p.lastSeenAt };
      if (conv.peerAddress) this.presenceByAddress.set(conv.peerAddress.toLowerCase(), this.presence[conversationId]);
      this.emit();
    } catch { /* offline */ }
  }

  async addContact(addressInput: string, openChat = true, alias = ''): Promise<StoredContact> {
    if (!this.vault) throw new Error('Not signed in');
    const address = normalizeLoomAddress(addressInput, this.localDomain());
    const peer = await this.resolvePeer(address, true);
    if (address.toLowerCase() === this.vault.address.toLowerCase()) throw new Error('Use Saved Messages for your own account');
    const existing = this.contacts.find((c) => c.address.toLowerCase() === address.toLowerCase());
    const contact: StoredContact = {
      address: peer.address, displayName: alias.trim().slice(0,80) || existing?.displayName || peer.displayName || address, identityId: peer.identityId,
      publicKey: peer.identityPublicKey, fingerprint: peer.identityFingerprint, addedAt: existing?.addedAt ?? Date.now(),
    };
    if (existing) this.contacts = this.contacts.map((c) => c.address.toLowerCase() === address.toLowerCase() ? contact : c);
    else this.contacts = [...this.contacts, contact].sort((a, b) => a.displayName.localeCompare(b.displayName));
    await this.privateCache!.write('contacts', this.contacts);
    this.peerNames.set(address.toLowerCase(), contact.displayName);
    await this.privateCache!.write('names', Object.fromEntries(this.peerNames));
    if (openChat) await this.openChatWith(address);
    this.emit();
    return contact;
  }

  async removeContact(address: string): Promise<void> {
    if (!this.vault) return;
    this.contacts = this.contacts.filter((c) => c.address.toLowerCase() !== address.toLowerCase());
    await this.privateCache!.write('contacts', this.contacts);
    this.emit();
  }

  async openChatWith(addressInput: string): Promise<string> {
    if (!this.vault) throw new Error('Not signed in');
    const address = normalizeLoomAddress(addressInput, this.localDomain());
    if (address.toLowerCase() === this.vault.address.toLowerCase()) {
      const self = this.conversations.find((c) => c.kind === 'self');
      if (self) { await this.selectConversation(self.id); return self.id; }
    }
    const existing = this.conversations.find((c) => c.kind === 'direct' && c.peerAddress?.toLowerCase() === address.toLowerCase());
    if (existing) { await this.selectConversation(existing.id); return existing.id; }
    const created = await this.api.createDirectConversation(address);
    const conv: ConversationRecord = {
      id: created.conversationId, kind: 'direct', title: null, peerAddress: created.peerAddress,
      updatedOrder: 0, unreadCount: 0, isMuted: false, isPinned: false,
    };
    if (!this.conversations.some((c) => c.id === conv.id)) this.conversations.unshift(conv);
    await this.selectConversation(conv.id);
    return conv.id;
  }

  async openSavedMessages(): Promise<void> {
    let self = this.conversations.find((c) => c.kind === 'self');
    if (!self) {
      const list = await this.api.listConversations();
      this.conversations = list;
      self = list.find((c) => c.kind === 'self');
    }
    if (self) await this.selectConversation(self.id);
    else this.setNotice('Saved Messages conversation is not available on this server');
  }

  async updateDisplayName(displayName: string,photo?:string|null): Promise<void> {
    const trimmed = displayName.trim();
    if (!trimmed || trimmed.length > 80) throw new Error('Display name must be 1–80 characters');
    const avatar = this.selfProfile?.avatar ?? { png: null, color: 0 };
    this.selfProfile = await this.api.updateProfile({ displayName: trimmed, avatar:photo===undefined?avatar:{...avatar,png:photo} });
    this.setNotice('Profile updated on Loom Node');
    this.emit();
  }

  async listDevices(): Promise<DeviceBundle[]> {
    if (!this.vault) return [];
    return (await this.api.listIdentityDevices(this.vault.identityId)).devices;
  }

  async revokeDevice(deviceId: string): Promise<void> {
    if (deviceId === this.vault?.deviceId) throw new Error('Cannot revoke the current browser device from here. Use Log out instead.');
    await this.api.revokeDevice(deviceId);
    this.ownDevicesCache = null;
    this.setNotice('Device access revoked on this Node');
    this.emit();
  }

  async createLinkInvitation(): Promise<{ qrText: string; qrDataUrl: string; expiresAt: string }> {
    if (!this.vault) throw new Error('Not signed in');
    const ids = createDeviceLinkIds();
    const payload = await sealDeviceLinkPackage({
      linkId: ids.linkId, encryptionSecret: ids.encryptionSecret, identityId: this.vault.identityId, sourceDeviceId: this.vault.deviceId,
      recoveryEntropy: fromBase64(this.vault.identityEntropy), sourceAgreementSecret: fromBase64(this.vault.agreementSecret),
    });
    const invitation = await this.api.createDeviceLinkInvitation({ linkId: ids.linkId, tokenHash: await deviceLinkTokenHash(ids.token), payload });
    const qrText = formatDeviceLinkQr({ homeNode: this.localDomain(), linkId: ids.linkId, token: ids.token, encryptionSecret: ids.encryptionSecret });
    const QRCode = (await import('qrcode')).default;
    const qrDataUrl = await QRCode.toDataURL(qrText, { width: 280, margin: 2, color: { dark: '#101814', light: '#ffffff' } });
    return { qrText, qrDataUrl, expiresAt: invitation.expiresAt };
  }

  recoveryWords(): string {
    if (!this.vault) throw new Error('Not signed in');
    return mnemonicForEntropy(fromBase64(this.vault.identityEntropy));
  }

  identityFingerprint(): string {
    if (!this.vault) return '';
    return deriveIdentityFromEntropy(fromBase64(this.vault.identityEntropy)).identity.fingerprint;
  }

  // --- Realtime ---------------------------------------------------------------

  connectRealtime(): void {
    if (!this.vault || this.closed) return;
    if (this.reconnectTimer) clearTimeout(this.reconnectTimer);
    this.reconnectTimer = null;
    this.openSocket();
  }

  private opening=false;
  private async openSocket(): Promise<void> {
    if (!this.vault || this.closed||this.ws||this.opening) return;
    this.opening=true;
    const owner=this.vault;
    try {
      const { ticket } = await this.api.mintRealtimeTicket();
      if (this.closed || owner!==this.vault) return;
      const endpoint = this.runtimeOrigin();
      const wsUrl = new URL('/realtime/v1', endpoint);
      wsUrl.protocol = wsUrl.protocol === 'https:' ? 'wss:' : 'ws:';
      wsUrl.searchParams.set('stream', 'messages');
      wsUrl.searchParams.set('ticket', ticket);
      const ws = new WebSocket(wsUrl.toString());
      this.ws = ws;
      this.syncStatus = 'reconnecting';
      this.emit();
      const handshake=setTimeout(()=>{if(this.ws===ws&&!this.wsOpen)ws.close()},12000);
      ws.onopen = () => {
        clearTimeout(handshake);
        if (this.ws !== ws) return;
        this.wsOpen = true;
        this.reconnectAttempt = 0;
        if (this.retryTimer) clearTimeout(this.retryTimer);
        this.retryTimer = undefined;
        this.scheduleOutboxFlush();
        this.syncStatus = 'realtime';
        this.emit();
        void this.syncNow();
      };
      let messageScheduled = false;
      ws.onmessage = () => {
        if (messageScheduled) return;
        messageScheduled = true;
        setTimeout(() => { messageScheduled = false; void this.syncNow(); }, 60);
      };
      const onEnd = () => {
        clearTimeout(handshake);
        if (this.ws !== ws) return;
        this.ws = null;
        this.wsOpen = false;
        if (!this.closed) {
          this.syncStatus = 'reconnecting';
          this.scheduleReconnect();
        }
        this.emit();
      };
      ws.onclose = onEnd;
      ws.onerror = () => { try { ws.close(); } catch { /* ignore */ } };
    } catch {
      this.scheduleReconnect();
    }finally{this.opening=false;}
  }

  private scheduleReconnect(): void {
    if (this.reconnectTimer || this.closed) return;
    const delays = [1500, 3000, 6000, 12_000, 30_000];
    const delay = delays[Math.min(this.reconnectAttempt, delays.length - 1)];
    this.reconnectAttempt += 1;
    this.reconnectTimer = setTimeout(() => {
      this.reconnectTimer = null;
      if (!this.closed) { void this.syncNow(); this.openSocket(); }
    }, delay);
  }
}

function controlReact(target: string, emoji: string): Record<string, unknown> {
  return { op: 'react', target, emoji };
}

async function imageDimensions(file: File): Promise<Partial<{ width: number; height: number }>> {
  if (typeof createImageBitmap !== 'undefined') {
    const bitmap = await createImageBitmap(file);
    const result = { width: bitmap.width, height: bitmap.height };
    bitmap.close();
    return result;
  }
  return {};
}

function defaultDeviceName(): string {
  if (typeof navigator === 'undefined') return 'Loom Web Browser';
  return /Firefox/.test(navigator.userAgent) ? 'Loom Web · Firefox' : /Edg/.test(navigator.userAgent) ? 'Loom Web · Edge' : /Chrome|Chromium/.test(navigator.userAgent) ? 'Loom Web · Chromium' : 'Loom Web Browser';
}

function validateAccountFields(username: string, displayName: string, password: string): void {
  const normalized = username.trim().toLowerCase();
  if (!/^[a-z0-9_][a-z0-9_.-]{2,31}$/.test(normalized)) throw new Error('Username must be 3–32 characters: lowercase letters, digits, _, . or -');
  if (!displayName.trim() || displayName.trim().length > 80) throw new Error('Display name must be 1–80 characters');
  if (password.length < 12 || password.length > 256) throw new Error('Password must be at least 12 characters');
}

export function errorText(error: unknown): string {
  const code = error instanceof Error ? error.message : String(error);
  const map: Record<string, string> = {
    invalid_credentials: 'Incorrect username or password.',
    username_taken: 'That username is already taken on this Loom Node.',
    identity_already_registered: 'This Loom identity is already registered on this Node. Sign in instead.',
    registration_closed: 'Registration is closed by the server operator.',
    invalid_refresh_token: 'Session expired. Please sign in again.',
    device_key_bundle_required: 'This session has no published device keys. Use recovery words or device-link QR to sign in.',
    invalid_device_request_signature: 'Device request signature was rejected. Sign out and sign in again.',
    user_not_found: 'No Loom user with that address was found.',
    device_link_not_found: 'Device-link invitation was not found or was already used.',
    device_link_expired: 'Device-link QR expired (valid for 5 minutes). Generate a new one on the other device.',
    device_link_token_mismatch: 'Device-link code was incorrect.',
    prekey_unavailable: 'Recipient keys are unavailable.',
  };
  return map[code] ?? code;
}
