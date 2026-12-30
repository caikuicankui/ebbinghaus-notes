import '../../review/data/schedule_store.dart';

import '../../review/data/archive_store.dart';
import '../../review/data/session_store.dart';
import '../../review/data/question_store.dart';

import 'dart:io';

import '../../stats/study_report.dart';
import '../../focus/focus_store.dart';

import 'library_impl.dart';

typedef Row = Map<String, dynamic>;

abstract class LibraryStore {
  static Future<LibraryStore> open(Directory root) => openLibrary(root);
  Future<List<Row>> vaults(); // id,name
  Future<String> activeVault();
  Future<String> createVault(String name);
  Future<void> selectVault(String id);
  Future<void> renameVault(String id, String name);
  Future<void> deleteVault(String id);
  Future<VaultStore> vault(String id);
  Future<void> close();
}

abstract class VaultStore {
  Future<StudyReport> statistics(ReportRange range, String today);
  FocusStore get focus;
  ScheduleStore get schedules;
  QuestionStore get questions;
  SessionStore get sessions;
  ArchiveStore get archive;
  String get id;
  // Notes: id,title,body,subject,chapter,folderId,tags (List<String>),
  // importance,difficulty,learningDate (strings),favorite(bool),version(int),
  // createdAt,updatedAt,trashedAt (ISO UTC strings).
  Future<List<Row>> notes({
    String query = '',
    bool trash = false,
    bool favorites = false,
    String? folderId,
    String? tag,
    String? subject,
    String? difficulty,
    String sort = 'updated',
    int limit = 100,
    int offset = 0,
    // 列表只返回标题、摘要、收藏及更新时间；编辑和导出保持完整行。
    bool previewOnly = false,
  });
  Future<Row?> note(String id);
  Future<String> saveNote(Row fields, {String? draftKey});
  Future<void> saveDraft(String key, Row fields);
  Future<Row?> draft(String key);
  Future<void> discardDraft(String key);
  Future<void> trashNote(String id);
  Future<void> restoreNote(String id);
  Future<void> purgeNote(String id);
  Future<void> favorite(String id, bool value);
  Future<String> copyNote(String id);
  Future<List<Row>> folders(); // id,name,parentId
  Future<String> createFolder(String name, {String? parentId});
  Future<void> updateFolder(String id, String name, {String? parentId});
  Future<void> deleteFolder(String id); // empty folders only
  Future<List<Row>> items(String noteId); // id,snapshot,start,end,stale(bool)
  Future<String> split(String noteId, int start, int end);
  Future<void> rebind(String itemId, int start, int end);
  Future<List<Row>> links(
    String noteId,
  ); // raw,targetId (nullable),candidates (List<String>)
  Future<List<Row>> backlinks(String noteId); // id,title
  Future<void> bindLink(String noteId, String raw, String targetId);
  // Imported media is owned by draftKey until saved; embed as attachment:<id>.
  Future<Row> importAttachment(
    String draftKey,
    String name,
    Stream<List<int>> bytes,
  );
  Future<Row?> attachment(
    String id,
  ); // id,name,mime,path (absolute validated private path)
}
