import 'dart:math';

/// 字数统计：中文按字计，英文/数字按单词计
/// 与后端 CountWords 逻辑一致
int countWords(String s) {
  if (s.isEmpty) return 0;
  int count = 0;
  bool inWord = false;
  for (final ch in s.runes) {
    if (_isHan(ch)) {
      count++;
      inWord = false;
      continue;
    }
    if (_isAlnum(ch)) {
      if (!inWord) {
        count++;
        inWord = true;
      }
    } else {
      inWord = false;
    }
  }
  return count;
}

/// 字符数（不含空白）
int countChars(String s) {
  int c = 0;
  for (final ch in s.runes) {
    if (!_isWhitespace(ch)) c++;
  }
  return c;
}

int countLines(String s) => s.isEmpty ? 0 : '\n'.allMatches(s).length + 1;

/// 段落数
int countParagraphs(String s) {
  return s
      .split('\n')
      .where((l) => l.trim().isNotEmpty)
      .length;
}

/// 阅读时长（分钟，按 400 字/分钟）
int readingMinutes(int words) => max(1, (words / 400).ceil());

bool _isHan(int c) =>
    (c >= 0x4E00 && c <= 0x9FFF) ||
    (c >= 0x3400 && c <= 0x4DBF) ||
    (c >= 0xF900 && c <= 0xFAFF);

bool _isAlnum(int c) =>
    (c >= 0x30 && c <= 0x39) || // 0-9
    (c >= 0x41 && c <= 0x5A) || // A-Z
    (c >= 0x61 && c <= 0x7A) || // a-z
    (c >= 0xC0 && c <= 0x024F); // 拉丁扩展

bool _isWhitespace(int c) =>
    c == 0x20 || c == 0x09 || c == 0x0A || c == 0x0D || c == 0x0B || c == 0x0C;
