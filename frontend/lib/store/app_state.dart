import 'package:flutter/foundation.dart';
import 'package:uuid/uuid.dart';

import '../api/api_client.dart';
import '../config/app_config.dart';
import '../db/local_db.dart';
import '../models/models.dart';
import '../sync/sync_manager.dart';

/// 全局应用状态
/// 页面通过 Provider.of<AppState>(context) 访问
class AppState extends ChangeNotifier {
  late AppConfig config;
  ApiClient? api;
  SyncManager? syncMgr;

  List<Book> books = [];
  bool _initialized = false;
  bool get initialized => _initialized;

  SyncState syncState = SyncState.idle;
  String? syncError;
  bool get isSyncing => syncState == SyncState.syncing;
  bool get isConfigured => config.isConfigured;

  final _uuid = const Uuid();

  Future<void> init() async {
    config = await AppConfig.load();
    await LocalDb.get(); // 确保本地库初始化
    _rebuildClients();
    await refreshBooks();
    if (config.isConfigured) {
      syncMgr?.startAutoSync();
      // 后台同步，不阻塞 UI
      sync();
    }
    _initialized = true;
    notifyListeners();
  }

  void _rebuildClients() {
    if (config.isConfigured) {
      api = ApiClient(baseUrl: config.serverUrl, token: config.authToken);
      syncMgr = SyncManager(config, onStateChange: (s, err) {
        syncState = s;
        syncError = err;
        notifyListeners();
        if (s == SyncState.success) {
          refreshBooks();
        }
      });
    } else {
      api = null;
      syncMgr = null;
      syncState = SyncState.idle;
    }
  }

  /// 保存服务器配置（地址 + token）
  Future<bool> saveServerConfig(String url, String token) async {
    config.serverUrl = url.trim();
    config.authToken = token.trim();
    await config.save();
    _rebuildClients();
    notifyListeners();
    // 测试连接
    if (syncMgr != null) {
      final ok = await syncMgr!.testConnection();
      if (ok) {
        await sync();
      }
      return ok;
    }
    return false;
  }

  /// 手动触发同步
  Future<SyncResult> sync() async {
    if (syncMgr == null) {
      return SyncResult(success: false, error: '未配置服务器');
    }
    final r = await syncMgr!.sync();
    if (r.success) {
      await refreshBooks();
    }
    return r;
  }

  // ===== Books =====
  Future<void> refreshBooks() async {
    books = await LocalDb.listBooks();
    notifyListeners();
  }

  Future<Book> createBook({
    required String title,
    String summary = '',
    String genre = '',
    int targetWords = 0,
  }) async {
    final now = DateTime.now();
    final book = Book(
      id: _uuid.v4(),
      title: title,
      summary: summary,
      genre: genre,
      targetWords: targetWords,
      createdAt: now,
      updatedAt: now,
    );
    await LocalDb.upsertBook(book, dirty: true);
    books.add(book);
    books.sort((a, b) => a.sortOrder.compareTo(b.sortOrder));
    notifyListeners();
    _tryBackgroundSync();
    return book;
  }

  Future<void> updateBook(Book book) async {
    final updated = book.copyWith(updatedAt: DateTime.now());
    await LocalDb.upsertBook(updated, dirty: true);
    final idx = books.indexWhere((b) => b.id == updated.id);
    if (idx >= 0) books[idx] = updated;
    notifyListeners();
    _tryBackgroundSync();
  }

  Future<void> deleteBook(String id) async {
    await LocalDb.softDeleteBook(id);
    books.removeWhere((b) => b.id == id);
    notifyListeners();
    _tryBackgroundSync();
  }

  Future<void> reorderBooks(int oldIdx, int newIdx) async {
    if (newIdx > books.length) newIdx = books.length;
    if (oldIdx < newIdx) newIdx--;
    final item = books.removeAt(oldIdx);
    books.insert(newIdx, item);
    final now = DateTime.now();
    for (var i = 0; i < books.length; i++) {
      if (books[i].sortOrder != i) {
        final updated = books[i].copyWith(sortOrder: i, updatedAt: now);
        books[i] = updated;
        await LocalDb.upsertBook(updated, dirty: true);
      }
    }
    notifyListeners();
    _tryBackgroundSync();
  }

  // ===== 章节辅助 =====
  Future<Chapter> createChapter({
    required String bookId,
    String volumeId = '',
    required String title,
    String content = '',
    int sortOrder = 0,
  }) async {
    final now = DateTime.now();
    final ch = Chapter(
      id: _uuid.v4(),
      bookId: bookId,
      volumeId: volumeId,
      title: title,
      content: content,
      sortOrder: sortOrder,
      createdAt: now,
      updatedAt: now,
    );
    await LocalDb.upsertChapter(ch, dirty: true);
    _tryBackgroundSync();
    return ch;
  }

  Future<void> saveChapter(Chapter ch) async {
    final updated = Chapter(
      id: ch.id,
      bookId: ch.bookId,
      volumeId: ch.volumeId,
      title: ch.title,
      content: ch.content,
      notes: ch.notes,
      wordCount: ch.wordCount,
      status: ch.status,
      sortOrder: ch.sortOrder,
      createdAt: ch.createdAt,
      updatedAt: DateTime.now(),
      deletedAt: ch.deletedAt,
    );
    await LocalDb.upsertChapter(updated, dirty: true);
    _tryBackgroundSync();
  }

  Future<void> deleteChapter(String id) async {
    await LocalDb.softDeleteChapter(id);
    _tryBackgroundSync();
  }

  // ===== 设置项 =====
  Future<void> setThemeMode(String mode) async {
    config.themeMode = mode;
    await config.save();
    notifyListeners();
  }

  Future<void> setFont(String family, double size, double lineHeight) async {
    config.fontFamily = family;
    config.fontSize = size;
    config.lineHeight = lineHeight;
    await config.save();
    notifyListeners();
  }

  Future<void> setDailyGoal(int goal) async {
    config.dailyGoal = goal;
    await config.save();
    notifyListeners();
  }

  Future<void> setAutoSaveSec(int sec) async {
    config.autoSaveSec = sec;
    await config.save();
    notifyListeners();
  }

  void _tryBackgroundSync() {
    if (syncMgr != null && config.isConfigured) {
      syncMgr!.sync(); // fire and forget
    }
  }
}
