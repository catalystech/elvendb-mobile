// How a person's name is put together from its two halves, and taken
// apart again. Names written in Chinese, Japanese or Korean characters
// put the family name first and take no space (王芳, 山田太郎, 김민준);
// names in other scripts are given name, space, family name.

class PersonName {
  PersonName._();

  static bool _han(int c) =>
      (c >= 0x4E00 && c <= 0x9FFF) ||
      (c >= 0x3400 && c <= 0x4DBF) ||
      (c >= 0xF900 && c <= 0xFAFF) ||
      (c >= 0x20000 && c <= 0x2FA1F) ||
      c == 0x3005; // 々
  static bool _kana(int c) => c >= 0x3040 && c <= 0x30FF;
  static bool _hangul(int c) =>
      (c >= 0xAC00 && c <= 0xD7AF) || (c >= 0x1100 && c <= 0x11FF);

  /// Whether [text] is written in Chinese, Japanese or Korean
  /// characters (every letter of it; a name with Latin letters is not).
  static bool cjk(String text) {
    final runes = text.runes.where(
      (c) => c != 0x20 && c != 0x3000 && c != 0xB7,
    );
    return runes.isNotEmpty &&
        runes.every((c) => _han(c) || _kana(c) || _hangul(c));
  }

  /// The full name from a given ([first]) and a family ([last]) name.
  static String join(String first, String last) {
    final a = first.trim(), b = last.trim();
    if (a.isEmpty || b.isEmpty) return a.isEmpty ? b : a;
    return cjk(a + b) ? '$b$a' : '$a $b';
  }

  static const _double = {
    // Chinese family names of two characters.
    '欧阳', '歐陽', '司马', '司馬', '上官', '诸葛', '諸葛', '东方', '東方', '皇甫',
    '尉迟', '尉遲', '公孙', '公孫', '慕容', '令狐', '夏侯', '司徒', '端木', '轩辕',
    '軒轅', '长孙', '長孫', '宇文', '独孤', '獨孤', '南宫', '南宮', '西门', '西門',
    // Korean ones.
    '남궁', '황보', '제갈', '선우', '독고', '사공', '서문',
  };

  /// The given and the family name of a full name, as `(given, family)`.
  /// With a space, the last word is the family name, or the first when
  /// the name is in CJK characters. Without one, a CJK name gives up its
  /// first character (or a known two-character family name); a Japanese
  /// name cannot be told apart that way and is left whole.
  static (String, String) halves(String full) {
    final name = full.trim();
    final words = name.split(RegExp(r'[\s\u3000]+'));
    if (cjk(name)) {
      if (words.length > 1) return (words.sublist(1).join(), words.first);
      final chars = name.runes.toList();
      if (chars.length < 2 || chars.any(_kana)) return (name, '');
      final n =
          chars.length > 2 &&
              _double.contains(String.fromCharCodes(chars.take(2)))
          ? 2
          : 1;
      return (
        String.fromCharCodes(chars.skip(n)),
        String.fromCharCodes(chars.take(n)),
      );
    }
    if (words.length < 2) return (name, '');
    return (words.sublist(0, words.length - 1).join(' '), words.last);
  }

  /// What stands for the name on a small disc: for "Grace Nakato", GN;
  /// for one word, its first two letters; for a name in CJK characters,
  /// its last two (the given name, as is usual), or all of a short one.
  static String initials(String name) {
    final words = name
        .trim()
        .split(RegExp(r'[\s\u3000]+'))
        .where((w) => w.isNotEmpty)
        .toList();
    if (words.isEmpty) return '?';
    if (cjk(name)) {
      final chars = words.join().runes.toList();
      return String.fromCharCodes(
        chars.length <= 2 ? chars : chars.skip(chars.length - 2),
      );
    }
    String head(String w, int n) =>
        String.fromCharCodes(w.runes.take(n)).toUpperCase();
    return words.length == 1
        ? head(words.first, 2)
        : head(words.first, 1) + head(words.last, 1);
  }
}
