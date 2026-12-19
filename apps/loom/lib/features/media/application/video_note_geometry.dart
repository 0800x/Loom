import 'dart:math' as math;

import 'package:flutter/services.dart';

/// Display-space video-note framing constants. The circular preview and player
/// cover-crop their source to a square viewport; Android encoding also writes
/// a fixed 4:3, rotation-free output for consistent playback geometry.
class LoomVideoNoteGeometry {
  static const aspectRatio = 4 / 3;
  static Size circularPreviewSize(Size available) {
    final diameter = math.max(1.0, math.min(320.0, available.shortestSide));
    return Size.square(diameter);
  }

  static Size previewSize(Size available) {
    final width = math.max(
      1.0,
      math.min(
        440.0,
        math.min(available.width, available.height * aspectRatio),
      ),
    );
    return Size(width, width / aspectRatio);
  }

  static Rect centerCrop(Size source) {
    final width = math.min(source.width, source.height * aspectRatio);
    final height = width / aspectRatio;
    return Rect.fromCenter(
      center: Offset(source.width / 2, source.height / 2),
      width: width,
      height: height,
    );
  }
}

Future<String> normalizeLoomVideoNote(String path, String output) async {
  final result = await const MethodChannel('video_compress')
      .invokeMapMethod<String, dynamic>('normalizeVideoNote', {
        'path': path,
        'output': output,
      });
  if (result?['path'] != output ||
      result?['width'] != 640 ||
      result?['height'] != 480 ||
      result?['rotation'] != 0) {
    throw StateError('video_note_geometry_invalid');
  }
  return output;
}

/// Native metadata reports milliseconds. Reject missing or truncated tracks.
bool loomUsableVideoTake(Map<String, Object?> metadata) {
  final width = metadata['width'],
      height = metadata['height'],
      ms = metadata['durationMs'];
  return width is int &&
      width > 0 &&
      height is int &&
      height > 0 &&
      ms is int &&
      ms >= 700 &&
      ms <= 62000;
}
