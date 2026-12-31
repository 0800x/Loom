import 'package:livekit_client/livekit_client.dart' as lk;

import 'group_call_models.dart';

bool allowedGroupSource(
  LoomGroupCallParticipant? sender,
  lk.TrackSource source,
) {
  if (sender == null || sender.state != 'connected') return false;
  return switch (source) {
    lk.TrackSource.microphone => sender.microphone,
    lk.TrackSource.camera || lk.TrackSource.screenShareVideo => sender.camera,
    _ => false,
  };
}

class GroupTrackRevocationFailed implements Exception {
  const GroupTrackRevocationFailed();
}

/// LiveKit silently ignores subscribe() while its SFU grant is false. A zero-
/// grant join must not leave a track permanently marked as already requested.
Future<void> syncLoomGroupTrack(
  lk.RemoteTrackPublication track,
  Set<String> requested, {
  required bool authorized,
}) async {
  if (!authorized || !track.subscriptionAllowed) {
    requested.remove(track.sid);
    if (track.subscribed) {
      try {
        await track.unsubscribe().timeout(const Duration(seconds: 2));
      } catch (_) {
        throw const GroupTrackRevocationFailed();
      }
    }
    return;
  }
  if (!requested.add(track.sid)) return;
  try {
    await track.subscribe();
    if (!track.subscriptionAllowed) requested.remove(track.sid);
  } catch (_) {
    requested.remove(track.sid);
    rethrow;
  }
}
