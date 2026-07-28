import 'package:flutter/material.dart';
import 'package:uuid/uuid.dart';

import 'package:bailing_writer/db/local_db.dart';
import 'package:bailing_writer/models/models.dart';

/// 大纲管理页：以可展开/折叠的树形结构展示某本书的大纲节点，支持增删改
class OutlinePage extends StatefulWidget {
  final String bookId;
  const OutlinePage({super.key, required this.bookId});

  @override
  State<OutlinePage> createState() => _OutlinePageState();
}

class _OutlinePageState extends State<OutlinePage> {
  final _uuid = const Uuid();
  List<Outline> _outlines = [];
  bool _loading = true;
  final Set<String> _expanded = {};

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final list = await LocalDb.listOutlines(widget.bookId);
    if (!mounted) return;
    setState(() {
      _outlines = list;
      _loading = false;
    });
  }

  /// 按父节点分组并按 sortOrder 排序
  List<Outline> _childrenOf(String parentId) {
    return _outlines.where((o) => o.parentId == parentId).toList()
      ..sort((a, b) => a.sortOrder.compareTo(b.sortOrder));
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final roots = _childrenOf('');

    return Scaffold(
      appBar: AppBar(title: const Text('大纲')),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : roots.isEmpty
              ? _emptyState(theme)
              : RefreshIndicator(
                  onRefresh: _load,
                  child: ListView(
                    padding: const EdgeInsets.symmetric(vertical: 4),
                    children: roots.expand((r) => _buildNode(r, 0)).toList(),
                  ),
                ),
      floatingActionButton: FloatingActionButton.extended(
        icon: const Icon(Icons.add),
        label: const Text('新建节点'),
        onPressed: () => _showFormDialog(parentId: ''),
      ),
    );
  }

  Widget _emptyState(ThemeData theme) {
    return ListView(
      physics: const AlwaysScrollableScrollPhysics(),
      children: [
        const SizedBox(height: 120),
        Icon(Icons.account_tree_outlined,
            size: 96, color: theme.colorScheme.outline),
        const SizedBox(height: 16),
        Text('还没有大纲',
            textAlign: TextAlign.center, style: theme.textTheme.titleMedium),
        const SizedBox(height: 8),
        Text('点击右下角「新建节点」开始梳理故事脉络',
            textAlign: TextAlign.center,
            style: theme.textTheme.bodyMedium
                ?.copyWith(color: theme.colorScheme.onSurfaceVariant)),
      ],
    );
  }

  /// 递归构建节点及其子节点
  List<Widget> _buildNode(Outline node, int depth) {
    final theme = Theme.of(context);
    final children = _childrenOf(node.id);
    final hasChildren = children.isNotEmpty;
    final isExpanded = _expanded.contains(node.id);
    return <Widget>[
      InkWell(
        onTap: () => _showFormDialog(existing: node),
        onLongPress: () => _showNodeMenu(node),
        child: Padding(
          padding: EdgeInsets.only(
              left: 12 + depth * 20.0, top: 10, bottom: 10, right: 8),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (hasChildren)
                GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTap: () => setState(() {
                    if (isExpanded) {
                      _expanded.remove(node.id);
                    } else {
                      _expanded.add(node.id);
                    }
                  }),
                  child: Padding(
                    padding: const EdgeInsets.only(right: 6, top: 2),
                    child: Icon(
                      isExpanded ? Icons.expand_more : Icons.chevron_right,
                      size: 20,
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                  ),
                )
              else
                const SizedBox(width: 26),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(node.title, style: theme.textTheme.titleSmall),
                    if (node.content.trim().isNotEmpty)
                      Padding(
                        padding: const EdgeInsets.only(top: 2),
                        child: Text(
                          node.content.replaceAll('\n', ' '),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: theme.textTheme.bodySmall
                              ?.copyWith(color: theme.colorScheme.onSurfaceVariant),
                        ),
                      ),
                  ],
                ),
              ),
              IconButton(
                icon: const Icon(Icons.add, size: 18),
                tooltip: '新建子节点',
                onPressed: () => _showFormDialog(parentId: node.id),
              ),
            ],
          ),
        ),
      ),
      if (hasChildren && isExpanded)
        ...children.expand((c) => _buildNode(c, depth + 1)),
    ];
  }

  void _showNodeMenu(Outline node) {
    showModalBottomSheet<void>(
      context: context,
      builder: (ctx) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: const Icon(Icons.edit_outlined),
              title: const Text('编辑节点'),
              onTap: () {
                Navigator.pop(ctx);
                _showFormDialog(existing: node);
              },
            ),
            ListTile(
              leading: const Icon(Icons.add),
              title: const Text('新建子节点'),
              onTap: () {
                Navigator.pop(ctx);
                _showFormDialog(parentId: node.id);
              },
            ),
            ListTile(
              leading: Icon(Icons.delete_outline,
                  color: Theme.of(ctx).colorScheme.error),
              title: Text('删除节点',
                  style: TextStyle(color: Theme.of(ctx).colorScheme.error)),
              onTap: () {
                Navigator.pop(ctx);
                _confirmDelete(node);
              },
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _confirmDelete(Outline node) async {
    final hasChildren = _childrenOf(node.id).isNotEmpty;
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('删除节点'),
        content: Text(hasChildren
            ? '确定删除「${node.title}」及其所有子节点吗？此操作不可恢复。'
            : '确定删除「${node.title}」吗？此操作不可恢复。'),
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
      await _deleteWithDescendants(node.id);
      await _load();
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(const SnackBar(content: Text('已删除节点')));
      }
    }
  }

  Future<void> _deleteWithDescendants(String id) async {
    await LocalDb.softDeleteOutline(id);
    for (final c in _childrenOf(id)) {
      await _deleteWithDescendants(c.id);
    }
  }

  void _showFormDialog({String parentId = '', Outline? existing}) {
    final isEdit = existing != null;
    final titleCtrl = TextEditingController(text: existing?.title ?? '');
    final contentCtrl = TextEditingController(text: existing?.content ?? '');
    String selectedParent = isEdit ? existing!.parentId : parentId;

    showDialog<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setState) {
          final items = _parentItems(excludeId: existing?.id);
          final validParent =
              items.any((e) => e.value == selectedParent) ? selectedParent : '';
          return AlertDialog(
            title: Text(isEdit ? '编辑节点' : '新建节点'),
            content: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  TextField(
                    controller: titleCtrl,
                    autofocus: !isEdit,
                    decoration: const InputDecoration(
                        labelText: '标题', hintText: '请输入节点标题'),
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: contentCtrl,
                    maxLines: 5,
                    decoration: const InputDecoration(
                        labelText: '内容',
                        hintText: '详细描述（可选）',
                        alignLabelWithHint: true),
                  ),
                  const SizedBox(height: 12),
                  DropdownButtonFormField<String>(
                    value: validParent,
                    decoration: const InputDecoration(labelText: '父节点'),
                    items: items,
                    onChanged: (v) {
                      if (v != null) setState(() => selectedParent = v);
                    },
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
                    parentId: selectedParent,
                    existing: existing,
                  );
                },
                child: Text(isEdit ? '保存' : '创建'),
              ),
            ],
          );
        },
      ),
    );
  }

  Future<void> _save({
    required String title,
    required String content,
    required String parentId,
    Outline? existing,
  }) async {
    final now = DateTime.now();
    if (existing != null) {
      final updated = Outline(
        id: existing.id,
        bookId: existing.bookId,
        parentId: parentId,
        title: title,
        content: content,
        sortOrder: existing.sortOrder,
        createdAt: existing.createdAt,
        updatedAt: now,
      );
      await LocalDb.upsertOutline(updated, dirty: true);
    } else {
      final siblings = _childrenOf(parentId);
      final sortOrder = siblings.isEmpty
          ? 0
          : siblings.map((e) => e.sortOrder).reduce((a, b) => a > b ? a : b) + 1;
      final o = Outline(
        id: _uuid.v4(),
        bookId: widget.bookId,
        parentId: parentId,
        title: title,
        content: content,
        sortOrder: sortOrder,
        createdAt: now,
        updatedAt: now,
      );
      await LocalDb.upsertOutline(o, dirty: true);
      _expanded.add(parentId);
    }
    await _load();
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(existing != null ? '已更新节点' : '已创建节点')));
    }
  }

  /// 构建父节点下拉项，编辑时排除自身及其后代以防环
  List<DropdownMenuItem<String>> _parentItems({String? excludeId}) {
    final excluded = <String>{};
    if (excludeId != null) {
      void collect(String id) {
        for (final c in _childrenOf(id)) {
          excluded.add(c.id);
          collect(c.id);
        }
      }
      collect(excludeId);
      excluded.add(excludeId);
    }
    final items = <DropdownMenuItem<String>>[
      const DropdownMenuItem(value: '', child: Text('无（顶级）')),
    ];
    void addChildren(String pid, int depth) {
      for (final o in _childrenOf(pid)) {
        if (excluded.contains(o.id)) continue;
        items.add(DropdownMenuItem(
          value: o.id,
          child: Text('${'　' * depth}${o.title}'),
        ));
        addChildren(o.id, depth + 1);
      }
    }
    addChildren('', 0);
    return items;
  }
}
