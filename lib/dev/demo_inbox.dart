// What waits on the demo's person and what their notifications are
// made from: a calm handful by default, and behind the Me page's "busy
// inbox" switch enough of both to fill pages. Nothing here is reachable
// in a normal build.
import 'package:elvendb/apps/finaxt/data.dart';
import 'package:elvendb/apps/finaxt/money_repo.dart';
import 'package:elvendb/dev/demo.dart';
import 'package:elvendb/dev/demo_finaxt.dart';
import 'package:elvendb/dev/demo_lists.dart';
import 'package:elvendb/home/feed.dart';
import 'package:elvendb/home/needs.dart';
import 'package:elvendb/ui/paged.dart';

class DemoInbox {
  DemoInbox._();

  /// Many requests wait and many things have happened. Switched from Me.
  static bool busy = false;

  static void setBusy(bool on) {
    busy = on;
    Demo.flips.value++;
  }

  static final _now = DateTime(2026, 12, 23, 12);

  /// The requests answered in this session: they stay answered.
  static final _gone = <String>{};

  static void answered(String id) => _gone.add(id);

  static final _calm = [
    LeaveAsk(
      id: 'a',
      person: '陈伟',
      days: 3,
      type: 'Annual leave',
      from: DateTime(2026, 12, 29),
      to: DateTime(2026, 12, 31),
      reason: 'Family visit in Suzhou.',
      asked: DateTime(2026, 12, 23, 9, 12),
    ),
    LeaveAsk(
      id: 'b',
      person: '李娜',
      days: 1,
      type: 'Sick leave',
      from: DateTime(2026, 12, 23),
      to: DateTime(2026, 12, 23),
      asked: DateTime(2026, 12, 23, 7, 40),
    ),
    LeaveAsk(
      id: 'c',
      person: '赵敏',
      days: 2,
      type: '',
      from: DateTime(2026, 12, 24),
      to: DateTime(2026, 12, 25),
      reason: 'Client site in Ningbo',
      remote: true,
      asked: DateTime(2026, 12, 22, 17, 5),
    ),
    LeaveAsk(
      id: 'd',
      person: '孙悦',
      days: .5,
      type: 'Annual leave',
      from: DateTime(2026, 12, 30),
      to: DateTime(2026, 12, 30),
      reason: 'Dentist in the afternoon.',
      asked: DateTime(2026, 12, 21, 11, 30),
    ),
  ];

  static const _reasons = [
    'Family visit.',
    '',
    'Moving house.',
    'School meeting in the morning.',
    '',
    'Wedding in Hangzhou.',
  ];
  static const _sites = [
    'Client site in Ningbo',
    'Supplier audit in Kunshan',
    'Trade fair in Guangzhou',
    'Customs office, Yangshan port',
  ];

  /// How many days ago each of the busy inbox's requests was asked:
  /// from today back over two weeks and more, so the folded lines have
  /// an oldest to speak of and the lists by kind have ages to run down.
  static const _ago = [
    0, 0, 0, 0, 0, 0, 1, 1, 1, 1, 2, 2, 2, 5, 5, 6, //
    7, 8, 8, 9, 12, 12, 13, 14, 15, 16, 0, 1, 2, 2, 6, 9, //
    3, 4, 4, 10, 11, 17,
  ];

  static final _many = [
    for (final (i, ago) in _ago.indexed)
      () {
        final person = DemoLists.staff[(i * 7) % DemoLists.staff.length].name;
        // The last few are for working away from the site.
        final remote = (i >= 26 && i < 32) || i % 9 == 4;
        final from = DateTime(2026, 12, 28 + i % 20);
        final days = remote ? 1 + i % 2 : 1 + i % 4;
        return LeaveAsk(
          id: 'busy$i',
          person: person,
          days: days.toDouble(),
          type: remote ? '' : (i % 5 == 3 ? 'Sick leave' : 'Annual leave'),
          from: from,
          to: from.add(Duration(days: days - 1)),
          reason: remote
              ? _sites[i % _sites.length]
              : (i % 5 == 3 ? '' : _reasons[i % _reasons.length]),
          remote: remote,
          asked: DateTime(2026, 12, 23 - ago, 16 - i % 8, (i * 13) % 60),
        );
      }(),
  ];

  /// The requests still waiting: leave first, the soonest to begin
  /// first, then the remote ones, the latest asked first.
  static List<LeaveAsk> asks() {
    final all = [
      for (final a in [..._calm, if (busy) ..._many])
        if (!_gone.contains(a.id)) a,
    ];
    final far = DateTime(9999);
    return [
      ...all.where((a) => !a.remote).toList()
        ..sort((a, b) => (a.from ?? far).compareTo(b.from ?? far)),
      ...all.where((a) => a.remote).toList()
        ..sort((a, b) => (b.asked ?? far).compareTo(a.asked ?? far)),
    ];
  }

  /// One read of what waits, as the server answers it.
  static Future<PageOf<Need>> read(NeedKind kind, int offset, int limit) async {
    await DemoLists.reach(180);
    final all = switch (kind) {
      NeedKind.loan => [for (final l in DemoFinaxt.pending()) Need.loan(l)],
      _ => [
        for (final a in asks())
          if (a.kind == kind) Need.ask(a),
      ],
    };
    return PageOf(all.skip(offset).take(limit).toList(), total: all.length);
  }

  /// Home's feed of what waits, without the wait of a read.
  static (List<LeaveAsk>, List<Loan>, Map<NeedKind, int>) waiting() {
    final all = asks();
    final loans = Demo.solo ? const <Loan>[] : DemoFinaxt.pending();
    return (
      all.take(HomeFeed.most).toList(),
      loans,
      {
        NeedKind.leave: all.where((a) => !a.remote).length,
        NeedKind.remote: all.where((a) => a.remote).length,
        if (!Demo.solo) NeedKind.loan: loans.length,
      },
    );
  }

  /// More tasks due and late, for the busy inbox: tasks of the demo's
  /// board, so each still opens, said to be due sooner than it is. Two
  /// projects have several late, one of them several due today too,
  /// and one task is late on its own, so each way of folding shows.
  static List<DueTask> due() => [
    if (busy)
      for (final (id, title, project, ago) in const [
        ('3', 'Book the electrician', 'Pudong Warehouse', 0),
        ('4', 'Racking layout sign-off', 'Pudong Warehouse', 3),
        ('5', 'Order safety signage', 'Pudong Warehouse', 6),
        ('8', 'Draft the seating plan', 'Office Move', 4),
        ('9', 'Pack the server room', 'Annual Stocktake', 2),
      ])
        DueTask(
          id: id,
          title: title,
          project: project,
          late: ago > 0,
          dueOn: DateTime(2026, 12, 23 - ago),
        ),
  ];

  /// More loans that went overdue this week, for the busy inbox: other
  /// officers' own, as if they were this person's.
  static List<LoanNote> loans() => [
    if (busy && !Demo.solo)
      for (final l
          in DemoFinaxt.money(true).book!
              .of(LoanList.overdue)
              .where((l) => l.daysLate(_now) <= FxCalc.freshDays)
              .take(9))
        LoanNote(
          id: l.id,
          borrower: l.borrower,
          late: true,
          account: l.account,
          amount: l.balance,
          since: l.due,
        ),
  ];
}
