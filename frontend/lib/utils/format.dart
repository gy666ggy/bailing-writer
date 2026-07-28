import 'package:intl/intl.dart';
import 'package:timeago/timeago.dart' as timeago;

import 'word_count.dart';

/// 一键排版：段落规范、首行缩进、空行处理
String formatText(String raw) {
  if (raw.isEmpty) return raw;
  // 按一个或多个换行分段
  final paragraphs = raw.split(RegExp(r'\n\s*\n'));
  final formatted = <String>[];
  for (var p in paragraphs) {
    p = p.trim();
    if (p.isEmpty) continue;
    // 去掉段内多余空白
    p = p.replaceAll(RegExp(r'[ \t]+'), ' ');
    p = p.replaceAll(RegExp(r'\n+'), '');
    // 首行缩进两个全角空格（中文）
    if (!_isAscii(p)) {
      p = '　　$p'; // 两个全角空格
    }
    formatted.add(p);
  }
  return formatted.join('\n\n');
}

bool _isAscii(String s) {
  for (final c in s.runes) {
    if (c > 127) return false;
  }
  return true;
}

String formatDateTime(DateTime t) {
  return DateFormat('yyyy-MM-dd HH:mm').format(t.toLocal());
}

String formatDate(DateTime t) {
  return DateFormat('yyyy-MM-dd').format(t.toLocal());
}

String timeAgo(DateTime t) {
  timeago.setLocaleMessages('zh', timeago.ZhMessages());
  return timeago.format(t.toLocal(), locale: 'zh');
}

String formatWordCount(int n) {
  if (n < 10000) return '$n 字';
  final w = (n / 10000).toStringAsFixed(1);
  return '$w 万字';
}

String formatReadingTime(int words) {
  final m = readingMinutes(words);
  if (m < 60) return '$m 分钟';
  return '${(m / 60).toStringAsFixed(1)} 小时';
}

/// 书籍状态中文
String bookStatusLabel(String status) {
  switch (status) {
    case 'drafting':
      return '构思中';
    case 'ongoing':
      return '连载中';
    case 'completed':
      return '已完结';
    case 'archived':
      return '已归档';
    default:
      return status;
  }
}
