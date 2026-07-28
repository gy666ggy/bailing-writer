import 'dart:convert';
import 'dart:io';

import 'package:dio/dio.dart';

import '../models/models.dart';

/// 后端 API 客户端
/// 单用户模式：直接用 config.yaml 里的 auth_token 作为 Bearer token
class ApiClient {
  final Dio dio;
  final String baseUrl;
  final String token;

  ApiClient({required this.baseUrl, required this.token})
      : dio = Dio(BaseOptions(
          baseUrl: baseUrl.replaceAll(RegExp(r'/+$'), ''),
          connectTimeout: const Duration(seconds: 10),
          receiveTimeout: const Duration(seconds: 30),
          sendTimeout: const Duration(seconds: 30),
        )) {
    dio.interceptors.add(InterceptorsWrapper(
      onRequest: (options, handler) {
        if (token.isNotEmpty) {
          options.headers['Authorization'] = 'Bearer $token';
        }
        handler.next(options);
      },
      onError: (e, handler) {
        // 统一错误信息
        if (e.type == DioExceptionType.connectionTimeout ||
            e.type == DioExceptionType.sendTimeout ||
            e.type == DioExceptionType.receiveTimeout) {
          return handler.reject(DioException(
            requestOptions: e.requestOptions,
            message: '连接服务器超时，请检查网络和服务器地址',
            type: e.type,
            error: e.error,
          ));
        }
        handler.next(e);
      },
    ));
  }

  Map<String, dynamic> _unwrap(Response r) {
    final body = r.data;
    if (body is Map<String, dynamic>) {
      final resp = ApiResponse.fromJson(body);
      if (resp.code != 0) {
        throw ApiException(resp.message, code: resp.code);
      }
      return body;
    }
    return {};
  }

  dynamic _data(Response r) => _unwrap(r)['data'];

  // ===== Auth =====
  Future<bool> login(String token) async {
    try {
      final r = await dio.post('/api/auth/login', data: {'token': token});
      final body = _unwrap(r);
      // 服务端会返回 static_token（与传入一致）+ jwt；单用户模式直接用 static_token 即可
      return true;
    } on DioException catch (e) {
      if (e.response?.statusCode == 401) return false;
      rethrow;
    }
  }

  Future<BookStats> getStats() async {
    final r = await dio.get('/api/stats');
    return BookStats.fromJson(_data(r));
  }

  // ===== Books =====
  Future<List<Book>> listBooks() async {
    final r = await dio.get('/api/books');
    final list = _data(r) as List? ?? [];
    return list.map((e) => Book.fromJson(e as Map<String, dynamic>)).toList();
  }

  Future<Book> createBook(Book b) async {
    final r = await dio.post('/api/books', data: b.toJson());
    return Book.fromJson(_data(r));
  }

  Future<Book> updateBook(Book b) async {
    final r = await dio.put('/api/books/${b.id}', data: b.toJson());
    return Book.fromJson(_data(r));
  }

  Future<void> deleteBook(String id) async {
    await dio.delete('/api/books/$id');
  }

  // ===== Volumes =====
  Future<List<Volume>> listVolumes(String bookId) async {
    final r = await dio.get('/api/books/$bookId/volumes');
    final list = _data(r) as List? ?? [];
    return list.map((e) => Volume.fromJson(e as Map<String, dynamic>)).toList();
  }

  Future<Volume> upsertVolume(Volume v) async {
    final r = await dio.post('/api/volumes', data: v.toJson());
    return Volume.fromJson(_data(r));
  }

  Future<void> deleteVolume(String id) async {
    await dio.delete('/api/volumes/$id');
  }

  // ===== Chapters =====
  Future<List<Chapter>> listChapters(String bookId) async {
    final r = await dio.get('/api/books/$bookId/chapters');
    final list = _data(r) as List? ?? [];
    return list.map((e) => Chapter.fromJson(e as Map<String, dynamic>)).toList();
  }

  Future<Chapter> getChapter(String id) async {
    final r = await dio.get('/api/chapters/$id');
    return Chapter.fromJson(_data(r));
  }

  Future<Chapter> upsertChapter(Chapter c) async {
    final r = await dio.post('/api/chapters', data: c.toJson());
    return Chapter.fromJson(_data(r));
  }

  Future<void> deleteChapter(String id) async {
    await dio.delete('/api/chapters/$id');
  }

  // ===== Chapter Versions =====
  Future<List<ChapterVersion>> listChapterVersions(String chapterId) async {
    final r = await dio.get('/api/chapters/$chapterId/versions');
    final list = _data(r) as List? ?? [];
    return list.map((e) => ChapterVersion.fromJson(e as Map<String, dynamic>)).toList();
  }

  Future<void> addChapterVersion(String chapterId, ChapterVersion v) async {
    await dio.post('/api/chapters/$chapterId/versions', data: v.toJson());
  }

  // ===== Outlines =====
  Future<List<Outline>> listOutlines(String bookId) async {
    final r = await dio.get('/api/books/$bookId/outlines');
    final list = _data(r) as List? ?? [];
    return list.map((e) => Outline.fromJson(e as Map<String, dynamic>)).toList();
  }

  Future<Outline> upsertOutline(Outline o) async {
    final r = await dio.post('/api/outlines', data: o.toJson());
    return Outline.fromJson(_data(r));
  }

  Future<void> deleteOutline(String id) async {
    await dio.delete('/api/outlines/$id');
  }

  // ===== Ideas =====
  Future<List<Idea>> listIdeas() async {
    final r = await dio.get('/api/ideas');
    final list = _data(r) as List? ?? [];
    return list.map((e) => Idea.fromJson(e as Map<String, dynamic>)).toList();
  }

  Future<Idea> upsertIdea(Idea i) async {
    final r = await dio.post('/api/ideas', data: i.toJson());
    return Idea.fromJson(_data(r));
  }

  Future<void> deleteIdea(String id) async {
    await dio.delete('/api/ideas/$id');
  }

  // ===== Settings =====
  Future<List<Setting>> listSettings() async {
    final r = await dio.get('/api/settings');
    final list = _data(r) as List? ?? [];
    return list.map((e) => Setting.fromJson(e as Map<String, dynamic>)).toList();
  }

  Future<void> upsertSetting(Setting s) async {
    await dio.put('/api/settings/${s.key}', data: s.toJson());
  }

  // ===== Sync =====
  Future<SyncResponse> sync(SyncChanges changes, DateTime lastSync) async {
    final r = await dio.post('/api/sync', data: {
      'last_sync_at': lastSync.toUtc().toIso8601String(),
      'changes': changes.toJson(),
    });
    return SyncResponse.fromJson(_data(r));
  }

  // ===== Upload =====
  Future<Map<String, dynamic>> upload(File file,
      {void Function(int sent, int total)? onProgress}) async {
    final form = FormData.fromMap({
      'file': await MultipartFile.fromFile(file.path),
    });
    final r = await dio.post('/api/upload',
        data: form,
        onSendProgress: onProgress != null
            ? (s, t) => onProgress(s, t)
            : null);
    return _data(r) as Map<String, dynamic>;
  }

  /// 文件 URL（用于显示封面等）
  String fileUrl(String path) {
    if (path.isEmpty) return '';
    final p = path.startsWith('/') ? path.substring(1) : path;
    return '${baseUrl.replaceAll(RegExp(r"/+$"), "")}/files/$p';
  }

  // ===== Export =====
  Future<String> exportBookTxt(String bookId) async {
    final r = await dio.get('/api/export/book/$bookId',
        options: Options(responseType: ResponseType.plain, headers: {'Accept': 'text/plain'}));
    return r.data.toString();
  }

  Future<String> exportBookJson(String bookId) async {
    final r = await dio.get('/api/export/book/$bookId',
        queryParameters: {'format': 'json'});
    return JsonEncoder.withIndent('  ').convert(r.data);
  }

  Future<void> checkHealth() async {
    await dio.get('/healthz');
  }
}

class ApiException implements Exception {
  final String message;
  final int code;
  ApiException(this.message, {this.code = -1});
  @override
  String toString() => message;
}
