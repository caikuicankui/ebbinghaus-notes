import 'dart:typed_data';

class ExchangeFile {
  const ExchangeFile(this.name, this.bytes);
  final String name;
  final Uint8List bytes;
}
