import 'dart:io';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:sqflite/sqflite.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import '../models/models.dart';

/// 本地 SQLite 数据库（离线优先）
/// 所有写操作先落本地，由 SyncManager 异步推送到服务器
class LocalDb {
  static Database? _db;

  static Future<Database> get() async {
    if (_db != null) return _db!;
    // 桌面端用 FFI
    if (Platform.isWindows || Platform.isLinux || Platform.isMacOS) {
      sqfliteFfiInit();
      databaseFactory = databaseFactoryFfi;
    }
    final dir = await getApplicationDocumentsDirectory();
    final path = p.join(dir.path, 'bailing_writer.db');
    _db = await openDatabase(
      path,
      version: 1,
      onCreate: _onCreate,
    );
    return _db!;
  }

  static Future<void> _onCreate(Database db, int v) async {
    await db.execute('''
CREATE TABLE IF NOT EXISTS books (
  id TEXT PRIMARY KEY, title TEXT, summary TEXT, cover TEXT,
  status TEXT, genre TEXT, tags TEXT, target_words INTEGER,
  sort_order INTEGER, word_count INTEGER,
  created_at TEXT, updated_at TEXT, deleted_at TEXT, dirty INTEGER DEFAULT 0
)''');
    await db.execute('CREATE INDEX IF NOT EXISTS idx_books_dirty ON books(dirty)');
    await db.execute('CREATE INDEX IF NOT EXISTS idx_books_sort ON books(sort_order)');

    await db.execute('''
CREATE TABLE IF NOT EXISTS volumes (
  id TEXT PRIMARY KEY, book_id TEXT, title TEXT, summary TEXT,
  sort_order INTEGER, created_at TEXT, updated_at TEXT, deleted_at TEXT, dirty INTEGER DEFAULT 0
)''');
    await db.execute('CREATE INDEX IF NOT EXISTS idx_vols_book ON volumes(book_id)');

    await db.execute('''
CREATE TABLE IF NOT EXISTS chapters (
  id TEXT PRIMARY KEY, book_id TEXT, volume_id TEXT, title TEXT,
  content TEXT, notes TEXT, word_count INTEGER, status TEXT,
  sort_order INTEGER, created_at TEXT, updated_at TEXT, deleted_at TEXT, dirty INTEGER DEFAULT 0
)''');
    await db.execute('CREATE INDEX IF NOT EXISTS idx_ch_book ON chapters(book_id)');
    await db.execute('CREATE INDEX IF NOT EXISTS idx_ch_vol ON chapters(volume_id)');
    await db.execute('CREATE INDEX IF NOT EXISTS idx_ch_dirty ON chapters(dirty)');

    await db.execute('''
CREATE TABLE IF NOT EXISTS outlines (
  id TEXT PRIMARY KEY, book_id TEXT, parent_id TEXT, title TEXT, content TEXT,
  sort_order INTEGER, created_at TEXT, updated_at TEXT, deleted_at TEXT, dirty INTEGER DEFAULT 0
)''');
    await db.execute('CREATE INDEX IF NOT EXISTS idx_out_book ON outlines(book_id)');

    await db.execute('''
CREATE TABLE IF NOT EXISTS ideas (
  id TEXT PRIMARY KEY, book_id TEXT, title TEXT, content TEXT, color TEXT, tags TEXT,
  created_at TEXT, updated_at TEXT, deleted_at TEXT, dirty INTEGER DEFAULT 0
)''');

    await db.execute('''
CREATE TABLE IF NOT EXISTS settings (
  key TEXT PRIMARY KEY, value TEXT, updated_at TEXT
)''');

    await db.execute('''
CREATE TABLE IF NOT EXISTS chapter_versions (
  id TEXT PRIMARY KEY, chapter_id TEXT, content TEXT, word_count INTEGER,
  note TEXT, created_at TEXT
)''');
    await db.execute('CREATE INDEX IF NOT EXISTS idx_cv_chapter ON chapter_versions(chapter_id)');

    // 写作记录（每日字数统计）
    await db.execute('''
CREATE TABLE IF NOT EXISTS writing_log (
  date TEXT PRIMARY KEY, words INTEGER, duration_sec INTEGER
)''');
  }

  // ===== Books =====
  static Future<List<Book>> listBooks({bool includeDeleted = false}) async {
    final db = await get();
    final where = includeDeleted ? '' : 'WHERE deleted_at IS NULL';
    final rows = await db.query('books', where: where.isEmpty ? null : where.replaceFirst('WHERE ', ''), orderBy: 'sort_order, created_at');
    return rows.map(Book.fromJson).toList();
  }

  static Future<Book?> getBook(String id) async {
    final db = await get();
    final rows = await db.query('books', where: 'id = ?', whereArgs: [id]);
    if (rows.isEmpty) return null;
    return Book.fromJson(rows.first);
  }

  static Future<void> upsertBook(Book b, {bool dirty = false}) async {
    final db = await get();
    final m = b.toJson();
    m['dirty'] = dirty ? 1 : 0;
    await db.insert('books', m, conflictAlgorithm: ConflictAlgorithm.replace);
  }

  static Future<void> softDeleteBook(String id) async {
    final db = await get();
    final now = DateTime.now().toIso8601String();
    await db.update('books', {'deleted_at': now, 'updated_at': now, 'dirty': 1},
        where: 'id = ?', whereArgs: [id]);
  }

  static Future<List<Book>> dirtyBooks() async {
    final db = await get();
    final rows = await db.query('books', where: 'dirty = 1');
    return rows.map(Book.fromJson).toList();
  }

  static Future<void> clearDirtyBook(String id) async {
    final db = await get();
    await db.update('books', {'dirty': 0}, where: 'id = ?', whereArgs: [id]);
  }

  // ===== Volumes =====
  static Future<List<Volume>> listVolumes(String bookId) async {
    final db = await get();
    final rows = await db.query('volumes',
        where: 'book_id = ? AND deleted_at IS NULL', whereArgs: [bookId], orderBy: 'sort_order');
    return rows.map(Volume.fromJson).toList();
  }

  static Future<void> upsertVolume(Volume v, {bool dirty = false}) async {
    final db = await get();
    final m = v.toJson();
    m['dirty'] = dirty ? 1 : 0;
    await db.insert('volumes', m, conflictAlgorithm: ConflictAlgorithm.replace);
  }

  static Future<void> softDeleteVolume(String id) async {
    final db = await get();
    final now = DateTime.now().toIso8601String();
    await db.update('volumes', {'deleted_at': now, 'updated_at': now, 'dirty': 1},
        where: 'id = ?', whereArgs: [id]);
  }

  static Future<List<Volume>> dirtyVolumes() async {
    final db = await get();
    return (await db.query('volumes', where: 'dirty = 1')).map(Volume.fromJson).toList();
  }

  static Future<void> clearDirtyVolume(String id) async {
    final db = await get();
    await db.update('volumes', {'dirty': 0}, where: 'id = ?', whereArgs: [id]);
  }

  // ===== Chapters =====
  static Future<List<Chapter>> listChapters(String bookId) async {
    final db = await get();
    final rows = await db.query('chapters',
        where: 'book_id = ? AND deleted_at IS NULL', whereArgs: [bookId], orderBy: 'sort_order');
    return rows.map(Chapter.fromJson).toList();
  }

  static Future<Chapter?> getChapter(String id) async {
    final db = await get();
    final rows = await db.query('chapters', where: 'id = ?', whereArgs: [id]);
    if (rows.isEmpty) return null;
    return Chapter.fromJson(rows.first);
  }

  static Future<void> upsertChapter(Chapter c, {bool dirty = false}) async {
    final db = await get();
    final m = c.toJson();
    m['dirty'] = dirty ? 1 : 0;
    await db.insert('chapters', m, conflictAlgorithm: ConflictAlgorithm.replace);
  }

  static Future<void> softDeleteChapter(String id) async {
    final db = await get();
    final now = DateTime.now().toIso8601String();
    await db.update('chapters', {'deleted_at': now, 'updated_at': now, 'dirty': 1},
        where: 'id = ?', whereArgs: [id]);
  }

  static Future<List<Chapter>> dirtyChapters() async {
    final db = await get();
    return (await db.query('chapters', where: 'dirty = 1')).map(Chapter.fromJson).toList();
  }

  static Future<void> clearDirtyChapter(String id) async {
    final db = await get();
    await db.update('chapters', {'dirty': 0}, where: 'id = ?', whereArgs: [id]);
  }

  /// 章节历史版本
  static Future<void> addChapterVersion(ChapterVersion v) async {
    final db = await get();
    await db.insert('chapter_versions', {
      'id': v.id,
      'chapter_id': v.chapterId,
      'content': v.content,
      'word_count': v.wordCount,
      'note': v.note,
      'created_at': v.createdAt.toIso8601String(),
    }, conflictAlgorithm: ConflictAlgorithm.replace);
  }

  static Future<List<ChapterVersion>> listChapterVersions(String chapterId) async {
    final db = await get();
    final rows = await db.query('chapter_versions',
        where: 'chapter_id = ?', whereArgs: [chapterId], orderBy: 'created_at DESC', limit: 100);
    return rows.map(ChapterVersion.fromJson).toList();
  }

  // ===== Outlines =====
  static Future<List<Outline>> listOutlines(String bookId) async {
    final db = await get();
    final rows = await db.query('outlines',
        where: 'book_id = ? AND deleted_at IS NULL', whereArgs: [bookId], orderBy: 'sort_order');
    return rows.map(Outline.fromJson).toList();
  }

  static Future<void> upsertOutline(Outline o, {bool dirty = false}) async {
    final db = await get();
    final m = o.toJson();
    m['dirty'] = dirty ? 1 : 0;
    await db.insert('outlines', m, conflictAlgorithm: ConflictAlgorithm.replace);
  }

  static Future<void> softDeleteOutline(String id) async {
    final db = await get();
    final now = DateTime.now().toIso8601String();
    await db.update('outlines', {'deleted_at': now, 'updated_at': now, 'dirty': 1},
        where: 'id = ?', whereArgs: [id]);
  }

  static Future<List<Outline>> dirtyOutlines() async {
    final db = await get();
    return (await db.query('outlines', where: 'dirty = 1')).map(Outline.fromJson).toList();
  }

  static Future<void> clearDirtyOutline(String id) async {
    final db = await get();
    await db.update('outlines', {'dirty': 0}, where: 'id = ?', whereArgs: [id]);
  }

  // ===== Ideas =====
  static Future<List<Idea>> listIdeas() async {
    final db = await get();
    final rows = await db.query('ideas',
        where: 'deleted_at IS NULL', orderBy: 'updated_at DESC');
    return rows.map(Idea.fromJson).toList();
  }

  static Future<void> upsertIdea(Idea i, {bool dirty = false}) async {
    final db = await get();
    final m = i.toJson();
    m['dirty'] = dirty ? 1 : 0;
    await db.insert('ideas', m, conflictAlgorithm: ConflictAlgorithm.replace);
  }

  static Future<void> softDeleteIdea(String id) async {
    final db = await get();
    final now = DateTime.now().toIso8601String();
    await db.update('ideas', {'deleted_at': now, 'updated_at': now, 'dirty': 1},
        where: 'id = ?', whereArgs: [id]);
  }

  static Future<List<Idea>> dirtyIdeas() async {
    final db = await get();
    return (await db.query('ideas', where: 'dirty = 1')).map(Idea.fromJson).toList();
  }

  static Future<void> clearDirtyIdea(String id) async {
    final db = await get();
    await db.update('ideas', {'dirty': 0}, where: 'id = ?', whereArgs: [id]);
  }

  // ===== Settings =====
  static Future<List<Setting>> listSettings() async {
    final db = await get();
    final rows = await db.query('settings');
    return rows.map(Setting.fromJson).toList();
  }

  static Future<void> upsertSetting(Setting s, {bool dirty = false}) async {
    final db = await get();
    await db.insert('settings', {
      'key': s.key,
      'value': s.value,
      'updated_at': s.updatedAt.toIso8601String(),
    }, conflictAlgorithm: ConflictAlgorithm.replace);
  }

  // ===== 写作记录 =====
  static Future<void> logWriting(int words, int durationSec) async {
    final db = await get();
    final today = DateTime.now().toIso8601String().substring(0, 10);
    final rows = await db.query('writing_log', where: 'date = ?', whereArgs: [today]);
    final existing = rows.isNotEmpty ? (rows.first['words'] as int) : 0;
    final existingSec = rows.isNotEmpty ? (rows.first['duration_sec'] as int) : 0;
    await db.insert('writing_log', {
      'date': today,
      'words': existing + words,
      'duration_sec': existingSec + durationSec,
    }, conflictAlgorithm: ConflictAlgorithm.replace);
  }

  static Future<int> todayWords() async {
    final db = await get();
    final today = DateTime.now().toIso8601String().substring(0, 10);
    final rows = await db.query('writing_log', where: 'date = ?', whereArgs: [today]);
    if (rows.isEmpty) return 0;
    return rows.first['words'] as int;
  }

  /// 最近 30 天每日字数
  static Future<List<Map<String, dynamic>>> dailyWords(int days) async {
    final db = await get();
    return db.query('writing_log', orderBy: 'date DESC', limit: days);
  }
}
