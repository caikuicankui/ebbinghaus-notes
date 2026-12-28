import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

/// 仅接收普通文件和目录。先检查中央目录，再按实际展开的字节数限流。
abstract final class SafeZip {
  static const maxFiles = 4096,
      maxFile = 32 * 1024 * 1024,
      maxTotal = 96 * 1024 * 1024,
      maxInput = 100 * 1024 * 1024;
  static Never bad() =>
      throw const FormatException('Invalid or unsupported ZIP');
  static String path(String name) {
    final directory = name.endsWith('/');
    final base = directory ? name.substring(0, name.length - 1) : name;
    final parts = base.split('/');
    if (name.length > 512 ||
        parts.length > 32 ||
        parts.any(
          (p) =>
              p.isEmpty ||
              p == '.' ||
              p == '..' ||
              p.endsWith('.') ||
              p.endsWith(' ') ||
              RegExp(r'[\\:<>|"?*\x00-\x1f]').hasMatch(p) ||
              RegExp(
                r'^(con|prn|aux|nul|com[1-9]|lpt[1-9])(\.|$)',
                caseSensitive: false,
              ).hasMatch(p),
        )) {
      bad();
    }
    return base;
  }

  static final _crcTable = List.generate(256, (i) {
    var n = i;
    for (var j = 0; j < 8; j++) {
      n = (n >>> 1) ^ ((n & 1) == 1 ? 0xedb88320 : 0);
    }
    return n;
  });
  static int _crc(List<int> data) {
    var n = 0xffffffff;
    for (final b in data) {
      n = (n >>> 8) ^ _crcTable[(n ^ b) & 255];
    }
    return n ^ 0xffffffff;
  }

  static Map<String, Uint8List> decode(Uint8List bytes) {
    if (bytes.length < 22 || bytes.length > maxInput) bad();
    final d = ByteData.sublistView(bytes);
    int u16(int p) => d.getUint16(p, Endian.little);
    int u32(int p) => d.getUint32(p, Endian.little);
    var end = bytes.length - 22;
    while (end >= 0 &&
        bytes.length - end <= 65557 &&
        (u32(end) != 0x06054b50 || end + 22 + u16(end + 20) != bytes.length)) {
      end--;
    }
    if (end < 0 ||
        bytes.length - end > 65557 ||
        u16(end + 4) != 0 ||
        u16(end + 6) != 0 ||
        u16(end + 8) != u16(end + 10)) {
      bad();
    }
    final count = u16(end + 10), central = u32(end + 16);
    if (count > maxFiles || central + u32(end + 12) != end) bad();
    var cursor = central, total = 0;
    final files = <String, Uint8List>{},
        names = <String>{},
        dirs = <String>{},
        regular = <String>{};
    final spans = <({int from, int to})>[];
    for (var i = 0; i < count; i++) {
      if (cursor + 46 > end || u32(cursor) != 0x02014b50) bad();
      final flags = u16(cursor + 8),
          method = u16(cursor + 10),
          crc = u32(cursor + 16),
          packed = u32(cursor + 20),
          size = u32(cursor + 24),
          len = u16(cursor + 28),
          off = u32(cursor + 42),
          attr = u32(cursor + 38);
      final next = cursor + 46 + len + u16(cursor + 30) + u16(cursor + 32);
      if (next > end ||
          u16(cursor + 34) != 0 ||
          flags & ~0x080e != 0 ||
          !(method == 0 || method == 8) ||
          size > maxFile ||
          (total += size) > maxTotal) {
        bad();
      }
      final type = (attr >>> 28) & 15;
      if (type != 0 && type != 4 && type != 8) bad();
      final name = utf8.decode(bytes.sublist(cursor + 46, cursor + 46 + len)),
          base = path(name).toLowerCase();
      final isDir = name.endsWith('/');
      if (!names.add(base) ||
          regular.contains(base) ||
          !isDir && dirs.contains(base) ||
          isDir && size != 0 ||
          type == 4 && !isDir) {
        bad();
      }
      final segments = base.split('/');
      for (var j = 1; j < segments.length; j++) {
        final parent = segments.take(j).join('/');
        if (regular.contains(parent)) bad();
        dirs.add(parent);
      }
      if (!isDir) regular.add(base);
      if (off + 30 > central ||
          u32(off) != 0x04034b50 ||
          u16(off + 6) != flags ||
          u16(off + 8) != method) {
        bad();
      }
      final start = off + 30 + u16(off + 26) + u16(off + 28);
      if (start + packed > central ||
          utf8.decode(bytes.sublist(off + 30, off + 30 + u16(off + 26))) !=
              name) {
        bad();
      }
      spans.add((from: off, to: start + packed));
      final input = Uint8List.sublistView(bytes, start, start + packed);
      final out = _Bounded(size);
      if (method == 0) {
        out.add(input);
      } else {
        final decoder = ZLibDecoder(raw: true).startChunkedConversion(out);
        for (var j = 0; j < input.length; j += 1024) {
          decoder.add(
            Uint8List.sublistView(input, j, (j + 1024).clamp(0, input.length)),
          );
        }
        decoder.close();
      }
      final data = out.builder.takeBytes();
      if (data.length != size || _crc(data) != crc) bad();
      if (!isDir) files[name] = data;
      cursor = next;
    }
    spans.sort((a, b) => a.from.compareTo(b.from));
    for (var i = 1; i < spans.length; i++) {
      if (spans[i].from < spans[i - 1].to) bad();
    }
    if (cursor != end) bad();
    return files;
  }

  static Uint8List encode(Map<String, Uint8List> files) {
    if (files.length > maxFiles) bad();
    final out = BytesBuilder(copy: false), central = BytesBuilder(copy: false);
    void word(BytesBuilder b, int n, int width) {
      b.add([for (var i = 0; i < width; i++) (n >>> (8 * i)) & 255]);
    }

    var total = 0;
    for (final e in files.entries) {
      path(e.key);
      final name = utf8.encode(e.key),
          data = e.value,
          offset = out.length,
          crc = _crc(data);
      if (e.key.endsWith('/') ||
          data.length > maxFile ||
          (total += data.length) > maxTotal) {
        bad();
      }
      for (final b in [out, central]) {
        final c = identical(b, central);
        word(b, c ? 0x02014b50 : 0x04034b50, 4);
        if (c) word(b, 20, 2);
        for (final v in [20, 0x800, 0, 0, 33]) {
          word(b, v, 2);
        }
        for (final v in [crc, data.length, data.length]) {
          word(b, v, 4);
        }
        word(b, name.length, 2);
        word(b, 0, 2);
        if (c) {
          for (var j = 0; j < 3; j++) {
            word(b, 0, 2);
          }
          word(b, 0, 4);
          word(b, offset, 4);
        }
        b.add(name);
      }
      out.add(data);
    }
    final offset = out.length, length = central.length;
    out.add(central.takeBytes());
    word(out, 0x06054b50, 4);
    for (final n in [0, 0, files.length, files.length]) {
      word(out, n, 2);
    }
    word(out, length, 4);
    word(out, offset, 4);
    word(out, 0, 2);
    if (out.length > maxInput) bad();
    return out.takeBytes();
  }
}

class _Bounded implements Sink<List<int>> {
  _Bounded(this.limit);
  final int limit;
  final builder = BytesBuilder(copy: true);
  @override
  void add(List<int> data) {
    if (builder.length + data.length > limit) SafeZip.bad();
    builder.add(data);
  }

  @override
  void close() {}
}
