import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:uuid/uuid.dart';

import 'package:bailing_writer/db/local_db.dart';
import 'package:bailing_writer/models/models.dart';
import 'package:bailing_writer/store/app_state.dart';
import 'package:bailing_writer/utils/format.dart';

/// 灵感便签页：彩色卡片网格，支持新建、编辑、长按删除，可按书籍过滤
class IdeasPage extends StatefulWidget {
  const IdeasPage({super.key});

  @override
  State<IdeasPage> createState() => _IdeasPageState();
}

class _IdeasPageState extends State<IdeasPage> {
  final _uuid = const Uuid();
  List<Idea> _ideas = [];
  bool _loading = true;
  String _bookFilter = ''; // '' = 全部

  static const List<({String hex, String label, Color color})> _presets = [
    (hex: '#FFF59D', label: '暖黄', color: Color(0xFFFFF59D)),
    (hex: '#FFCCBC', label: '暖橙', color: Color(0xFFFFCCBC)),
    (hex: '#F8BBD0', label: '樱花粉', color: Color(0xFFF8BBD0)),
    (hex: '#C5CAE9', label: '天青', color: Color(0xFFC5CAE9)),
    (hex: '#B2DFDB', label: '薄荷', color: Color(0xFFB2DFDB)),
    (hex: '#DCEDC8', label: '嫩绿', color: Color(0xFFDCEDC8)),
    (hex: '#D7CCC8', label: '咖啡', color: Color(0xFFD7CCC8)),
    (hex: '#E1BEE7', label: '丁香', color: Color(0xFFE1BEE7)),
  ];

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final list = await LocalDb.listIdeas();
    if (!mounted) return;
    setState(() {
      _ideas = list;
      _loading = false;
    });
  }

  Color _colorFor(Idea idea) {
    if (idea.color.isNotEmpty) return _parseHex(idea.color);
    final palette = _presets.map((p) => p.color).toList();
    var hash = 0;
    for (final c in idea.title.runes) {
      hash = (hash * 31 + c) & 0x7fffffff;
    }
    return palette[hash % palette.length];
  }

  Color _parseHex(String hex) {
    var h = hex.replaceAll('#', '');
    if (h.length == 6) h = 'FF$h';
    final v = int.tryParse(h, radix: 16);
    if (v == null) return Colors.white;
    return Color(v);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final app = Provider.of<AppState>(context, listen: true);
    // 过滤值兜底：若书籍已被删除则回退为全部
    final validFilter = (_bookFilter.isEmpty ||
            app.books.any((b) => b.id == _bookFilter))
        ? _bookFilter
        : '';
    final ideas = validFilter.isEmpty
        ? _ideas
        : _ideas.where((i) => i.bookId == validFilter).toList();

    return Scaffold(
      appBar: AppBar(title: const Text('灵感便签')),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            child: Row(
              children: [
                const Icon(Icons.filter_list, size: 20),
                const SizedBox(width: 8),
                Expanded(
                  child: DropdownButtonFormField<String>(
                    value: validFilter,
                    decoration: const InputDecoration(
                      isDense: true,
                      contentPadding:
                          EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                      border: OutlineInputBorder(),
                    ),
                    items: [
                      const DropdownMenuItem(
                          value: '', child: Text('全部灵感')),
                      ...app.books
                          .map((b) => DropdownMenuItem(
                              value: b.id, child: Text(b.title))),
                    ],
                    onChanged: (v) => setState(() => _bookFilter = v ?? ''),
                  ),
                ),
              ],
            ),
          ),
          Expanded(
            child: _loading
                ? const Center(child: CircularProgressIndicator())
                : RefreshIndicator(
                    onRefresh: _load,
                    child: ideas.isEmpty
                        ? _emptyState(theme)
                        : LayoutBuilder(
                            builder: (context, c) {
                              final cols = c.maxWidth < 500
                                  ? 2
                                  : (c.maxWidth < 800 ? 3 : 4);
                              return GridView.builder(
                                padding: const EdgeInsets.all(12),
                                gridDelegate:
                                    SliverGridDelegateWithFixedCrossAxisCount(
                                  crossAxisCount: cols,
                                  mainAxisSpacing: 12,
                                  crossAxisSpacing: 12,
                                  childAspectRatio: 0.85,
                                ),
                                itemCount: ideas.length,
                                itemBuilder: (context, i) {
                                  final idea = ideas[i];
                                  return _IdeaCard(
                                    idea: idea,
                                    color: _colorFor(idea),
                                    onTap: () =>
                                        _showFormDialog(existing: idea),
                                    onLongPress: () => _confirmDelete(idea),
                                  );
                                },
                              );
                            },
                          ),
                  ),
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        icon: const Icon(Icons.add),
        label: const Text('新建灵感'),
        onPressed: () => _showFormDialog(),
      ),
    );
  }

  Widget _emptyState(ThemeData theme) {
    return ListView(
      physics: const AlwaysScrollableScrollPhysics(),
      children: [
        const SizedBox(height: 120),
        Icon(Icons.lightbulb_outline, size: 96, color: theme.colorScheme.outline),
        const SizedBox(height: 16),
        Text('还没有灵感',
            textAlign: TextAlign.center, style: theme.textTheme.titleMedium),
        const SizedBox(height: 8),
        Text('随手记录闪现的灵感与片段',
            textAlign: TextAlign.center,
            style: theme.textTheme.bodyMedium
                ?.copyWith(color: theme.colorScheme.onSurfaceVariant)),
      ],
    );
  }

  Future<void> _confirmDelete(Idea idea) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('删除灵感'),
        content: Text('确定删除「${idea.title}」吗？'),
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
      await LocalDb.softDeleteIdea(idea.id);
      await _load();
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(const SnackBar(content: Text('已删除灵感')));
      }
    }
  }

  void _showFormDialog({Idea? existing}) {
    final theme = Theme.of(context);
    final app = Provider.of<AppState>(context, listen: false);
    final isEdit = existing != null;
    final titleCtrl = TextEditingController(text: existing?.title ?? '');
    final contentCtrl = TextEditingController(text: existing?.content ?? '');
    final tagsCtrl = TextEditingController(text: existing?.tags ?? '');
    final bookIds = app.books.map((b) => b.id).toSet();
    String selectedBook = existing?.bookId ?? '';
    if (selectedBook.isNotEmpty && !bookIds.contains(selectedBook)) {
      selectedBook = '';
    }
    String selectedColor = existing?.color ?? _presets.first.hex;

    showDialog<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setState) => AlertDialog(
          title: Text(isEdit ? '编辑灵感' : '新建灵感'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                TextField(
                  controller: titleCtrl,
                  autofocus: !isEdit,
                  decoration: const InputDecoration(
                      labelText: '标题', hintText: '一句话灵感'),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: contentCtrl,
                  maxLines: 5,
                  decoration: const InputDecoration(
                      labelText: '内容',
                      hintText: '详细记录...',
                      alignLabelWithHint: true),
                ),
                const SizedBox(height: 12),
                DropdownButtonFormField<String>(
                  value: selectedBook,
                  decoration: const InputDecoration(labelText: '关联书籍'),
                  items: [
                    const DropdownMenuItem(
                        value: '', child: Text('不关联')),
                    ...app.books
                        .map((b) => DropdownMenuItem(
                            value: b.id, child: Text(b.title))),
                  ],
                  onChanged: (v) => setState(() => selectedBook = v ?? ''),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: tagsCtrl,
                  decoration: const InputDecoration(
                      labelText: '标签', hintText: '用逗号分隔，如：设定,人物'),
                ),
                const SizedBox(height: 12),
                const Align(
                    alignment: Alignment.centerLeft, child: Text('颜色')),
                const SizedBox(height: 6),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: _presets.map((p) {
                    final selected = p.hex == selectedColor;
                    return GestureDetector(
                      onTap: () => setState(() => selectedColor = p.hex),
                      child: Container(
                        width: 34,
                        height: 34,
                        decoration: BoxDecoration(
                          color: p.color,
                          shape: BoxShape.circle,
                          border: Border.all(
                              color: selected
                                  ? theme.colorScheme.primary
                                  : Colors.transparent,
                              width: 3),
                        ),
                        child: selected
                            ? Icon(Icons.check,
                                size: 18, color: theme.colorScheme.onPrimary)
                            : null,
                      ),
                    );
                  }).toList(),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
                onPressed: () => Navigator.pop(ctx),
                child: const Text('取消')),
            FilledButton(
              onPressed: () async {
                if (titleCtrl.text.trim().isEmpty) return;
                Navigator.pop(ctx);
                await _save(
                  title: titleCtrl.text.trim(),
                  content: contentCtrl.text.trim(),
                  tags: tagsCtrl.text.trim(),
                  color: selectedColor,
                  bookId: selectedBook,
                  existing: existing,
                );
              },
              child: Text(isEdit ? '保存' : '创建'),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _save({
    required String title,
    required String content,
    required String tags,
    required String color,
    required String bookId,
    Idea? existing,
  }) async {
    final now = DateTime.now();
    if (existing != null) {
      final updated = Idea(
        id: existing.id,
        bookId: bookId,
        title: title,
        content: content,
        color: color,
        tags: tags,
        createdAt: existing.createdAt,
        updatedAt: now,
      );
      await LocalDb.upsertIdea(updated, dirty: true);
    } else {
      final idea = Idea(
        id: _uuid.v4(),
        bookId: bookId,
        title: title,
        content: content,
        color: color,
        tags: tags,
        createdAt: now,
        updatedAt: now,
      );
      await LocalDb.upsertIdea(idea, dirty: true);
    }
    await _load();
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(existing != null ? '已更新灵感' : '已创建灵感')));
    }
  }
}

class _IdeaCard extends StatelessWidget {
  final Idea idea;
  final Color color;
  final VoidCallback onTap;
  final VoidCallback onLongPress;
  const _IdeaCard(
      {required this.idea,
      required this.color,
      required this.onTap,
      required this.onLongPress});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final tags = idea.tags
        .split(',')
        .map((t) => t.trim())
        .where((t) => t.isNotEmpty)
        .toList();
    return Card(
      margin: EdgeInsets.zero,
      clipBehavior: Clip.antiAlias,
      color: color,
      child: InkWell(
        onTap: onTap,
        onLongPress: onLongPress,
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(idea.title,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.titleSmall
                      ?.copyWith(fontWeight: FontWeight.bold)),
              const SizedBox(height: 6),
              Expanded(
                child: Text(
                  idea.content.isEmpty ? '（无内容）' : idea.content,
                  maxLines: 6,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.bodySmall,
                ),
              ),
              if (tags.isNotEmpty)
                Padding(
                  padding: const EdgeInsets.only(top: 6),
                  child: Wrap(
                    spacing: 4,
                    runSpacing: 4,
                    children: tags
                        .map((t) => Container(
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 6, vertical: 2),
                              decoration: BoxDecoration(
                                  color: Colors.black.withOpacity(0.08),
                                  borderRadius: BorderRadius.circular(4)),
                              child: Text(t, style: theme.textTheme.labelSmall),
                            ))
                        .toList(),
                  ),
                ),
              const SizedBox(height: 6),
              Row(
                children: [
                  Icon(Icons.access_time,
                      size: 12, color: theme.colorScheme.onSurfaceVariant),
                  const SizedBox(width: 4),
                  Text(timeAgo(idea.updatedAt),
                      style: theme.textTheme.labelSmall
                          ?.copyWith(color: theme.colorScheme.onSurfaceVariant)),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
