// Reads the markdown ElvenAI writes into blocks and runs of styled text:
// headings, paragraphs, lists, quotes, code, rules and tables; bold,
// italic, struck, inline code and links. Only reading here; drawing is
// in markdown_view.dart.

/// A run of text in one style.
class MdSpan {
  const MdSpan(
    this.text, {
    this.bold = false,
    this.italic = false,
    this.strike = false,
    this.code = false,
    this.link,
  });

  final String text;
  final bool bold;
  final bool italic;
  final bool strike;
  final bool code;

  /// Where it leads when it is a link.
  final String? link;

  @override
  String toString() =>
      '${bold ? 'b' : ''}${italic ? 'i' : ''}${strike ? 's' : ''}'
      '${code ? 'c' : ''}${link != null ? '<$link>' : ''}"$text"';
}

sealed class MdBlock {
  const MdBlock();
}

class MdHeading extends MdBlock {
  const MdHeading(this.level, this.spans);
  final int level;
  final List<MdSpan> spans;
}

class MdPara extends MdBlock {
  const MdPara(this.spans);
  final List<MdSpan> spans;
}

/// One line of a list. [level] is how far in it sits, from 0.
class MdItem extends MdBlock {
  const MdItem(this.spans, {required this.level, this.number});
  final List<MdSpan> spans;
  final int level;

  /// Its number in a numbered list; null for a bullet.
  final int? number;
}

class MdQuote extends MdBlock {
  const MdQuote(this.spans);
  final List<MdSpan> spans;
}

class MdCode extends MdBlock {
  const MdCode(this.text, this.lang);
  final String text;
  final String lang;
}

class MdRule extends MdBlock {
  const MdRule();
}

class MdTable extends MdBlock {
  const MdTable(this.head, this.rows);
  final List<List<MdSpan>> head;
  final List<List<List<MdSpan>>> rows;
}

class Md {
  Md._();

  static final _heading = RegExp(r'^ {0,3}(#{1,6})\s+(.*?)\s*#*\s*$');
  static final _fence = RegExp(r'^ {0,3}(```|~~~)\s*([\w+#.-]*)\s*$');
  static final _bullet = RegExp(r'^(\s*)[-*+•]\s+(.*)$');
  static final _numbered = RegExp(r'^(\s*)(\d{1,4})[.)]\s+(.*)$');
  static final _rule = RegExp(r'^ {0,3}([-*_])( *\1){2,}\s*$');
  static final _quote = RegExp(r'^ {0,3}>\s?(.*)$');
  static final _divider = RegExp(
    r'^\s*\|?\s*:?-{1,}:?\s*(\|\s*:?-{1,}:?\s*)*\|?\s*$',
  );

  /// Reads [source] into blocks. With [open] the text is still being
  /// written: a mark that has not been closed yet styles what follows
  /// it, so the page does not flicker with stray asterisks.
  static List<MdBlock> parse(String source, {bool open = false}) {
    final lines = source.replaceAll('\r\n', '\n').split('\n');
    // The top of a table that has not got its rule yet would show as
    // bare bars: it waits until the table can be drawn.
    if (open) {
      while (lines.isNotEmpty && lines.last.trim().isEmpty) {
        lines.removeLast();
      }
      var top = lines.length;
      while (top > 0 && lines[top - 1].trimLeft().startsWith('|')) {
        top--;
      }
      final ruled =
          lines.length - top >= 2 && _divider.hasMatch(lines[top + 1]);
      if (!ruled) lines.removeRange(top, lines.length);
    }
    final out = <MdBlock>[];
    final para = <String>[];

    List<MdSpan> spans(String text) => inline(text, open: open);

    void flush() {
      if (para.isEmpty) return;
      out.add(MdPara(spans(para.join('\n'))));
      para.clear();
    }

    var i = 0;
    while (i < lines.length) {
      final line = lines[i];
      final fence = _fence.firstMatch(line);
      if (fence != null) {
        flush();
        final body = <String>[];
        i++;
        while (i < lines.length && !lines[i].trim().startsWith(fence[1]!)) {
          body.add(lines[i]);
          i++;
        }
        // Past the closing fence; one never closed runs to the end.
        i++;
        out.add(MdCode(body.join('\n'), fence[2] ?? ''));
        continue;
      }
      if (line.trim().isEmpty) {
        flush();
        i++;
        continue;
      }
      final heading = _heading.firstMatch(line);
      if (heading != null) {
        flush();
        out.add(MdHeading(heading[1]!.length, spans(heading[2]!)));
        i++;
        continue;
      }
      if (_rule.hasMatch(line)) {
        flush();
        out.add(const MdRule());
        i++;
        continue;
      }
      // A table: a row of cells with a row of dashes under it.
      if (line.contains('|') &&
          i + 1 < lines.length &&
          lines[i + 1].contains('-') &&
          _divider.hasMatch(lines[i + 1])) {
        flush();
        final head = _cells(line);
        final rows = <List<List<MdSpan>>>[];
        i += 2;
        while (i < lines.length &&
            lines[i].contains('|') &&
            lines[i].trim().isNotEmpty) {
          final cells = _cells(lines[i]);
          rows.add([
            for (var c = 0; c < head.length; c++)
              spans(c < cells.length ? cells[c] : ''),
          ]);
          i++;
        }
        out.add(MdTable([for (final h in head) spans(h)], rows));
        continue;
      }
      final quote = _quote.firstMatch(line);
      if (quote != null) {
        flush();
        final body = <String>[];
        while (i < lines.length) {
          final more = _quote.firstMatch(lines[i]);
          if (more == null) break;
          body.add(more[1]!);
          i++;
        }
        out.add(MdQuote(spans(body.join('\n').trim())));
        continue;
      }
      final bullet = _bullet.firstMatch(line);
      final numbered = bullet == null ? _numbered.firstMatch(line) : null;
      if (bullet != null || numbered != null) {
        flush();
        final indent = (bullet?[1] ?? numbered![1]!).replaceAll('\t', '  ');
        var text = bullet?[2] ?? numbered![3]!;
        i++;
        // Lines set in under an item belong to it.
        while (i < lines.length &&
            lines[i].trim().isNotEmpty &&
            lines[i].startsWith(' ') &&
            !_bullet.hasMatch(lines[i]) &&
            !_numbered.hasMatch(lines[i])) {
          text = '$text\n${lines[i].trim()}';
          i++;
        }
        out.add(
          MdItem(
            spans(text),
            level: (indent.length ~/ 2).clamp(0, 3),
            number: numbered == null ? null : int.parse(numbered[2]!),
          ),
        );
        continue;
      }
      para.add(line.trim());
      i++;
    }
    flush();
    return out;
  }

  static List<String> _cells(String line) {
    var t = line.trim();
    if (t.startsWith('|')) t = t.substring(1);
    if (t.endsWith('|') && !t.endsWith(r'\|')) t = t.substring(0, t.length - 1);
    return [
      for (final c in t.split(RegExp(r'(?<!\\)\|')))
        c.trim().replaceAll(r'\|', '|'),
    ];
  }

  static final _link = RegExp(r'^\[([^\]]+)\]\(([^)\s]+)(?:\s+"[^"]*")?\)');
  static final _bare = RegExp(r'^https?://[^\s<>()\u4e00-\u9fff]+');

  /// Whether [target] is a web address. A reply is written by the
  /// model, so a link in it may open a web page and nothing else: not
  /// the dialler, a message, or another app.
  static bool web(String target) {
    final uri = Uri.tryParse(target.trim());
    return uri != null &&
        (uri.scheme == 'http' || uri.scheme == 'https') &&
        uri.host.isNotEmpty;
  }

  static bool _word(String s, int i) =>
      i >= 0 && i < s.length && RegExp(r'[A-Za-z0-9]').hasMatch(s[i]);

  /// Reads one stretch of text into styled runs.
  static List<MdSpan> inline(
    String text, {
    bool open = false,
    bool bold = false,
    bool italic = false,
    bool strike = false,
    String? link,
  }) {
    final out = <MdSpan>[];
    final plain = StringBuffer();

    void flush() {
      if (plain.isEmpty) return;
      out.add(
        MdSpan(
          plain.toString(),
          bold: bold,
          italic: italic,
          strike: strike,
          link: link,
        ),
      );
      plain.clear();
    }

    // The text inside a pair of [mark]s starting at [at], or to the end
    // when the pair is still open. Null when there is no such pair.
    (String, int)? inside(String mark, int at) {
      final from = at + mark.length;
      if (from >= text.length || text[from] == ' ' || text[from] == '\n') {
        return null;
      }
      var end = text.indexOf(mark, from);
      // A single star must not close on half of a double one.
      while (mark == '*' &&
          end >= 0 &&
          end + 1 < text.length &&
          text[end + 1] == '*') {
        final after = text.indexOf('**', end + 2);
        if (after < 0) {
          end = -1;
        } else {
          end = text.indexOf(mark, after + 2);
        }
      }
      // Three stars close bold and italic together: the bold ends on
      // the last two.
      while (mark.length == 2 &&
          end >= 0 &&
          end + 2 < text.length &&
          text[end + 2] == mark[0]) {
        end++;
      }
      if (end > from) return (text.substring(from, end), end + mark.length);
      if (end < 0 && open) return (text.substring(from), text.length);
      return null;
    }

    var i = 0;
    while (i < text.length) {
      final c = text[i];
      if (c == r'\' &&
          i + 1 < text.length &&
          r'\`*_{}[]()#+-.!|~>'.contains(text[i + 1])) {
        plain.write(text[i + 1]);
        i += 2;
        continue;
      }
      if (c == '`') {
        final end = text.indexOf('`', i + 1);
        if (end > i + 1 || (end < 0 && open && i + 1 < text.length)) {
          flush();
          final stop = end < 0 ? text.length : end;
          out.add(MdSpan(text.substring(i + 1, stop), code: true, link: link));
          i = end < 0 ? text.length : end + 1;
          continue;
        }
      }
      if (c == '[' && link == null) {
        final m = _link.firstMatch(text.substring(i));
        if (m != null) {
          flush();
          out.addAll(
            inline(
              m[1]!,
              bold: bold,
              italic: italic,
              strike: strike,
              // Anything but a web address stays as its words alone.
              link: web(m[2]!) ? m[2] : null,
            ),
          );
          i += m[0]!.length;
          continue;
        }
      }
      if (c == 'h' && link == null && !_word(text, i - 1)) {
        final m = _bare.firstMatch(text.substring(i));
        if (m != null) {
          // A full stop or comma after an address is the sentence's.
          final url = m[0]!.replaceFirst(RegExp(r'[.,;:!?]+$'), '');
          flush();
          out.add(
            MdSpan(url, bold: bold, italic: italic, strike: strike, link: url),
          );
          i += url.length;
          continue;
        }
      }
      (String, int)? got;
      if (text.startsWith('**', i) || text.startsWith('__', i)) {
        got = inside(text.substring(i, i + 2), i);
        if (got != null) {
          flush();
          out.addAll(
            inline(
              got.$1,
              open: open,
              bold: true,
              italic: italic,
              strike: strike,
              link: link,
            ),
          );
          i = got.$2;
          continue;
        }
      }
      if (text.startsWith('~~', i)) {
        got = inside('~~', i);
        if (got != null) {
          flush();
          out.addAll(
            inline(
              got.$1,
              open: open,
              bold: bold,
              italic: italic,
              strike: true,
              link: link,
            ),
          );
          i = got.$2;
          continue;
        }
      }
      // An underscore inside a word is part of the word (file_name).
      if ((c == '*' && !text.startsWith('**', i)) ||
          (c == '_' && !text.startsWith('__', i) && !_word(text, i - 1))) {
        got = inside(c, i);
        if (got != null && (c == '*' || !_word(text, got.$2))) {
          flush();
          out.addAll(
            inline(
              got.$1,
              open: open,
              bold: bold,
              italic: true,
              strike: strike,
              link: link,
            ),
          );
          i = got.$2;
          continue;
        }
      }
      plain.write(c);
      i++;
    }
    flush();
    return out;
  }

  /// The words alone, for copying a table cell or reading a heading out.
  static String plain(List<MdSpan> spans) => spans.map((s) => s.text).join();
}
