// Draws what markdown.dart reads, in the app's own type: a reply reads
// as a page of the app, not as a web page set into it.
import 'package:elvendb/chat/markdown.dart';
import 'package:elvendb/ui/theme.dart';
import 'package:fluent_ui/fluent_ui.dart';
import 'package:flutter/gestures.dart';

class MarkdownView extends StatefulWidget {
  const MarkdownView(
    this.text, {
    super.key,
    this.open = false,
    required this.onLink,
  });

  final String text;

  /// Still being written.
  final bool open;
  final ValueChanged<String> onLink;

  @override
  State<MarkdownView> createState() => _MarkdownViewState();
}

class _MarkdownViewState extends State<MarkdownView> {
  late List<MdBlock> _blocks = Md.parse(widget.text, open: widget.open);
  final _taps = <TapGestureRecognizer>[];

  static const _mono = ['Menlo', 'Roboto Mono', 'Consolas', 'monospace'];

  // A table's columns are measured from its words, so they are
  // measured again when a font arrives after the words did.
  void _fonts() {
    if (mounted) setState(() {});
  }

  @override
  void initState() {
    super.initState();
    PaintingBinding.instance.systemFonts.addListener(_fonts);
  }

  @override
  void didUpdateWidget(MarkdownView old) {
    super.didUpdateWidget(old);
    if (old.text != widget.text || old.open != widget.open) {
      _blocks = Md.parse(widget.text, open: widget.open);
    }
  }

  void _clear() {
    for (final t in _taps) {
      t.dispose();
    }
    _taps.clear();
  }

  @override
  void dispose() {
    PaintingBinding.instance.systemFonts.removeListener(_fonts);
    _clear();
    super.dispose();
  }

  /// Chinese, Japanese and Korean have no slanted form: the phone
  /// would only skew the upright one.
  static final _cjk = RegExp(
    '[\u2E80-\u9FFF\uF900-\uFAFF\uAC00-\uD7AF\u1100-\u11FF]',
  );

  /// A word in a script that is written with spaces.
  static final _latin = RegExp(
    '[^\\s\u2E80-\u9FFF\uF900-\uFAFF\uAC00-\uD7AF\u1100-\u11FF\uFF00-\uFFEF]+',
  );

  /// A hyphen inside a number or a code ("SO-2026-1179").
  static final _hyphen = RegExp(r'(?<=[A-Za-z0-9])-(?=[A-Za-z0-9])');

  /// [whole] keeps codes and dates in one piece (a table cell must not
  /// break "SO-2026-1179" at a hyphen); [taps] is off when the text is
  /// only being measured.
  TextSpan _spans(
    List<MdSpan> spans,
    TextStyle base,
    Deck d, {
    bool whole = false,
    bool taps = true,
  }) => TextSpan(
    style: base,
    children: [
      for (final s in spans)
        TextSpan(
          // Thin spaces give inline code room inside its tint.
          text: s.code
              ? '\u200A${s.text}\u200A'
              : whole
              ? s.text.replaceAll(_hyphen, '\u2011')
              : s.text,
          recognizer: s.link == null || !taps
              ? null
              : (() {
                  final link = s.link!;
                  final tap = TapGestureRecognizer()
                    ..onTap = () => widget.onLink(link);
                  _taps.add(tap);
                  return tap;
                })(),
          style: TextStyle(
            // Stress in Chinese is a little weight, not a slant.
            fontWeight: s.bold
                ? FontWeight.w600
                : (s.italic && _cjk.hasMatch(s.text) ? FontWeight.w500 : null),
            fontStyle: s.italic && !_cjk.hasMatch(s.text)
                ? FontStyle.italic
                : null,
            decoration: s.strike ? TextDecoration.lineThrough : null,
            color: s.link != null ? d.accent : null,
            fontFamily: s.code ? _mono.first : null,
            fontFamilyFallback: s.code ? [..._mono, ...deckFallback] : null,
            fontSize: s.code ? base.fontSize! - 1.5 : null,
            backgroundColor: s.code ? d.sunk : null,
          ),
        ),
    ],
  );

  /// Whether every cell under a heading is a figure, to set it right.
  static final _figure = RegExp(r'^[\s¥$€£₹₩₦A-Za-z]{0,4}[-+]?[\d,.]+\s?%?$');

  /// The widest a cell in a table that slides sideways may be.
  static const _widest = 180.0;

  /// A column is not squeezed under this while it has more to say.
  static const _narrowest = 56.0;

  /// A table [wide] across. Each column is as wide as what it holds
  /// asks for: words wrap only between words, headings and figures
  /// never, and when that cannot be had the table slides sideways.
  Widget _table(BuildContext context, MdTable t, Deck d, double wide) {
    final n = t.head.length;
    // Cells not yet written say nothing about their column, or a
    // column of figures would jump left and back as each row came.
    // The cell being written counts once it reads as a figure.
    String at(List<List<MdSpan>> row, int c) => Md.plain(row[c]).trim();
    // A row with nothing in it yet (the reply stopped on its first
    // bar) is not drawn.
    final rows = [
      for (final r in t.rows)
        if (List.generate(n, (c) => at(r, c)).any((x) => x.isNotEmpty)) r,
    ];
    var writing = -1;
    if (widget.open && t.rows.isNotEmpty) {
      writing = List.generate(
        n,
        (c) => c,
      ).lastWhere((c) => at(t.rows.last, c).isNotEmpty, orElse: () => -1);
    }
    final right = [
      for (var c = 0; c < n; c++)
        () {
          final cells = [
            for (final r in rows)
              if (at(r, c).isNotEmpty &&
                  !(identical(r, t.rows.last) &&
                      c == writing &&
                      !_figure.hasMatch(at(r, c))))
                at(r, c),
          ];
          return cells.isNotEmpty && cells.every(_figure.hasMatch);
        }(),
    ];
    final ground = DefaultTextStyle.of(context).style;
    final cell = DeckText.body(d).copyWith(
      fontSize: 14,
      height: 1.35,
      fontFeatures: const [FontFeature.tabularFigures()],
    );
    final head = DeckText.label(d).copyWith(fontSize: 12.5);
    final scaler = MediaQuery.textScalerOf(context);

    double across(InlineSpan text) {
      final p = TextPainter(
        text: text,
        textDirection: TextDirection.ltr,
        textScaler: scaler,
      )..layout();
      final got = p.maxIntrinsicWidth.ceil() + 1.0;
      p.dispose();
      return got;
    }

    // The least a cell can be without breaking a word, and what it
    // takes on one line. The least is worked out here, word by word:
    // the phone's own figure takes a run of Chinese for one long word.
    (double, double) measure(List<MdSpan> spans, TextStyle style) {
      final whole = ground.merge(style);
      var least = 0.0;
      for (final s in spans) {
        final one = _spans([s], whole, d, whole: true, taps: false);
        final own = one.children!.first.style;
        TextSpan piece(String text) => TextSpan(
          style: whole,
          children: [TextSpan(text: text, style: own)],
        );
        for (final word in _latin.allMatches(s.code ? '' : s.text)) {
          final w = across(piece(word[0]!.replaceAll(_hyphen, '\u2011')));
          if (w > least) least = w;
        }
        // A character and the mark that may not leave it.
        final han = _cjk.firstMatch(s.text);
        if (han != null) {
          final w = across(piece('${han[0]}${han[0]}'));
          if (w > least) least = w;
        }
        // Code keeps to its line.
        if (s.code) {
          final w = across(one);
          if (w > least) least = w;
        }
      }
      return (least, across(_spans(spans, whole, d, whole: true, taps: false)));
    }

    double pad(int c) => (c == 0 ? 14 : 8) + 14;
    final least = List<double>.filled(n, 0);
    final most = List<double>.filled(n, 0);
    for (var c = 0; c < n; c++) {
      final h = measure(t.head[c], head).$2;
      var lo = h, hi = h;
      for (final r in rows) {
        final (a, b) = measure(r[c], cell);
        if ((right[c] ? b : a) > lo) lo = right[c] ? b : a;
        if (b > hi) hi = b;
      }
      if (lo < _narrowest) lo = hi < _narrowest ? hi : _narrowest;
      least[c] = lo + pad(c);
      most[c] = hi + pad(c);
    }
    double sum(List<double> l) => l.fold(0, (a, b) => a + b);
    // The frame's own lines.
    final room = wide - 2;
    final fits = sum(least) <= room;
    final List<double> widths;
    if (!fits) {
      widths = [
        for (var c = 0; c < n; c++)
          most[c] < _widest + pad(c)
              ? most[c]
              : (least[c] > _widest + pad(c) ? least[c] : _widest + pad(c)),
      ];
    } else if (sum(most) <= room) {
      // Room to spare goes to the columns of words, so figures end at
      // the table's edge.
      final spare = room - sum(most);
      final takes = [
        for (var c = 0; c < n; c++)
          right.contains(false) && right[c] ? 0.0 : most[c],
      ];
      final all = sum(takes);
      widths = [for (var c = 0; c < n; c++) most[c] + spare * takes[c] / all];
    } else {
      // Each column gets its least. What is left first makes whole
      // the columns that need little, so as few as can be are left to
      // wrap, and those share the rest by how much more each wants.
      var spare = room - sum(least);
      final wants = [for (var c = 0; c < n; c++) most[c] - least[c]];
      final order = [for (var c = 0; c < n; c++) c]
        ..sort((a, b) => wants[a].compareTo(wants[b]));
      final short = <int>[];
      for (final c in order) {
        if (short.isEmpty && wants[c] <= spare) {
          spare -= wants[c];
        } else {
          short.add(c);
        }
      }
      final all = short.fold(0.0, (a, c) => a + wants[c]);
      widths = [
        for (var c = 0; c < n; c++)
          short.contains(c) ? least[c] + spare * wants[c] / all : most[c],
      ];
    }

    Widget box(
      List<MdSpan> spans,
      int c,
      TextStyle style, {
      bool wrap = true,
    }) => Padding(
      padding: EdgeInsets.fromLTRB(c == 0 ? 14 : 8, 10, 14, 10),
      child: Text.rich(
        _spans(spans, style, d, whole: true),
        textAlign: right[c] ? TextAlign.right : TextAlign.left,
        softWrap: wrap,
      ),
    );

    final table = Table(
      columnWidths: {
        for (var c = 0; c < n; c++) c: FixedColumnWidth(widths[c]),
      },
      defaultVerticalAlignment: TableCellVerticalAlignment.middle,
      border: TableBorder(horizontalInside: BorderSide(color: d.sunk)),
      children: [
        TableRow(
          decoration: BoxDecoration(color: d.sunk),
          children: [
            for (var c = 0; c < n; c++) box(t.head[c], c, head, wrap: false),
          ],
        ),
        for (final r in rows)
          TableRow(children: [for (var c = 0; c < n; c++) box(r[c], c, cell)]),
      ],
    );
    return Container(
      decoration: BoxDecoration(
        color: d.card,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: d.faint),
      ),
      clipBehavior: Clip.antiAlias,
      child: fits
          ? table
          : SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              physics: const ClampingScrollPhysics(),
              child: SizedBox(width: sum(widths), child: table),
            ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final d = Deck.of(context);
    _clear();
    final body = DeckText.body(d).copyWith(fontSize: 15.5, height: 1.5);
    final out = <Widget>[];
    for (var i = 0; i < _blocks.length; i++) {
      final b = _blocks[i];
      final prev = i > 0 ? _blocks[i - 1] : null;
      // Lines of one list sit close; everything else takes a breath.
      final gap = prev == null
          ? 0.0
          : (b is MdItem && prev is MdItem)
          ? 6.0
          : (b is MdHeading ? 20.0 : 12.0);
      final Widget w;
      switch (b) {
        case MdHeading():
          w = Semantics(
            header: true,
            child: Text.rich(
              _spans(
                b.spans,
                DeckText.title(d).copyWith(
                  fontSize: switch (b.level) {
                    1 => 21,
                    2 => 19,
                    _ => 16.5,
                  },
                  height: 1.25,
                  letterSpacing: -.3,
                ),
                d,
              ),
            ),
          );
        case MdPara():
          w = Text.rich(_spans(b.spans, body, d));
        case MdItem():
          w = Padding(
            padding: EdgeInsets.only(left: b.level * 18.0),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                SizedBox(
                  width: b.number == null ? 18 : 26,
                  child: b.number == null
                      ? Padding(
                          padding: const EdgeInsets.only(top: 9.5, left: 3),
                          child: Align(
                            alignment: Alignment.topLeft,
                            child: Container(
                              width: 5,
                              height: 5,
                              decoration: BoxDecoration(
                                color: d.muted,
                                shape: BoxShape.circle,
                              ),
                            ),
                          ),
                        )
                      : Text(
                          '${b.number}.',
                          style: body.copyWith(
                            color: d.muted,
                            fontFeatures: const [FontFeature.tabularFigures()],
                          ),
                        ),
                ),
                Expanded(child: Text.rich(_spans(b.spans, body, d))),
              ],
            ),
          );
        case MdQuote():
          w = Container(
            padding: const EdgeInsets.fromLTRB(14, 2, 0, 2),
            decoration: BoxDecoration(
              border: Border(left: BorderSide(color: d.faint, width: 3)),
            ),
            child: Text.rich(_spans(b.spans, body.copyWith(color: d.muted), d)),
          );
        case MdCode():
          w = Container(
            decoration: BoxDecoration(
              color: d.sunk,
              borderRadius: BorderRadius.circular(14),
            ),
            clipBehavior: Clip.antiAlias,
            child: SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              physics: const ClampingScrollPhysics(),
              padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
              child: Text(
                b.text,
                style: TextStyle(
                  fontFamily: _mono.first,
                  fontFamilyFallback: [..._mono, ...deckFallback],
                  fontSize: 13,
                  height: 1.5,
                  color: d.ink,
                ),
              ),
            ),
          );
        case MdRule():
          w = Container(height: 1, color: d.faint);
        case MdTable():
          w = LayoutBuilder(
            builder: (context, size) => _table(context, b, d, size.maxWidth),
          );
      }
      out.add(
        Padding(
          padding: EdgeInsets.only(top: gap),
          child: w,
        ),
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: out,
    );
  }
}
