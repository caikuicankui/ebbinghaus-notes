import 'package:ebbinghaus_notes/features/exchange/exchange_platform.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const channel = MethodChannel('ebbinghaus/exchange');
  final messenger =
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
  tearDown(() => messenger.setMockMethodCallHandler(channel, null));

  test('系统多选保留文件名和字节', () async {
    messenger.setMockMethodCallHandler(channel, (call) async {
      expect(call.method, 'pick');
      return [
        for (final i in [1, 2])
          {
            'name': '$i.md',
            'bytes': Uint8List.fromList([i]),
          },
      ];
    });
    final files = await ExchangePlatform.pick();
    expect(files.map((file) => file.name), ['1.md', '2.md']);
    expect(files.last.bytes, [2]);
  });

  test('保存取消和未授权自动备份向界面返回 false', () async {
    final methods = <String>[];
    messenger.setMockMethodCallHandler(channel, (call) async {
      methods.add(call.method);
      return false;
    });
    final bytes = Uint8List(0);
    expect(await ExchangePlatform.save('notes.md', bytes), isFalse);
    expect(await ExchangePlatform.chooseBackupDirectory(), isFalse);
    expect(await ExchangePlatform.writeAutomatic('notes.zip', bytes), isFalse);
    expect(methods, ['save', 'chooseDirectory', 'automatic']);
  });
}
