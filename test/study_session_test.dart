import 'dart:io';

import 'package:ebbinghaus_notes/features/library/data/library_store.dart';
import 'package:ebbinghaus_notes/features/review/data/question_store.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('题序与草稿重启可恢复，完成事务只推进一个节点', () async {
    final root = await Directory.systemTemp.createTemp('study-session-');
    var store = await LibraryStore.open(root);
    addTearDown(() async {
      await store.close();
      await root.delete(recursive: true);
    });
    final id = await store.activeVault();
    var v = await store.vault(id);
    final note = await v.saveNote({'title': 'sample', 'body': 'text'});
    final plan = await v.schedules.start(
      noteId: note,
      settings: {'mode': 'fixed', 'practice': 'questions'},
      learningDay: '2024-01-01',
      commandId: 'start',
    );
    final tasks = await v.schedules.tasks(planId: plan);
    final first = tasks.first['id'] as String,
        second = tasks[1]['id'] as String;
    for (final key in ['a', 'b']) {
      await v.questions.save(
        tasks.first['itemId'],
        ReviewQuestion(
          id: key,
          type: QuestionType.fill,
          prompt: key,
          reference: 'example',
        ),
      );
    }
    final session = (await v.sessions.open([first, second, first]))!;
    final sid = session['id'] as String;
    expect(session['total'], 2);
    final question = session['card']['questions'][1]['id'];
    await v.sessions.position(sid, first, 1);
    await v.sessions.draft(sid, first, 1, '{"text":" example "}');
    await v.sessions.moveLast(sid, first);
    await store.close();
    store = await LibraryStore.open(root);
    v = await store.vault(id);
    final resumed = (await v.sessions.open([]))!;
    expect(resumed['card']['taskId'], second);
    await v.sessions.moveLast(sid, second);
    final c = (await v.sessions.load(sid))['card'];
    expect(c['position'], 1);
    expect(c['answers'][question], '{"text":" example "}');
    await expectLater(v.sessions.complete(sid, first, 0), throwsStateError);
    expect((await v.sessions.load(sid))['remaining'], 2);
    await Future.wait([
      v.sessions.complete(sid, first, c['version']),
      v.sessions.complete(sid, first, c['version']),
    ]);
    expect((await v.sessions.load(sid))['remaining'], 1);
    final history = await v.schedules.history(plan);
    expect(history.where((e) => e['action'] == 'complete'), hasLength(1));
    await v.trashNote(note);
    expect((await v.sessions.open([]))!['unavailable'], 1);
    expect(await v.sessions.hasActive(), isFalse);
  });
}
