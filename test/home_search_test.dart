// Pins the rules of Home's search that need no server: how much must
// be typed, how answers are put together and cut to a group, how many
// requests run at once, and how recent searches are kept.
import 'package:elvendb/base/paged_rows.dart';
import 'package:elvendb/home/search_rules.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('how much must be typed', () {
    expect(SearchRules.query(''), '');
    expect(SearchRules.query('  '), '');
    expect(SearchRules.query('LE'), '');
    expect(SearchRules.query(' LED '), 'LED');
    // Two characters are a whole name in Chinese.
    expect(SearchRules.query('恒'), '');
    expect(SearchRules.query('恒通'), '恒通');
    expect(SearchRules.query('王a'), '王a');
    expect(SearchRules.query('ab '), '');
  });

  test('answers are put together, each record once', () {
    final page = PagedRows.merge<String>(
      [
        ['a', 'b'],
        null,
        ['b', 'c'],
      ],
      10,
      id: (r) => r,
    );
    expect(page.rows, ['a', 'b', 'c']);
    expect(page.capped, false);
    // Every request failed: that is a failure, not "nothing found".
    expect(
      () => PagedRows.merge<String>([null, null], 10, id: (r) => r),
      throwsStateError,
    );
    // A request that came back full may have left some behind.
    expect(
      PagedRows.merge<String>(
        [
          ['a', 'b'],
        ],
        2,
        id: (r) => r,
      ).capped,
      true,
    );
  });

  test('a group shows five and says when there are more', () {
    final few = SearchRules.cap([1, 2, 3]);
    expect(few.shown, [1, 2, 3]);
    expect(few.more, false);
    final five = SearchRules.cap([1, 2, 3, 4, 5]);
    expect(five.shown.length, 5);
    expect(five.more, false);
    final many = SearchRules.cap([1, 2, 3, 4, 5, 6, 7]);
    expect(many.shown, [1, 2, 3, 4, 5]);
    expect(many.more, true);
    // The server stopped at its limit: there may be more than came.
    expect(SearchRules.cap([1, 2], capped: true).more, true);
    expect(SearchRules.cap(<int>[]).shown, isEmpty);
  });

  test('never more than four requests at once', () async {
    var running = 0, most = 0, done = 0;
    await SearchRules.pooled([
      for (var i = 0; i < 11; i++)
        () async {
          most = ++running > most ? running : most;
          await Future<void>.delayed(const Duration(milliseconds: 2));
          running--;
          done++;
        },
    ]);
    expect(done, 11);
    expect(most, SearchRules.atOnce);
    await SearchRules.pooled([]);
    var one = 0;
    await SearchRules.pooled([() async => one++]);
    expect(one, 1);
  });

  test('recent searches', () {
    expect(Recent.add([], '  LED '), ['LED']);
    expect(Recent.add(['LED'], ''), ['LED']);
    // Searched again: moved to the front, not listed twice.
    expect(Recent.add(['a1', 'LED', 'b2'], 'led'), ['led', 'a1', 'b2']);
    final full = [for (var i = 0; i < 8; i++) 'q$i'];
    final next = Recent.add(full, 'new');
    expect(next.length, Recent.max);
    expect(next.first, 'new');
    expect(next.last, 'q6');
  });
}
