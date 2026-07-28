import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import 'package:bailing_writer/db/local_db.dart';
import 'package:bailing_writer/models/models.dart';
import 'package:bailing_writer/store/app_state.dart';
import 'package:bailing_writer/utils/format.dart';

class _DailyStat {
  final String date;
  final int words;
  _DailyStat(this.date, this.words);
}

/// 写作统计页：总览、今日进度、近30天柱状图、写作日历热力图、书籍字数排行
class StatsPage extends StatefulWidget {
  const StatsPage({super.key});

  @override
  State<StatsPage> createState() => _StatsPageState();
}

class _StatsPageState extends State<StatsPage> {
  bool _loading = true;
  int _totalWords = 0;
  int _totalBooks = 0;
  int _totalChapters = 0;
  int _todayWords = 0;
  List<_DailyStat> _daily = [];

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final app = context.read<AppState>();
    final books = app.books;
    var totalWords = 0;
    var totalChapters = 0;
    for (final b in books) {
      totalWords += b.wordCount;
      final chs = await LocalDb.listChapters(b.id);
      totalChapters += chs.length;
    }
    final today = await LocalDb.todayWords();
    final raw = await LocalDb.dailyWords(30);
    final byDate = <String, int>{
      for (final m in raw)
        m['date'] as String: (m['words'] as num?)?.toInt() ?? 0
    };
    // 补全最近 30 天（含今天），缺失日补 0
    final now = DateTime.now();
    final daily = <_DailyStat>[];
    for (var i = 29; i >= 0; i--) {
      final d = now.subtract(Duration(days: i));
      final key = d.toIso8601String().substring(0, 10);
      daily.add(_DailyStat(key, byDate[key] ?? 0));
    }
    if (!mounted) return;
    setState(() {
      _totalWords = totalWords;
      _totalBooks = books.length;
      _totalChapters = totalChapters;
      _todayWords = today;
      _daily = daily;
      _loading = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final app = Provider.of<AppState>(context, listen: true);
    final cfg = app.config;
    final goal = cfg.dailyGoal > 0 ? cfg.dailyGoal : 1;
    final todayProgress =
        (_todayWords / goal).clamp(0.0, 1.0).toDouble();

    return Scaffold(
      appBar: AppBar(title: const Text('写作统计')),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : RefreshIndicator(
              onRefresh: _load,
              child: ListView(
                padding: const EdgeInsets.all(12),
                children: [
                  _summaryRow(theme),
                  const SizedBox(height: 16),
                  _todayCard(theme, cfg.dailyGoal, todayProgress),
                  const SizedBox(height: 16),
                  _barChart(theme),
                  const SizedBox(height: 16),
                  _heatmap(theme),
                  const SizedBox(height: 16),
                  _bookRanking(theme, app.books),
                  const SizedBox(height: 24),
                ],
              ),
            ),
    );
  }

  Widget _summaryRow(ThemeData theme) {
    return Row(
      children: [
        Expanded(
            child: _statCard(theme, Icons.text_snippet_outlined,
                formatWordCount(_totalWords), '总字数')),
        const SizedBox(width: 12),
        Expanded(
            child: _statCard(
                theme, Icons.menu_book_outlined, '$_totalBooks', '书籍数')),
        const SizedBox(width: 12),
        Expanded(
            child: _statCard(
                theme, Icons.list_alt, '$_totalChapters', '章节数')),
      ],
    );
  }

  Widget _statCard(
      ThemeData theme, IconData icon, String value, String label) {
    return Card(
      margin: EdgeInsets.zero,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 16, horizontal: 8),
        child: Column(
          children: [
            Icon(icon, color: theme.colorScheme.primary),
            const SizedBox(height: 8),
            FittedBox(
                child: Text(value,
                    style: theme.textTheme.titleLarge
                        ?.copyWith(fontWeight: FontWeight.bold))),
            const SizedBox(height: 4),
            Text(label,
                style: theme.textTheme.bodySmall
                    ?.copyWith(color: theme.colorScheme.onSurfaceVariant)),
          ],
        ),
      ),
    );
  }

  Widget _todayCard(ThemeData theme, int goal, double progress) {
    final reached = goal > 0 && _todayWords >= goal;
    final remain = goal > _todayWords ? goal - _todayWords : 0;
    return Card(
      margin: EdgeInsets.zero,
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(Icons.today, color: theme.colorScheme.primary),
                const SizedBox(width: 8),
                Text('今日字数', style: theme.textTheme.titleMedium),
                const Spacer(),
                Text('$_todayWords / $goal 字',
                    style: theme.textTheme.bodyMedium
                        ?.copyWith(color: theme.colorScheme.onSurfaceVariant)),
              ],
            ),
            const SizedBox(height: 12),
            ClipRRect(
              borderRadius: BorderRadius.circular(6),
              child: LinearProgressIndicator(
                value: progress,
                minHeight: 12,
                backgroundColor: theme.colorScheme.surfaceVariant,
                valueColor: AlwaysStoppedAnimation<Color>(
                    reached ? Colors.green.shade600 : theme.colorScheme.primary),
              ),
            ),
            const SizedBox(height: 8),
            Text(
                reached ? '已达成今日目标，继续加油！' : '距离目标还差 $remain 字',
                style: theme.textTheme.bodySmall
                    ?.copyWith(color: theme.colorScheme.onSurfaceVariant)),
          ],
        ),
      ),
    );
  }

  Widget _barChart(ThemeData theme) {
    final list = _daily;
    final maxWords = list.fold<int>(0, (m, e) => e.words > m ? e.words : m);
    final maxForScale = maxWords < 1000 ? 1000 : maxWords;
    return Card(
      margin: EdgeInsets.zero,
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(Icons.bar_chart, color: theme.colorScheme.primary),
                const SizedBox(width: 8),
                Text('最近 30 天', style: theme.textTheme.titleMedium),
              ],
            ),
            const SizedBox(height: 16),
            SizedBox(
              height: 130,
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  for (var i = 0; i < list.length; i++)
                    Expanded(
                      child: Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 1),
                        child: LayoutBuilder(
                          builder: (context, c) {
                            final h = maxForScale == 0
                                ? 0.0
                                : (list[i].words / maxForScale) * c.maxHeight;
                            return Column(
                              mainAxisAlignment: MainAxisAlignment.end,
                              children: [
                                Tooltip(
                                  message:
                                      '${list[i].date}：${list[i].words} 字',
                                  child: Container(
                                    height:
                                        h < 2 && list[i].words > 0 ? 2 : h,
                                    decoration: BoxDecoration(
                                      color: list[i].words > 0
                                          ? theme.colorScheme.primary
                                          : theme.colorScheme.surfaceVariant,
                                      borderRadius: const BorderRadius.vertical(
                                          top: Radius.circular(2)),
                                    ),
                                  ),
                                ),
                              ],
                            );
                          },
                        ),
                      ),
                    ),
                ],
              ),
            ),
            const SizedBox(height: 8),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(list.first.date.substring(5),
                    style: theme.textTheme.labelSmall),
                Text(list.last.date.substring(5),
                    style: theme.textTheme.labelSmall),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _heatmap(ThemeData theme) {
    final list = _daily;
    final maxWords = list.fold<int>(0, (m, e) => e.words > m ? e.words : m);
    return Card(
      margin: EdgeInsets.zero,
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(Icons.calendar_view_month, color: theme.colorScheme.primary),
                const SizedBox(width: 8),
                Text('写作日历', style: theme.textTheme.titleMedium),
              ],
            ),
            const SizedBox(height: 12),
            Wrap(
              spacing: 4,
              runSpacing: 4,
              children: [
                for (final d in list)
                  Tooltip(
                    message: '${d.date}：${d.words} 字',
                    child: Container(
                      width: 22,
                      height: 22,
                      decoration: BoxDecoration(
                        color: _heatColor(d.words, maxWords, theme),
                        borderRadius: BorderRadius.circular(3),
                      ),
                    ),
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Color _heatColor(int words, int max, ThemeData theme) {
    if (words <= 0) return theme.colorScheme.surfaceVariant;
    final ratio = max == 0 ? 0.0 : (words / max).clamp(0.0, 1.0);
    final base = theme.colorScheme.primary;
    return Color.lerp(base.withOpacity(0.25), base, ratio)!;
  }

  Widget _bookRanking(ThemeData theme, List<Book> books) {
    final sorted = List<Book>.from(books)
      ..sort((a, b) => b.wordCount.compareTo(a.wordCount));
    final maxW = sorted.isEmpty ? 1 : sorted.first.wordCount;
    return Card(
      margin: EdgeInsets.zero,
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(Icons.leaderboard, color: theme.colorScheme.primary),
                const SizedBox(width: 8),
                Text('书籍字数排行', style: theme.textTheme.titleMedium),
              ],
            ),
            const SizedBox(height: 12),
            if (sorted.isEmpty)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 16),
                child: Center(
                    child:
                        Text('还没有书籍', style: theme.textTheme.bodySmall)),
              )
            else
              for (var i = 0; i < sorted.length; i++)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 5),
                  child: Row(
                    children: [
                      SizedBox(
                          width: 24,
                          child: Text('${i + 1}',
                              style: theme.textTheme.labelLarge?.copyWith(
                                  color: theme.colorScheme.primary,
                                  fontWeight: FontWeight.bold))),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Expanded(
                                    child: Text(sorted[i].title,
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: theme.textTheme.bodyMedium)),
                                const SizedBox(width: 8),
                                Text(formatWordCount(sorted[i].wordCount),
                                    style: theme.textTheme.bodySmall?.copyWith(
                                        color:
                                            theme.colorScheme.onSurfaceVariant)),
                              ],
                            ),
                            const SizedBox(height: 4),
                            ClipRRect(
                              borderRadius: BorderRadius.circular(3),
                              child: LinearProgressIndicator(
                                value: maxW == 0
                                    ? 0.0
                                    : (sorted[i].wordCount / maxW)
                                        .clamp(0.0, 1.0)
                                        .toDouble(),
                                minHeight: 6,
                                backgroundColor:
                                    theme.colorScheme.surfaceVariant,
                                valueColor: AlwaysStoppedAnimation<Color>(
                                    theme.colorScheme.primary),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
          ],
        ),
      ),
    );
  }
}