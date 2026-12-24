import 'dart:async';
import 'dart:convert';

import 'package:appwrite/appwrite.dart' show Query;
import 'package:elvendb/apps/finaxt/data.dart';
import 'package:elvendb/apps/finaxt/keys.dart';
import 'package:elvendb/apps/finaxt/money_repo.dart';
import 'package:elvendb/apps/hr/people_repo.dart';
import 'package:elvendb/base/paged_rows.dart';
import 'package:elvendb/base/search_plan.dart';
import 'package:elvendb/dev/demo_base.dart';
import 'package:elvendb/home/feed.dart';
import 'package:elvendb/models/db.dart';
import 'package:elvendb/ui/paged.dart';
import 'package:flutter_test/flutter_test.dart';

/// A list of [n] numbers served a page at a time, with each read held
/// until the test lets it go.
class _Server {
  _Server(this.n);

  int n;
  final asked = <(PageAsk, bool)>[];
  final held = <Completer<void>>[];
  bool hold = false;
  bool fail = false;

  Future<PageOf<int>> load(PageAsk ask, {required bool total}) async {
    asked.add((ask, total));
    if (hold) {
      final gate = Completer<void>();
      held.add(gate);
      await gate.future;
    }
    if (fail) throw StateError('down');
    final all = [
      for (var i = 0; i < n; i++)
        if (!ask.searching || '$i'.contains(ask.search))
          if (ask.filters['odd'] != true || i.isOdd) i,
    ];
    return PageOf(
      all.skip(ask.offset).take(ask.size).toList(),
      total: total ? all.length : null,
    );
  }
}

/// A query as sent, in a line: "equal(status, [overdue])".
String _said(Object query) {
  final q = query is String ? jsonDecode(query) as Map : query as Map;
  return '${q['method']}(${q['attribute']}, ${q['values']})';
}

void main() {
  group('where a page sits', () {
    PageSpan span(int page, int count, int? total) =>
        PageSpan.of(page: page, size: 25, count: count, total: total);

    test('the first of several', () {
      final s = span(0, 25, 312);
      expect((s.from, s.to, s.total, s.pages), (1, 25, 312, 13));
      expect(
        (s.hasPrev, s.hasNext, s.single, s.plus),
        (false, true, false, false),
      );
    });

    test('the middle and the last', () {
      final mid = span(1, 25, 312);
      expect(
        (mid.from, mid.to, mid.hasPrev, mid.hasNext),
        (26, 50, true, true),
      );
      final last = span(12, 12, 312);
      expect((last.from, last.to, last.hasNext), (301, 312, false));
      // A list that ends exactly on a page has no page after it.
      expect(span(1, 25, 50).hasNext, false);
    });

    test('one page, and none', () {
      expect(span(0, 7, 7).single, true);
      expect(span(0, 25, 25).single, true);
      final empty = span(0, 0, 0);
      expect(
        (empty.from, empty.to, empty.pages, empty.single),
        (0, 0, 1, true),
      );
    });

    test('a total at the cap is a floor while full pages come', () {
      final s = span(3, 25, Paged.cap);
      expect((s.plus, s.pages, s.hasNext), (true, null, true));
      // Past the cap the rows themselves say there are more.
      final past = span(200, 25, Paged.cap);
      expect(
        (past.from, past.to, past.total, past.plus),
        (5001, 5025, 5025, true),
      );
      // A short page ends it, whatever the count said.
      final end = span(200, 9, Paged.cap);
      expect((end.total, end.plus, end.hasNext), (5009, false, false));
    });

    test('no total: a full page may have another', () {
      expect(span(2, 25, null).hasNext, true);
      expect(span(2, 11, null).hasNext, false);
      expect(span(2, 25, null).pages, null);
    });

    test('counts are grouped, and a capped one says so', () {
      expect(countText(312), '312');
      expect(countText(5000, plus: true), '5,000+');
      expect(cappedCount(100, 100), '100+');
      expect(cappedCount(99, 100), '99');
    });
  });

  group('what is asked of the search field', () {
    test('three characters, or two when one is Chinese', () {
      expect(Paged.query('  li  '), '');
      expect(Paged.query(' liu '), 'liu');
      expect(Paged.query('张'), '');
      expect(Paged.query('张伟'), '张伟');
      expect(Paged.tooShort('li'), true);
      expect(Paged.tooShort(''), false);
      expect(Paged.tooShort('张伟'), false);
    });
  });

  group('where the total comes from', () {
    const plain = PageAsk();
    test('the kept count only for a whole table', () {
      expect(
        Paged.totalFrom(wholeTable: true, ask: plain, counter: true),
        TotalFrom.counter,
      );
      expect(
        Paged.totalFrom(wholeTable: false, ask: plain, counter: true),
        TotalFrom.asked,
      );
      expect(
        Paged.totalFrom(wholeTable: true, ask: plain, counter: false),
        TotalFrom.asked,
      );
    });

    test('never for a search or a filter', () {
      expect(
        Paged.totalFrom(
          wholeTable: true,
          ask: plain.searched('abc'),
          counter: true,
        ),
        TotalFrom.asked,
      );
      expect(
        Paged.totalFrom(
          wholeTable: true,
          ask: plain.filter('status', 'paid'),
          counter: true,
        ),
        TotalFrom.asked,
      );
    });

    test('a kept count that is missing or negative is not one', () {
      expect(PagedRows.kept(640), 640);
      expect(PagedRows.kept(null), null);
      expect(PagedRows.kept(-3), null);
      expect(PagedRows.kept('12'), null);
    });
  });

  group('the list as it is paged', () {
    test('the server counts on the first page and not again', () async {
      final server = _Server(60);
      final c = PagedController<int>(load: server.load);
      await c.start();
      expect((c.rows!.first, c.rows!.length, c.total), (0, 25, 60));
      await c.go(1);
      await c.go(2);
      expect(c.rows, [for (var i = 50; i < 60; i++) i]);
      expect(c.total, 60);
      expect(
        [for (final (_, total) in server.asked) total],
        [true, false, false],
      );
      expect((c.span.from, c.span.to, c.span.hasNext), (51, 60, false));
      c.dispose();
    });

    test('a whole table takes its total from the kept count', () async {
      final server = _Server(60);
      final c = PagedController<int>(
        load: server.load,
        wholeTable: true,
        live: LiveCount(read: () async => 58),
      );
      await c.start();
      expect(c.total, 58);
      expect(server.asked.single.$2, false);
      // Filtered, the same list asks the server instead.
      await c.setFilter('odd', true);
      expect(c.total, 30);
      expect(server.asked.last.$2, true);
      c.dispose();
    });

    test('with no count kept the server counts from then on', () async {
      final server = _Server(60);
      var reads = 0;
      final c = PagedController<int>(
        load: server.load,
        wholeTable: true,
        live: LiveCount(
          read: () async {
            reads++;
            return null;
          },
        ),
      );
      await c.start();
      expect(c.total, 60);
      await c.refresh();
      expect((c.total, reads), (60, 1));
      c.dispose();
    });

    test('a filter or a sort starts again at the first page', () async {
      final server = _Server(200);
      final c = PagedController<int>(load: server.load);
      await c.start();
      await c.go(3);
      await c.setFilter('odd', true);
      expect((c.ask.page, c.total, c.rows!.first), (0, 100, 1));
      await c.go(2);
      await c.setSort((column: 'n', ascending: true));
      expect(c.ask.page, 0);
      expect(c.ask.filters, {'odd': true});
      // Clearing the filter is a new list as well.
      await c.go(1);
      await c.setFilter('odd', null);
      expect((c.ask.page, c.ask.filtered, c.total), (0, false, 200));
      c.dispose();
    });

    test('a search, then its pages, then the list again', () async {
      final server = _Server(1000);
      final c = PagedController<int>(
        load: server.load,
        debounce: Duration.zero,
      );
      await c.start();
      await c.go(2);
      c.type('77');
      expect(c.waiting, false, reason: 'two digits are too few to ask');
      c.type('777');
      expect(c.waiting, true);
      await Future<void>.delayed(const Duration(milliseconds: 10));
      expect((c.ask.search, c.ask.page, c.total), ('777', 0, 1));
      expect(c.rows, [777]);
      c.type('7');
      await Future<void>.delayed(const Duration(milliseconds: 10));
      expect((c.ask.searching, c.ask.page, c.total), (false, 0, 1000));
      c.type('12');
      c.type('123');
      await Future<void>.delayed(const Duration(milliseconds: 10));
      expect(c.rows, [123]);
      c.dispose();
    });

    test('an answer that comes late is dropped', () async {
      final server = _Server(200)..hold = true;
      final c = PagedController<int>(load: server.load);
      final first = c.start();
      await Future<void>.delayed(Duration.zero);
      final second = c.setFilter('odd', true);
      await Future<void>.delayed(Duration.zero);
      expect(server.held.length, 2);
      // The later question is answered first, then the earlier one.
      server.held[1].complete();
      await second;
      expect((c.rows!.first, c.total, c.busy), (1, 100, false));
      server.held[0].complete();
      await first;
      expect((c.rows!.first, c.total), (1, 100));
      expect(c.ask.filters, {'odd': true});
      c.dispose();
    });

    test('a page turned while a search is out keeps the search', () async {
      final server = _Server(30000)..hold = true;
      final c = PagedController<int>(
        load: server.load,
        debounce: Duration.zero,
      );
      final first = c.start();
      await Future<void>.delayed(Duration.zero);
      server.held[0].complete();
      await first;
      c.type('100');
      await Future<void>.delayed(const Duration(milliseconds: 10));
      final turned = c.go(1);
      await Future<void>.delayed(Duration.zero);
      server.held.last.complete();
      await turned;
      expect((c.ask.search, c.ask.page), ('100', 1));
      c.dispose();
    });

    test(
      'a failed first read is an error; a failed turn keeps the page',
      () async {
        final server = _Server(60)..fail = true;
        final c = PagedController<int>(load: server.load);
        await c.start();
        expect((c.rows, c.error != null, c.busy), (null, true, false));
        server.fail = false;
        await c.refresh();
        expect((c.rows!.length, c.error), (25, null));
        server.fail = true;
        await c.next();
        expect((c.ask.page, c.rows!.first, c.slips, c.error), (0, 0, 1, null));
        server.fail = false;
        await c.next();
        expect((c.ask.page, c.rows!.first), (1, 25));
        c.dispose();
      },
    );

    test('refreshing stays on the page; past the end steps back', () async {
      final server = _Server(60);
      final c = PagedController<int>(load: server.load);
      await c.start();
      await c.go(2);
      server.n = 70;
      await c.refresh();
      expect((c.ask.page, c.total, c.rows!.length), (2, 70, 20));
      // Rows were removed while the page was open.
      server.n = 30;
      await c.refresh();
      expect((c.ask.page, c.total, c.rows!.length), (1, 30, 5));
      c.dispose();
    });

    test('a row changed in place, or taken away', () async {
      final server = _Server(60);
      final c = PagedController<int>(load: server.load);
      await c.start();
      c.patch((n) => n == 3, 300);
      expect((c.rows![3], c.total), (300, 60));
      c.patch((n) => n == 300, null);
      expect((c.rows!.length, c.total, c.ask.page), (24, 59, 0));
      c.dispose();
    });

    test('word of the kept count moving, and nothing reshuffled', () async {
      final server = _Server(60);
      final word = StreamController<int?>();
      final c = PagedController<int>(
        load: server.load,
        wholeTable: true,
        live: LiveCount(read: () async => server.n, watch: () => word.stream),
      );
      await c.start();
      final shown = [...c.rows!];
      word.add(60);
      await Future<void>.delayed(Duration.zero);
      expect(c.drift, Drift.none);
      server.n = 61;
      word.add(61);
      await Future<void>.delayed(Duration.zero);
      expect((c.drift, c.total, server.asked.length), (Drift.more, 60, 1));
      expect(c.rows, shown);
      await c.refresh();
      expect((c.drift, c.total), (Drift.none, 61));
      word.add(59);
      await Future<void>.delayed(Duration.zero);
      expect(c.drift, Drift.changed);
      c.dispose();
      expect(word.hasListener, false);
    });

    test('a filtered list asks again when the table moves', () async {
      final server = _Server(60);
      final word = StreamController<int?>();
      var counted = 0;
      final c = PagedController<int>(
        load: server.load,
        initial: const PageAsk(filters: {'odd': true}),
        live: LiveCount(read: () async => server.n, watch: () => word.stream),
        count: (ask) async {
          counted++;
          return (await server.load(ask.at(0), total: true)).total;
        },
      );
      await c.start();
      expect(c.total, 30);
      // The table grew by a row this list does not hold.
      server.n = 61;
      word.add(61);
      await Future<void>.delayed(const Duration(milliseconds: 700));
      expect((counted, c.drift), (1, Drift.none));
      server.n = 62;
      word.add(62);
      await Future<void>.delayed(const Duration(milliseconds: 700));
      expect((counted, c.drift, c.total), (2, Drift.more, 30));
      c.dispose();
    });

    test('a refresh keeps a filter that is still on its way', () async {
      final server = _Server(200)..hold = true;
      final c = PagedController<int>(load: server.load);
      final first = c.start();
      await Future<void>.delayed(Duration.zero);
      server.held[0].complete();
      await first;
      final picked = c.setFilter('odd', true);
      await Future<void>.delayed(Duration.zero);
      final pulled = c.refresh();
      await Future<void>.delayed(Duration.zero);
      for (final gate in server.held.skip(1)) {
        gate.complete();
      }
      await Future.wait([picked, pulled]);
      expect(c.ask.filters, {'odd': true});
      expect((c.total, c.rows!.first), (100, 1));
      c.dispose();
    });

    test('a refresh keeps what was typed a moment before', () async {
      final server = _Server(1000);
      final c = PagedController<int>(load: server.load);
      await c.start();
      c.type('777');
      await c.refresh();
      expect((c.ask.search, c.waiting), ('777', false));
      expect(c.rows, [777]);
      c.dispose();
    });

    test('a short page ends the list, whatever the kept count says', () async {
      // The table holds 640, and this person may read 12 of them.
      final server = _Server(12);
      var reads = 0;
      final c = PagedController<int>(
        load: server.load,
        wholeTable: true,
        live: LiveCount(
          read: () async {
            reads++;
            return 640;
          },
        ),
      );
      await c.start();
      expect((c.total, c.span.pages, c.span.hasNext), (12, 1, false));
      // The kept count is not gone back to.
      await c.refresh();
      expect((c.total, reads, server.asked.last.$2), (12, 1, true));
      c.dispose();
    });

    test('a short later page corrects a count gone stale', () async {
      final server = _Server(60);
      final c = PagedController<int>(load: server.load);
      await c.start();
      server.n = 55;
      await c.go(2);
      expect((c.total, c.span.to, c.span.hasNext), (55, 55, false));
      c.dispose();
    });

    test('a list that cannot be counted only says it changed', () async {
      final server = _Server(60);
      final word = StreamController<int?>();
      var counted = 0;
      final c = PagedController<int>(
        load: server.load,
        initial: const PageAsk(filters: {'odd': true}),
        live: LiveCount(read: () async => server.n, watch: () => word.stream),
        count: (ask) async {
          counted++;
          return null;
        },
      );
      await c.start();
      word.add(61);
      await Future<void>.delayed(const Duration(milliseconds: 700));
      expect((counted, c.drift), (1, Drift.changed));
      // Said once: nothing is asked again until the list is read.
      word.add(62);
      await Future<void>.delayed(const Duration(milliseconds: 700));
      expect(counted, 1);
      await c.refresh();
      expect(c.drift, Drift.none);
      c.dispose();
    });

    test('a watch that cannot be had leaves a list that still reads', () async {
      final server = _Server(60);
      final c = PagedController<int>(
        load: server.load,
        wholeTable: true,
        live: LiveCount(
          read: () async => 60,
          watch: () => throw StateError('no realtime'),
        ),
      );
      await c.start();
      expect((c.rows!.length, c.total), (25, 60));
      c.dispose();
    });
  });

  group('what a search looks in', () {
    final db = DemoBase.schema();
    DBTable? table(String id) {
      for (final t in db.tables) {
        if (t.$id == id) return t;
      }
      return null;
    }

    List<String> paths(SearchPlan plan) => [
      for (final p in plan.probes) p.path,
    ];

    test('its own full-text columns, then those it links to', () {
      final plan = SearchPlan.of(table('orders')!, table);
      expect(paths(plan), ['number', 'customer.name', 'customer.contact']);
      expect([for (final p in plan.probes) p.own], [true, false, false]);
      expect((plan.any, plan.paged), (true, false));
    });

    test('one column of its own can be paged', () {
      final plan = SearchPlan.of(table('products')!, table);
      expect(paths(plan), ['name']);
      expect(plan.paged, true);
    });

    test('nothing indexed, nothing to search', () {
      final plan = SearchPlan.of(table('suppliers')!, table, maxDepth: 0);
      expect((plan.any, plan.paged), (false, false));
    });

    test('columns left out, links not followed, columns kept back', () {
      final orders = table('orders')!;
      expect(paths(SearchPlan.of(orders, table, skip: {'number'})), [
        'customer.name',
        'customer.contact',
      ]);
      expect(paths(SearchPlan.of(orders, table, links: const {})), ['number']);
      expect(paths(SearchPlan.of(orders, table, maxDepth: 0)), ['number']);
      expect(
        paths(
          SearchPlan.of(
            orders,
            table,
            hidden: (t, column) => t.$id == 'customers' && column == 'contact',
          ),
        ),
        ['number', 'customer.name'],
      );
    });

    test('how each is asked', () {
      expect(
        const SearchProbe('name', own: true).query('abc'),
        contains('search'),
      );
      final linked = const SearchProbe(
        'customer.name',
        own: false,
      ).query('abc');
      expect(linked, contains('contains'));
      expect(linked, contains('customer.name'));
    });
  });

  group('answers put together', () {
    String id(String row) => row;

    test('by id, in the order they came', () {
      final got = PagedRows.merge<String>(
        [
          ['a', 'b'],
          ['b', 'c'],
        ],
        25,
        id: id,
      );
      expect(got.rows, ['a', 'b', 'c']);
      expect((got.unpaged, got.capped, got.total), (true, false, null));
    });

    test('one failed: the rest stand. All failed: so does the search', () {
      expect(
        PagedRows.merge<String>(
          [
            null,
            ['a'],
          ],
          25,
          id: id,
        ).rows,
        ['a'],
      );
      expect(
        () => PagedRows.merge<String>([null, null], 25, id: id),
        throwsStateError,
      );
    });

    test('a full answer may not be all of it', () {
      final got = PagedRows.merge<String>(
        [
          ['a', 'b'],
          ['c'],
        ],
        2,
        id: id,
      );
      expect(got.capped, true);
    });
  });

  group('a list of loans as the server is asked for it', () {
    final now = DateTime(2026, 12, 23, 12);
    DateTime ago(int days) => DateTime(2026, 12, 23 - days);

    test('the steps of lateness are told apart by the due date', () {
      for (final days in [0, 1, 29, 30, 90, 91, 180, 181, 400]) {
        final due = ago(days);
        final step = FxCalc.tier('overdue', due, now);
        for (final list in [
          LoanList.overdue,
          LoanList.highRisk,
          LoanList.defaulted,
          LoanList.delinquent,
        ]) {
          expect(
            LoanWindow.of(list, now).admits('overdue', due),
            list == step,
            reason: '$days days late in ${list.name}',
          );
        }
        expect(
          LoanWindow.of(LoanList.due, now).admits('ongoing', due),
          days == 0,
        );
      }
    });

    test('a status that is over is in no list, all of them included', () {
      for (final status in Fx.hidden) {
        expect(LoanWindow.of(null, now).admits(status, ago(3)), false);
        expect(
          LoanWindow.of(LoanList.overdue, now).admits(status, ago(3)),
          false,
        );
      }
      expect(LoanWindow.of(null, now).admits('ongoing', null), true);
      expect(
        LoanWindow.of(LoanList.pending, now).admits('pending', null),
        true,
      );
      expect(
        LoanWindow.of(LoanList.approved, now).admits('pending', null),
        false,
      );
    });

    test('an unmapped column makes a list that cannot be asked for', () {
      expect(
        LoanWindow.of(
          LoanList.highRisk,
          now,
        ).where(status: 'status', due: null),
        null,
      );
      final all = LoanWindow.of(
        null,
        now,
      ).where(status: 'status', due: 'dueDate')!;
      expect(all.single, contains('notContains'));
    });

    test('each list is asked for by its status and its due date', () {
      List<String> asked(LoanList? list) => [
        for (final q in LoanWindow.of(list, now).where(status: 's', due: 'd')!)
          _said(q),
      ];
      String wall(int days) =>
          now.subtract(Duration(days: days)).toIso8601String();
      final d30 = wall(30), d91 = wall(91), d181 = wall(181);

      expect(asked(null), ['notContains(s, ${Fx.hidden})']);
      expect(asked(LoanList.due), [
        'equal(s, ${Fx.active})',
        'between(d, [2026-12-23T00:00:00.000, 2026-12-23T23:59:59.999])',
      ]);
      expect(asked(LoanList.highRisk), [
        'equal(s, [overdue])',
        'greaterThan(d, [$d91])',
        'lessThanEqual(d, [$d30])',
      ]);
      expect(asked(LoanList.defaulted), [
        'equal(s, [overdue])',
        'greaterThan(d, [$d181])',
        'lessThanEqual(d, [$d91])',
      ]);
      expect(asked(LoanList.delinquent), [
        'equal(s, [overdue])',
        'lessThanEqual(d, [$d181])',
      ]);
      expect(asked(LoanList.approved), ['equal(s, [approved])']);
      expect(asked(LoanList.pending), ['equal(s, [pending])']);

      // Overdue takes a loan with no due date as well.
      final overdue = LoanWindow.of(
        LoanList.overdue,
        now,
      ).where(status: 's', due: 'd')!;
      expect(overdue.length, 2);
      expect(_said(overdue[0]), 'equal(s, [overdue])');
      final either = jsonDecode(overdue[1]) as Map;
      expect(either['method'], 'or');
      expect(
        [for (final q in either['values'] as List) _said(q as Object)],
        ['isNull(d, null)', 'greaterThan(d, [$d30])'],
      );
    });

    test('at the very second a step begins, list and tier agree', () {
      for (final days in [30, 91, 181]) {
        for (final by in [-1, 0, 1]) {
          final due = now.subtract(Duration(days: days, seconds: by));
          final step = FxCalc.tier('overdue', due, now);
          expect(
            [
              for (final list in LoanList.values)
                if (LoanWindow.of(list, now).admits('overdue', due)) list,
            ],
            [step],
            reason: '$days days and $by s late',
          );
        }
      }
    });

    test('the newly overdue are asked for with the undated among them', () {
      final asked = FxData.freshQueries('s', 'd', now);
      final since = now
          .subtract(const Duration(days: FxCalc.freshDays + 1))
          .toIso8601String();
      expect(_said(asked[0]), 'equal(s, [overdue])');
      final either = jsonDecode(asked[1]) as Map;
      expect(either['method'], 'or');
      expect(
        [for (final q in either['values'] as List) _said(q as Object)],
        ['isNull(d, null)', 'greaterThan(d, [$since])'],
      );
      expect(_said(asked[2]), 'orderDesc(d, null)');
    });

    test('a page is asked for in order, ties broken by the id', () {
      List<String> sent(PageAsk ask) => [
        for (final q in PagedRows.queries(
          ask,
          where: [Query.equal('s', 'x')],
          select: const ['*'],
          order: [Query.orderDesc('d')],
        ))
          _said(q),
      ];
      expect(sent(const PageAsk()), [
        'equal(s, [x])',
        'select(null, [*])',
        'orderDesc(d, null)',
        r'orderAsc($id, null)',
        'limit(null, [25])',
      ]);
      expect(sent(const PageAsk(page: 3)).last, 'offset(null, [75])');
    });

    test('a count the server may have stopped at says so', () {
      final book = LoanBook.counted(
        counts: {LoanList.overdue: Paged.cap, LoanList.highRisk: 12},
        due: const [],
        delinquentAccounts: 0,
      );
      expect(book.said([LoanList.overdue]), '5,000+');
      expect(book.said([LoanList.overdue, LoanList.highRisk]), '5,012+');
      expect(book.said([LoanList.highRisk]), '12');
    });

    test('the book keeps counts it was handed', () {
      final book = LoanBook.counted(
        counts: {LoanList.overdue: 63, LoanList.pending: 4},
        due: const [],
        fresh: const [],
        delinquentAccounts: 2,
        paidToday: const {},
      );
      expect((book.count(LoanList.overdue), book.count(LoanList.due)), (63, 0));
      expect(book.isEmpty, false);
    });
  });

  group('the directory', () {
    test('a name is searched by what any name column contains', () {
      const names = ['fullname', 'firstname', 'lastname'];
      final loose = jsonDecode(PeopleRepo.nameQuery('wang', names: names));
      expect((loose as Map)['method'], 'or');
      expect(
        [for (final q in loose['values'] as List) _said(q as Object)],
        [for (final c in names) 'contains($c, [wang])'],
      );
      expect(
        _said(PeopleRepo.nameQuery('wang', names: ['fullname'])),
        'contains(fullname, [wang])',
      );
    });
  });

  group('what waits on a person', () {
    test('a full read says there may be more', () {
      expect(HomeFeed().waiting, '0');
      expect(HomeFeed(capped: true).waiting, '0+');
    });
  });
}
