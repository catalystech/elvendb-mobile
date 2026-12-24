// The markdown ElvenAI writes, read into blocks and styled runs: the
// subset the phone draws, and how text still being written is treated.
import 'package:elvendb/chat/markdown.dart';
import 'package:flutter_test/flutter_test.dart';

String runs(List<MdSpan> spans) => spans.join(' ');

void main() {
  test('bold, italic, struck, code and links', () {
    expect(runs(Md.inline('plain')), '"plain"');
    expect(runs(Md.inline('a **b** c')), '"a " b"b" " c"');
    expect(runs(Md.inline('a __b__')), '"a " b"b"');
    expect(runs(Md.inline('*i* and _j_')), 'i"i" " and " i"j"');
    expect(runs(Md.inline('***both***')), 'bi"both"');
    expect(runs(Md.inline('**a *b* c**')), 'b"a " bi"b" b" c"');
    expect(runs(Md.inline('~~gone~~')), 's"gone"');
    expect(runs(Md.inline('use `a*b` now')), '"use " c"a*b" " now"');
    expect(
      runs(Md.inline('see [the **site**](https://x.cn/a?b=1) ok')),
      '"see " <https://x.cn/a?b=1>"the " b<https://x.cn/a?b=1>"site" " ok"',
    );
    expect(
      runs(Md.inline('at https://elvendb.com/docs. Then')),
      '"at " <https://elvendb.com/docs>"https://elvendb.com/docs" ". Then"',
    );
  });

  test('only a web address makes a link', () {
    for (final to in [
      'tel:+8613800000000',
      'sms:10086',
      'mailto:a@b.cn',
      'elvendb://open',
      '/orders/1',
      '#top',
      'javascript:void',
      'https:',
    ]) {
      expect(
        runs(Md.inline('call [the **shop**]($to) now')),
        '"call " "the " b"shop" " now"',
        reason: to,
      );
      expect(Md.web(to), false, reason: to);
    }
    expect(Md.web('https://elvendb.com/a'), true);
    expect(Md.web('http://x.cn'), true);
  });

  test('marks that are not marks', () {
    expect(runs(Md.inline('2 * 3 * 4')), '"2 * 3 * 4"');
    expect(runs(Md.inline('file_name_here')), '"file_name_here"');
    expect(runs(Md.inline(r'\*not\*')), '"*not*"');
    expect(runs(Md.inline('a ** b')), '"a ** b"');
    // Never closed: left as written once the reply is over...
    expect(runs(Md.inline('**half')), '"**half"');
    expect(runs(Md.inline('a `half')), '"a `half"');
    // ...and styled to the end while it is still being written.
    expect(runs(Md.inline('**half', open: true)), 'b"half"');
    expect(runs(Md.inline('a `half', open: true)), '"a " c"half"');
    expect(runs(Md.inline('王丽有 **7.5 天', open: true)), '"王丽有 " b"7.5 天"');
  });

  test('headings, paragraphs and rules', () {
    final b = Md.parse(
      '# One\n\nfirst line\nsecond line\n\n### Three ##\n---\nlast',
    );
    expect(b.length, 5);
    expect(
      ((b[0] as MdHeading).level, Md.plain((b[0] as MdHeading).spans)),
      (1, 'One'),
    );
    expect(Md.plain((b[1] as MdPara).spans), 'first line\nsecond line');
    expect(
      ((b[2] as MdHeading).level, Md.plain((b[2] as MdHeading).spans)),
      (3, 'Three'),
    );
    expect(b[3], isA<MdRule>());
    expect(Md.plain((b[4] as MdPara).spans), 'last');
    // A hash with no space is not a heading.
    expect(Md.parse('#tag').single, isA<MdPara>());
  });

  test('lists, numbered and nested', () {
    final b = Md.parse(
      '- one\n- **two**\n  more of two\n  - inner\n* star\n\n3. three\n4) four',
    );
    final items = b.cast<MdItem>();
    expect(items.map((i) => Md.plain(i.spans)), [
      'one',
      'two\nmore of two',
      'inner',
      'star',
      'three',
      'four',
    ]);
    expect(items.map((i) => i.level), [0, 0, 1, 0, 0, 0]);
    expect(items.map((i) => i.number), [null, null, null, null, 3, 4]);
    expect(items[1].spans.first.bold, true);
    // Bold at the start of a line is not a bullet.
    expect(Md.parse('**Total** is 5').single, isA<MdPara>());
  });

  test('quotes and code blocks', () {
    final b = Md.parse(
      '> said\n> twice\n\n```dart\nfinal a = *b*;\n\n  indented\n```\nafter',
    );
    expect(Md.plain((b[0] as MdQuote).spans), 'said\ntwice');
    final code = b[1] as MdCode;
    expect((code.lang, code.text), ('dart', 'final a = *b*;\n\n  indented'));
    expect(Md.plain((b[2] as MdPara).spans), 'after');
    // A fence never closed runs to the end.
    final open = Md.parse('text\n```\nselect *').last as MdCode;
    expect(open.text, 'select *');
  });

  test('tables', () {
    final b = Md.parse(
      'Totals:\n\n| Borrower | Owed |\n|:--|--:|\n| 黄丽华 | **¥35,700** |\n| 吴强 |\n\nafter',
    );
    expect(b.length, 3);
    final t = b[1] as MdTable;
    expect(t.head.map(Md.plain), ['Borrower', 'Owed']);
    expect(t.rows.length, 2);
    expect(t.rows[0].map(Md.plain), ['黄丽华', '¥35,700']);
    expect(t.rows[0][1].single.bold, true);
    // A short row is filled out.
    expect(t.rows[1].map(Md.plain), ['吴强', '']);
    // Without bars at the edges too.
    final bare = Md.parse('a | b\n--- | ---\n1 | 2').single as MdTable;
    expect(bare.rows.single.map(Md.plain), ['1', '2']);
    // A bar in a sentence is not a table.
    expect(Md.parse('a | b').single, isA<MdPara>());
  });

  test('a table still arriving waits for its rule', () {
    expect(Md.parse('Totals:\n\n| Borrower | Ow', open: true).length, 1);
    expect(Md.parse('Totals:\n\n| Borrower | Owed |\n|', open: true).length, 1);
    final b = Md.parse(
      'Totals:\n\n| Borrower | Owed |\n|---|---|\n| 黄',
      open: true,
    );
    final t = b.last as MdTable;
    expect(t.rows.single.map(Md.plain), ['黄', '']);
    // Over and never ruled: shown as it was written.
    expect(Md.parse('| Borrower | Owed |').single, isA<MdPara>());
  });
}
