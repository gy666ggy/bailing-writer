import 'dart:async';

import '../api/api_client.dart';
import '../config/app_config.dart';
import '../db/local_db.dart';
import '../models/models.dart';

/// 同步状态
enum SyncState { idle, syncing, success, failed }

/// 同步管理器：离线优先
///   1. 收集本地 dirty 记录
///   2. 调用 /api/sync 上传，服务端 LWW 合并
///   3. 应用服务端变更到本地（dirty=false）
///   4. 冲突数据：以服务端版本覆盖本地（单用户场景足够）
///   5. 清除已上传记录的 dirty 标记
///   6. 更新 lastSync
class SyncManager {
  final AppConfig config;
  ApiClient? _client;
  Timer? _timer;
  final void Function(SyncState, String?)? onStateChange;

  SyncState _state = SyncState.idle;
  SyncState get state => _state;
  String? lastError;

  SyncManager(this.config, {this.onStateChange}) {
    _rebuild();
  }

  void _rebuild() {
    if (config.isConfigured) {
      _client = ApiClient(baseUrl: config.serverUrl, token: config.authToken);
    } else {
      _client = null;
    }
  }

  void reconfigure(AppConfig newConfig) {
    _rebuild();
  }

  void startAutoSync({Duration interval = const Duration(seconds: 30)}) {
    _timer?.cancel();
    _timer = Timer.periodic(interval, (_) => sync());
  }

  void stopAutoSync() {
    _timer?.cancel();
    _timer = null;
  }

  Future<bool> testConnection() async {
    if (_client == null) return false;
    try {
      await _client!.checkHealth();
      return true;
    } catch (_) {
      return false;
    }
  }

  Future<SyncResult> sync() async {
    if (_client == null) {
      return SyncResult(success: false, error: '未配置服务器');
    }
    if (_state == SyncState.syncing) {
      return SyncResult(success: false, error: '正在同步中');
    }
    _setState(SyncState.syncing, null);
    try {
      // 1. 收集本地变更
      final dirtyBooks = await LocalDb.dirtyBooks();
      final dirtyVolumes = await LocalDb.dirtyVolumes();
      final dirtyChapters = await LocalDb.dirtyChapters();
      final dirtyOutlines = await LocalDb.dirtyOutlines();
      final dirtyIdeas = await LocalDb.dirtyIdeas();

      final changes = SyncChanges(
        books: dirtyBooks,
        volumes: dirtyVolumes,
        chapters: dirtyChapters,
        outlines: dirtyOutlines,
        ideas: dirtyIdeas,
      );

      // 2. 上传 + 拉取
      final resp = await _client!.sync(changes, config.lastSync);

      // 3. 应用服务端变更
      await _applyChanges(resp.changes, fromServer: true);

      // 4. 处理冲突：服务端版本较新，覆盖本地
      await _applyChanges(resp.conflicts, fromServer: true);

      // 5. 清除已上传记录的 dirty
      for (final b in dirtyBooks) {
        await LocalDb.clearDirtyBook(b.id);
      }
      for (final v in dirtyVolumes) {
        await LocalDb.clearDirtyVolume(v.id);
      }
      for (final c in dirtyChapters) {
        await LocalDb.clearDirtyChapter(c.id);
      }
      for (final o in dirtyOutlines) {
        await LocalDb.clearDirtyOutline(o.id);
      }
      for (final i in dirtyIdeas) {
        await LocalDb.clearDirtyIdea(i.id);
      }

      // 6. 更新 lastSync
      await config.setLastSync(resp.serverLastSync);

      _setState(SyncState.success, null);
      return SyncResult(
        success: true,
        uploaded: dirtyBooks.length +
            dirtyVolumes.length +
            dirtyChapters.length +
            dirtyOutlines.length +
            dirtyIdeas.length,
        downloaded: resp.changes.books.length +
            resp.changes.volumes.length +
            resp.changes.chapters.length +
            resp.changes.outlines.length +
            resp.changes.ideas.length,
      );
    } catch (e) {
      lastError = e.toString();
      _setState(SyncState.failed, lastError);
      return SyncResult(success: false, error: lastError);
    }
  }

  /// 把服务端返回的变更应用到本地（dirty=false）
  Future<void> _applyChanges(SyncChanges changes, {required bool fromServer}) async {
    for (final b in changes.books) {
      // 仅当本地没有未同步修改时才覆盖
      final local = await LocalDb.getBook(b.id);
      if (local != null && local.dirty && local.updatedAt.isAfter(b.updatedAt)) {
        continue; // 本地有更新的未同步修改，跳过
      }
      await LocalDb.upsertBook(b, dirty: false);
    }
    for (final v in changes.volumes) {
      await LocalDb.upsertVolume(v, dirty: false);
    }
    for (final c in changes.chapters) {
      final local = await LocalDb.getChapter(c.id);
      if (local != null && local.dirty && local.updatedAt.isAfter(c.updatedAt)) {
        continue;
      }
      await LocalDb.upsertChapter(c, dirty: false);
    }
    for (final o in changes.outlines) {
      await LocalDb.upsertOutline(o, dirty: false);
    }
    for (final i in changes.ideas) {
      await LocalDb.upsertIdea(i, dirty: false);
    }
    for (final s in changes.settings) {
      await LocalDb.upsertSetting(s);
    }
  }

  void _setState(SyncState s, String? err) {
    _state = s;
    onStateChange?.call(s, err);
  }
}

class SyncResult {
  final bool success;
  final String? error;
  final int uploaded;
  final int downloaded;
  SyncResult({
    required this.success,
    this.error,
    this.uploaded = 0,
    this.downloaded = 0,
  });
}


