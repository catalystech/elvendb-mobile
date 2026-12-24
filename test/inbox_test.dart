// What waits on a person and their notifications: the true total on
// Home's badge, where a page of every kind falls, grouping by day,
// folding many of a kind, and the pages cut on the phone.
import 'package:elvendb/home/feed.dart';
import 'package:elvendb/home/inbox_list.dart';
import 'package:elvendb/home/needs.dart';
import 'package:elvendb/ui/paged.dart';
import 'package:flutter_test/flutter_test.dart';

LeaveAsk ask(String id, {bool remote = false, DateTime? asked}) => LeaveAsk(
  id: id,
  person: 'P$id',
  days: 1,
  type: '',
  remote: remote,
  asked: asked,
);

void main() {
  // A Wednesday.
  final now = DateTime(2026, 12, 23, 12);

  group('what waits on a person', () {
    test('the badge is the server\'s count, not what is listed', () {
      expect(HomeFeed().waiting, '0');
      final feed = HomeFeed(
        asks: [ask('a'), ask('b', remote: true)],
        counts: const {
          NeedKind.leave: 1240,
          NeedKind.remote: 1,
          NeedKind.loan: 7,
        },
      );
      expect(feed.waitingCount, 1248);
      expect(feed.waiting, '1,248');
    });

    test('never fewer than are listed', () {
      final feed = HomeFeed(asks: [ask('a'), ask('b')]);
      expect(feed.waiting, '2');
    });

    test('an answered request takes one off its own kind', () {
      final feed = HomeFeed(
        asks: [ask('a'), ask('b', remote: true)],
        counts: const {NeedKind.leave: 40, NeedKind.remote: 3},
      );
      final left = feed.without(feed.asks.last);
      expect(left.counts, {NeedKind.leave: 40, NeedKind.remote: 2});
      expect(left.waiting, '42');
    });
  });

  group('a page of every kind', () {
    const counts = {NeedKind.leave: 30, NeedKind.remote: 10, NeedKind.loan: 7};

    test('starts in the first kind', () {
      expect(Needs.slices(0, 25, counts), [
        (kind: NeedKind.leave, offset: 0, limit: 25),
      ]);
    });

    test('runs over into the next kinds', () {
      expect(Needs.slices(25, 25, counts), [
        (kind: NeedKind.leave, offset: 25, limit: 5),
        (kind: NeedKind.remote, offset: 0, limit: 10),
        (kind: NeedKind.loan, offset: 0, limit: 7),
      ]);
    });

    test('skips a kind with nothing waiting, and ends at the end', () {
      const some = {NeedKind.leave: 26, NeedKind.loan: 30};
      expect(Needs.slices(25, 25, some), [
        (kind: NeedKind.leave, offset: 25, limit: 1),
        (kind: NeedKind.loan, offset: 0, limit: 24),
      ]);
      expect(Needs.slices(50, 25, some), [
        (kind: NeedKind.loan, offset: 24, limit: 6),
      ]);
      expect(Needs.slices(75, 25, some), isEmpty);
    });
  });

  group('the day a notification stands under', () {
    InboxDay of(DateTime at) => InboxList.dayOf(at, now);

    test('today, yesterday, earlier this week, then the date', () {
      expect(of(DateTime(2026, 12, 23, 0, 1)).name, DayName.today);
      expect(of(DateTime(2026, 12, 22, 23, 59)).name, DayName.yesterday);
      // Monday of the same week.
      expect(of(DateTime(2026, 12, 21, 9)).name, DayName.week);
      // The Sunday before is last week.
      final sunday = of(DateTime(2026, 12, 20, 9));
      expect(
        (sunday.name, sunday.date),
        (DayName.date, DateTime(2026, 12, 20)),
      );
    });

    test('on a Monday there is no "earlier this week"', () {
      final monday = DateTime(2026, 12, 21, 12);
      expect(
        InboxList.dayOf(DateTime(2026, 12, 20), monday).name,
        DayName.yesterday,
      );
      expect(
        InboxList.dayOf(DateTime(2026, 12, 19), monday).name,
        DayName.date,
      );
    });

    test('what is dated ahead is today\'s', () {
      expect(of(DateTime(2026, 12, 25)).name, DayName.today);
    });
  });

  group('gathering', () {
    test('the newest first, and nothing later than now', () {
      final feed = HomeFeed(
        asks: [
          ask('old', asked: DateTime(2026, 12, 10)),
          ask('new', asked: DateTime(2026, 12, 23, 9)),
          ask('ahead', asked: DateTime(2026, 12, 30)),
        ],
        due: [
          DueTask(id: 't', title: 'T', project: '', late: false),
          DueTask(
            id: 'l',
            title: 'L',
            project: '',
            late: true,
            dueOn: DateTime(2026, 12, 22),
          ),
        ],
      );
      final notes = InboxList.gather(feed, now);
      expect([for (final n in notes) n.id], ['ahead', 't', 'new', 'l', 'old']);
      expect(notes.first.at, now);
      expect(InboxList.counts(notes), {NoteTopic.leave: 3, NoteTopic.tasks: 2});
    });
  });

  group('folding many of a kind', () {
    Note note(NoteKind kind, int day, int n) => Note(
      kind,
      DateTime(2026, 12, day, 23 - n),
      '$n',
      '${kind.name}$day-$n',
    );

    final notes = [
      note(NoteKind.loanLate, 23, 0),
      note(NoteKind.leave, 23, 1),
      note(NoteKind.loanLate, 23, 2),
      note(NoteKind.leave, 23, 3),
      note(NoteKind.loanLate, 23, 4),
      note(NoteKind.loanLate, 22, 0),
      note(NoteKind.loanLate, 22, 1),
      note(NoteKind.remote, 22, 2),
    ];

    test('three of a kind on one day become one line', () {
      final lines = InboxList.entries(notes);
      expect(
        [for (final e in lines) (e.kind, e.notes.length)],
        [
          // Where the newest of the three stood.
          (NoteKind.loanLate, 3),
          (NoteKind.leave, 1),
          (NoteKind.leave, 1),
          // Two on a day stay two; the fold does not cross days.
          (NoteKind.loanLate, 1),
          (NoteKind.loanLate, 1),
          (NoteKind.remote, 1),
        ],
      );
      expect(lines.first.bunch, isTrue);
      expect(lines.first.at, notes.first.at);
    });

    test('a chosen topic lists its own one by one', () {
      final lines = InboxList.entries(notes, topic: NoteTopic.loans);
      expect(lines.length, 5);
      expect(lines.any((e) => e.bunch), isFalse);
    });
  });

  group('pages cut on the phone', () {
    final all = [
      for (var i = 0; i < 60; i++)
        InboxEntry([Note(NoteKind.leave, DateTime(2026, 12, 1), i, '$i')]),
    ];

    test('25 to a page, with the whole count', () {
      final first = InboxList.page(all, const PageAsk());
      expect((first.rows.length, first.total), (25, 60));
      final last = InboxList.page(all, const PageAsk(page: 2));
      expect(last.rows.length, 10);
      expect(last.rows.first.notes.single.id, '50');
      final span = PageSpan.of(page: 2, size: 25, count: 10, total: 60);
      expect(
        (span.from, span.to, span.pages, span.hasNext),
        (51, 60, 3, false),
      );
    });

    test('one page has nothing to turn', () {
      final page = InboxList.page(all.take(25).toList(), const PageAsk());
      final span = PageSpan.of(
        page: 0,
        size: 25,
        count: page.rows.length,
        total: page.total,
      );
      expect(span.single, isTrue);
    });

    test('past the end is empty, and the controller walks back', () async {
      var list = all;
      final c = PagedController<InboxEntry>(
        load: (ask, {required total}) async => InboxList.page(list, ask),
      );
      await c.start();
      await c.go(2);
      expect(c.ask.page, 2);
      list = all.take(30).toList();
      await c.refresh();
      expect((c.ask.page, c.rows!.length, c.total), (1, 5, 30));
      c.dispose();
    });
  });
}
