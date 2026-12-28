import 'package:ebbinghaus_notes/features/reminders/reminder_platform.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const channel = MethodChannel('ebbinghaus/reminders');
  final messenger =
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
  tearDown(() => messenger.setMockMethodCallHandler(channel, null));

  test('denied permission is returned without retrying', () async {
    final methods = <String>[];
    messenger.setMockMethodCallHandler(channel, (call) async {
      methods.add(call.method);
      return false;
    });
    expect(await ReminderPlatform.permission(), isFalse);
    expect(await ReminderPlatform.requestPermission(), isFalse);
    expect(methods, ['permission', 'requestPermission']);
  });

  test('replacement preserves local wall date and focus instant', () async {
    MethodCall? sent;
    messenger.setMockMethodCallHandler(channel, (call) async {
      sent = call;
      return null;
    });
    final instant = DateTime(2028, 2, 29, 23, 55);
    await ReminderPlatform.replace(
      [
        ReminderAlarm(
          id: 'synthetic',
          kind: 'focus',
          at: instant,
          title: 'Timer',
          body: 'Time elapsed',
          vaultId: 'v',
        ),
      ],
      sound: false,
      quietStart: 1380,
      quietEnd: 420,
    );
    final args = sent!.arguments as Map;
    final alarm = (args['alarms'] as List).single as Map;
    expect(alarm['wall'], [2028, 2, 29, 23, 55, 0]);
    expect(alarm['instant'], instant.millisecondsSinceEpoch);
    expect(args['sound'], false);
    expect(args['quietEnd'], 420);
  });

  test('cold launch delivers selected task and vault', () async {
    messenger.setMockMethodCallHandler(
      channel,
      (call) async => {'kind': 'task', 'vaultId': 'v', 'taskId': 't'},
    );
    Map<String, String>? target;
    await ReminderPlatform.listen((value) => target = value);
    expect(target, {'kind': 'task', 'vaultId': 'v', 'taskId': 't'});
  });
}
