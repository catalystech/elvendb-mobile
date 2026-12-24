// The rules behind the Projects extras on the phone: what typed time
// comes to, the day an entry is stored on, how a task's file cell is
// rewritten, and what a project's tasks add up to. The desktop keeps the
// same ones.
import 'package:elvendb/apps/projects/project_repo.dart';
import 'package:elvendb/apps/projects/settings.dart';
import 'package:elvendb/apps/projects/tasks_repo.dart';
import 'package:elvendb/apps/projects/work_repo.dart';
import 'package:elvendb/l10n/l10n.dart';
import 'package:flutter/widgets.dart' show Locale;
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('typed time', () {
    const set = PmSettings(); // rounds to 15 minutes
    expect(LogTime.hours('1', '', set), 1);
    expect(LogTime.hours('1', '30', set), 1.5);
    expect(LogTime.hours('', '45', set), .75);
    expect(LogTime.hours('1.5', '', set), 1.5);
    expect(LogTime.hours('1,5', '', set), 1.5);
    expect(LogTime.hours(' 2 ', ' 15 ', set), 2.25);
    // Not a time, nothing, or more than a day.
    expect(LogTime.hours('', '', set), null);
    expect(LogTime.hours('0', '0', set), null);
    expect(LogTime.hours('abc', '', set), null);
    expect(LogTime.hours('1', '60', set), null);
    expect(LogTime.hours('1', '1.5', set), null);
    expect(LogTime.hours('-1', '', set), null);
    expect(LogTime.hours('24', '', set), 24);
    expect(LogTime.hours('24', '1', set), null);
  });

  test('typed time is rounded to the workspace step', () {
    const quarter = PmSettings();
    expect(LogTime.hours('1', '20', quarter), 1.25);
    expect(LogTime.hours('1', '25', quarter), 1.5);
    // Never less than one step.
    expect(LogTime.hours('', '3', quarter), .25);
    const minute = PmSettings(roundTo: 1);
    expect(LogTime.hours('', '7', minute), closeTo(7 / 60, 1e-9));
    const hour = PmSettings(roundTo: 60);
    expect(LogTime.hours('1', '20', hour), 1);
    expect(LogTime.hours('23', '50', hour), 24);
    const six = PmSettings(roundTo: 6);
    expect(LogTime.hours('', '10', six), closeTo(.2, 1e-9));
  });

  test('time as words', () {
    final en = lookupS(const Locale('en'));
    expect(LogTime.text(.75, en), '45 min');
    expect(LogTime.text(2, en), '2 h');
    expect(LogTime.text(1.5, en), '1 h 30 min');
    expect(LogTime.text(1.5, lookupS(const Locale('zh'))), '1 小时 30 分钟');
  });

  test('the day an entry is stored on', () {
    // Midnight on the phone's own clock, written with no zone, exactly
    // as the desktop writes it.
    final day = LogTime.day(DateTime(2026, 12, 23, 15, 40));
    expect(day, DateTime(2026, 12, 23));
    expect(day.isUtc, false);
    expect(day.toIso8601String(), '2026-12-23T00:00:00.000');
    // Read back as the server returns it: taken as UTC, shown on the
    // local day. East of UTC that is the day written; west of it, the
    // day before, on the desktop too.
    final stored = DateTime.utc(2026, 12, 23);
    final local = stored.toLocal();
    expect(
      LogTime.read(stored.toIso8601String()),
      DateTime(local.year, local.month, local.day),
    );
    expect(LogTime.read(null), null);
    expect(LogTime.read('soon'), null);
  });

  test('a task\'s file cell', () {
    expect(Attachments.ids(null), <String>[]);
    expect(Attachments.ids('a'), <String>[]);
    expect(Attachments.ids(['a', null, '', 7]), ['a', '7']);
    expect(Attachments.added(null, 'a'), ['a']);
    expect(Attachments.added(['a', 'b'], 'c'), ['a', 'b', 'c']);
    // Never twice.
    expect(Attachments.added(['a', 'b'], 'a'), ['a', 'b']);
    expect(Attachments.removed(['a', 'b', 'c'], 'b'), ['a', 'c']);
    expect(Attachments.removed(['a'], 'x'), ['a']);
    expect(Attachments.removed(null, 'x'), <String>[]);
  });

  WorkTask task(
    String status, {
    DateTime? due,
    double logged = 0,
    double estimate = 0,
    String? milestone,
  }) => WorkTask(
    id: status,
    title: '',
    project: '',
    status: status,
    due: due,
    logged: logged,
    estimate: estimate,
    milestone: milestone,
  );

  test('a project\'s figures', () {
    final today = DateTime(2026, 12, 23, 9);
    final f = ProjectFigures.of([
      task('todo', due: DateTime(2026, 12, 22), logged: 1, estimate: 2),
      task('inProgress', due: DateTime(2026, 12, 23), logged: 2.5),
      task('review', logged: .5, estimate: 4, milestone: 'm'),
      task('done', due: DateTime(2026, 12, 1), logged: 3, estimate: 3),
      task('cancelled', due: DateTime(2026, 12, 1), logged: 9, estimate: 9),
    ], today);
    expect(f.mix.total, 4);
    expect(f.mix.done, 1);
    expect(f.mix.percent, 25);
    // Due today is not late; done and cancelled never are.
    expect(f.late, 1);
    expect(f.logged, 7);
    expect(f.estimate, 9);
    expect(ProjectFigures.of([], today).mix.percent, 0);
  });

  test('milestones', () {
    final a = Milestone(id: 'a', name: 'a', due: DateTime(2027, 1, 8));
    final b = Milestone(id: 'b', name: 'b', due: DateTime(2026, 12, 24));
    final c = Milestone(id: 'c', name: 'c');
    final d = Milestone(
      id: 'd',
      name: 'd',
      due: DateTime(2026, 12, 1),
      done: true,
    );
    expect(ProjectFigures.next([a, b, c, d])?.id, 'b');
    expect(ProjectFigures.next([c, a])?.id, 'a');
    expect(ProjectFigures.next([c])?.id, 'c');
    expect(ProjectFigures.next([d]), null);
    final mix = ProjectFigures.under([
      task('done', milestone: 'a'),
      task('todo', milestone: 'a'),
      task('done', milestone: 'b'),
      task('cancelled', milestone: 'a'),
    ], 'a');
    expect((mix.done, mix.total), (1, 2));
  });

  test('a project\'s folder', () {
    expect(ProjectFigures.folder('abc'), 'pf-abc');
    expect(ProjectFigures.folder('x' * 36).length, 36);
  });
}
