// Home's search. First what needs no server and no screen: how much
// must be typed, how what was typed is read (English and Chinese), how
// results are ranked and put together, which one is the best match,
// what is lit up and why a result is there, which actions and pages
// are found, and what a role is offered. Then the page itself, over
// the demo's books.
import 'package:appwrite/models.dart' as aw;
import 'package:elvendb/apps/finaxt/data.dart';
import 'package:elvendb/apps/finaxt/holders.dart';
import 'package:elvendb/apps/finaxt/money_repo.dart';
import 'package:elvendb/apps/hr/people_repo.dart';
import 'package:elvendb/apps/projects/work_repo.dart';
import 'package:elvendb/base/paged_rows.dart';
import 'package:elvendb/dev/demo.dart';
import 'package:elvendb/dev/demo_base.dart';
import 'package:elvendb/dev/demo_finaxt.dart';
import 'package:elvendb/dev/demo_lists.dart';
import 'package:elvendb/home/search_page.dart';
import 'package:elvendb/home/search_parse.dart';
import 'package:elvendb/home/search_parts.dart';
import 'package:elvendb/home/search_rank.dart';
import 'package:elvendb/home/search_repo.dart';
import 'package:elvendb/home/search_rules.dart';
import 'package:elvendb/l10n/l10n.dart';
import 'package:elvendb/models/db.dart';
import 'package:elvendb/models/storage.dart';
import 'package:elvendb/ui/paged.dart';
import 'package:elvendb/ui/paged_parts.dart';
import 'package:elvendb/ui/theme.dart';
import 'package:fluent_ui/fluent_ui.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shadcn_ui/shadcn_ui.dart' show ShadApp, ShadAppBuilder;

final _today = DateTime(2026, 12, 23);
final _now = DateTime(2026, 12, 23, 12);

SearchAsk _read(String typed, {Set<String> plain = const {}}) =>
    SearchParse.parse(typed, today: _today, plain: plain);

Hit _hit(
  HitKind kind,
  String id,
  String title, {
  int tier = Tier.holds,
  bool filtered = false,
}) => Hit(
  kind: kind,
  id: id,
  title: title,
  item: id,
  tier: tier,
  filtered: filtered,
);

/// The demo's books, answering as the server would. A normal build has
/// no demo, so the page is given them through its desk.
class _Desk extends SearchDesk {
  _Desk({this.can = SearchAccess.all, this.fail = false});

  final SearchAccess can;
  final bool fail;
  final asked = <String>[];

  @override
  DateTime get today => _today;

  @override
  DateTime get now => _now;

  @override
  int? get perMajor => 100;

  @override
  SearchAccess access() => can;

  T _go<T>(String what, T Function() get) {
    asked.add(what);
    if (fail) throw StateError('told to fail');
    return get();
  }

  @override
  Future<List<Holder>> holders(String text) async =>
      _go('holders', () => DemoFinaxt.holders(text));

  @override
  Future<PageOf<Loan>> loans(String text) => _go(
    'loans',
    () => DemoFinaxt.loans(
      PageAsk(search: text, size: SearchDesk.size),
      list: null,
      everyone: true,
    ),
  );

  @override
  Future<PageOf<Loan>> loansIn(LoanWindow window, PageAsk ask, {int? sum}) =>
      _go(
        'loansIn',
        () => DemoFinaxt.loansIn(window, ask, everyone: true, sum: sum),
      );

  @override
  Future<List<Loan>> loansOf(List<String> accounts) =>
      _go('loansOf', () => DemoFinaxt.loansOf(accounts, everyone: true));

  @override
  Future<PageOf<Person>> employees(String text, int page) => _go(
    'employees',
    () => DemoLists.directory(
      PageAsk(search: text, size: SearchDesk.size, page: page),
    ),
  );

  @override
  People? get peopleNow => Demo.people();

  @override
  Future<People> people() async => _go('people', Demo.people);

  @override
  Future<Work> work() async => _go('work', Demo.work);

  @override
  Future<List<ElvenFile>> files(String text) =>
      _go('files', () => DemoBase.findFiles(text, 20));

  @override
  List<DBTable> tables() => [
    for (final t in DemoBase.schema().tables)
      if (t.indexes.any((i) => i.type == 'fulltext')) t,
  ];

  @override
  Future<PageOf<aw.Row>> records(DBTable table, String text) => _go(
    'records',
    () async => PagedRows.merge([
      (await DemoBase.search(table.$id, text)).take(10).toList(),
    ], 10),
  );
}

Widget _stage({String locale = 'en', Brightness b = Brightness.light}) =>
    ShadApp.custom(
      theme: deckShadTheme(b),
      appBuilder: (context) => FluentApp(
        theme: deckTheme(b),
        locale: Locale(locale),
        supportedLocales: S.supportedLocales,
        localizationsDelegates: const [
          S.delegate,
          GlobalWidgetsLocalizations.delegate,
          FluentLocalizations.delegate,
        ],
        builder: (context, child) => ShadAppBuilder(child: child!),
        home: const SearchPage(),
      ),
    );

Finder _chip(String label) =>
    find.byWidgetPredicate((w) => w is DeckChip && w.label == label);

/// Types [text] and waits for every place to answer.
Future<void> _type(WidgetTester tester, String text) async {
  await tester.enterText(find.byType(EditableText), text);
  await tester.pump(const Duration(milliseconds: 500));
  for (var i = 0; i < 12; i++) {
    await tester.pump(const Duration(milliseconds: 200));
  }
}

Future<Listed> _search(_Desk desk, String typed) async {
  HomeSearch.desk = desk;
  var list = const Listed();
  await HomeSearch.run(
    HomeSearch.read(typed),
    found: (a) => list = Rank.place(list, a.hits, frozen: false),
    wanted: () => true,
    label: (id) => id.name,
  );
  return list;
}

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
    // A number of three digits or more is asked for as it is.
    expect(HomeSearch.asked('884'), '884');
    expect(HomeSearch.asked('88'), '');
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

  test('a table gives five and says when there are more', () {
    final few = SearchRules.cap([1, 2, 3]);
    expect(few.shown, [1, 2, 3]);
    expect(few.more, false);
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
  });

  test('recent searches, and what was opened', () {
    expect(Recent.add([], '  LED '), ['LED']);
    expect(Recent.add(['LED'], ''), ['LED']);
    // Searched again: moved to the front, not listed twice.
    expect(Recent.add(['a1', 'LED', 'b2'], 'led'), ['led', 'a1', 'b2']);
    final full = [for (var i = 0; i < 8; i++) 'q$i'];
    expect(Recent.add(full, 'new').length, Recent.max);

    const loan = Opened(kind: HitKind.loan, id: 'l1', title: '张伟', line: 'x');
    final back = Opened.read(loan.write())!;
    expect(
      (back.kind, back.id, back.title, back.line),
      (HitKind.loan, 'l1', '张伟', 'x'),
    );
    expect(Opened.read('not json'), isNull);
    expect(Opened.read('{"k":"nothing","i":"1","t":"x"}'), isNull);
    // Opened again: first, and once.
    const other = Opened(kind: HitKind.task, id: '2', title: 'A task');
    final list = Opened.add(Opened.add([loan], other), loan);
    expect([for (final o in list) o.key], ['loan:l1', 'task:2']);
    expect(
      Opened.add([
        for (var i = 0; i < 9; i++)
          Opened(kind: HitKind.task, id: '$i', title: 't'),
      ], loan).length,
      Opened.max,
    );
    // A borrower is kept with the accounts that open their loans.
    const holder = Holder(
      id: 'i4',
      name: '张伟',
      mobile: '138 1620 4471',
      accounts: [HolderAccount(id: 'a1', name: '消费贷', number: '40238841')],
    );
    final kept = Opened.read(
      Opened(
        kind: HitKind.borrower,
        id: holder.key,
        title: holder.name,
        data: Opened.ofHolder(holder),
      ).write(),
    )!.holder!;
    expect((kept.id, kept.name, kept.mobile), ('i4', '张伟', '138 1620 4471'));
    expect(kept.accounts.single.number, '40238841');
  });

  group('what was typed is read', () {
    test('plain words stay plain', () {
      final ask = _read('  Zhang   Wei ');
      expect(ask.text, 'zhang wei');
      expect(ask.parts, isEmpty);
      expect(ask.scopes, isEmpty);
      expect(_read('').isEmpty, true);
      // Wide forms are read as plain ones.
      expect(_read('ＬＥＤ　１２').text, 'led 12');
      expect(_read('张伟').text, '张伟');
    });

    test('status words, in both languages', () {
      for (final (typed, status) in [
        ('overdue', LoanAsk.overdue),
        ('逾期', LoanAsk.overdue),
        ('Past due', LoanAsk.overdue),
        ('due today', LoanAsk.dueToday),
        ('今天到期', LoanAsk.dueToday),
        ('pending', LoanAsk.pending),
        ('待审批', LoanAsk.pending),
        ('approved', LoanAsk.approved),
        ('已批准', LoanAsk.approved),
        ('ongoing', LoanAsk.ongoing),
        ('cleared', LoanAsk.cleared),
        ('已结清', LoanAsk.cleared),
        ('drafts', LoanAsk.drafts),
        ('rejected', LoanAsk.rejected),
        ('terminated', LoanAsk.terminated),
      ]) {
        final ask = _read(typed);
        expect(ask.status, status, reason: typed);
        expect(ask.text, '', reason: typed);
        expect(ask.scopes, {SearchScope.loans}, reason: typed);
      }
      // A word that only holds one is not one.
      expect(_read('overdueness').status, isNull);
      expect(_read('approvedly').text, 'approvedly');
    });

    test('days late', () {
      for (final typed in [
        'overdue 3 days',
        'overdue by 3 days',
        'overdue 3d',
        'overdue >= 3 days',
        '3 days overdue',
        '逾期3天',
        '逾期 3 天以上',
        '逾期超过3天',
      ]) {
        final ask = _read(typed);
        expect(ask.status, LoanAsk.overdue, reason: typed);
        expect(ask.lateDays, 3, reason: typed);
        expect(ask.text, '', reason: typed);
      }
      // "3 days late" says overdue by itself; "3 days" alone does not.
      expect(_read('3 days late').lateDays, 3);
      expect(_read('3 days').lateDays, isNull);
      expect(_read('3 days').text, '3 days');
      // Days mean nothing of a loan waiting for approval.
      expect(_read('pending 3 days').lateDays, isNull);
    });

    test('what is left over is the text', () {
      final ask = _read('overdue 3 days ningbo');
      expect(ask.status, LoanAsk.overdue);
      expect(ask.lateDays, 3);
      expect(ask.text, 'ningbo');
      // With words left, the other kinds are searched for them too.
      expect(ask.scopes, isEmpty);
      expect(_read('逾期3天 宁波').text, '宁波');
      expect(_read('张伟 逾期').text, '张伟');
    });

    test('dates', () {
      DaySpan span(String typed) => _read(typed).span!;
      expect(span('today'), DaySpan(_today, _today, ''));
      expect(span('今天').word, 'today');
      expect(span('tomorrow').from, DateTime(2026, 12, 24));
      expect(span('明天到期').from, DateTime(2026, 12, 24));
      // The week the day is in, Monday to Sunday.
      expect(
        span('this week'),
        DaySpan(DateTime(2026, 12, 21), DateTime(2026, 12, 27), ''),
      );
      expect(span('本周').word, 'week');
      expect(span('next week').from, DateTime(2026, 12, 28));
      expect(span('next week').to, DateTime(2027, 1, 3));
      expect(span('2027-01-05').from, DateTime(2027, 1, 5));
      expect(span('due 5 jan').from, DateTime(2026, 1, 5));
      expect(span('Jan 5, 2027').from, DateTime(2027, 1, 5));
      expect(span('1月5日').from, DateTime(2026, 1, 5));
      expect(span('2027年1月5日到期').from, DateTime(2027, 1, 5));
      // No such day: left as words.
      expect(_read('2027-02-31').span, isNull);
      expect(_read('13月5日').span, isNull);
      // A date alone is a due date, of loans and of tasks.
      expect(_read('tomorrow').scopes, {SearchScope.loans, SearchScope.tasks});
      expect(_read('tomorrow').text, '');
      expect(span('today').holds(DateTime(2026, 12, 23, 18)), true);
      expect(span('today').holds(DateTime(2026, 12, 24)), false);
      expect(span('today').holds(null), false);
    });

    test('amounts', () {
      int? minor(String typed) => _read(typed).amountMinor(100);
      expect(minor('¥30,000'), 3000000);
      expect(minor('￥30000'), 3000000);
      expect(minor('3万'), 3000000);
      expect(minor('3.5万'), 3500000);
      expect(minor('30k'), 3000000);
      expect(minor('30,000'), 3000000);
      expect(minor('30000元'), 3000000);
      expect(minor('¥1,250.50'), 125050);
      expect(_read('3万').text, '');
      expect(_read('3万').scopes, {SearchScope.loans});
      // A bare number is asked for as a sum and as a number both.
      final bare = _read('30000');
      expect(bare.amountMinor(100), 3000000);
      expect(bare.text, '30000');
      expect(bare.parts.single.kept, true);
      // Too short for a sum, or a mobile, or part of an account's.
      expect(_read('884').amountMilli, isNull);
      expect(_read('13816204471').amountMilli, isNull);
      expect(_read('4023 0088').amountMilli, isNull);
      // A currency with no cents has no half units.
      expect(_read('¥1.5').amountMinor(1), isNull);
      expect(_read('¥1.5').amountMinor(100), 150);
    });

    test('numbers', () {
      expect(SearchParse.digits('8841'), '8841');
      expect(SearchParse.digits('138 1620 4471'), '13816204471');
      expect(SearchParse.digits('4023-0088'), '40230088');
      expect(SearchParse.digits('88'), isNull);
      expect(SearchParse.digits('a88'), isNull);
    });

    test('kind words', () {
      var ask = _read('loan 张伟');
      expect(ask.scope, SearchScope.loans);
      expect(ask.text, '张伟');
      expect(ask.scopes, {SearchScope.loans});
      ask = _read('贷款 张伟');
      expect((ask.scope, ask.text), (SearchScope.loans, '张伟'));
      expect(_read('task survey').scope, SearchScope.tasks);
      expect(_read('survey tasks').text, 'survey');
      expect(_read('file contract').scope, SearchScope.files);
      expect(_read('文件 合同').scope, SearchScope.files);
      expect(_read('employee chen').scope, SearchScope.people);
      expect(_read('逾期贷款').scope, SearchScope.loans);
      expect(_read('逾期的贷款').text, '');
      // The word alone is a word to search for, and so it is inside
      // other words.
      expect(_read('loan').scope, isNull);
      expect(_read('loan').text, 'loan');
      expect(_read('big loan shark').scope, isNull);
    });

    test('who is away, and my tasks', () {
      for (final typed in [
        'on leave',
        'who is on leave today',
        '请假',
        '今天谁请假',
      ]) {
        final ask = _read(typed);
        expect(ask.onLeave, true, reason: typed);
        expect(ask.text, '', reason: typed);
        expect(ask.scopes, {SearchScope.people}, reason: typed);
      }
      // "leave" alone is a word: it finds Request leave.
      expect(_read('leave').onLeave, false);
      for (final typed in ['my tasks', '我的任务']) {
        expect(_read(typed).myTasks, true, reason: typed);
        expect(_read(typed).scopes, {SearchScope.tasks}, reason: typed);
      }
      final week = _read('my tasks this week');
      expect((week.myTasks, week.span?.word, week.text), (true, 'week', ''));
      expect(week.scopes, {SearchScope.tasks});
      expect(_read('我的任务 本周').span?.word, 'week');
    });

    test('taking a part away reads its words as plain text', () {
      final ask = _read('overdue 3 days ningbo');
      final days = ask.parts.firstWhere((p) => p.kind == PartKind.lateDays);
      var less = _read('overdue 3 days ningbo', plain: {days.raw});
      expect(less.status, LoanAsk.overdue);
      expect(less.lateDays, isNull);
      expect(less.text, '3 days ningbo');
      final status = ask.parts.firstWhere((p) => p.kind == PartKind.status);
      less = _read('overdue 3 days ningbo', plain: {status.raw});
      // Without "overdue", days late mean nothing either.
      expect(less.parts, isEmpty);
      expect(less.text, 'overdue 3 days ningbo');
      final zh = _read('逾期3天');
      expect(_read('逾期3天', plain: {zh.parts.first.raw}).text, '逾期3天');
      final scope = _read('loan 张伟').parts.single;
      expect(_read('loan 张伟', plain: {scope.raw}).text, 'loan 张伟');
    });

    test('a filter that cannot be asked for never blocks the search', () {
      // No lending here: every loan word is plain text.
      const none = SearchAccess(people: true, tasks: true);
      var ask = SearchParse.fit(
        'overdue 3 days',
        today: _today,
        allows: none.allows,
      );
      expect(ask.parts, isEmpty);
      expect(ask.text, 'overdue 3 days');
      // Loans, but no due date to ask by: the status stands, the days
      // do not.
      const noDue = SearchAccess(loans: true, loanStatus: true);
      ask = SearchParse.fit(
        'overdue 3 days',
        today: _today,
        allows: noDue.allows,
      );
      expect(ask.status, LoanAsk.overdue);
      expect(ask.lateDays, isNull);
      expect(ask.text, '3 days');
      ask = SearchParse.fit('请假', today: _today, allows: noDue.allows);
      expect((ask.onLeave, ask.text), (false, '请假'));
      ask = SearchParse.fit('3万', today: _today, allows: noDue.allows);
      expect((ask.amountMilli, ask.text), (null, '3万'));
    });

    test('the loans a status names', () {
      LoanWindow of(String typed) => HomeSearch.window(_read(typed), _now);
      final late = of('overdue 3 days');
      expect(late.admits('overdue', DateTime(2026, 12, 20, 12)), true);
      expect(late.admits('overdue', DateTime(2026, 12, 21)), false);
      expect(late.admits('ongoing', DateTime(2026, 12, 1)), false);
      // Overdue alone takes those with no due date too.
      expect(of('overdue').admits('overdue', null), true);
      expect(of('overdue').admits('pending', null), false);
      expect(of('due today').admits('ongoing', _now), true);
      expect(of('due today').admits('ongoing', DateTime(2026, 12, 24)), false);
      expect(of('tomorrow').admits('ongoing', DateTime(2026, 12, 24, 9)), true);
      expect(of('tomorrow').admits('pending', DateTime(2026, 12, 24)), false);
      expect(of('cleared').admits('cleared', null), true);
      expect(of('pending').admits('pending', null), true);
      // An amount alone: every loan that is not over.
      expect(of('3万').admits('ongoing', null), true);
      expect(of('3万').admits('cleared', null), false);
    });
  });

  group('ranking', () {
    test('how near a name is', () {
      expect(Rank.near('张伟', '张伟'), Tier.exact);
      expect(Rank.near('张伟明', '张伟'), Tier.starts);
      expect(Rank.near('小张伟', '张伟'), Tier.holds);
      expect(Rank.near('李娜', '张伟'), isNull);
      // Case, width and spaces do not count.
      expect(Rank.near('Li Wei', 'liwei'), Tier.exact);
      expect(Rank.near('Li Wei', 'ＬＩ ＷＥＩ'), Tier.exact);
      expect(Rank.near('Marco Bianchi', 'marco'), Tier.starts);
      expect(Rank.near('138 1620 4471', '1620 44'), Tier.holds);
      // Words in another order still hold.
      expect(Rank.near('Marco Bianchi', 'bianchi marco'), Tier.holds);
      expect(Rank.near('Marco Bianchi', 'marco rossi'), isNull);
    });

    test('names before other fields, and why a result is there', () {
      const fields = [
        Why('138 0013 8000', field: WhyField.mobile),
        Why('chen.wei@lanting.cn', field: WhyField.email),
      ];
      expect(Rank.score('陈伟', '陈伟', fields), (Tier.exact, null));
      final (tier, why) = Rank.score('0013 8000', '陈伟', fields);
      expect(tier, Tier.fieldHolds);
      expect(why!.field, WhyField.mobile);
      expect(Rank.score('13800138000', '陈伟', fields).$1, Tier.fieldExact);
      expect(Rank.score('lanting', '陈伟', fields).$2!.field, WhyField.email);
      // Found by the server in something the phone cannot see.
      expect(Rank.score('xyz', '陈伟', fields), (Tier.unseen, null));
      // The nearest field is the one shown.
      const two = [Why('ningbo road'), Why('Ningbo')];
      expect(Rank.score('ningbo', 'x', two).$2!.text, 'Ningbo');
      // A name that holds it is nearer than a field that is it.
      expect(Tier.holds < Tier.fieldExact, true);
    });

    test('one order: nearest first, kinds in turn on a tie', () {
      final sorted = Rank.sorted([
        _hit(HitKind.record, 'r', 'x', tier: Tier.holds),
        _hit(HitKind.employee, 'e', '张伟', tier: Tier.exact),
        _hit(HitKind.task, 't', 'Call 张伟', tier: Tier.holds),
        _hit(HitKind.loan, 'l', '张伟', tier: Tier.exact),
        _hit(HitKind.borrower, 'b', '张伟', tier: Tier.exact),
        _hit(HitKind.borrower, 'b2', '张伟明', tier: Tier.starts),
        // The same result from two places is there once.
        _hit(HitKind.loan, 'l', '张伟', tier: Tier.exact),
      ]);
      expect(
        [for (final h in sorted) h.key],
        [
          'borrower:b',
          'loan:l',
          'employee:e',
          'borrower:b2',
          'task:t',
          'record:r',
        ],
      );
      // What passes the filters goes before what only mentions a word.
      final mixed = Rank.sorted([
        _hit(HitKind.record, 'r', 'Ningbo branch', tier: Tier.starts),
        _hit(HitKind.loan, 'l', 'x', tier: Tier.unseen, filtered: true),
      ]);
      expect(mixed.first.key, 'loan:l');
    });

    test('the kinds a person opens most lead on a tie', () {
      expect(Rank.order(const {}), Rank.kinds);
      final order = Rank.order(const {'employee': 5, 'task': 2});
      expect(order.take(3), [HitKind.employee, HitKind.task, HitKind.borrower]);
      final sorted = Rank.sorted([
        _hit(HitKind.borrower, 'b', '张伟', tier: Tier.exact),
        _hit(HitKind.employee, 'e', '张伟', tier: Tier.exact),
      ], order: order);
      expect(sorted.first.kind, HitKind.employee);
    });

    test('a late answer never moves what was touched', () {
      final first = [
        _hit(HitKind.task, 't', 'Call 张伟'),
        _hit(HitKind.record, 'r', 'x'),
      ];
      var list = Rank.place(const Listed(), first, frozen: false);
      // Untouched: the newcomer takes its place in rank.
      list = Rank.place(list, [
        _hit(HitKind.borrower, 'b', '张伟', tier: Tier.exact),
      ], frozen: false);
      expect(
        [for (final h in list.top) h.key],
        ['borrower:b', 'task:t', 'record:r'],
      );
      expect(list.late, isEmpty);
      // Touched: what is shown stays, the rest goes underneath in rank.
      final before = [for (final h in list.top) h.key];
      list = Rank.place(list, [
        _hit(HitKind.file, 'f', 'x'),
        _hit(HitKind.employee, 'e', '张伟', tier: Tier.exact),
        // Already there: not listed twice.
        _hit(HitKind.task, 't', 'Call 张伟'),
      ], frozen: true);
      expect([for (final h in list.top) h.key], before);
      expect([for (final h in list.late) h.key], ['employee:e', 'file:f']);
      list = Rank.place(list, [
        _hit(HitKind.loan, 'l', '张伟', tier: Tier.exact),
      ], frozen: true);
      expect([for (final h in list.top) h.key], before);
      expect(list.late.first.key, 'loan:l');
      // Nothing new: the very same list.
      expect(identical(Rank.place(list, first, frozen: true), list), true);
      // More of one kind is put at the end as it came.
      final more = Rank.extend(Listed(top: first), [
        _hit(HitKind.employee, 'e9', 'z', tier: Tier.exact),
        _hit(HitKind.task, 't', 'again'),
      ]);
      expect(
        [for (final h in more.top) h.key],
        ['task:t', 'record:r', 'employee:e9'],
      );
    });

    test('the best match', () {
      final borrower = _hit(HitKind.borrower, 'b', '张伟', tier: Tier.exact);
      final employee = _hit(HitKind.employee, 'e', '张伟', tier: Tier.exact);
      final task = _hit(HitKind.task, 't', 'Call 张伟');
      // A namesake of another kind does not make it less clear.
      expect(Rank.best([borrower, employee, task]), borrower);
      // Two borrowers of the one name: neither stands out.
      expect(
        Rank.best([
          borrower,
          _hit(HitKind.borrower, 'b2', '张伟', tier: Tier.exact),
        ]),
        isNull,
      );
      // One that only starts with it does not contest an exact one.
      expect(
        Rank.best([
          borrower,
          _hit(HitKind.borrower, 'b2', '张伟明', tier: Tier.starts),
        ]),
        borrower,
      );
      expect(
        Rank.best([_hit(HitKind.loan, 'l', '张伟明', tier: Tier.starts)])!.id,
        'l',
      );
      // The whole of an account's number is as good as a name.
      expect(
        Rank.best([
          _hit(HitKind.borrower, 'b', 'x', tier: Tier.fieldExact),
        ])!.id,
        'b',
      );
      // Not near enough, or not a kind that has a card.
      expect(Rank.best([_hit(HitKind.borrower, 'b', 'x')]), isNull);
      expect(
        Rank.best([_hit(HitKind.borrower, 'b', 'x', tier: Tier.fieldHolds)]),
        isNull,
      );
      expect(
        Rank.best([_hit(HitKind.task, 't', 'x', tier: Tier.exact)]),
        isNull,
      );
      expect(Rank.best(const []), isNull);
    });

    test('counts for the chips', () {
      expect(
        Rank.counts([
          _hit(HitKind.borrower, 'b', 'x'),
          _hit(HitKind.employee, 'e', 'x'),
          _hit(HitKind.loan, 'l', 'x'),
          _hit(HitKind.task, 't', 'x'),
          _hit(HitKind.project, 'p', 'x'),
        ]),
        {SearchScope.people: 2, SearchScope.loans: 1, SearchScope.tasks: 2},
      );
    });

    test('what is lit up', () {
      expect(Rank.marks('张伟', '张伟'), [(0, 2)]);
      expect(Rank.marks('Call 张伟 about January', '张伟'), [(5, 7)]);
      expect(Rank.marks('138 0013 8000', '0013 80'), [(4, 11)]);
      expect(Rank.marks('88 Zhongshan East Rd', 'zhongshan'), [(3, 12)]);
      expect(Rank.marks('Li Wei', 'liwei'), [(0, 6)]);
      expect(Rank.marks('张伟', ''), isEmpty);
      expect(Rank.marks('李娜', '张伟'), isEmpty);
    });
  });

  group('actions and pages', () {
    String label(DoId id) => switch (id) {
      DoId.requestLeave => 'Request leave',
      DoId.goDark => 'Dark mode',
      DoId.goLanguage => 'Language',
      DoId.goAbout => 'About ElvenDB',
      DoId.goFiles => 'Storage',
      DoId.newLoan => 'New loan',
      DoId.recordPayment => 'Record payment',
      DoId.clockIn => 'Clock in',
      DoId.clockOut => 'Clock out',
      _ => id.name,
    };
    List<String> found(String q, [SearchAccess can = SearchAccess.all]) => [
      for (final h in DoRules.match(q, can, label)) h.id,
    ];

    test('found by their name, or a word they go by', () {
      expect(found('leave'), ['requestLeave']);
      expect(found('dark'), ['goDark']);
      expect(found('language'), ['goLanguage']);
      expect(found('about'), ['goAbout']);
      expect(found('storage'), ['goFiles']);
      expect(found('payment'), ['recordPayment']);
      // In the other language, by the words they also go by.
      expect(found('请假'), ['requestLeave']);
      expect(found('打卡'), ['clockIn']);
      expect(found('theme'), ['goDark']);
      expect(found('中文'), ['goLanguage']);
      expect(found('zzz'), isEmpty);
      expect(found('a'), isEmpty);
      // Something to do is an action; somewhere to go is a page.
      final hits = DoRules.match('loan', SearchAccess.all, label);
      expect(hits.first.kind, HitKind.action);
      expect(
        DoRules.match('dark', SearchAccess.all, label).single.kind,
        HitKind.page,
      );
      // A name that starts with it is nearer than one that holds it.
      expect(
        DoRules.match('dark', SearchAccess.all, label).single.tier,
        Tier.starts,
      );
      expect(
        DoRules.match('leave', SearchAccess.all, label).single.tier,
        Tier.holds,
      );
    });

    test('only what the role is offered', () {
      const self = SearchAccess(leave: true, clock: true, profile: true);
      expect(found('leave', self), ['requestLeave']);
      expect(found('loan', self), isEmpty);
      expect(found('payment', self), isEmpty);
      expect(found('storage', self), isEmpty);
      expect(found('打卡', self), ['clockOut']);
      expect(found('dark', self), ['goDark']);
      expect(DoRules.offered(self), [DoId.requestLeave, DoId.clockOut]);
      expect(DoRules.tries(self), isEmpty);
      // Sees loans, may not add one or take a payment.
      const reader = SearchAccess(
        loans: true,
        loanStatus: true,
        loanDue: true,
        money: true,
      );
      expect(DoRules.offered(reader), isEmpty);
      expect(DoRules.tries(reader), [TryId.dueToday, TryId.overdue]);
      expect(found('loan', reader), ['goLoans']);
      expect(DoRules.offered(SearchAccess.all), [
        DoId.newLoan,
        DoId.recordPayment,
        DoId.requestLeave,
        DoId.clockIn,
        DoId.remoteWork,
        DoId.upload,
      ]);
      expect(DoRules.tries(SearchAccess.all), TryId.values);
      // A kind the person cannot open is never searched or shown.
      expect(self.sees(SearchScope.loans), false);
      expect(self.sees(SearchScope.people), false);
      expect(reader.sees(SearchScope.people), true);
      expect(self.sees(SearchScope.actions), true);
    });
  });

  group('searching the demo books', () {
    setUp(() {
      Demo.signIn();
      DemoFinaxt.reset();
      HomeSearch.reset();
    });
    tearDown(() => HomeSearch.desk = const SearchDesk());

    test('one result for a holder, however many accounts', () async {
      final list = await _search(_Desk(), '张伟');
      final borrowers = [
        for (final h in list.top)
          if (h.kind == HitKind.borrower) h,
      ];
      expect(borrowers.where((h) => h.title == '张伟').length, 1);
      final holder = borrowers.first.item as Holder;
      expect(holder.accounts.length, 3);
      // The borrower leads; his namesake on the staff, the loan, the
      // task and the file that mention him follow, each of its kind.
      expect(Rank.best(list.top)!.kind, HitKind.borrower);
      final kinds = {for (final h in list.top) h.kind};
      expect(
        kinds.containsAll([
          HitKind.borrower,
          HitKind.loan,
          HitKind.employee,
          HitKind.task,
          HitKind.file,
        ]),
        true,
      );
      final employee = list.top.firstWhere((h) => h.kind == HitKind.employee);
      expect((employee.title, employee.tier), ('张伟', Tier.exact));
    });

    test('overdue 3 days: only such loans', () async {
      final desk = _Desk();
      final list = await _search(desk, 'overdue 3 days');
      expect(list.top, isNotEmpty);
      for (final h in list.top) {
        final loan = h.item as Loan;
        expect(loan.status, 'overdue');
        expect(loan.daysLate(_now) >= 3, true, reason: loan.id);
        expect(h.filtered, true);
      }
      // Nothing else was asked.
      expect(desk.asked, ['loansIn']);
      final zh = await _search(_Desk(), '逾期3天');
      expect(
        [for (final h in zh.top) h.key],
        [for (final h in list.top) h.key],
      );
    });

    test('an account number finds its holder, and says by what', () async {
      final list = await _search(_Desk(), '4023008841003367');
      final hit = list.top.firstWhere((h) => h.kind == HitKind.borrower);
      expect(hit.title, '张伟');
      expect(hit.tier, Tier.fieldExact);
      expect(hit.why!.field, WhyField.account);
      expect(Rank.best(list.top), hit);
    });

    test('a record found by another field says which', () async {
      final list = await _search(_Desk(), 'zhongshan');
      final hit = list.top.firstWhere((h) => h.kind == HitKind.record);
      expect(hit.title, '宁波海通物流');
      expect(hit.why!.label, 'Address');
      expect(hit.why!.text, contains('Zhongshan'));
    });

    test('a colleague is found by their mobile, forgivingly', () async {
      final list = await _search(_Desk(), '0013 8000');
      final hit = list.top.firstWhere((h) => h.kind == HitKind.employee);
      expect(hit.title, '陈伟');
      expect(hit.why!.field, WhyField.mobile);
      final marco = await _search(_Desk(), 'MARCO  bianchi');
      expect(marco.top.first.title, 'Marco Bianchi');
    });

    test('who is on leave, my tasks this week, an amount', () async {
      var list = await _search(_Desk(), '请假');
      expect({for (final h in list.top) h.title}, {'李娜', '刘洋'});
      list = await _search(_Desk(), 'my tasks this week');
      expect(list.top, isNotEmpty);
      for (final h in list.top) {
        final due = (h.item as WorkTask).due!;
        expect(due.isBefore(DateTime(2026, 12, 28)), true);
        expect(due.isBefore(DateTime(2026, 12, 21)), false);
      }
      list = await _search(_Desk(), '¥60,000');
      expect(list.top, isNotEmpty);
      for (final h in list.top) {
        final loan = h.item as Loan;
        expect(loan.principal == 6000000 || loan.amount == 6000000, true);
      }
    });

    test('a role sees only its own kinds', () async {
      // Self-service: the directory and their own work, no lending, no
      // storage.
      const self = SearchAccess(people: true, tasks: true, leave: true);
      final desk = _Desk(can: self);
      final list = await _search(desk, '张伟');
      expect(
        {for (final h in list.top) h.kind},
        {HitKind.employee, HitKind.task},
      );
      expect(desk.asked.toSet(), {'employees', 'work'});
      // A loan word is plain text to them, not a filter.
      expect(HomeSearch.read('overdue 3 days').parts, isEmpty);
      // "loan 张伟" cannot be kept to loans they do not see.
      expect(HomeSearch.read('loan 张伟').scope, isNull);
    });

    test('a place that fails is left out; all failing says so', () async {
      HomeSearch.desk = _Desk(fail: true);
      final tally = await HomeSearch.run(
        HomeSearch.read('张伟'),
        found: (_) {},
        wanted: () => true,
        label: (id) => id.name,
      );
      expect(tally.asked > 3, true);
      expect(tally.failed, tally.asked);
    });

    testWidgets('before anything is typed', (tester) async {
      tester.view.physicalSize = const Size(390 * 2, 2400 * 2);
      tester.view.devicePixelRatio = 2;
      addTearDown(tester.view.reset);
      HomeSearch.desk = _Desk();
      HomeSearch.remember('overdue 3 days');
      HomeSearch.open(
        const Opened(kind: HitKind.loan, id: 'l1', title: '张伟', line: '8841'),
      );
      await tester.pumpWidget(_stage());
      await tester.pump();
      expect(find.text('Recent'), findsOneWidget);
      expect(find.byType(OpenedRow), findsOneWidget);
      expect(find.text('Loan · 8841'), findsOneWidget);
      expect(find.text('overdue 3 days'), findsOneWidget);
      expect(find.text('Try'), findsOneWidget);
      expect(find.text('Loans due today'), findsOneWidget);
      expect(find.text('Who is on leave today'), findsOneWidget);
      expect(find.text('Do'), findsOneWidget);
      expect(find.text('New loan'), findsOneWidget);
      expect(find.text('Request leave'), findsOneWidget);
      // One taken off, then all of them.
      await tester.tap(find.bySemanticsLabel('Remove overdue 3 days'));
      await tester.pump();
      expect(find.text('overdue 3 days'), findsNothing);
      expect(find.byType(OpenedRow), findsOneWidget);
      await tester.tap(find.text('Clear all'));
      await tester.pump();
      expect(find.text('Recent'), findsNothing);
      expect(HomeSearch.opened(), isEmpty);
    });

    testWidgets('a role with nothing to lend is not offered loans', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(390 * 2, 2400 * 2);
      tester.view.devicePixelRatio = 2;
      addTearDown(tester.view.reset);
      HomeSearch.desk = _Desk(
        can: const SearchAccess(people: true, tasks: true, leave: true),
      );
      await tester.pumpWidget(_stage());
      await tester.pump();
      expect(find.text('Request leave'), findsOneWidget);
      expect(find.text('New loan'), findsNothing);
      expect(find.text('Record payment'), findsNothing);
      expect(find.text('Loans due today'), findsNothing);
      expect(find.text('My tasks due this week'), findsOneWidget);
    });

    testWidgets('张伟: the best match, one labelled list, chips', (tester) async {
      tester.view.physicalSize = const Size(900 * 2, 2400 * 2);
      tester.view.devicePixelRatio = 2;
      addTearDown(tester.view.reset);
      HomeSearch.desk = _Desk();
      await tester.pumpWidget(_stage());
      await _type(tester, '张伟');
      expect(find.text('Best match'), findsOneWidget);
      final card = find.byType(BestCard);
      expect(card, findsOneWidget);
      expect(
        find.descendant(of: card, matching: find.text('Owes')),
        findsOneWidget,
      );
      expect(
        find.descendant(of: card, matching: find.text('Open loans')),
        findsOneWidget,
      );
      for (final act in ['Record payment', 'New loan', 'Call']) {
        expect(
          find.descendant(of: card, matching: find.text(act)),
          findsOneWidget,
          reason: act,
        );
      }
      // Each result says what it is.
      expect(find.text('EMPLOYEE'), findsWidgets);
      expect(find.textContaining('LOAN · '), findsWidgets);
      expect(find.textContaining('TASK · '), findsOneWidget);
      expect(find.text('FILE'), findsOneWidget);
      // Chips for the kinds that hold something, each with its count.
      final chips = tester.widgetList<DeckChip>(find.byType(DeckChip)).toList();
      expect(chips.first.label, 'All');
      expect(chips.first.on, true);
      final labels = [for (final c in chips) c.label];
      expect(labels, containsAll(['People', 'Loans', 'Tasks', 'Files']));
      final total = int.parse(chips.first.count!);
      expect(
        total,
        chips.skip(1).fold<int>(0, (n, c) => n + int.parse(c.count!)),
      );

      // A chip narrows the list to its kind, and the card gives way.
      await tester.tap(_chip('Tasks'));
      await tester.pump();
      expect(find.byType(BestCard), findsNothing);
      expect(find.byType(HitRow), findsNWidgets(1));
      expect(find.text('Send 张伟 the revised lease terms'), findsOneWidget);
      await tester.tap(_chip('All'));
      await tester.pump();
      expect(find.byType(BestCard), findsOneWidget);
      // The chip's press settles.
      await tester.pump(const Duration(seconds: 1));
    });

    testWidgets('overdue 3 days: the filters as chips, only such loans', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(390 * 2, 3000 * 2);
      tester.view.devicePixelRatio = 2;
      addTearDown(tester.view.reset);
      HomeSearch.desk = _Desk();
      await tester.pumpWidget(_stage());
      await _type(tester, 'overdue 3 days');
      expect(find.text('Loans · Overdue'), findsOneWidget);
      expect(find.text('≥ 3 days late'), findsOneWidget);
      final rows = tester.widgetList<HitRow>(find.byType(HitRow)).toList();
      expect(rows, isNotEmpty);
      for (final r in rows) {
        expect(r.hit.kind, HitKind.loan);
        expect((r.hit.item as Loan).daysLate(_now) >= 3, true);
      }
      // One kind only: no chips to choose between.
      expect(find.byType(DeckChip), findsNothing);
      // Taking the days away leaves "3 days" as words to search for.
      await tester.tap(find.bySemanticsLabel('Remove ≥ 3 days late'));
      for (var i = 0; i < 12; i++) {
        await tester.pump(const Duration(milliseconds: 200));
      }
      expect(find.text('≥ 3 days late'), findsNothing);
      expect(find.text('Loans · Overdue'), findsOneWidget);
    });

    testWidgets('nothing found, with the way to ElvenAI', (tester) async {
      HomeSearch.desk = _Desk();
      await tester.pumpWidget(_stage());
      await _type(tester, 'qqqzzz');
      expect(find.text('Nothing found for “qqqzzz”'), findsOneWidget);
      expect(find.text('Ask ElvenAI: “qqqzzz”'), findsOneWidget);
      expect(find.byType(HitRow), findsNothing);
      // Not offered to someone whose plan or role has no ElvenAI.
      HomeSearch.desk = _Desk(can: const SearchAccess(people: true));
      await tester.pumpWidget(const SizedBox());
      await tester.pumpWidget(_stage());
      await _type(tester, 'qqqzzz');
      expect(find.text('Nothing found for “qqqzzz”'), findsOneWidget);
      expect(find.textContaining('Ask ElvenAI'), findsNothing);
    });

    testWidgets('every place failing asks to try again', (tester) async {
      HomeSearch.desk = _Desk(fail: true);
      await tester.pumpWidget(_stage());
      await _type(tester, 'qqqzzz');
      expect(find.text('The search could not be run'), findsOneWidget);
      expect(find.text('Try again'), findsOneWidget);
    });

    testWidgets('an action is found by a word', (tester) async {
      HomeSearch.desk = _Desk();
      await tester.pumpWidget(_stage());
      await _type(tester, 'dark');
      expect(find.text('Dark mode'), findsOneWidget);
      expect(find.text('GO TO'), findsOneWidget);
    });

    testWidgets('in Chinese, on the dark ground', (tester) async {
      tester.view.physicalSize = const Size(390 * 2, 3000 * 2);
      tester.view.devicePixelRatio = 2;
      addTearDown(tester.view.reset);
      HomeSearch.desk = _Desk();
      await tester.pumpWidget(_stage(locale: 'zh', b: Brightness.dark));
      await tester.pump();
      expect(find.text('试试'), findsOneWidget);
      expect(find.text('今天到期的贷款'), findsOneWidget);
      expect(find.text('快捷操作'), findsOneWidget);
      await _type(tester, '逾期3天');
      expect(find.text('贷款 · 已逾期'), findsOneWidget);
      expect(find.text('逾期 ≥ 3 天'), findsOneWidget);
      expect(find.byType(HitRow), findsWidgets);
      await _type(tester, '张伟');
      expect(find.text('最佳匹配'), findsOneWidget);
      expect(find.text('员工'), findsWidgets);
    });
  });
}
