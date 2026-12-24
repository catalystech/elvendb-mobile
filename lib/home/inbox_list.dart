// How the notifications are put in order: each one dated, sorted the
// newest first, gathered by day, and many of a kind on one day folded
// into a single line. Nothing here draws; inbox.dart does.
import 'package:elvendb/home/feed.dart';
import 'package:elvendb/home/needs.dart';
import 'package:elvendb/ui/paged.dart';

/// What a notification says.
enum NoteKind {
  leave(NoteTopic.leave),
  remote(NoteTopic.remote),
  approval(NoteTopic.loans),
  payslip(NoteTopic.payslips),
  taskLate(NoteTopic.tasks),
  taskToday(NoteTopic.tasks),
  loanLate(NoteTopic.loans),
  loanDue(NoteTopic.loans);

  const NoteKind(this.topic);

  /// The filter chip it is found under.
  final NoteTopic topic;

  /// The list of things waiting that a notification of this kind is
  /// about; null for one that waits on nobody's answer.
  NeedKind? get need => switch (this) {
    NoteKind.leave => NeedKind.leave,
    NoteKind.remote => NeedKind.remote,
    NoteKind.approval => NeedKind.loan,
    _ => null,
  };
}

/// The chips the notifications are narrowed by.
enum NoteTopic { leave, remote, tasks, loans, payslips }

/// One notification: what it is about ([item] is the feed's own
/// object) and when it happened.
class Note {
  const Note(this.kind, this.at, this.item, this.id);

  final NoteKind kind;
  final DateTime at;
  final Object item;
  final String id;
}

/// A line of the inbox: one notification, or several of a kind from
/// one day folded together.
class InboxEntry {
  const InboxEntry(this.notes);

  /// Never empty; the newest first.
  final List<Note> notes;

  NoteKind get kind => notes.first.kind;
  DateTime get at => notes.first.at;
  bool get bunch => notes.length > 1;

  /// Tells one line from another while the list is on screen.
  String get key => '${kind.name} ${notes.first.id} ${notes.length}';
}

enum DayName { today, yesterday, week, date }

/// The heading a day's notifications stand under.
class InboxDay {
  const InboxDay(this.name, this.date);

  final DayName name;

  /// The day itself for [DayName.date]; the week's Monday for
  /// [DayName.week], whose days share one heading.
  final DateTime date;

  @override
  bool operator ==(Object other) =>
      other is InboxDay && other.name == name && other.date == date;

  @override
  int get hashCode => Object.hash(name, date);
}

class InboxList {
  InboxList._();

  /// This many of a kind on one day are said in one line.
  static const bunchFrom = 3;

  static DateTime day(DateTime at) => DateTime(at.year, at.month, at.day);

  /// Today, yesterday, earlier in this week (which begins on Monday),
  /// or the date. Anything dated ahead counts as today.
  static InboxDay dayOf(DateTime at, DateTime now) {
    final today = day(now), on = day(at);
    if (!on.isBefore(today)) return InboxDay(DayName.today, today);
    final yesterday = DateTime(today.year, today.month, today.day - 1);
    if (on == yesterday) return InboxDay(DayName.yesterday, yesterday);
    final monday = DateTime(
      today.year,
      today.month,
      today.day - (today.weekday - 1),
    );
    if (!on.isBefore(monday)) return InboxDay(DayName.week, monday);
    return InboxDay(DayName.date, on);
  }

  /// Every notification the feed gives rise to, the newest first.
  /// Nothing is dated later than [now]: a payslip with its pay day
  /// ahead is news today.
  static List<Note> gather(HomeFeed feed, DateTime now) {
    DateTime at(DateTime? when) =>
        when == null || when.isAfter(now) ? now : when;
    final out = [
      for (final a in feed.asks)
        Note(a.remote ? NoteKind.remote : NoteKind.leave, at(a.asked), a, a.id),
      for (final l in feed.approvals)
        Note(NoteKind.approval, at(l.updated), l, l.id),
      if (feed.payslip case final slip?)
        Note(
          NoteKind.payslip,
          at(slip.paidAt ?? slip.payDate ?? slip.created),
          slip,
          slip.id,
        ),
      for (final t in feed.due)
        Note(
          t.late ? NoteKind.taskLate : NoteKind.taskToday,
          at(t.late ? t.dueOn : null),
          t,
          t.id,
        ),
      for (final l in feed.loans)
        Note(
          l.late ? NoteKind.loanLate : NoteKind.loanDue,
          at(l.late ? l.since : null),
          l,
          l.id,
        ),
    ];
    // A sort that keeps the feed's order among those of one moment.
    final placed = out.indexed.toList()
      ..sort((a, b) {
        final order = b.$2.at.compareTo(a.$2.at);
        return order != 0 ? order : a.$1.compareTo(b.$1);
      });
    return [for (final (_, n) in placed) n];
  }

  /// How many notifications each topic holds; a topic with none is
  /// not there.
  static Map<NoteTopic, int> counts(List<Note> notes) {
    final out = <NoteTopic, int>{};
    for (final n in notes) {
      out[n.kind.topic] = (out[n.kind.topic] ?? 0) + 1;
    }
    return out;
  }

  /// The lines of the inbox from [notes], which are the newest first.
  /// With no [topic] chosen, [bunchFrom] or more of one kind on one
  /// day become a single line, where the newest of them stood. With a
  /// topic chosen its notifications are listed one by one: whoever
  /// picked it is looking for them.
  static List<InboxEntry> entries(
    List<Note> notes, {
    NoteTopic? topic,
    int bunchFrom = InboxList.bunchFrom,
  }) {
    if (topic != null) {
      return [
        for (final n in notes)
          if (n.kind.topic == topic) InboxEntry([n]),
      ];
    }
    final groups = <(DateTime, NoteKind), List<Note>>{};
    for (final n in notes) {
      groups.putIfAbsent((day(n.at), n.kind), () => []).add(n);
    }
    final out = <InboxEntry>[];
    for (final n in notes) {
      final group = groups[(day(n.at), n.kind)]!;
      if (group.length < bunchFrom) {
        out.add(InboxEntry([n]));
      } else if (identical(group.first, n)) {
        out.add(InboxEntry(group));
      }
    }
    return out;
  }

  /// One page of [all]. The notifications are worked out on the phone
  /// from reads that each stop at a limit, so their pages are cut here
  /// and not asked of the server.
  static PageOf<InboxEntry> page(List<InboxEntry> all, PageAsk ask) =>
      PageOf(all.skip(ask.offset).take(ask.size).toList(), total: all.length);
}
