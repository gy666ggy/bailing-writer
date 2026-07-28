import 'dart:convert';

/// 数据模型，与后端 Go 结构一一对应
/// 时间统一用 ISO8601 字符串传输，本地用 DateTime

class Book {
  final String id;
  String title;
  String summary;
  String cover;
  String status; // drafting/ongoing/completed/archived
  String genre;
  String tags;
  int targetWords;
  int sortOrder;
  int wordCount;
  DateTime createdAt;
  DateTime updatedAt;
  DateTime? deletedAt;
  bool dirty;

  Book({
    required this.id,
    required this.title,
    this.summary = '',
    this.cover = '',
    this.status = 'drafting',
    this.genre = '',
    this.tags = '',
    this.targetWords = 0,
    this.sortOrder = 0,
    this.wordCount = 0,
    required this.createdAt,
    required this.updatedAt,
    this.deletedAt,
    this.dirty = false,
  });

  factory Book.fromJson(Map<String, dynamic> j) => Book(
        id: j['id'] ?? '',
        title: j['title'] ?? '',
        summary: j['summary'] ?? '',
        cover: j['cover'] ?? '',
        status: j['status'] ?? 'drafting',
        genre: j['genre'] ?? '',
        tags: j['tags'] ?? '',
        targetWords: (j['target_words'] as num?)?.toInt() ?? 0,
        sortOrder: (j['sort_order'] as num?)?.toInt() ?? 0,
        wordCount: (j['word_count'] as num?)?.toInt() ?? 0,
        createdAt: DateTime.tryParse(j['created_at'] ?? '') ?? DateTime.now(),
        updatedAt: DateTime.tryParse(j['updated_at'] ?? '') ?? DateTime.now(),
        deletedAt: j['deleted_at'] != null
            ? DateTime.tryParse(j['deleted_at'])
            : null,
        dirty: (j['dirty'] as num?)?.toInt() == 1,
      );

  Map<String, dynamic> toJson() => {
        'id': id,
        'title': title,
        'summary': summary,
        'cover': cover,
        'status': status,
        'genre': genre,
        'tags': tags,
        'target_words': targetWords,
        'sort_order': sortOrder,
        'word_count': wordCount,
        'created_at': createdAt.toIso8601String(),
        'updated_at': updatedAt.toIso8601String(),
        'deleted_at': deletedAt?.toIso8601String(),
        'dirty': dirty ? 1 : 0,
      };

  Book copyWith({
    String? title,
    String? summary,
    String? cover,
    String? status,
    String? genre,
    String? tags,
    int? targetWords,
    int? sortOrder,
    int? wordCount,
    DateTime? updatedAt,
    DateTime? deletedAt,
    bool? dirty,
  }) =>
      Book(
        id: id,
        title: title ?? this.title,
        summary: summary ?? this.summary,
        cover: cover ?? this.cover,
        status: status ?? this.status,
        genre: genre ?? this.genre,
        tags: tags ?? this.tags,
        targetWords: targetWords ?? this.targetWords,
        sortOrder: sortOrder ?? this.sortOrder,
        wordCount: wordCount ?? this.wordCount,
        dirty: dirty ?? this.dirty,
        createdAt: createdAt,
        updatedAt: updatedAt ?? this.updatedAt,
        deletedAt: deletedAt ?? this.deletedAt,
      );
}

class Volume {
  final String id;
  final String bookId;
  String title;
  String summary;
  int sortOrder;
  DateTime createdAt;
  DateTime updatedAt;
  DateTime? deletedAt;

  Volume({
    required this.id,
    required this.bookId,
    required this.title,
    this.summary = '',
    this.sortOrder = 0,
    required this.createdAt,
    required this.updatedAt,
    this.deletedAt,
  });

  factory Volume.fromJson(Map<String, dynamic> j) => Volume(
        id: j['id'] ?? '',
        bookId: j['book_id'] ?? '',
        title: j['title'] ?? '',
        summary: j['summary'] ?? '',
        sortOrder: (j['sort_order'] as num?)?.toInt() ?? 0,
        createdAt: DateTime.tryParse(j['created_at'] ?? '') ?? DateTime.now(),
        updatedAt: DateTime.tryParse(j['updated_at'] ?? '') ?? DateTime.now(),
        deletedAt: j['deleted_at'] != null ? DateTime.tryParse(j['deleted_at']) : null,
      );

  Map<String, dynamic> toJson() => {
        'id': id,
        'book_id': bookId,
        'title': title,
        'summary': summary,
        'sort_order': sortOrder,
        'created_at': createdAt.toIso8601String(),
        'updated_at': updatedAt.toIso8601String(),
        'deleted_at': deletedAt?.toIso8601String(),
      };
}

class Chapter {
  final String id;
  final String bookId;
  String volumeId;
  String title;
  String content;
  String notes;
  int wordCount;
  String status; // draft/finalized
  int sortOrder;
  DateTime createdAt;
  DateTime updatedAt;
  DateTime? deletedAt;
  // 本地标记：是否有未同步的修改
  bool dirty;

  Chapter({
    required this.id,
    required this.bookId,
    this.volumeId = '',
    required this.title,
    this.content = '',
    this.notes = '',
    this.wordCount = 0,
    this.status = 'draft',
    this.sortOrder = 0,
    required this.createdAt,
    required this.updatedAt,
    this.deletedAt,
    this.dirty = false,
  });

  factory Chapter.fromJson(Map<String, dynamic> j) => Chapter(
        id: j['id'] ?? '',
        bookId: j['book_id'] ?? '',
        volumeId: j['volume_id'] ?? '',
        title: j['title'] ?? '',
        content: j['content'] ?? '',
        notes: j['notes'] ?? '',
        wordCount: (j['word_count'] as num?)?.toInt() ?? 0,
        status: j['status'] ?? 'draft',
        sortOrder: (j['sort_order'] as num?)?.toInt() ?? 0,
        createdAt: DateTime.tryParse(j['created_at'] ?? '') ?? DateTime.now(),
        updatedAt: DateTime.tryParse(j['updated_at'] ?? '') ?? DateTime.now(),
        deletedAt: j['deleted_at'] != null ? DateTime.tryParse(j['deleted_at']) : null,
      );

  Map<String, dynamic> toJson() => {
        'id': id,
        'book_id': bookId,
        'volume_id': volumeId,
        'title': title,
        'content': content,
        'notes': notes,
        'word_count': wordCount,
        'status': status,
        'sort_order': sortOrder,
        'created_at': createdAt.toIso8601String(),
        'updated_at': updatedAt.toIso8601String(),
        'deleted_at': deletedAt?.toIso8601String(),
      };
}

class Outline {
  final String id;
  final String bookId;
  String parentId;
  String title;
  String content;
  int sortOrder;
  DateTime createdAt;
  DateTime updatedAt;
  DateTime? deletedAt;
  bool dirty;

  Outline({
    required this.id,
    required this.bookId,
    this.parentId = '',
    required this.title,
    this.content = '',
    this.sortOrder = 0,
    required this.createdAt,
    required this.updatedAt,
    this.deletedAt,
    this.dirty = false,
  });

  factory Outline.fromJson(Map<String, dynamic> j) => Outline(
        id: j['id'] ?? '',
        bookId: j['book_id'] ?? '',
        parentId: j['parent_id'] ?? '',
        title: j['title'] ?? '',
        content: j['content'] ?? '',
        sortOrder: (j['sort_order'] as num?)?.toInt() ?? 0,
        createdAt: DateTime.tryParse(j['created_at'] ?? '') ?? DateTime.now(),
        updatedAt: DateTime.tryParse(j['updated_at'] ?? '') ?? DateTime.now(),
        deletedAt: j['deleted_at'] != null ? DateTime.tryParse(j['deleted_at']) : null,
      );

  Map<String, dynamic> toJson() => {
        'id': id,
        'book_id': bookId,
        'parent_id': parentId,
        'title': title,
        'content': content,
        'sort_order': sortOrder,
        'created_at': createdAt.toIso8601String(),
        'updated_at': updatedAt.toIso8601String(),
        'deleted_at': deletedAt?.toIso8601String(),
      };
}

class Idea {
  final String id;
  final String bookId;
  String title;
  String content;
  String color;
  String tags;
  DateTime createdAt;
  DateTime updatedAt;
  DateTime? deletedAt;
  bool dirty;

  Idea({
    required this.id,
    required this.bookId,
    required this.title,
    this.content = '',
    this.color = '',
    this.tags = '',
    required this.createdAt,
    required this.updatedAt,
    this.deletedAt,
    this.dirty = false,
  });

  factory Idea.fromJson(Map<String, dynamic> j) => Idea(
        id: j['id'] ?? '',
        bookId: j['book_id'] ?? '',
        title: j['title'] ?? '',
        content: j['content'] ?? '',
        color: j['color'] ?? '',
        tags: j['tags'] ?? '',
        createdAt: DateTime.tryParse(j['created_at'] ?? '') ?? DateTime.now(),
        updatedAt: DateTime.tryParse(j['updated_at'] ?? '') ?? DateTime.now(),
        deletedAt: j['deleted_at'] != null ? DateTime.tryParse(j['deleted_at']) : null,
      );

  Map<String, dynamic> toJson() => {
        'id': id,
        'book_id': bookId,
        'title': title,
        'content': content,
        'color': color,
        'tags': tags,
        'created_at': createdAt.toIso8601String(),
        'updated_at': updatedAt.toIso8601String(),
        'deleted_at': deletedAt?.toIso8601String(),
      };
}

class Setting {
  final String key;
  String value;
  DateTime updatedAt;
  Setting({required this.key, required this.value, required this.updatedAt});

  factory Setting.fromJson(Map<String, dynamic> j) => Setting(
        key: j['key'] ?? '',
        value: j['value'] ?? '',
        updatedAt: DateTime.tryParse(j['updated_at'] ?? '') ?? DateTime.now(),
      );

  Map<String, dynamic> toJson() => {
        'key': key,
        'value': value,
        'updated_at': updatedAt.toIso8601String(),
      };
}

class ChapterVersion {
  final String id;
  final String chapterId;
  final String content;
  final int wordCount;
  final String note;
  final DateTime createdAt;

  ChapterVersion({
    required this.id,
    required this.chapterId,
    required this.content,
    this.wordCount = 0,
    this.note = '',
    required this.createdAt,
  });

  factory ChapterVersion.fromJson(Map<String, dynamic> j) => ChapterVersion(
        id: j['id'] ?? '',
        chapterId: j['chapter_id'] ?? '',
        content: j['content'] ?? '',
        wordCount: (j['word_count'] as num?)?.toInt() ?? 0,
        note: j['note'] ?? '',
        createdAt: DateTime.tryParse(j['created_at'] ?? '') ?? DateTime.now(),
      );

  Map<String, dynamic> toJson() => {
        'id': id,
        'chapter_id': chapterId,
        'content': content,
        'word_count': wordCount,
        'note': note,
        'created_at': createdAt.toIso8601String(),
      };
}

/// 同步请求/响应
class SyncChanges {
  final List<Book> books;
  final List<Volume> volumes;
  final List<Chapter> chapters;
  final List<Outline> outlines;
  final List<Idea> ideas;
  final List<Setting> settings;

  SyncChanges({
    this.books = const [],
    this.volumes = const [],
    this.chapters = const [],
    this.outlines = const [],
    this.ideas = const [],
    this.settings = const [],
  });

  Map<String, dynamic> toJson() => {
        'books': books.map((e) => e.toJson()).toList(),
        'volumes': volumes.map((e) => e.toJson()).toList(),
        'chapters': chapters.map((e) => e.toJson()).toList(),
        'outlines': outlines.map((e) => e.toJson()).toList(),
        'ideas': ideas.map((e) => e.toJson()).toList(),
        'settings': settings.map((e) => e.toJson()).toList(),
      };

  factory SyncChanges.fromJson(Map<String, dynamic> j) => SyncChanges(
        books: ((j['books'] ?? []) as List).map((e) => Book.fromJson(e as Map<String, dynamic>)).toList(),
        volumes: ((j['volumes'] ?? []) as List).map((e) => Volume.fromJson(e as Map<String, dynamic>)).toList(),
        chapters: ((j['chapters'] ?? []) as List).map((e) => Chapter.fromJson(e as Map<String, dynamic>)).toList(),
        outlines: ((j['outlines'] ?? []) as List).map((e) => Outline.fromJson(e as Map<String, dynamic>)).toList(),
        ideas: ((j['ideas'] ?? []) as List).map((e) => Idea.fromJson(e as Map<String, dynamic>)).toList(),
        settings: ((j['settings'] ?? []) as List).map((e) => Setting.fromJson(e as Map<String, dynamic>)).toList(),
      );

  bool get isEmpty =>
      books.isEmpty &&
      volumes.isEmpty &&
      chapters.isEmpty &&
      outlines.isEmpty &&
      ideas.isEmpty &&
      settings.isEmpty;
}

class SyncResponse {
  final DateTime serverLastSync;
  final SyncChanges changes;
  final SyncChanges conflicts;

  SyncResponse({
    required this.serverLastSync,
    required this.changes,
    required this.conflicts,
  });

  factory SyncResponse.fromJson(Map<String, dynamic> j) => SyncResponse(
        serverLastSync: DateTime.tryParse(j['server_last_sync'] ?? '') ?? DateTime.now(),
        changes: SyncChanges.fromJson(j['changes'] ?? {}),
        conflicts: SyncChanges.fromJson(j['conflicts'] ?? {}),
      );
}

class BookStats {
  final int totalBooks;
  final int totalChapters;
  final int totalWords;
  BookStats({this.totalBooks = 0, this.totalChapters = 0, this.totalWords = 0});

  factory BookStats.fromJson(Map<String, dynamic> j) => BookStats(
        totalBooks: (j['total_books'] as num?)?.toInt() ?? 0,
        totalChapters: (j['total_chapters'] as num?)?.toInt() ?? 0,
        totalWords: (j['total_words'] as num?)?.toInt() ?? 0,
      );
}

/// API 统一响应包装
class ApiResponse {
  final int code;
  final String message;
  final dynamic data;
  ApiResponse({required this.code, required this.message, this.data});

  factory ApiResponse.fromJson(Map<String, dynamic> j) => ApiResponse(
        code: (j['code'] as num?)?.toInt() ?? -1,
        message: j['message'] ?? '',
        data: j['data'],
      );
}

// 辅助：dynamic 解析为 List<Map>
List<Map<String, dynamic>> parseList(dynamic v) {
  if (v is List) {
    return v.map((e) => Map<String, dynamic>.from(e as Map)).toList();
  }
  return [];
}

Map<String, dynamic> parseMap(dynamic v) {
  if (v is Map) return Map<String, dynamic>.from(v);
  return {};
}

// ignore: unused_element
dynamic _jsonDecode(String s) => jsonDecode(s);
