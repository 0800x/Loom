import { ExternalE2EEKeyProvider, Room, RoomEvent } from 'livekit-client';
import workerURL from 'livekit-client/e2ee-worker?url';
import { nativeFrameMaterial } from './callIdentity';

class NativeKeyProvider extends ExternalE2EEKeyProvider {
  async install(bytes: Uint8Array<ArrayBuffer>) {
    this.onSetEncryptionKey(await nativeFrameMaterial(bytes));
  }
}

export async function frameProvider(bytes: Uint8Array<ArrayBuffer>) {
  const provider = new NativeKeyProvider({
    ratchetWindowSize: 0, failureTolerance: 0, keyringSize: 1,
  });
  await provider.install(bytes);
  return provider;
}

export function encryptedRoom(keyProvider: ExternalE2EEKeyProvider, fail: () => void) {
  const worker = new Worker(workerURL, { type: 'module' });
  try {
    const room = new Room({
      encryption: { keyProvider, worker },
      adaptiveStream: true,
      publishDefaults: { videoCodec: 'vp8' },
    });
    worker.addEventListener('error', fail);
    worker.addEventListener('messageerror', fail);
    room.on(RoomEvent.EncryptionError, fail)
      .on(RoomEvent.ParticipantEncryptionStatusChanged, (enabled, participant) => {
        if (participant === room.localParticipant && !enabled) fail();
      })
      .on(RoomEvent.LocalTrackPublished, pub => {
        if (!pub.isEncrypted) fail();
      });
    return { worker, room };
  } catch (error) {
    worker.terminate();
    throw error;
  }
}

// setE2EEEnabled queues a worker command. Wait for the SDK's local acknowledgement.
export async function enableFrames(room: Room, timeout = 8000) {
  await room.setE2EEEnabled(true);
  if (!room.isE2EEEnabled) {
    await new Promise<void>((resolve, reject) => {
      function done() {
        clearTimeout(timer);
        room.off(RoomEvent.ParticipantEncryptionStatusChanged, check);
        if (room.isE2EEEnabled) resolve();
        else reject(Error('Media encryption unavailable'));
      }
      function check() {
        if (room.isE2EEEnabled) done();
      }
      const timer = setTimeout(done, timeout);
      room.on(RoomEvent.ParticipantEncryptionStatusChanged, check);
    });
  }
}
