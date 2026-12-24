// What waits on a person and their notifications: the true total on
// Home's badge, where a page of every kind falls, the sections by what
// there is to do, folding many about one subject, and the pages cut on
// the phone.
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

  group('how long ago', () {
    test('whole days by the calendar, never less than none', () {
      expect(InboxList.daysSince(DateTime(2026, 12, 23, 0, 1), now), 0);
      expect(InboxList.daysSince(DateTime(2026, 12, 22, 23, 59), now), 1);
      expect(InboxList.daysSince(DateTime(2026, 12, 9), now), 14);
      expect(InboxList.daysSince(DateTime(2026, 12, 25), now), 0);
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

  // Notes as gather hands them on: the newest first.
  var made = 0;
  Note note(NoteKind kind, int day, {String project = ''}) {
    final id = '${kind.name}${made++}';
    return Note(
      kind,
      DateTime(2026, 12, day, 9),
      kind.topic == NoteTopic.tasks
          ? DueTask(
              id: id,
              title: id,
              project: project,
              late: kind == NoteKind.taskLate,
            )
          : id,
      id,
    );
  }

  List<Note> newestFirst(List<Note> notes) =>
      notes..sort((a, b) => b.at.compareTo(a.at));

  group('sections by what there is to do', () {
    test('each kind has its section', () {
      expect(
        {for (final k in NoteKind.values) k: k.section},
        {
          NoteKind.leave: NoteSection.waiting,
          NoteKind.remote: NoteSection.waiting,
          NoteKind.approval: NoteSection.waiting,
          NoteKind.taskLate: NoteSection.overdue,
          NoteKind.loanLate: NoteSection.overdue,
          NoteKind.taskToday: NoteSection.today,
          NoteKind.loanDue: NoteSection.today,
          NoteKind.payslip: NoteSection.news,
        },
      );
    });

    final notes = newestFirst([
      note(NoteKind.payslip, 23),
      note(NoteKind.taskToday, 23),
      note(NoteKind.loanLate, 21),
      note(NoteKind.leave, 22),
      note(NoteKind.taskLate, 19),
      note(NoteKind.approval, 15),
      note(NoteKind.loanDue, 23),
    ]);

    test('waiting, overdue, due today, then news; the oldest first', () {
      expect(
        [for (final e in InboxList.entries(notes)) e.kind],
        [
          NoteKind.approval,
          NoteKind.leave,
          NoteKind.taskLate,
          NoteKind.loanLate,
          // Those of one moment keep the feed's order.
          NoteKind.taskToday,
          NoteKind.loanDue,
          NoteKind.payslip,
        ],
      );
    });

    test('a section counts its notifications, and only those there', () {
      expect(InboxList.sections(notes), {
        NoteSection.waiting: 2,
        NoteSection.overdue: 2,
        NoteSection.today: 2,
        NoteSection.news: 1,
      });
      expect(InboxList.sections(notes, topic: NoteTopic.loans), {
        NoteSection.waiting: 1,
        NoteSection.overdue: 1,
        NoteSection.today: 1,
      });
    });
  });

  group('folding many about one subject', () {
    List<(NoteKind, int, String)> said(List<InboxEntry> lines) => [
      for (final e in lines) (e.kind, e.notes.length, e.project),
    ];

    test('three requests of a kind fold, across days; two do not', () {
      final lines = InboxList.entries(
        newestFirst([
          note(NoteKind.leave, 23),
          note(NoteKind.leave, 20),
          note(NoteKind.leave, 12),
          note(NoteKind.remote, 22),
          note(NoteKind.remote, 10),
          note(NoteKind.approval, 21),
        ]),
      );
      expect(said(lines), [
        // Where its oldest stands: after the remote request of the 10th.
        (NoteKind.remote, 1, ''),
        (NoteKind.leave, 3, ''),
        (NoteKind.approval, 1, ''),
        (NoteKind.remote, 1, ''),
      ]);
      final fold = lines[1];
      expect(fold.folded, isTrue);
      // The longest waiting leads it.
      expect([for (final n in fold.notes) n.at.day], [12, 20, 23]);
    });

    test('tasks fold by project from two, and never across sections', () {
      final lines = InboxList.entries(
        newestFirst([
          note(NoteKind.taskLate, 22, project: 'Pudong'),
          note(NoteKind.taskLate, 17, project: 'Pudong'),
          note(NoteKind.taskLate, 20, project: 'Office'),
          note(NoteKind.taskLate, 19),
          note(NoteKind.taskLate, 18),
          note(NoteKind.taskToday, 23, project: 'Pudong'),
          note(NoteKind.taskToday, 23, project: 'Office'),
          note(NoteKind.taskToday, 23, project: 'Office'),
        ]),
      );
      expect(said(lines), [
        (NoteKind.taskLate, 2, 'Pudong'),
        // Tasks of no project are not one subject.
        (NoteKind.taskLate, 1, ''),
        (NoteKind.taskLate, 1, ''),
        (NoteKind.taskLate, 1, ''),
        (NoteKind.taskToday, 1, ''),
        (NoteKind.taskToday, 2, 'Office'),
      ]);
      expect(lines.first.key, isNot(lines.last.key));
    });

    test('repayments fold by kind from three', () {
      final lines = InboxList.entries(
        newestFirst([
          for (final day in [22, 21, 19, 18]) note(NoteKind.loanLate, day),
          note(NoteKind.loanDue, 23),
          note(NoteKind.loanDue, 23),
        ]),
      );
      expect(said(lines), [
        (NoteKind.loanLate, 4, ''),
        (NoteKind.loanDue, 1, ''),
        (NoteKind.loanDue, 1, ''),
      ]);
    });

    test('a fold keeps its key as its members change', () {
      final three = [
        for (final d in [22, 21, 19]) note(NoteKind.loanLate, d),
      ];
      final before = InboxList.entries(newestFirst(three)).single.key;
      final after = InboxList.entries(
        newestFirst([...three, note(NoteKind.loanLate, 16)]),
      ).single.key;
      expect(after, before);
    });

    test('a chosen topic lists its own one by one, still in sections', () {
      final lines = InboxList.entries(
        newestFirst([
          for (final day in [22, 21, 19]) note(NoteKind.loanLate, day),
          for (final day in [20, 18, 17]) note(NoteKind.approval, day),
          note(NoteKind.leave, 1),
        ]),
        topic: NoteTopic.loans,
      );
      expect(lines.any((e) => e.folded), isFalse);
      expect(
        [for (final e in lines) (e.section, e.at.day)],
        [
          (NoteSection.waiting, 17),
          (NoteSection.waiting, 18),
          (NoteSection.waiting, 20),
          (NoteSection.overdue, 19),
          (NoteSection.overdue, 21),
          (NoteSection.overdue, 22),
        ],
      );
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

    test('a heading where the section changes, and atop every page', () {
      final lines = InboxList.entries(
        newestFirst([
          for (var i = 0; i < 30; i++) note(NoteKind.leave, 1 + i % 20),
          note(NoteKind.taskLate, 20),
          note(NoteKind.taskLate, 21),
        ]),
        topic: null,
        bunchFrom: 99,
      );
      final first = InboxList.page(lines, const PageAsk()).rows;
      expect(
        [for (var i = 0; i < first.length; i++) InboxList.heads(first, i)],
        [true, ...List.filled(24, false)],
      );
      // The second page begins inside "waiting": its heading is said
      // again, and the next where the late tasks begin.
      final next = InboxList.page(lines, const PageAsk(page: 1)).rows;
      expect(
        [for (final e in next) e.section],
        [
          ...List.filled(5, NoteSection.waiting),
          NoteSection.overdue,
          NoteSection.overdue,
        ],
      );
      expect(
        [for (var i = 0; i < next.length; i++) InboxList.heads(next, i)],
        [true, false, false, false, false, true, false],
      );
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
