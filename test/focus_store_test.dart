import 'dart:io';

import 'package:ebbinghaus_notes/features/focus/focus_store.dart';
import 'package:ebbinghaus_notes/features/library/data/library_store.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('暂停跨闰日、重开恢复、重复结束及按日复算', () async {
    final directory = await Directory.systemTemp.createTemp('focus-test');
    var library = await LibraryStore.open(directory);
    final id = await library.activeVault();
    var focus = (await library.vault(id)).focus;
    final origin = DateTime(2024, 2, 29, 23, 59);
    FocusInstant instant(int min) => FocusInstant(
      origin.add(Duration(minutes: min)),
      boot: 3,
      tick: 1000 + min * 60000,
    );
    try {
      await focus.start(
        id: 'demo',
        mode: 'down',
        kind: 'review',
        minutes: 5,
        at: instant(0),
      );
      await focus.change('demo', 'pause', at: instant(2));
      await library.close();
      library = await LibraryStore.open(directory);
      focus = (await library.vault(id)).focus;
      expect((await focus.current(at: instant(10)))!['total'], 120000);
      await focus.change('demo', 'resume', at: instant(10));
      expect((await focus.current(at: instant(20)))!['active'], isNull);
      await focus.change('demo', 'finish', at: instant(22));
      final days = await focus.days(at: instant(22));
      expect(
        days,
        containsAll([
          {'day': '2024-02-29', 'kind': 'review', 'milliseconds': 60000},
          {'day': '2024-03-01', 'kind': 'review', 'milliseconds': 240000},
        ]),
      );
      expect(days.length, 2);
      await focus.start(id: 'demo', mode: 'up', kind: 'study', at: instant(25));
      expect((await focus.current(at: instant(26)))!['active'], isNull);
      await focus.start(
        id: 'running',
        mode: 'up',
        kind: 'study',
        at: instant(30),
      );
      final shifted = FocusInstant(origin, boot: 3, tick: 1000 + 32 * 60000);
      final row = (await focus.current(at: shifted))!;
      expect(row['total'], 120000);
      expect(row['warning'], 1);
      final reboot = FocusInstant(
        origin.add(const Duration(minutes: 40)),
        boot: 4,
        tick: 50,
      );
      expect((await focus.current(at: reboot))!['total'], 600000);
    } finally {
      await library.close();
      await directory.delete(recursive: true);
    }
  });
}
