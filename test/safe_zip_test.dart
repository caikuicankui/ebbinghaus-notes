import 'dart:convert';
import 'dart:typed_data';

import 'package:ebbinghaus_notes/features/exchange/safe_zip.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('ZIP 核对目录、路径、摘要及展开大小', () {
    final body = Uint8List.fromList(utf8.encode('学科笔记'));
    final z = SafeZip.encode({'学科/复习.md': body});
    expect(SafeZip.decode(z)['学科/复习.md'], body);
    for (final name in [
      '../a',
      '/tmp/x',
      'c:/x',
      'notes\\a',
      'x/../y',
      'file:stream',
      'CON.md',
      'a//b',
    ]) {
      expect(() => SafeZip.encode({name: body}), throwsFormatException);
    }
    final corrupt = Uint8List.fromList(z);
    corrupt[30 + utf8.encode('学科/复习.md').length] ^= 1;
    expect(() => SafeZip.decode(corrupt), throwsFormatException);
    final data = Uint8List.fromList(z), d = ByteData.sublistView(data);
    final central = d.getUint32(data.length - 6, Endian.little);
    d.setUint32(central + 24, 1, Endian.little);
    expect(() => SafeZip.decode(data), throwsFormatException);
    d.setUint32(central + 38, 0xa0000000, Endian.little);
    expect(() => SafeZip.decode(data), throwsFormatException);
  });
}
