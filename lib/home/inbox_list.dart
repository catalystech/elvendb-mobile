// How the notifications are put in order: by what the person has to do
// about them (answer, catch up, do today, read), the most pressing
// first, and many about one subject folded into a single line. The day
// a thing happened is a detail of its row, not the order of the page.
// Nothing here draws; inbox.dart does.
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

  /// What it asks of the person. Anything that is only news, a kind
  /// added later too, is for reading.
  NoteSection get section => switch (this) {
    NoteKind.leave ||
    NoteKind.remote ||
    NoteKind.approval => NoteSection.waiting,
    NoteKind.taskLate || NoteKind.loanLate => NoteSection.overdue,
    NoteKind.taskToday || NoteKind.loanDue => NoteSection.today,
    NoteKind.payslip => NoteSection.news,
  };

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

/// What a notification asks of the person; the page's sections, in the
/// order they stand.
enum NoteSection { waiting, overdue, today, news }

/// A line of the inbox: one notification, or several about one subject
/// folded together.
class InboxEntry {
  const InboxEntry(this.notes, {this.folded = false});

  /// Never empty; the most pressing first.
  final List<Note> notes;

  /// Several, said as one line that counts them.
  final bool folded;

  NoteKind get kind => notes.first.kind;
  NoteSection get section => kind.section;
  DateTime get at => notes.first.at;

  /// The project a fold of tasks shares; empty for any other line.
  String get project => folded && kind.topic == NoteTopic.tasks
      ? InboxList.projectOf(notes.first)
      : '';

  /// Tells one line from another while the list is on screen. A fold
  /// keeps its key as its members come and go, so it stays open.
  String get key =>
      folded ? 'fold ${kind.name} $project' : '${kind.name} ${notes.first.id}';
}

class InboxList {
  InboxList._();

  /// This many requests of a kind, or repayments, are said in one line.
  static const bunchFrom = 3;

  /// This many tasks of one project are: two already read as a pair.
  static const projectFrom = 2;

  static DateTime day(DateTime at) => DateTime(at.year, at.month, at.day);

  /// Whole days from the day of [at] to today; never less than none.
  static int daysSince(DateTime at, DateTime now) {
    final days = DateTime.utc(
      now.year,
      now.month,
      now.day,
    ).difference(DateTime.utc(at.year, at.month, at.day)).inDays;
    return days < 0 ? 0 : days;
  }

  /// The project a task's notification belongs to; empty for one with
  /// no project and for anything that is not a task.
  static String projectOf(Note n) =>
      n.item is DueTask ? (n.item as DueTask).project.trim() : '';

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

  /// How many notifications each section holds under [topic]; a
  /// section with none is not there.
  static Map<NoteSection, int> sections(List<Note> notes, {NoteTopic? topic}) {
    final out = <NoteSection, int>{};
    for (final n in notes) {
      if (topic != null && n.kind.topic != topic) continue;
      out[n.kind.section] = (out[n.kind.section] ?? 0) + 1;
    }
    return out;
  }

  /// What a notification is folded with: its kind for a request or a
  /// repayment, its project for a task. Null for one that always
  /// stands alone.
  static (NoteKind, String)? _subject(Note n) {
    if (n.kind.topic == NoteTopic.tasks) {
      final project = projectOf(n);
      return project.isEmpty ? null : (n.kind, project);
    }
    return n.kind == NoteKind.payslip ? null : (n.kind, '');
  }

  /// The lines of the inbox from [notes], which are the newest first.
  /// They stand section by section; within the two that press, the one
  /// that has waited or been late the longest comes first. With no
  /// [topic] chosen, those about one subject become a single line where
  /// the most pressing of them stood, whatever days they are from:
  /// [bunchFrom] requests of a kind or repayments, [projectFrom] tasks
  /// of a project. With a topic chosen its notifications are listed one
  /// by one: whoever picked it is looking for them.
  static List<InboxEntry> entries(
    List<Note> notes, {
    NoteTopic? topic,
    int bunchFrom = InboxList.bunchFrom,
    int projectFrom = InboxList.projectFrom,
  }) {
    final out = <InboxEntry>[];
    for (final section in NoteSection.values) {
      final own = [
        for (final n in notes)
          if (n.kind.section == section &&
              (topic == null || n.kind.topic == topic))
            n,
      ];
      if (section == NoteSection.waiting || section == NoteSection.overdue) {
        // The oldest first; those of one moment keep the feed's order.
        final placed = own.indexed.toList()
          ..sort((a, b) {
            final order = a.$2.at.compareTo(b.$2.at);
            return order != 0 ? order : a.$1.compareTo(b.$1);
          });
        own
          ..clear()
          ..addAll([for (final (_, n) in placed) n]);
      }
      if (topic != null) {
        out.addAll([
          for (final n in own) InboxEntry([n]),
        ]);
        continue;
      }
      final groups = <(NoteKind, String), List<Note>>{};
      for (final n in own) {
        if (_subject(n) case final subject?) {
          groups.putIfAbsent(subject, () => []).add(n);
        }
      }
      for (final n in own) {
        final group = groups[_subject(n)];
        final from = n.kind.topic == NoteTopic.tasks ? projectFrom : bunchFrom;
        if (group == null || group.length < from) {
          out.add(InboxEntry([n]));
        } else if (identical(group.first, n)) {
          out.add(InboxEntry(group, folded: true));
        }
      }
    }
    return out;
  }

  /// Whether the line at [i] of a page's [rows] stands under a heading:
  /// the first of each section, and the first of every page, so a page
  /// that begins partway through a section still says which it is.
  static bool heads(List<InboxEntry> rows, int i) =>
      i <= 0 || rows[i - 1].section != rows[i].section;

  /// One page of [all]. The notifications are worked out on the phone
  /// from reads that each stop at a limit, so their pages are cut here
  /// and not asked of the server.
  static PageOf<InboxEntry> page(List<InboxEntry> all, PageAsk ask) =>
      PageOf(all.skip(ask.offset).take(ask.size).toList(), total: all.length);
}
