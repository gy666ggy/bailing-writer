import 'dart:async';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:uuid/uuid.dart';

import 'package:bailing_writer/db/local_db.dart';
import 'package:bailing_writer/models/models.dart';
import 'package:bailing_writer/store/app_state.dart';
import 'package:bailing_writer/utils/format.dart';
import 'package:bailing_writer/utils/sensitive_words.dart';
import 'package:bailing_writer/utils/word_count.dart';

/// 章节编辑器：标题 + 正文，自动保存，一键排版、敏感词检测、历史版本
class ChapterEditPage extends StatefulWidget {
  final String chapterId;
  const ChapterEditPage({super.key, required this.chapterId});

  @override
  State<ChapterEditPage> createState() => _ChapterEditPageState();
}

class _ChapterEditPageState extends State<ChapterEditPage> {
  Chapter? _chapter;
  bool _loading = true;
  bool _dirty = false;
  bool _saving = false;

  final _titleCtrl = TextEditingController();
  final _contentCtrl = TextEditingController();
  final _titleFocus = FocusNode();
  Timer? _saveTimer;

  int _wordCount = 0;
  int _charCount = 0;
  int _paragraphCount = 0;

  @override
  void initState() {
    super.initState();
    _titleCtrl.addListener(_onChanged);
    _contentCtrl.addListener(_onChanged);
    _loadChapter();
  }

  @override
  void dispose() {
    _saveTimer?.cancel();
    // 退出前若有未保存改动则保存
    if (_dirty && _chapter != null) {
      _flushSync();
    }
    _titleCtrl.removeListener(_onChanged);
    _contentCtrl.removeListener(_onChanged);
    _titleCtrl.dispose();
    _contentCtrl.dispose();
    _titleFocus.dispose();
    super.dispose();
  }

  Future<void> _loadChapter() async {
    final ch = await LocalDb.getChapter(widget.chapterId);
    if (!mounted) return;
    if (ch == null) {
      setState(() => _loading = false);
      return;
    }
    _chapter = ch;
    _titleCtrl.text = ch.title;
    _contentCtrl.text = ch.content;
    // 重置脏标记，避免初始填充触发保存
    _dirty = false;
    _saveTimer?.cancel();
    _updateStats();
    setState(() => _loading = false);
  }

  void _onChanged() {
    _dirty = true;
    _updateStats();
    _scheduleSave();
  }

  void _updateStats() {
    final text = _contentCtrl.text;
    setState(() {
      _wordCount = countWords(text);
      _charCount = countChars(text);
      _paragraphCount = countParagraphs(text);
    });
  }

  void _scheduleSave() {
    _saveTimer?.cancel();
    final sec = context.read<AppState>().config.autoSaveSec;
    _saveTimer = Timer(Duration(seconds: sec < 1 ? 1 : sec), _autoSave);
  }

  Future<void> _autoSave() async {
    if (!_dirty || _chapter == null || _saving) return;
    await _doSave(createVersion: false);
  }

  /// 手动保存（按钮触发），并创建一个历史版本快照
  Future<void> _saveManual() async {
    if (_chapter == null) return;
    await _doSave(createVersion: true);
  }

  Future<void> _doSave({required bool createVersion}) async {
    if (_chapter == null) return;
    setState(() => _saving = true);
    final title = _titleCtrl.text.trim();
    final content = _contentCtrl.text;
    final words = countWords(content);
    final now = DateTime.now();

    if (createVersion) {
      // 为当前正文创建一个历史版本快照
      await LocalDb.addChapterVersion(ChapterVersion(
        id: const Uuid().v4(),
        chapterId: _chapter!.id,
        content: content,
        wordCount: words,
        note: '手动保存',
        createdAt: now,
      ));
    }

    final updated = Chapter(
      id: _chapter!.id,
      bookId: _chapter!.bookId,
      volumeId: _chapter!.volumeId,
      title: title.isEmpty ? '无标题' : title,
      content: content,
      notes: _chapter!.notes,
      wordCount: words,
      status: _chapter!.status,
      sortOrder: _chapter!.sortOrder,
      createdAt: _chapter!.createdAt,
      updatedAt: now,
      deletedAt: _chapter!.deletedAt,
      dirty: true,
    );
    _chapter = updated;
    final app = context.read<AppState>();
    await app.saveChapter(updated);
    // 仅当用户在保存期间未继续编辑时，才标记为已保存
    if (_contentCtrl.text == content && _titleCtrl.text.trim() == title) {
      _dirty = false;
    }
    if (mounted) setState(() => _saving = false);
  }

  /// 同步落盘（dispose 时使用，不更新 UI）
  void _flushSync() {
    if (_chapter == null) return;
    final title = _titleCtrl.text.trim();
    final content = _contentCtrl.text;
    final words = countWords(content);
    final updated = Chapter(
      id: _chapter!.id,
      bookId: _chapter!.bookId,
      volumeId: _chapter!.volumeId,
      title: title.isEmpty ? '无标题' : title,
      content: content,
      notes: _chapter!.notes,
      wordCount: words,
      status: _chapter!.status,
      sortOrder: _chapter!.sortOrder,
      createdAt: _chapter!.createdAt,
      updatedAt: DateTime.now(),
      deletedAt: _chapter!.deletedAt,
      dirty: true,
    );
    LocalDb.upsertChapter(updated, dirty: true);
    _dirty = false;
  }

  @override
  Widget build(BuildContext context) {
    final app = Provider.of<AppState>(context, listen: true);
    final theme = Theme.of(context);
    final config = app.config;

    Widget body;
    if (_loading) {
      body = const Center(child: CircularProgressIndicator());
    } else if (_chapter == null) {
      body = Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Text('章节不存在或已删除'),
            const SizedBox(height: 12),
            ElevatedButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('返回'),
            ),
          ],
        ),
      );
    } else {
      body = Column(
        children: [
          // 标题输入
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 4),
            child: TextField(
              controller: _titleCtrl,
              focusNode: _titleFocus,
              style: theme.textTheme.titleLarge,
              decoration: const InputDecoration(
                hintText: '输入章节标题',
                border: InputBorder.none,
                isDense: true,
                contentPadding: EdgeInsets.zero,
              ),
            ),
          ),
          const Divider(height: 1),
          // 正文输入
          Expanded(
            child: TextFormField(
              controller: _contentCtrl,
              maxLines: null,
              expands: true,
              textAlign: TextAlign.justify,
              style: TextStyle(
                fontFamily:
                    config.fontFamily.isEmpty ? null : config.fontFamily,
                fontSize: config.fontSize,
                height: config.lineHeight,
              ),
              decoration: const InputDecoration(
                hintText: '在此输入正文...',
                border: InputBorder.none,
                contentPadding: EdgeInsets.symmetric(
                    horizontal: 16, vertical: 12),
              ),
            ),
          ),
          // 底部状态栏
          _StatusBar(
            words: _wordCount,
            chars: _charCount,
            paragraphs: _paragraphCount,
            saving: _saving,
            dirty: _dirty,
          ),
        ],
      );
    }

    return PopScope(
      canPop: !_dirty,
      onPopInvokedWithResult: (didPop, _) async {
        if (didPop) return;
        final action = await _showExitDialog();
        if (!mounted || action == null || action == 'cancel') return;
        if (action == 'save') {
          await _saveManual();
        }
        if (mounted) Navigator.pop(context);
      },
      child: Scaffold(
        appBar: AppBar(
          title: GestureDetector(
            onTap: () => _titleFocus.requestFocus(),
            child: Text(
              _chapter?.title ?? '章节',
              overflow: TextOverflow.ellipsis,
            ),
          ),
          actions: [
            IconButton(
              tooltip: '保存',
              icon: const Icon(Icons.save_outlined),
              onPressed: _chapter == null
                  ? null
                  : () async {
                      await _saveManual();
                      if (!mounted) return;
                      ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(content: Text('已保存')));
                    },
            ),
            PopupMenuButton<String>(
              icon: const Icon(Icons.more_vert),
              onSelected: (v) {
                switch (v) {
                  case 'format':
                    _formatText();
                    break;
                  case 'sensitive':
                    _checkSensitive();
                    break;
                  case 'history':
                    _showHistory();
                    break;
                  case 'prev':
                    _gotoSibling(-1);
                    break;
                  case 'next':
                    _gotoSibling(1);
                    break;
                  case 'props':
                    _showProps();
                    break;
                }
              },
              itemBuilder: (ctx) => [
                const PopupMenuItem(
                    value: 'format',
                    child: ListTile(
                        leading: Icon(Icons.format_align_left),
                        title: Text('一键排版'),
                        dense: true)),
                const PopupMenuItem(
                    value: 'sensitive',
                    child: ListTile(
                        leading: Icon(Icons.warning_amber),
                        title: Text('敏感词检测'),
                        dense: true)),
                const PopupMenuItem(
                    value: 'history',
                    child: ListTile(
                        leading: Icon(Icons.history),
                        title: Text('历史版本'),
                        dense: true)),
                const PopupMenuItem(
                    value: 'prev',
                    child: ListTile(
                        leading: Icon(Icons.chevron_left),
                        title: Text('上一章'),
                        dense: true)),
                const PopupMenuItem(
                    value: 'next',
                    child: ListTile(
                        leading: Icon(Icons.chevron_right),
                        title: Text('下一章'),
                        dense: true)),
                const PopupMenuItem(
                    value: 'props',
                    child: ListTile(
                        leading: Icon(Icons.tune),
                        title: Text('章节属性'),
                        dense: true)),
              ],
            ),
          ],
        ),
        body: body,
      ),
    );
  }

  // ===== 一键排版 =====
  void _formatText() {
    final raw = _contentCtrl.text;
    final formatted = formatText(raw);
    _contentCtrl.text = formatted;
    _dirty = true;
    _updateStats();
    ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('已一键排版')));
  }

  // ===== 敏感词检测 =====
  void _checkSensitive() {
    final hits = SensitiveChecker().check(_contentCtrl.text);
    if (hits.isEmpty) {
      showDialog<void>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: const Text('敏感词检测'),
          content: const Text('未发现敏感词'),
          actions: [
            TextButton(
                onPressed: () => Navigator.pop(ctx),
                child: const Text('好的')),
          ],
        ),
      );
      return;
    }
    showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('发现 ${hits.length} 处敏感词'),
        content: SizedBox(
          width: double.maxFinite,
          child: ListView.builder(
            shrinkWrap: true,
            itemCount: hits.length,
            itemBuilder: (c, i) {
              final h = hits[i];
              return ListTile(
                dense: true,
                leading: CircleAvatar(child: Text('${i + 1}')),
                title: Text(h.word),
                subtitle: Text('位置：${h.position}'),
              );
            },
          ),
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('关闭')),
        ],
      ),
    );
  }

  // ===== 历史版本 =====
  void _showHistory() {
    if (_chapter == null) return;
    showModalBottomSheet<void>(
      context: context,
      builder: (ctx) => FutureBuilder<List<ChapterVersion>>(
        future: LocalDb.listChapterVersions(_chapter!.id),
        builder: (ctx, snap) {
          final list = snap.data ?? [];
          return SafeArea(
            child: Column(
              children: [
                ListTile(
                  title: Text('历史版本',
                      style: Theme.of(ctx).textTheme.titleMedium),
                  trailing: Text('共 ${list.length} 条',
                      style: Theme.of(ctx).textTheme.bodySmall),
                ),
                const Divider(height: 1),
                if (list.isEmpty)
                  const Padding(
                    padding: EdgeInsets.all(24),
                    child: Text('暂无历史版本'),
                  )
                else
                  Expanded(
                    child: ListView.builder(
                      itemCount: list.length,
                      itemBuilder: (c, i) {
                        final v = list[i];
                        return ListTile(
                          leading: const Icon(Icons.history),
                          title: Text(formatDateTime(v.createdAt)),
                          subtitle: Text(
                              '${formatWordCount(v.wordCount)} · ${v.note.isEmpty ? "无备注" : v.note}'),
                          onTap: () {
                            Navigator.pop(ctx);
                            _confirmRestore(v);
                          },
                        );
                      },
                    ),
                  ),
              ],
            ),
          );
        },
      ),
    );
  }

  void _confirmRestore(ChapterVersion v) {
    showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('恢复历史版本'),
        content: Text(
            '将用 ${formatDateTime(v.createdAt)} 的版本（${formatWordCount(v.wordCount)}）替换当前正文，确定吗？'),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('取消')),
          FilledButton(
            onPressed: () {
              _contentCtrl.text = v.content;
              _dirty = true;
              _updateStats();
              Navigator.pop(ctx);
              ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(content: Text('已恢复，记得保存')));
            },
            child: const Text('恢复'),
          ),
        ],
      ),
    );
  }

  // ===== 上一章 / 下一章 =====
  Future<void> _gotoSibling(int dir) async {
    if (_chapter == null) return;
    final all = await LocalDb.listChapters(_chapter!.bookId);
    final idx = all.indexWhere((c) => c.id == _chapter!.id);
    if (idx < 0) return;
    final target = idx + dir;
    if (target < 0 || target >= all.length) {
      ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(dir < 0 ? '已经是第一章' : '已经是最后一章')));
      return;
    }
    final next = all[target];
    // 切换前保存当前
    if (_dirty) await _saveManual();
    if (!mounted) return;
    Navigator.pushReplacementNamed(context, '/chapter/${next.id}');
  }

  // ===== 章节属性 =====
  void _showProps() {
    if (_chapter == null) return;
    final ch = _chapter!;
    String status = ch.status;
    final notesCtrl = TextEditingController(text: ch.notes);
    String volId = ch.volumeId;

    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      builder: (ctx) {
        return FutureBuilder<List<Volume>>(
          future: LocalDb.listVolumes(ch.bookId),
          builder: (ctx, snap) {
            final volumes = snap.data ?? [];
            return StatefulBuilder(
              builder: (ctx, setState) => Padding(
                padding: EdgeInsets.fromLTRB(
                    16, 16, 16, 16 + MediaQuery.of(ctx).viewInsets.bottom),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text('章节属性',
                        style: Theme.of(ctx).textTheme.titleMedium),
                    const SizedBox(height: 12),
                    DropdownButtonFormField<String>(
                      value: status,
                      decoration: const InputDecoration(labelText: '状态'),
                      items: const [
                        DropdownMenuItem(value: 'draft', child: Text('草稿')),
                        DropdownMenuItem(
                            value: 'finalized', child: Text('已定稿')),
                      ],
                      onChanged: (v) {
                        if (v != null) setState(() => status = v);
                      },
                    ),
                    const SizedBox(height: 12),
                    DropdownButtonFormField<String>(
                      value: volumes.any((v) => v.id == volId)
                          ? volId
                          : (volId.isEmpty ? '' : '__orphan__'),
                      decoration: const InputDecoration(labelText: '所属卷'),
                      items: [
                        const DropdownMenuItem(
                            value: '', child: Text('未分卷')),
                        ...volumes.map((v) => DropdownMenuItem(
                              value: v.id,
                              child: Text(v.title),
                            )),
                        if (volId.isNotEmpty &&
                            !volumes.any((v) => v.id == volId))
                          const DropdownMenuItem(
                              value: '__orphan__', child: Text('（已删除的卷）')),
                      ],
                      onChanged: (v) {
                        if (v != null && v != '__orphan__') {
                          setState(() => volId = v);
                        }
                      },
                    ),
                    const SizedBox(height: 12),
                    TextField(
                      controller: notesCtrl,
                      maxLines: 3,
                      decoration: const InputDecoration(
                          labelText: '章节备注',
                          hintText: '可选，写作备忘'),
                    ),
                    const SizedBox(height: 16),
                    FilledButton(
                      onPressed: () async {
                        final updated = Chapter(
                          id: ch.id,
                          bookId: ch.bookId,
                          volumeId: volId,
                          title: _titleCtrl.text.trim().isEmpty
                              ? ch.title
                              : _titleCtrl.text.trim(),
                          content: ch.content,
                          notes: notesCtrl.text,
                          wordCount: ch.wordCount,
                          status: status,
                          sortOrder: ch.sortOrder,
                          createdAt: ch.createdAt,
                          updatedAt: DateTime.now(),
                          deletedAt: ch.deletedAt,
                          dirty: true,
                        );
                        await LocalDb.upsertChapter(updated, dirty: true);
                        _chapter = updated;
                        if (!ctx.mounted) return;
                        Navigator.pop(ctx);
                        setState(() {});
                        if (!mounted) return;
                        ScaffoldMessenger.of(context).showSnackBar(
                            const SnackBar(content: Text('已更新章节属性')));
                      },
                      child: const Text('保存'),
                    ),
                  ],
                ),
              ),
            );
          },
        );
      },
    );
  }

  // ===== 退出确认 =====
  Future<String?> _showExitDialog() {
    return showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('有未保存的修改'),
        content: const Text('章节内容已修改，是否保存后再离开？'),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx, 'discard'),
              child: const Text('不保存')),
          TextButton(
              onPressed: () => Navigator.pop(ctx, 'cancel'),
              child: const Text('继续编辑')),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, 'save'),
            child: const Text('保存并离开'),
          ),
        ],
      ),
    );
  }
}

/// 底部状态栏：字数 / 字符 / 段落 / 阅读时长
class _StatusBar extends StatelessWidget {
  final int words;
  final int chars;
  final int paragraphs;
  final bool saving;
  final bool dirty;
  const _StatusBar({
    required this.words,
    required this.chars,
    required this.paragraphs,
    required this.saving,
    required this.dirty,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      decoration: BoxDecoration(
        color: theme.colorScheme.surfaceVariant,
        border: Border(top: BorderSide(color: theme.dividerColor, width: 0.5)),
      ),
      child: Row(
        children: [
          Icon(_statusIcon(),
              size: 14, color: theme.colorScheme.onSurfaceVariant),
          const SizedBox(width: 6),
          Text(_statusText(), style: theme.textTheme.bodySmall),
          const SizedBox(width: 16),
          Expanded(
            child: Text(
              '${formatWordCount(words)} · $chars 字符 · $paragraphs 段 · ${formatReadingTime(words)}',
              style: theme.textTheme.bodySmall,
              overflow: TextOverflow.ellipsis,
              textAlign: TextAlign.right,
            ),
          ),
        ],
      ),
    );
  }

  IconData _statusIcon() {
    if (saving) return Icons.cloud_upload;
    if (dirty) return Icons.edit_note;
    return Icons.cloud_done;
  }

  String _statusText() {
    if (saving) return '保存中...';
    if (dirty) return '未保存';
    return '已保存';
  }
}
