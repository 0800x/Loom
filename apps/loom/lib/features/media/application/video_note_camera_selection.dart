import 'package:camera/camera.dart';
import 'package:loom_crypto_bridge/loom_crypto_bridge.dart';

/// Tracks the preferred and active physical lens for video-note capture.
class LoomVideoNoteCameraSelection {
  static const _preferenceKey = 'loom.media.video_note.last_camera.v1';

  CameraLensDirection preferredLens = CameraLensDirection.front;
  bool _preferenceLoaded = false;

  /// Remember the last selected facing across app launches, with front as the
  /// safe default when storage is unavailable or contains an unknown value.
  Future<void> loadPreference() async {
    if (_preferenceLoaded) return;
    _preferenceLoaded = true;
    try {
      final value = await LoomSecretStorage().read(key: _preferenceKey);
      if (value == 'back') preferredLens = CameraLensDirection.back;
      if (value == 'front') preferredLens = CameraLensDirection.front;
    } catch (_) {}
  }

  Future<void> savePreference() async {
    try {
      await LoomSecretStorage().write(
        key: _preferenceKey,
        value: preferredLens == CameraLensDirection.back ? 'back' : 'front',
      );
    } catch (_) {}
  }

  List<CameraDescription> _devices = const [];
  CameraLensDirection? _selectedLens;

  CameraDescription? updateDevices(List<CameraDescription> devices) {
    _devices = List.unmodifiable(devices);
    if (_devices.isEmpty) {
      _selectedLens = null;
      return null;
    }
    final preferred = _devices.where((c) => c.lensDirection == preferredLens);
    final selected = preferred.isEmpty ? _devices.first : preferred.first;
    _selectedLens = selected.lensDirection;
    return selected;
  }

  CameraDescription? selectLens(CameraLensDirection direction) {
    for (final camera in _devices) {
      if (camera.lensDirection == direction) {
        preferredLens = direction;
        _selectedLens = direction;
        return camera;
      }
    }
    return null;
  }

  CameraLensDirection? get alternateLens {
    for (final lens in [CameraLensDirection.front, CameraLensDirection.back]) {
      if (lens != _selectedLens &&
          _devices.any((camera) => camera.lensDirection == lens)) {
        return lens;
      }
    }
    return null;
  }
}
