import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:ebbinghaus_notes/features/library/data/library_store.dart';

void main() {
  test(
    'isolates vaults and restores notes, drafts, links and splits on restart',
    () async {
      final root = await Directory.systemTemp.createTemp();
      var store = await LibraryStore.open(root);
      try {
        final id = await store.activeVault();
        var vault = await store.vault(id);
        final target = await vault.saveNote({'title': 'Target', 'body': 'abc'});
        final source = await vault.saveNote({
          'title': 'Source',
          'body': '[[Target]]',
        });
        await vault.split(target, 0, 2);
        await vault.saveDraft('new', {'title': 'draft'});
        final other = await store.createVault('other');
        expect(await (await store.vault(other)).notes(), isEmpty);
        await store.close();
        store = await LibraryStore.open(root);
        vault = await store.vault(id);
        expect((await vault.links(source)).single['targetId'], target);
        expect((await vault.items(target)).single['snapshot'], 'ab');
        expect((await vault.draft('new'))!['title'], 'draft');
        await vault.trashNote(target);
        expect((await vault.notes(trash: true)).single['id'], target);
        await vault.restoreNote(target);
        expect((await vault.notes()).length, 2);
      } finally {
        await store.close();
        await root.delete(recursive: true);
      }
    },
  );
  test(
    'folder filters, favorite and shared media survive reopen and purge',
    () async {
      final root = await Directory.systemTemp.createTemp();
      var store = await LibraryStore.open(root);
      try {
        final id = await store.activeVault();
        var v = await store.vault(id);
        final parent = await v.createFolder('Science');
        final child = await v.createFolder('Cells', parentId: parent);
        await expectLater(
          v.updateFolder(parent, 'Science', parentId: child),
          throwsA(anything),
        );
        final media = await v.importAttachment(
          'new',
          'sample.wav',
          Stream.value('RIFF0000WAVEfmt '.codeUnits),
        );
        final key = media['id'] as String;
        final src = await v.saveNote({
          'title': 'Cell',
          'body': '![Audio](attachment:$key)',
          'folderId': child,
          'tags': ['bio'],
          'subject': 'Science',
          'difficulty': '2',
        }, draftKey: 'new');
        await v.favorite(src, true);
        final duplicate = await v.copyNote(src);
        await v.trashNote(src);
        await v.purgeNote(src);
        await store.close();
        store = await LibraryStore.open(root);
        v = await store.vault(id);
        final matches = await v.notes(
          query: 'cell',
          folderId: child,
          tag: 'bio',
          subject: 'Science',
          difficulty: '2',
          favorites: true,
        );
        expect(matches.single['id'], duplicate);
        expect(await v.notes(tag: 'bi'), isEmpty);
        final path = (await v.attachment(key))!['path'] as String;
        expect(await File(path).readAsBytes(), 'RIFF0000WAVEfmt '.codeUnits);
      } finally {
        await store.close();
        await root.delete(recursive: true);
      }
    },
  );
}
