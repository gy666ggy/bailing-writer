import 'dart:io';

import 'package:flutter/material.dart';
import 'package:path_provider/path_provider.dart';
import 'package:provider/provider.dart';
import 'package:share_plus/share_plus.dart';

import 'package:bailing_writer/db/local_db.dart';
import 'package:bailing_writer/models/models.dart';
import 'package:bailing_writer/store/app_state.dart';
import 'package:bailing_writer/sync/sync_manager.dart';
import 'package:bailing_writer/utils/format.dart';

/// 书架首页：展示所有书籍卡片，支持同步、新建、下拉刷新、长按菜单
class BookshelfPage extends StatelessWidget {
  const BookshelfPage({super.key});

  @override
  Widget build(BuildContext context) {
    final app = Provider.of<AppState>(context, listen: true);
    final theme = Theme.of(context);
    final books = app.books;

    return Scaffold(
      appBar: AppBar(
        title: const Text('百灵写作'),
        actions: [
          _SyncButton(state: app.syncState),
          IconButton(
            icon: const Icon(Icons.refresh),
            tooltip: '刷新',
            onPressed: () => app.refreshBooks(),
          ),
        ],
      ),
      drawer: const _AppDrawer(),
      body: RefreshIndicator(
        onRefresh: () => app.refreshBooks(),
        child: books.isEmpty
            ? const _EmptyState()
            : LayoutBuilder(
                builder: (context, c) {
                  final cols = c.maxWidth < 500
                      ? 2
                      : (c.maxWidth < 800 ? 3 : (c.maxWidth < 1200 ? 4 : 6));
                  return GridView.builder(
                    padding: const EdgeInsets.all(12),
                    gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                      crossAxisCount: cols,
                      mainAxisSpacing: 12,
                      crossAxisSpacing: 12,
                      childAspectRatio: 0.72,
                    ),
                    itemCount: books.length,
                    itemBuilder: (context, i) {
                      final book = books[i];
                      return _BookCard(
                        book: book,
                        onTap: () => Navigator.pushNamed(
                            context, '/book/${book.id}'),
                        onLongPress: () => _showBookMenu(context, book),
                      );
                    },
                  );
                },
              ),
      ),
      floatingActionButton: FloatingActionButton.extended(
        icon: const Icon(Icons.add),
        label: const Text('新建书籍'),
        onPressed: () => _showCreateBookDialog(context),
      ),
    );
  }

  void _showBookMenu(BuildContext context, Book book) {
    showModalBottomSheet<void>(
      context: context,
      builder: (ctx) {
        return SafeArea(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              ListTile(
                leading: const Icon(Icons.edit),
                title: const Text('编辑信息'),
                onTap: () {
                  Navigator.pop(ctx);
                  _showEditBookDialog(context, book);
                },
              ),
              ListTile(
                leading: const Icon(Icons.file_download),
                title: const Text('导出 TXT'),
                onTap: () {
                  Navigator.pop(ctx);
                  _exportBook(context, book);
                },
              ),
              ListTile(
                leading: Icon(Icons.delete,
                    color: Theme.of(ctx).colorScheme.error),
                title: Text('删除',
                    style:
                        TextStyle(color: Theme.of(ctx).colorScheme.error)),
                onTap: () {
                  Navigator.pop(ctx);
                  _confirmDelete(context, book);
                },
              ),
            ],
          ),
        );
      },
    );
  }

  Future<void> _exportBook(BuildContext context, Book book) async {
    final messenger = ScaffoldMessenger.of(context);
    try {
      final chapters = await LocalDb.listChapters(book.id);
      final buf = StringBuffer();
      buf.writeln(book.title);
      buf.writeln('=' * 20);
      buf.writeln();
      if (book.summary.isNotEmpty) {
        buf.writeln(book.summary);
        buf.writeln();
      }
      for (final ch in chapters) {
        buf.writeln(ch.title);
        buf.writeln('-' * 10);
        buf.writeln(ch.content);
        buf.writeln();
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

  String _safeName(String s) =>
      s.replaceAll(RegExp(r'[\\/:*?"<>|]'), '_').trim().isEmpty
          ? 'book'
          : s.replaceAll(RegExp(r'[\\/:*?"<>|]'), '_').trim();

  void _confirmDelete(BuildContext context, Book book) async {
    final app = Provider.of<AppState>(context, listen: false);
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('删除书籍'),
        content: Text('确定删除「${book.title}」吗？此操作不可恢复。'),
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
    if (ok == true) {
      await app.deleteBook(book.id);
      if (context.mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text('已删除「${book.title}」')));
      }
    }
  }

  void _showCreateBookDialog(BuildContext context) {
    _showBookFormDialog(context, book: null);
  }

  void _showEditBookDialog(BuildContext context, Book book) {
    _showBookFormDialog(context, book: book);
  }

  void _showBookFormDialog(BuildContext context, {Book? book}) async {
    final app = Provider.of<AppState>(context, listen: false);
    final isEdit = book != null;
    final titleCtrl = TextEditingController(text: book?.title ?? '');
    final summaryCtrl = TextEditingController(text: book?.summary ?? '');
    final genreCtrl = TextEditingController(text: book?.genre ?? '');
    final targetCtrl = TextEditingController(
        text: book != null && book.targetWords > 0
            ? book.targetWords.toString()
            : '');
    String status = book?.status ?? 'drafting';

    final saved = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setState) => AlertDialog(
          title: Text(isEdit ? '编辑书籍' : '新建书籍'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextField(
                  controller: titleCtrl,
                  autofocus: !isEdit,
                  decoration: const InputDecoration(
                    labelText: '书名',
                    hintText: '请输入书籍标题',
                  ),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: summaryCtrl,
                  maxLines: 3,
                  decoration: const InputDecoration(
                    labelText: '简介',
                    hintText: '一句话简介（可选）',
                  ),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: genreCtrl,
                  decoration: const InputDecoration(
                    labelText: '体裁',
                    hintText: '如：玄幻 / 都市 / 科幻',
                  ),
                ),
                const SizedBox(height: 12),
                DropdownButtonFormField<String>(
                  value: status,
                  decoration: const InputDecoration(labelText: '状态'),
                  items: const [
                    DropdownMenuItem(
                        value: 'drafting', child: Text('构思中')),
                    DropdownMenuItem(
                        value: 'ongoing', child: Text('连载中')),
                    DropdownMenuItem(
                        value: 'completed', child: Text('已完结')),
                    DropdownMenuItem(
                        value: 'archived', child: Text('已归档')),
                  ],
                  onChanged: (v) {
                    if (v != null) setState(() => status = v);
                  },
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: targetCtrl,
                  keyboardType: TextInputType.number,
                  decoration: const InputDecoration(
                    labelText: '目标字数',
                    hintText: '如 500000（可选）',
                  ),
                ),
              ],
            ),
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
              child: Text(isEdit ? '保存' : '创建'),
            ),
          ],
        ),
      ),
    );

    if (saved != true) {
      titleCtrl.dispose();
      summaryCtrl.dispose();
      genreCtrl.dispose();
      targetCtrl.dispose();
      return;
    }
    final title = titleCtrl.text.trim();
    final target = int.tryParse(targetCtrl.text.trim()) ?? 0;
    if (isEdit && book != null) {
      await app.updateBook(book.copyWith(
        title: title,
        summary: summaryCtrl.text.trim(),
        genre: genreCtrl.text.trim(),
        status: status,
        targetWords: target,
      ));
    } else {
      await app.createBook(
        title: title,
        summary: summaryCtrl.text.trim(),
        genre: genreCtrl.text.trim(),
        targetWords: target,
      );
    }
    titleCtrl.dispose();
    summaryCtrl.dispose();
    genreCtrl.dispose();
    targetCtrl.dispose();
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(isEdit ? '已更新' : '已创建「$title」')));
    }
  }
}

/// 同步按钮：根据状态展示不同图标
class _SyncButton extends StatelessWidget {
  final SyncState state;
  const _SyncButton({required this.state});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    Widget icon;
    switch (state) {
      case SyncState.syncing:
        icon = const SizedBox(
          width: 20,
          height: 20,
          child: CircularProgressIndicator(strokeWidth: 2.5),
        );
        break;
      case SyncState.success:
        icon = Icon(Icons.check_circle, color: Colors.green.shade600);
        break;
      case SyncState.failed:
        icon = Icon(Icons.cloud_off, color: theme.colorScheme.error);
        break;
      case SyncState.idle:
        icon = const Icon(Icons.sync);
        break;
    }
    final app = Provider.of<AppState>(context, listen: false);
    return IconButton(
      icon: icon,
      tooltip: state == SyncState.syncing ? '同步中...' : '同步',
      onPressed: state == SyncState.syncing
          ? null
          : () async {
              final r = await app.sync();
              if (!context.mounted) return;
              ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(
                  content: Text(r.success
                      ? '同步完成（↑${r.uploaded} ↓${r.downloaded}）'
                      : '同步失败：${r.error ?? '未知错误'}'),
                ),
              );
            },
    );
  }
}

/// 空状态引导
class _EmptyState extends StatelessWidget {
  const _EmptyState();

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return ListView(
      physics: const AlwaysScrollableScrollPhysics(),
      children: [
        const SizedBox(height: 120),
        Icon(Icons.auto_stories_outlined,
            size: 96, color: theme.colorScheme.outline),
        const SizedBox(height: 16),
        Text('还没有书籍', textAlign: TextAlign.center,
            style: theme.textTheme.titleMedium),
        const SizedBox(height: 8),
        Text('点击右下角「新建书籍」开始你的创作之旅',
            textAlign: TextAlign.center,
            style: theme.textTheme.bodyMedium
                ?.copyWith(color: theme.colorScheme.onSurfaceVariant)),
      ],
    );
  }
}

/// 书籍卡片
class _BookCard extends StatelessWidget {
  final Book book;
  final VoidCallback onTap;
  final VoidCallback onLongPress;
  const _BookCard(
      {required this.book, required this.onTap, required this.onLongPress});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final color = _colorForTitle(book.title);
    final progress = book.targetWords > 0
        ? (book.wordCount / book.targetWords).clamp(0.0, 1.0).toDouble()
        : 0.0;

    return Card(
      margin: EdgeInsets.zero,
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        onLongPress: onLongPress,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // 彩色头部
            Expanded(
              flex: 3,
              child: Container(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    colors: [color, color.withOpacity(0.7)],
                  ),
                ),
                child: Stack(
                  children: [
                    Positioned.fill(
                      child: Center(
                        child: Text(
                          book.title.isNotEmpty
                              ? String.fromCharCode(book.title.runes.first)
                              : '书',
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 40,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ),
                    ),
                    Positioned(
                      top: 6,
                      right: 6,
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 6, vertical: 2),
                        decoration: BoxDecoration(
                          color: Colors.black.withOpacity(0.35),
                          borderRadius: BorderRadius.circular(4),
                        ),
                        child: Text(
                          bookStatusLabel(book.status),
                          style: const TextStyle(
                              color: Colors.white, fontSize: 10),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            // 信息区
            Expanded(
              flex: 4,
              child: Padding(
                padding: const EdgeInsets.all(10),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      book.title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.titleSmall,
                    ),
                    const SizedBox(height: 2),
                    Text(
                      book.genre.isEmpty ? '未分类' : book.genre,
                      style: theme.textTheme.bodySmall?.copyWith(
                          color: theme.colorScheme.onSurfaceVariant),
                    ),
                    const Spacer(),
                    Text(
                      '${formatWordCount(book.wordCount)}'
                      '${book.targetWords > 0 ? ' / ${formatWordCount(book.targetWords)}' : ''}',
                      style: theme.textTheme.bodySmall,
                    ),
                    const SizedBox(height: 6),
                    if (book.targetWords > 0)
                      ClipRRect(
                        borderRadius: BorderRadius.circular(3),
                        child: LinearProgressIndicator(
                          value: progress,
                          minHeight: 6,
                          backgroundColor:
                              theme.colorScheme.surfaceVariant,
                          valueColor:
                              AlwaysStoppedAnimation<Color>(color),
                        ),
                      ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Color _colorForTitle(String title) {
    final palette = Colors.primaries;
    var hash = 0;
    for (final c in title.runes) {
      hash = (hash * 31 + c) & 0x7fffffff;
    }
    return palette[hash % palette.length];
  }
}

/// 侧边抽屉
class _AppDrawer extends StatelessWidget {
  const _AppDrawer();

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Drawer(
      child: SafeArea(
        child: ListView(
          children: [
            DrawerHeader(
              decoration: BoxDecoration(color: theme.colorScheme.primaryContainer),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  Icon(Icons.auto_stories,
                      size: 40, color: theme.colorScheme.onPrimaryContainer),
                  const SizedBox(height: 8),
                  Text('百灵写作',
                      style: theme.textTheme.headlineSmall
                          ?.copyWith(color: theme.colorScheme.onPrimaryContainer)),
                ],
              ),
            ),
            ListTile(
              leading: const Icon(Icons.lightbulb_outline),
              title: const Text('灵感便签'),
              onTap: () => Navigator.pushNamed(context, '/ideas'),
            ),
            ListTile(
              leading: const Icon(Icons.bar_chart),
              title: const Text('写作统计'),
              onTap: () => Navigator.pushNamed(context, '/stats'),
            ),
            ListTile(
              leading: const Icon(Icons.settings),
              title: const Text('设置'),
              onTap: () => Navigator.pushNamed(context, '/settings'),
            ),
            const Divider(),
            ListTile(
              leading: const Icon(Icons.cloud_sync),
              title: const Text('重新配置服务器'),
              onTap: () => Navigator.pushNamed(context, '/setup'),
            ),
          ],
        ),
      ),
    );
  }
}
