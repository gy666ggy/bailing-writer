import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:path_provider/path_provider.dart';
import 'package:provider/provider.dart';
import 'package:share_plus/share_plus.dart';
import 'package:uuid/uuid.dart';

import 'package:bailing_writer/db/local_db.dart';
import 'package:bailing_writer/models/models.dart';
import 'package:bailing_writer/store/app_state.dart';
import 'package:bailing_writer/utils/format.dart';

/// 书籍详情页：信息卡 + 按卷分组的章节列表
class BookDetailPage extends StatefulWidget {
  final String bookId;
  const BookDetailPage({super.key, required this.bookId});

  @override
  State<BookDetailPage> createState() => _BookDetailPageState();
}

class _ChapterGroup {
  final String volumeId;
  final String title;
  final Volume? volume;
  final List<Chapter> chapters;
  _ChapterGroup({
    required this.volumeId,
    required this.title,
    this.volume,
    required this.chapters,
  });
}

class _BookDetailPageState extends State<BookDetailPage> {
  Book? _book;
  List<Volume> _volumes = [];
  List<Chapter> _chapters = [];
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _loadData();
  }

  Future<void> _loadData() async {
    final book = await LocalDb.getBook(widget.bookId);
    final volumes = await LocalDb.listVolumes(widget.bookId);
    final chapters = await LocalDb.listChapters(widget.bookId);
    if (!mounted) return;
    setState(() {
      _book = book;
      _volumes = volumes;
      _chapters = chapters;
      _loading = false;
    });
  }

  List<_ChapterGroup> get _groups {
    final result = <_ChapterGroup>[];
    final orphan = <Chapter>[];
    for (final v in _volumes) {
      final cs = _chapters.where((c) => c.volumeId == v.id).toList();
      result.add(_ChapterGroup(
          volumeId: v.id, title: v.title, volume: v, chapters: cs));
    }
    final volumeIds = _volumes.map((v) => v.id).toSet();
    for (final c in _chapters) {
      if (c.volumeId.isEmpty || !volumeIds.contains(c.volumeId)) {
        orphan.add(c);
      }
    }
    if (orphan.isNotEmpty) {
      result.add(_ChapterGroup(
          volumeId: '', title: '未分卷', volume: null, chapters: orphan));
    }
    return result;
  }

  @override
  Widget build(BuildContext context) {
    final app = Provider.of<AppState>(context, listen: true);
    final theme = Theme.of(context);
    if (_loading) {
      return Scaffold(
        appBar: AppBar(title: const Text('加载中...')),
        body: const Center(child: CircularProgressIndicator()),
      );
    }
    final book = _book;
    if (book == null) {
      return Scaffold(
        appBar: AppBar(title: const Text('未找到')),
        body: Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Text('书籍不存在或已删除'),
              const SizedBox(height: 12),
              ElevatedButton(
                onPressed: () => Navigator.pop(context),
                child: const Text('返回'),
              ),
            ],
          ),
        ),
      );
    }
    // 同步外层 books 的最新状态到 _book（如标题在别处被改）
    final synced = app.books.firstWhere((b) => b.id == book.id,
        orElse: () => book);

    return Scaffold(
      appBar: AppBar(
        title: Text(synced.title, overflow: TextOverflow.ellipsis),
        actions: [
          IconButton(
            tooltip: '大纲',
            icon: const Icon(Icons.account_tree_outlined),
            onPressed: () =>
                Navigator.pushNamed(context, '/outline/${widget.bookId}'),
          ),
          PopupMenuButton<String>(
            icon: const Icon(Icons.more_vert),
            onSelected: (v) {
              switch (v) {
                case 'export':
                  _exportBook(synced);
                  break;
                case 'edit':
                  _showEditBookSheet(synced);
                  break;
                case 'new_volume':
                  _showCreateVolumeDialog();
                  break;
              }
            },
            itemBuilder: (ctx) => [
              const PopupMenuItem(value: 'export', child: Text('导出 TXT')),
              const PopupMenuItem(value: 'edit', child: Text('编辑书籍信息')),
              const PopupMenuItem(value: 'new_volume', child: Text('新建卷')),
            ],
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.all(12),
        children: [
          _InfoCard(
            book: synced,
            onStatusChanged: (s) async {
              final app2 =
                  Provider.of<AppState>(context, listen: false);
              await app2.updateBook(synced.copyWith(status: s));
              await _loadData();
            },
          ),
          const SizedBox(height: 12),
          if (_chapters.isEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 40),
              child: Column(
                children: [
                  Icon(Icons.menu_book_outlined,
                      size: 72, color: theme.colorScheme.outline),
                  const SizedBox(height: 12),
                  Text('还没有章节',
                      style: theme.textTheme.titleMedium),
                  const SizedBox(height: 4),
                  Text('点击右下角开始写第一章',
                      style: theme.textTheme.bodySmall),
                ],
              ),
            )
          else
            ..._groups.map((g) => _VolumeSection(
                  group: g,
                  onAddChapter: () => _showCreateChapterDialog(g.volumeId),
                  onReorder: (o, n) => _reorderChapters(g, o, n),
                  onChapterLongPress: (ch) => _showChapterMenu(ch, g),
                  onChapterTap: (ch) => Navigator.pushNamed(
                      context, '/chapter/${ch.id}'),
                )),
          const SizedBox(height: 80),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        icon: const Icon(Icons.post_add),
        label: const Text('新建章节'),
        onPressed: () => _showCreateChapterDialog(
            _volumes.isNotEmpty ? _volumes.first.id : ''),
      ),
    );
  }

  // ===== 章节排序 =====
  Future<void> _reorderChapters(
      _ChapterGroup g, int oldIdx, int newIdx) async {
    if (newIdx > g.chapters.length) newIdx = g.chapters.length;
    if (oldIdx < newIdx) newIdx--;
    final item = g.chapters.removeAt(oldIdx);
    g.chapters.insert(newIdx, item);
    for (var i = 0; i < g.chapters.length; i++) {
      final ch = g.chapters[i];
      final updated = Chapter(
        id: ch.id,
        bookId: ch.bookId,
        volumeId: g.volumeId,
        title: ch.title,
        content: ch.content,
        notes: ch.notes,
        wordCount: ch.wordCount,
        status: ch.status,
        sortOrder: i,
        createdAt: ch.createdAt,
        updatedAt: DateTime.now(),
        deletedAt: ch.deletedAt,
        dirty: true,
      );
      await LocalDb.upsertChapter(updated, dirty: true);
    }
    await _loadData();
  }

  // ===== 新建章节 =====
  Future<void> _showCreateChapterDialog(String volumeId) async {
    final titleCtrl = TextEditingController();
    String vol = volumeId;
    final volumes = _volumes;
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setState) => AlertDialog(
          title: const Text('新建章节'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: titleCtrl,
                autofocus: true,
                decoration: const InputDecoration(
                  labelText: '章节标题',
                  hintText: '如：第一章 初遇',
                ),
                onSubmitted: (v) {
                  if (v.trim().isNotEmpty) Navigator.pop(ctx, true);
                },
              ),
              const SizedBox(height: 12),
              DropdownButtonFormField<String>(
                value: vol,
                decoration: const InputDecoration(labelText: '所属卷'),
                items: [
                  const DropdownMenuItem(value: '', child: Text('未分卷')),
                  ...volumes.map((v) => DropdownMenuItem(
                        value: v.id,
                        child: Text(v.title),
                      )),
                ],
                onChanged: (v) {
                  if (v != null) setState(() => vol = v);
                },
              ),
            ],
          ),
          actions: [
            TextButton(
                onPressed: () => Navigator.pop(ctx, false),
                child: const Text('取消')),
            FilledButton(
              onPressed: () {
                if (titleCtrl.text.trim().isEmpty) return;
                Navigator.pop(ctx, true);
              },
              child: const Text('创建'),
            ),
          ],
        ),
      ),
    );
    titleCtrl.dispose();
    if (ok != true) return;
    final app = Provider.of<AppState>(context, listen: false);
    final sameVol = _chapters.where((c) => c.volumeId == vol).length;
    await app.createChapter(
      bookId: widget.bookId,
      volumeId: vol,
      title: titleCtrl.text.trim(),
      sortOrder: sameVol,
    );
    await _loadData();
    if (context.mounted) {
      ScaffoldMessenger.of(context)
          .showSnackBar(const SnackBar(content: Text('已创建章节')));
    }
  }

  // ===== 新建卷 =====
  Future<void> _showCreateVolumeDialog() async {
    final ctrl = TextEditingController();
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('新建卷'),
        content: TextField(
          controller: ctrl,
          autofocus: true,
          decoration: const InputDecoration(
            labelText: '卷名',
            hintText: '如：第一卷 风起',
          ),
          onSubmitted: (v) {
            if (v.trim().isNotEmpty) Navigator.pop(ctx, true);
          },
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('取消')),
          FilledButton(
            onPressed: () {
              if (ctrl.text.trim().isEmpty) return;
              Navigator.pop(ctx, true);
            },
            child: const Text('创建'),
          ),
        ],
      ),
    );
    if (ok != true) {
      ctrl.dispose();
      return;
    }
    final now = DateTime.now();
    final vol = Volume(
      id: const Uuid().v4(),
      bookId: widget.bookId,
      title: ctrl.text.trim(),
      sortOrder: _volumes.length,
      createdAt: now,
      updatedAt: now,
    );
    ctrl.dispose();
    await LocalDb.upsertVolume(vol, dirty: true);
    await _loadData();
    if (context.mounted) {
      ScaffoldMessenger.of(context)
          .showSnackBar(const SnackBar(content: Text('已创建卷')));
    }
  }

  // ===== 章节长按菜单 =====
  void _showChapterMenu(Chapter ch, _ChapterGroup group) {
    showModalBottomSheet<void>(
      context: context,
      builder: (ctx) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: const Icon(Icons.edit_outlined),
              title: const Text('编辑'),
              onTap: () {
                Navigator.pop(ctx);
                Navigator.pushNamed(context, '/chapter/${ch.id}');
              },
            ),
            ListTile(
              leading: const Icon(Icons.copy),
              title: const Text('复制内容'),
              onTap: () async {
                await Clipboard.setData(ClipboardData(text: ch.content));
                if (!ctx.mounted) return;
                Navigator.pop(ctx);
                if (!context.mounted) return;
                ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(content: Text('已复制章节内容')));
              },
            ),
            ListTile(
              leading: const Icon(Icons.swap_horiz),
              title: const Text('移动到其他卷'),
              onTap: () {
                Navigator.pop(ctx);
                _showMoveChapterDialog(ch);
              },
            ),
            ListTile(
              leading: Icon(Icons.delete_outline,
                  color: Theme.of(ctx).colorScheme.error),
              title: Text('删除',
                  style: TextStyle(color: Theme.of(ctx).colorScheme.error)),
              onTap: () {
                Navigator.pop(ctx);
                _confirmDeleteChapter(ch);
              },
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _showMoveChapterDialog(Chapter ch) async {
    final target = await showDialog<String>(
      context: context,
      builder: (ctx) => SimpleDialog(
        title: const Text('移动到卷'),
        children: [
          SimpleDialogOption(
            child: const Text('未分卷'),
            onPressed: () => Navigator.pop(ctx, ''),
          ),
          ..._volumes.map((v) => SimpleDialogOption(
                child: Text(v.title),
                onPressed: () => Navigator.pop(ctx, v.id),
              )),
        ],
      ),
    );
    if (target == null || target == ch.volumeId) return;
    final updated = Chapter(
      id: ch.id,
      bookId: ch.bookId,
      volumeId: target,
      title: ch.title,
      content: ch.content,
      notes: ch.notes,
      wordCount: ch.wordCount,
      status: ch.status,
      sortOrder: _chapters.where((c) => c.volumeId == target).length,
      createdAt: ch.createdAt,
      updatedAt: DateTime.now(),
      deletedAt: ch.deletedAt,
      dirty: true,
    );
    await LocalDb.upsertChapter(updated, dirty: true);
    await _loadData();
    if (context.mounted) {
      ScaffoldMessenger.of(context)
          .showSnackBar(const SnackBar(content: Text('已移动章节')));
    }
  }

  Future<void> _confirmDeleteChapter(Chapter ch) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('删除章节'),
        content: Text('确定删除「${ch.title}」吗？'),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('取消')),
          FilledButton(
            style: FilledButton.styleFrom(
                backgroundColor: Theme.of(ctx).colorScheme.error),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('删除'),
          ),
        ],
      ),
    );
    if (ok != true) return;
    final app = Provider.of<AppState>(context, listen: false);
    await app.deleteChapter(ch.id);
    await _loadData();
    if (context.mounted) {
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text('已删除「${ch.title}」')));
    }
  }

  // ===== 编辑书籍信息 =====
  void _showEditBookSheet(Book book) {
    final titleCtrl = TextEditingController(text: book.title);
    final summaryCtrl = TextEditingController(text: book.summary);
    final genreCtrl = TextEditingController(text: book.genre);
    final targetCtrl = TextEditingController(
        text: book.targetWords > 0 ? book.targetWords.toString() : '');
    String status = book.status;

    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setState) => Padding(
          padding: EdgeInsets.fromLTRB(
              16, 16, 16, 16 + MediaQuery.of(ctx).viewInsets.bottom),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text('编辑书籍信息',
                  style: Theme.of(ctx).textTheme.titleMedium),
              const SizedBox(height: 12),
              TextField(
                  controller: titleCtrl,
                  decoration: const InputDecoration(labelText: '书名')),
              const SizedBox(height: 12),
              TextField(
                  controller: summaryCtrl,
                  maxLines: 3,
                  decoration: const InputDecoration(labelText: '简介')),
              const SizedBox(height: 12),
              TextField(
                  controller: genreCtrl,
                  decoration: const InputDecoration(labelText: '体裁')),
              const SizedBox(height: 12),
              DropdownButtonFormField<String>(
                value: status,
                decoration: const InputDecoration(labelText: '状态'),
                items: const [
                  DropdownMenuItem(value: 'drafting', child: Text('构思中')),
                  DropdownMenuItem(value: 'ongoing', child: Text('连载中')),
                  DropdownMenuItem(value: 'completed', child: Text('已完结')),
                  DropdownMenuItem(value: 'archived', child: Text('已归档')),
                ],
                onChanged: (v) {
                  if (v != null) setState(() => status = v);
                },
              ),
              const SizedBox(height: 12),
              TextField(
                controller: targetCtrl,
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(labelText: '目标字数'),
              ),
              const SizedBox(height: 16),
              FilledButton(
                onPressed: () async {
                  if (titleCtrl.text.trim().isEmpty) return;
                  final app =
                      Provider.of<AppState>(context, listen: false);
                  await app.updateBook(book.copyWith(
                    title: titleCtrl.text.trim(),
                    summary: summaryCtrl.text.trim(),
                    genre: genreCtrl.text.trim(),
                    status: status,
                    targetWords: int.tryParse(targetCtrl.text.trim()) ?? 0,
                  ));
                  await _loadData();
                  if (!ctx.mounted) return;
                  Navigator.pop(ctx);
                },
                child: const Text('保存'),
              ),
            ],
          ),
        ),
      ),
    );
  }

  // ===== 导出 =====
  Future<void> _exportBook(Book book) async {
    final messenger = ScaffoldMessenger.of(context);
    try {
      final volumes = _volumes;
      final chapters = _chapters;
      final buf = StringBuffer();
      buf.writeln(book.title);
      buf.writeln('=' * 20);
      buf.writeln();
      if (book.summary.isNotEmpty) {
        buf.writeln(book.summary);
        buf.writeln();
      }
      void writeChapters(List<Chapter> cs) {
        for (final ch in cs) {
          buf.writeln(ch.title);
          buf.writeln('-' * 10);
          buf.writeln(ch.content);
          buf.writeln();
        }
      }

      if (volumes.isEmpty) {
        writeChapters(chapters);
      } else {
        for (final v in volumes) {
          buf.writeln(v.title);
          buf.writeln('-' * 10);
          buf.writeln();
          writeChapters(chapters.where((c) => c.volumeId == v.id).toList());
        }
        final orphan = chapters
            .where((c) =>
                c.volumeId.isEmpty ||
                !volumes.any((v) => v.id == c.volumeId))
            .toList();
        if (orphan.isNotEmpty) {
          buf.writeln('未分卷');
          buf.writeln('-' * 10);
          buf.writeln();
          writeChapters(orphan);
        }
      }
      final dir = await getTemporaryDirectory();
      final path = '${dir.path}/${_safeName(book.title)}.txt';
      await File(path).writeAsString(buf.toString());
      await Share.shareXFiles([XFile(path)], text: '${book.title}.txt');
    } catch (e) {
      if (context.mounted) {
        messenger.showSnackBar(SnackBar(content: Text('导出失败：$e')));
      }
    }
  }

  String _safeName(String s) {
    final n = s.replaceAll(RegExp(r'[\\/:*?"<>|]'), '_').trim();
    return n.isEmpty ? 'book' : n;
  }
}

/// 顶部信息卡
class _InfoCard extends StatelessWidget {
  final Book book;
  final ValueChanged<String> onStatusChanged;
  const _InfoCard({required this.book, required this.onStatusChanged});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final progress = book.targetWords > 0
        ? (book.wordCount / book.targetWords).clamp(0.0, 1.0).toDouble()
        : 0.0;
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: Text(book.title,
                      style: theme.textTheme.titleLarge),
                ),
                DropdownButton<String>(
                  value: book.status,
                  underline: const SizedBox(),
                  items: const [
                    DropdownMenuItem(value: 'drafting', child: Text('构思中')),
                    DropdownMenuItem(value: 'ongoing', child: Text('连载中')),
                    DropdownMenuItem(value: 'completed', child: Text('已完结')),
                    DropdownMenuItem(value: 'archived', child: Text('已归档')),
                  ],
                  onChanged: (v) {
                    if (v != null) onStatusChanged(v);
                  },
                ),
              ],
            ),
            if (book.summary.isNotEmpty) ...[
              const SizedBox(height: 8),
              Text(book.summary, style: theme.textTheme.bodyMedium),
            ],
            const SizedBox(height: 8),
            Wrap(
              spacing: 6,
              children: [
                if (book.genre.isNotEmpty)
                  _Chip(label: book.genre, icon: Icons.category_outlined),
                _Chip(
                    label: '更新于 ${timeAgo(book.updatedAt)}',
                    icon: Icons.update),
              ],
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                _Stat(label: '总字数', value: formatWordCount(book.wordCount)),
                const SizedBox(width: 24),
                _Stat(label: '目标', value: book.targetWords > 0
                    ? formatWordCount(book.targetWords)
                    : '未设定'),
              ],
            ),
            if (book.targetWords > 0) ...[
              const SizedBox(height: 8),
              ClipRRect(
                borderRadius: BorderRadius.circular(4),
                child: LinearProgressIndicator(
                  value: progress,
                  minHeight: 8,
                  backgroundColor: theme.colorScheme.surfaceVariant,
                  valueColor: AlwaysStoppedAnimation<Color>(
                      theme.colorScheme.primary),
                ),
              ),
              const SizedBox(height: 4),
              Text('${(progress * 100).toStringAsFixed(1)}%',
                  style: theme.textTheme.bodySmall),
            ],
          ],
        ),
      ),
    );
  }
}

class _Stat extends StatelessWidget {
  final String label;
  final String value;
  const _Stat({required this.label, required this.value});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label,
            style: theme.textTheme.bodySmall
                ?.copyWith(color: theme.colorScheme.onSurfaceVariant)),
        Text(value, style: theme.textTheme.titleMedium),
      ],
    );
  }
}

class _Chip extends StatelessWidget {
  final String label;
  final IconData icon;
  const _Chip({required this.label, required this.icon});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: theme.colorScheme.surfaceVariant,
        borderRadius: BorderRadius.circular(6),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 14, color: theme.colorScheme.onSurfaceVariant),
          const SizedBox(width: 4),
          Text(label, style: theme.textTheme.bodySmall),
        ],
      ),
    );
  }
}

/// 卷分组组件：标题 + 添加按钮 + 可拖拽章节列表
class _VolumeSection extends StatelessWidget {
  final _ChapterGroup group;
  final VoidCallback onAddChapter;
  final void Function(int, int) onReorder;
  final ValueChanged<Chapter> onChapterTap;
  final ValueChanged<Chapter> onChapterLongPress;
  const _VolumeSection({
    required this.group,
    required this.onAddChapter,
    required this.onReorder,
    required this.onChapterTap,
    required this.onChapterLongPress,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      child: ExpansionTile(
        initiallyExpanded: true,
        tilePadding: const EdgeInsets.only(left: 8, right: 8),
        title: Row(
          children: [
            Expanded(
              child: Text(
                group.title,
                style: theme.textTheme.titleMedium,
                overflow: TextOverflow.ellipsis,
              ),
            ),
            Text('${group.chapters.length} 章',
                style: theme.textTheme.bodySmall
                    ?.copyWith(color: theme.colorScheme.onSurfaceVariant)),
            IconButton(
              icon: const Icon(Icons.add, size: 20),
              tooltip: '在此卷添加章节',
              onPressed: onAddChapter,
            ),
          ],
        ),
        children: [
          if (group.chapters.isEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(
                  horizontal: 16, vertical: 12),
              child: Text('本卷暂无章节',
                  style: theme.textTheme.bodySmall),
            )
          else
            ReorderableListView(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              buildDefaultDragHandles: false,
              onReorder: onReorder,
              children: group.chapters.map((ch) {
                return ListTile(
                  key: ValueKey(ch.id),
                  contentPadding:
                      const EdgeInsets.symmetric(horizontal: 16),
                  title: Text(ch.title, maxLines: 1, overflow: TextOverflow.ellipsis),
                  subtitle: Text(
                    '${formatWordCount(ch.wordCount)} · ${ch.status == 'draft' ? '草稿' : '已定稿'}',
                    style: theme.textTheme.bodySmall,
                  ),
                  leading: ReorderableDragStartListener(
                    index: group.chapters.indexOf(ch),
                    child: const Icon(Icons.drag_handle,
                        color: Colors.grey),
                  ),
                  onTap: () => onChapterTap(ch),
                  onLongPress: () => onChapterLongPress(ch),
                );
              }).toList(),
            ),
        ],
      ),
    );
  }
}
