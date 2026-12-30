import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:crypto/crypto.dart';
import 'package:ebbinghaus_notes/features/exchange/backup_page.dart';
import 'package:ebbinghaus_notes/features/exchange/safe_zip.dart';
import 'package:ebbinghaus_notes/features/library/data/library_impl.dart';
import 'package:ebbinghaus_notes/features/library/data/library_store.dart';
import 'package:ebbinghaus_notes/features/settings/display_page.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  late Directory dir;
  late LibraryStore store;
  late BackupService service;
  late String first;
  setUp(() async {
    dir = await Directory.systemTemp.createTemp('backup_test_');
    store = await LibraryStore.open(dir);
    first = await store.activeVault();
    service = BackupService(store);
  });
  tearDown(() async {
    await store.close();
    await dir.delete(recursive: true);
  });
  test('普通备份保存显示偏好，缺失和非法选项不会覆盖本机偏好', () async {
    for (final accent in Accent.values) {
      final values = <String, Object>{
        'display.accent': accent.name,
        'display.size': accent.index % 3,
        'display.reduced': accent.index.isEven,
      };
      SharedPreferences.setMockInitialValues(values);
      final prefs = await SharedPreferences.getInstance();
      final settings = backupSettings(prefs, null);
      expect(settings, values);
      final preview = await service.preview(
        await service.export(settings: settings),
      );
      expect(preview.settings, values);
    }
    final invalid = {
      'display.accent': 'unknown',
      'display.size': 3,
      'display.reduced': 1,
      'display.extra': true,
    };
    for (final entry in invalid.entries) {
      expect(supportedSetting(entry.key, entry.value), isFalse);
    }
    expect(supportedSetting('display.size', -1), isFalse);
    expect(supportedSetting('display.size', 1.0), isFalse);
    final rejected = await service.preview(
      await service.export(settings: invalid),
    );
    expect(rejected.settings, isEmpty);
    final old = await service.preview(
      await service.export(settings: {'themeMode': 'dark'}),
    );
    expect(old.settings, {'themeMode': 'dark'});
  });

  test('multi-vault clone restores private attachments, links, drafts and approved settings', () async {
    final v = await store.vault(first);
    final data = Uint8List.fromList([137, 80, 78, 71, 13, 10, 26, 10]);
    final a = await v.importAttachment('new', 'image.png', Stream.value(data));
    final target = await v.saveNote({'title': 'Target'});
    final origin = await v.saveNote({
      'title': 'Note',
      'body': '[[Target]] ![](attachment:${a['id']})',
    }, draftKey: 'new');
    await v.saveDraft('later', {'title': 'Draft'});
    final second = await store.createVault('Two');
    final bytes = await service.export(
      settings: {'themeMode': 'dark', 'reminder.due': true, 'apiKey': 'secret'},
    );
    final preview = await service.preview(bytes);
    expect(preview.attachments, 1);
    expect(preview.settings, {'themeMode': 'dark', 'reminder.due': true});
    final ids = await service.restore(preview);
    expect(await store.activeVault(), ids[second]);
    final clone = await store.vault(ids[first]!);
    expect((await clone.links(origin)).single['targetId'], target);
    expect((await clone.draft('later'))!['title'], 'Draft');
    expect(
      await File((await clone.attachment(a['id']))!['path']).readAsBytes(),
      data,
    );
  });
  test('hash and foreign key damage, stale preview and unconfirmed replacement preserve catalog', () async {
    final v = await store.vault(first);
    final id = await v.saveNote({'title': 'Original'});
    final bytes = await service.export();
    final files = SafeZip.decode(bytes);
    final key = 'vaults/$first/data.json';
    final tables = jsonDecode(utf8.decode(files[key]!));
    tables['notes'][0]['folderId'] = 'missing';
    files[key] = Uint8List.fromList(utf8.encode(jsonEncode(tables)));
    await expectLater(
      service.preview(SafeZip.encode(files)),
      throwsFormatException,
    );
    final manifest = jsonDecode(utf8.decode(files['manifest.json']!));
    manifest['files'][key] = {
      'size': files[key]!.length,
      'sha256': sha256.convert(files[key]!).toString(),
    };
    files['manifest.json'] = Uint8List.fromList(
      utf8.encode(jsonEncode(manifest)),
    );
    await expectLater(
      service.preview(SafeZip.encode(files)),
      throwsA(anything),
    );
    final plan = await service.preview(bytes, mode: RestoreMode.replaceAll);
    await expectLater(service.restore(plan), throwsStateError);
    await v.favorite(id, true);
    await expectLater(
      service.restore(plan, confirmReplace: true),
      throwsStateError,
    );
    expect(await store.activeVault(), first);
    final current = await service.preview(bytes, mode: RestoreMode.replaceAll);
    await service.restore(current, confirmReplace: true);
    final point = (await service.recoveryPoints()).single;
    final before = await service.preview(
      await service.readRecoveryPoint(point),
    );
    final map = await service.restore(before);
    expect(
      (await (await store.vault(map[first]!)).note(id))!['favorite'],
      true,
    );
  });
  test('merge preserves local edits and adds new notes', () async {
    final v = await store.vault(first);
    final id = await v.saveNote({'title': 'Shared'});
    final clone = (await service.restore(
      await service.preview(await service.export()),
    ))[first]!;
    final other = await store.vault(clone);
    await other.favorite(id, true);
    final fresh = await other.saveNote({'title': 'New'});
    final incoming = await service.export(vaultIds: {clone});
    final plan = await service.preview(
      incoming,
      mode: RestoreMode.merge,
      targetId: first,
    );
    expect(plan.conflicts, greaterThan(0));
    final mapping = await service.restore(plan);
    final merged = await store.vault(mapping[clone]!);
    expect((await merged.note(id))!['favorite'], false);
    expect((await merged.note(fresh))!['title'], 'New');
  });
}
