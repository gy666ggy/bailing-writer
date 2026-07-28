import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import 'package:bailing_writer/store/app_state.dart';
import 'package:bailing_writer/sync/sync_manager.dart';
import 'package:bailing_writer/utils/format.dart';

/// 设置页：服务器、同步、主题、字体、写作目标、自动保存、关于
class SettingsPage extends StatefulWidget {
  const SettingsPage({super.key});

  @override
  State<SettingsPage> createState() => _SettingsPageState();
}

class _SettingsPageState extends State<SettingsPage> {
  final _fontFamilies = <(String, String)>[
    ('', '系统默认'),
    ('SourceHanSerifSC', '思源宋体'),
    ('DengXian', '等线'),
    ('KaiTi', '楷体'),
    ('SimSun', '宋体'),
    ('Microsoft YaHei', '微软雅黑'),
  ];

  Future<void> _sync() async {
    final app = Provider.of<AppState>(context, listen: false);
    final r = await app.sync();
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
          content: Text(r.success
              ? '同步完成（↑${r.uploaded} ↓${r.downloaded}）'
              : '同步失败：${r.error ?? '未知错误'}')),
    );
  }

  Future<void> _editDailyGoal() async {
    final app = Provider.of<AppState>(context, listen: false);
    final ctrl = TextEditingController(text: app.config.dailyGoal.toString());
    final v = await showDialog<int>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('每日字数目标'),
        content: TextField(
          controller: ctrl,
          keyboardType: TextInputType.number,
          autofocus: true,
          decoration:
              const InputDecoration(labelText: '目标字数', suffixText: '字'),
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx), child: const Text('取消')),
          FilledButton(
              onPressed: () =>
                  Navigator.pop(ctx, int.tryParse(ctrl.text.trim()) ?? 0),
              child: const Text('保存')),
        ],
      ),
    );
    ctrl.dispose();
    if (v != null && v > 0) {
      await app.setDailyGoal(v);
    }
  }

  String _lastSyncText(DateTime t) {
    if (t.year < 2000) return '从未';
    return formatDateTime(t);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final app = Provider.of<AppState>(context, listen: true);
    final cfg = app.config;

    return Scaffold(
      appBar: AppBar(title: const Text('设置')),
      body: ListView(
        children: [
          _section('服务器'),
          Card(
            margin: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
            child: Column(
              children: [
                ListTile(
                  leading: const Icon(Icons.cloud_outlined),
                  title: const Text('服务器地址'),
                  subtitle: Text(
                    cfg.isConfigured ? cfg.serverUrl : '未配置',
                    style: TextStyle(
                        color:
                            cfg.isConfigured ? null : theme.colorScheme.error),
                  ),
                ),
                ListTile(
                  leading: const Icon(Icons.dns_outlined),
                  title: const Text('访问令牌'),
                  subtitle: Text(cfg.authToken.isEmpty
                      ? '未设置'
                      : '已设置（${cfg.authToken.length} 位）'),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
                  child: SizedBox(
                    width: double.infinity,
                    child: OutlinedButton.icon(
                      icon: const Icon(Icons.settings_applications),
                      label: const Text('重新配置'),
                      onPressed: () => Navigator.pushNamed(context, '/setup'),
                    ),
                  ),
                ),
              ],
            ),
          ),

          _section('同步'),
          Card(
            margin: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
            child: Column(
              children: [
                ListTile(
                  leading: app.isSyncing
                      ? const SizedBox(
                          width: 24,
                          height: 24,
                          child: CircularProgressIndicator(strokeWidth: 2.5))
                      : Icon(_syncIcon(app.syncState),
                          color: _syncColor(app.syncState, theme)),
                  title: const Text('同步状态'),
                  subtitle: Text(_syncText(app) +
                      (cfg.isConfigured
                          ? '　·　上次同步：${_lastSyncText(cfg.lastSync)}'
                          : '')),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
                  child: SizedBox(
                    width: double.infinity,
                    child: FilledButton.icon(
                      icon: const Icon(Icons.sync),
                      label: const Text('立即同步'),
                      onPressed:
                          app.isSyncing || !cfg.isConfigured ? null : _sync,
                    ),
                  ),
                ),
                if (!cfg.isConfigured)
                  const Padding(
                    padding: EdgeInsets.fromLTRB(16, 0, 16, 12),
                    child: Text(
                        '未配置服务器，无法同步。请先配置服务器地址和令牌。',
                        style: TextStyle(fontSize: 12)),
                  ),
              ],
            ),
          ),

          _section('外观'),
          Card(
            margin: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
            child: Column(
              children: [
                RadioListTile<String>(
                  value: 'system',
                  groupValue: cfg.themeMode,
                  title: const Text('跟随系统'),
                  onChanged: (v) => app.setThemeMode(v!),
                ),
                RadioListTile<String>(
                  value: 'light',
                  groupValue: cfg.themeMode,
                  title: const Text('浅色'),
                  onChanged: (v) => app.setThemeMode(v!),
                ),
                RadioListTile<String>(
                  value: 'dark',
                  groupValue: cfg.themeMode,
                  title: const Text('深色'),
                  onChanged: (v) => app.setThemeMode(v!),
                ),
              ],
            ),
          ),

          _section('字体'),
          Card(
            margin: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
            child: Column(
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 16, 16, 0),
                  child: Row(
                    children: [
                      const Text('字体'),
                      const Spacer(),
                      DropdownButton<String>(
                        value: _fontFamilies.any((f) => f.$1 == cfg.fontFamily)
                            ? cfg.fontFamily
                            : '',
                        items: _fontFamilies
                            .map((f) =>
                                DropdownMenuItem(value: f.$1, child: Text(f.$2)))
                            .toList(),
                        onChanged: (v) =>
                            app.setFont(v ?? '', cfg.fontSize, cfg.lineHeight),
                      ),
                    ],
                  ),
                ),
                ListTile(
                  title: Text('字号（${cfg.fontSize.toStringAsFixed(0)}）'),
                  subtitle: Slider(
                    min: 12,
                    max: 24,
                    divisions: 12,
                    value: cfg.fontSize,
                    label: cfg.fontSize.toStringAsFixed(0),
                    onChanged: (v) =>
                        app.setFont(cfg.fontFamily, v, cfg.lineHeight),
                  ),
                ),
                ListTile(
                  title: Text('行高（${cfg.lineHeight.toStringAsFixed(1)}）'),
                  subtitle: Slider(
                    min: 1.2,
                    max: 2.5,
                    divisions: 13,
                    value: cfg.lineHeight,
                    label: cfg.lineHeight.toStringAsFixed(1),
                    onChanged: (v) =>
                        app.setFont(cfg.fontFamily, cfg.fontSize, v),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
                  child: Text(
                    '预览：近年来网络文学蓬勃发展，越来越多读者选择在移动端阅读。',
                    style: TextStyle(
                        fontSize: cfg.fontSize,
                        height: cfg.lineHeight,
                        fontFamily:
                            cfg.fontFamily.isEmpty ? null : cfg.fontFamily),
                  ),
                ),
              ],
            ),
          ),

          _section('写作'),
          Card(
            margin: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
            child: Column(
              children: [
                ListTile(
                  leading: const Icon(Icons.flag_outlined),
                  title: const Text('每日字数目标'),
                  subtitle: Text('${cfg.dailyGoal} 字'),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: _editDailyGoal,
                ),
                const Divider(height: 1),
                ListTile(
                  leading: const Icon(Icons.save_outlined),
                  title: const Text('自动保存间隔'),
                  trailing: DropdownButton<int>(
                    value: const [3, 5, 10, 30].contains(cfg.autoSaveSec)
                        ? cfg.autoSaveSec
                        : 5,
                    items: const [
                      DropdownMenuItem(value: 3, child: Text('3 秒')),
                      DropdownMenuItem(value: 5, child: Text('5 秒')),
                      DropdownMenuItem(value: 10, child: Text('10 秒')),
                      DropdownMenuItem(value: 30, child: Text('30 秒')),
                    ],
                    onChanged: (v) => app.setAutoSaveSec(v ?? 5),
                  ),
                ),
              ],
            ),
          ),

          _section('关于'),
          Card(
            margin: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
            child: Column(
              children: [
                ListTile(
                  leading: const Icon(Icons.auto_stories),
                  title: const Text('百灵写作'),
                  subtitle: const Text('版本 1.0.0'),
                ),
                const Padding(
                  padding: EdgeInsets.fromLTRB(16, 0, 16, 16),
                  child: Text(
                    '百灵写作是一款跨平台（安卓 + 桌面）的离线优先码字软件，支持自建服务器同步。所有数据先保存到本地，再后台同步到你的服务器，断网也能安心写作。',
                    style: TextStyle(fontSize: 13),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 24),
        ],
      ),
    );
  }

  Widget _section(String title) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 16, 16, 4),
      child: Text(title,
          style: theme.textTheme.labelLarge
              ?.copyWith(color: theme.colorScheme.primary)),
    );
  }

  IconData _syncIcon(SyncState s) {
    switch (s) {
      case SyncState.success:
        return Icons.check_circle;
      case SyncState.failed:
        return Icons.cloud_off;
      default:
        return Icons.cloud_queue;
    }
  }

  Color _syncColor(SyncState s, ThemeData theme) {
    switch (s) {
      case SyncState.success:
        return Colors.green.shade600;
      case SyncState.failed:
        return theme.colorScheme.error;
      default:
        return theme.colorScheme.onSurfaceVariant;
    }
  }

  String _syncText(AppState app) {
    switch (app.syncState) {
      case SyncState.syncing:
        return '正在同步...';
      case SyncState.success:
        return '同步成功';
      case SyncState.failed:
        return '同步失败：${app.syncError ?? ''}';
      default:
        return app.config.isConfigured ? '空闲' : '未配置';
    }
  }
}
