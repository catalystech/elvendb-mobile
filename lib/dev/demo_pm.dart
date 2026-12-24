// The demo's projects, seen closer: each project's page, the time logged
// on a task and the files it holds. It builds on the tasks and projects
// in demo.dart. Nothing here is reachable in a normal build.
import 'package:elvendb/apps/projects/project_repo.dart';
import 'package:elvendb/apps/projects/tasks_repo.dart';
import 'package:elvendb/apps/projects/work_repo.dart';
import 'package:elvendb/dev/demo.dart';
import 'package:elvendb/models/storage.dart';

class DemoPm {
  DemoPm._();

  // Hours logged, hours given and the milestone, by task id.
  static const _sums = <String, (double, double, String?)>{
    '1': (2.5, 6, 'm1'),
    '2': (0, 3, 'n1'),
    '3': (0, 1, 'm2'),
    '4': (5, 4, 'm2'),
    '5': (0, 2, 'm3'),
    '6': (3, 3, 'm1'),
    '7': (7.5, 8, 'm1'),
    '8': (1.5, 4, 'n1'),
    '9': (0, 6, 'n2'),
  };

  // The catalogue's tasks: demo.dart has none for it.
  static final _catalogue = <WorkTask>[
    for (final (i, (title, who, status, day)) in const [
      ('Proof the price pages', '李娜', 'review', 29),
      ('Shoot the lighting range', '赵敏', 'done', 4),
      ('Write the product notes', '李娜', 'done', 8),
      ('Translate to English', '王丽', 'done', 11),
      ('Lay out the cover', '赵敏', 'done', 12),
      ('Check barcodes', '陈伟', 'done', 15),
      ('Book the printer', '陈伟', 'done', 16),
      ('Approve the paper stock', '陈伟', 'done', 18),
    ].indexed)
      WorkTask(
        id: 'c${i + 1}',
        title: title,
        project: 'Spring Catalogue',
        status: status,
        due: DateTime(2026, 12, day),
        assignee: who,
        logged: i == 0 ? 1.5 : 2 + i * .5,
        estimate: 3,
        milestone: i == 0 || i > 5 ? 'k2' : 'k1',
      ),
  ];

  // State, first day, budget and who leads, by project id.
  static final _more = <String, (String, DateTime, String, String)>{
    'p1': ('active', DateTime(2026, 11, 9), '¥480,000.00', '陈伟'),
    'p2': ('planning', DateTime(2026, 12, 14), '¥65,000.00', '王丽'),
    'p3': ('active', DateTime(2026, 10, 12), '', '李娜'),
  };

  static final _milestones = <String, List<Milestone>>{
    'p1': [
      Milestone(
        id: 'm1',
        name: 'Survey signed off',
        due: DateTime(2026, 12, 24),
      ),
      Milestone(id: 'm2', name: 'Racking in', due: DateTime(2027, 1, 8)),
      Milestone(id: 'm3', name: 'Handover', due: DateTime(2027, 1, 20)),
    ],
    'p2': [
      Milestone(id: 'n1', name: 'Plan agreed', due: DateTime(2027, 1, 9)),
      Milestone(id: 'n2', name: 'Moving day', due: DateTime(2027, 2, 13)),
    ],
    'p3': [
      Milestone(
        id: 'k1',
        name: 'Artwork complete',
        due: DateTime(2026, 12, 18),
        done: true,
      ),
      Milestone(id: 'k2', name: 'To the printer', due: DateTime(2026, 12, 31)),
    ],
  };

  static ElvenFile _file(
    String id,
    String name,
    String mime,
    int size,
    int day,
  ) => ElvenFile(
    $id: id,
    fuid: id,
    name: name,
    ext: name.split('.').last,
    mime: mime,
    size: size,
    createdBy: 'demo',
    $createdAt: DateTime(2026, 12, day),
    $updatedAt: DateTime(2026, 12, day),
  );

  static final _files = <String, List<ElvenFile>>{
    'p1': [
      _file('pf-1', 'Bay 2 photos.jpg', 'image/jpeg', 2936012, 22),
      _file('pf-2', 'Racking layout v3.pdf', 'application/pdf', 1524000, 19),
      _file('pf-3', 'Landlord notes.txt', 'text/plain', 2210, 16),
      _file('pf-4', 'Lease 浦东仓库.pdf', 'application/pdf', 884736, 2),
    ],
    'p3': [_file('pf-5', 'Cover draft.jpg', 'image/jpeg', 4194304, 12)],
  };

  static Future<ProjectView> project(WorkProject p) async {
    await Future<void>.delayed(const Duration(milliseconds: 220));
    final tasks = p.id == 'p3' ? _catalogue : Demo.board(p.id);
    for (final t in tasks) {
      final sums = _sums[t.id];
      if (sums == null) continue;
      // The task page may have logged more since; it keeps the total.
      t.logged = _seen[t.id]?.logged ?? sums.$1;
      t.estimate = sums.$2;
      t.milestone = sums.$3;
    }
    final more = _more[p.id]!;
    return ProjectView(
      id: p.id,
      name: p.name,
      status: more.$1,
      start: more.$2,
      due: p.due,
      budget: more.$3,
      owner: more.$4,
      tasks: tasks,
      milestones: _milestones[p.id] ?? const [],
      files: _files[p.id] ?? const [],
    );
  }

  static final _seen = <String, TaskDetail>{};

  /// A task with its time and its files. The same one each time, so
  /// what is logged or attached in the demo stays.
  static TaskDetail task(String id) => _seen.putIfAbsent(id, () {
    final TaskDetail t;
    if (id.startsWith('c')) {
      final from = _catalogue.firstWhere((x) => x.id == id);
      t = TaskDetail(
        id: id,
        title: from.title,
        project: from.project,
        status: from.status,
        due: from.due,
        logged: from.logged,
        steps: [],
        comments: [],
      );
    } else {
      t = Demo.task(id);
    }
    final sums = _sums[id];
    if (sums != null) {
      t.logged = sums.$1;
      t.estimate = sums.$2;
    }
    if (id == '1') {
      t.entries.addAll([
        TimeEntry(
          day: DateTime(2026, 12, 22),
          hours: 1.5,
          note: 'Walked the site with the landlord',
        ),
        TimeEntry(
          day: DateTime(2026, 12, 21),
          hours: 1,
          note: 'Loading bay photos',
        ),
      ]);
    } else if (t.logged > 0) {
      t.entries.add(TimeEntry(day: DateTime(2026, 12, 18), hours: t.logged));
    }
    // Files that the demo's own storage knows, so they open.
    t.files = id == '1' ? ['file-6', 'file-10'] : [];
    return t;
  });

  static Future<void> log(
    TaskDetail task,
    double hours,
    DateTime day,
    String note,
  ) async {
    await Future<void>.delayed(const Duration(milliseconds: 400));
    task.entries
      ..add(TimeEntry(day: day, hours: hours, note: note.trim()))
      ..sort((a, b) => b.day.compareTo(a.day));
    task.logged += hours;
  }
}
