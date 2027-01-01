import { afterEach, expect, it, vi } from 'vitest';
import { LoomApi } from '../src/lib/loom/api';
import type { VisibleMessage } from '../src/lib/loom/session';
import { photoLayout, renderAlbums } from '../web-a/components/middle/message/Album';
import { createAxisSnap, getLayerHalfExtents } from '../web-a/components/ui/mediaEditor/canvas/snapLayer';

afterEach(() => vi.unstubAllGlobals());

it('cancels the live XHR and rejects instead of enqueuing a receipt', async () => {
  const started = Promise.withResolvers<void>();
  const abort = vi.fn();
  vi.stubGlobal('XMLHttpRequest', class {
    upload = {};
    onabort?: () => void;
    onloadend?: () => void;
    open() {}
    setRequestHeader() {}
    send() { started.resolve(); }
    abort() { abort(); this.onabort?.(); this.onloadend?.(); }
  });
  const api = new LoomApi();
  api.setAuth({accountId:'alice',deviceId:'phone',signingSeed:new Uint8Array(32),
    accessToken:'test',refreshToken:'test',accessTokenExpiresAtMs:Date.now()+60_000});
  const controller = new AbortController();
  const upload = api.uploadEncryptedAttachment({
    encryptedBytes:new Uint8Array([0,1,2]), conversationId:'conversation', contentType:'image/png', signal:controller.signal,
  });
  await started.promise;
  controller.abort();
  await expect(upload).rejects.toMatchObject({name:'AbortError'});
  expect(abort).toHaveBeenCalledOnce();
});

it('keeps albums separate across sender and day boundaries while preserving item order', () => {
  const messages = ['alice','alice','bob','bob','bob'].map((senderAddress,i) => ({
    senderAddress, clientId:String(i), content:{attachment:{albumId:'x'.repeat(36)}},
    createdAt: new Date(2026,0,i===4 ? 2 : 1,12).toISOString(),
  } as VisibleMessage));
  const indices: number[] = [];
  const rendered = renderAlbums(messages, (_,i) => { indices.push(i); return i; });
  expect(rendered).toHaveLength(3);
  expect(indices).toEqual([0,1,2,3,4]);
});

it('snaps a dragged layer to center and computes rotated bounds in display pixels', () => {
  const snap = createAxisSnap(70, 10, 300, 10);
  expect(snap(154)).toEqual({value:150,anchor:'center'});
  expect(snap(190)).toEqual({value:190});
  const bounds = getLayerHalfExtents({id:'layer',type:'photo',photo:{aspectRatio:2},
    x:0,y:0,scale:1,rotation:90},{width:400,height:300},.5);
  expect(bounds.width).toBeCloseTo(25);
  expect(bounds.height).toBeCloseTo(50);
});


it('fits two to ten images in the Web A mosaic without overlap or invalid bounds', () => {
  for (let count = 2; count <= 10; count++) {
    const photos = Array.from({length:count}, (_, i) => ({
      readable:true, reactions:[], content:{attachment:{kind:'image',width:i%2 ? 800 : 600,height:700}},
    } as unknown as VisibleMessage));
    const layout = photoLayout(photos)!;
    expect(layout.items).toHaveLength(count);
    for (const [i, {rect:a}] of layout.items.entries()) {
      for (const {rect:b} of layout.items.slice(i+1)) {
        const overlap = Math.min(a.x+a.width,b.x+b.width)-Math.max(a.x,b.x);
        const vertical = Math.min(a.y+a.height,b.y+b.height)-Math.max(a.y,b.y);
        expect(Math.min(overlap,vertical)).toBeLessThan(0.001);
      }
    }
    photos[0].content.text = 'Keep this caption visible';
    expect(photoLayout(photos)).toBeUndefined();
  }
});

it('lays out ordinary videos next to photos while keeping clips and captions out of the mosaic', () => {
  const tile = (kind: string, text = '') => ({
    readable: true, reactions: [], content: { text, attachment: {kind} },
  } as unknown as VisibleMessage);
  expect(photoLayout([tile('image'), tile('video')])?.items).toHaveLength(2);
  for (const kind of ['video_note','file','audio']) {
    expect(photoLayout([tile('image'), tile(kind)])).toBeUndefined();
  }
  expect(photoLayout([tile('video','توضیح'),tile('image')])).toBeUndefined();
});
