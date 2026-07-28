/// 敏感词检测：内置一份常用违禁词表，并支持从服务器加载自定义词表
/// 注意：本词表仅作辅助提示，不能保证过审，请以平台审核为准
class SensitiveChecker {
  static const List<String> _builtIn = [
    // 政治类（示例，部署时按需补充）
    '反动', '颠覆', '暴动', '叛乱',
    // 色情类
    '性交', '做爱', '阴道', '阴茎', '自慰', '色情', '黄片',
    // 暴力类
    '自杀方法', '炸弹制作', '杀人技巧',
    // 赌博
    '赌博网站', '六合彩', '在线赌场',
    // 毒品
    '毒品贩卖', '冰毒制作', '海洛因',
    // 其它
    '法轮功', '六四', '天安门事件',
  ];

  final Set<String> _words = _builtIn.toSet();
  List<String> _custom = [];

  void loadCustom(List<String> words) {
    _custom = words;
    _words.addAll(words);
  }

  List<String> get allWords => _words.toList();

  /// 检测文本中的敏感词，返回 (词, 出现位置)
  List<SensitiveHit> check(String text) {
    final hits = <SensitiveHit>[];
    if (text.isEmpty) return hits;
    final lower = text.toLowerCase();
    for (final w in _words) {
      if (w.isEmpty) continue;
      int start = 0;
      while (true) {
        final idx = lower.indexOf(w.toLowerCase(), start);
        if (idx < 0) break;
        hits.add(SensitiveHit(word: w, position: idx));
        start = idx + w.length;
      }
    }
    hits.sort((a, b) => a.position.compareTo(b.position));
    return hits;
  }

  /// 替换敏感词为 *
  String censor(String text) {
    var result = text;
    for (final w in _words) {
      if (w.isEmpty) continue;
      result = result.replaceAll(w, '*' * w.length);
    }
    return result;
  }
}

class SensitiveHit {
  final String word;
  final int position;
  SensitiveHit({required this.word, required this.position});
}
