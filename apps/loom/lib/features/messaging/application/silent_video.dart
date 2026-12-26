import 'dart:typed_data';

/// Read only MP4/MOV container headers. Never inspect compressed samples.
/// Unknown or malformed track layouts keep ordinary video playback.
bool isSilentVideo(Uint8List bytes) {
  final data = ByteData.sublistView(bytes);
  var boxes = 0, movies = 0, videos = 0, audio = 0, handlers = 0;
  bool scan(int start, int end, int depth) {
    for (var i = start; i < end;) {
      if (++boxes > 4096 || end - i < 8) return false;
      var size = data.getUint32(i);
      final tag = data.getUint32(i + 4);
      var body = i + 8;
      if (size == 1) {
        if (end - body < 8 || data.getUint32(body) != 0) return false;
        size = data.getUint32(body + 4);
        body += 8;
      } else if (size == 0) {
        size = end - i;
      }
      if (size < body - i || size > end - i) return false;
      final next = i + size;
      if (depth == 0 && tag == 0x6d6f6f76) {
        movies++;
        if (!scan(body, next, 1)) return false;
      } else if (depth == 1 && tag == 0x7472616b) {
        final before = handlers;
        if (!scan(body, next, 2) || handlers != before + 1) return false;
      } else if (depth == 2 && tag == 0x6d646961) {
        if (!scan(body, next, 3)) return false;
      } else if (depth == 3 && tag == 0x68646c72) {
        if (next - body < 12) return false;
        handlers++;
        final kind = data.getUint32(body + 8);
        if (kind == 0x76696465) videos++;
        if (kind == 0x736f756e) audio++;
      }
      i = next;
    }
    return true;
  }

  return scan(0, bytes.length, 0) && movies == 1 && videos > 0 && audio == 0;
}
