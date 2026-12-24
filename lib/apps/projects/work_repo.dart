// Work, as the phone lists it: the tasks that are mine, the projects, and
// a project's board. Reads go through the desktop's PmData.
import 'package:appwrite/models.dart' as aw;
import 'package:elvendb/apps/hr/keys.dart';
import 'package:elvendb/apps/projects/data.dart';
import 'package:elvendb/apps/projects/keys.dart';
import 'package:elvendb/apps/projects/tasks_repo.dart';
import 'package:elvendb/dev/demo.dart';

class WorkTask {
  WorkTask({
    required this.id,
    required this.title,
    required this.project,
    required this.status,
    this.due,
    this.assignee = '',
    this.stepsDone = 0,
    this.steps = 0,
    this.logged = 0,
    this.estimate = 0,
    this.milestone,
    this.row,
  });

  final String id;
  final String title;
  final String project;
  String status;
  final DateTime? due;
  final String assignee;
  final int stepsDone, steps;

  /// Hours logged on it and hours it was given.
  double logged, estimate;

  /// The milestone it belongs to, by id.
  String? milestone;
  final aw.Row? row;

  bool get open => status != 'done' && status != 'cancelled';

  /// late, today, week or later, counted from [today].
  String bucket(DateTime today) {
    final d = due;
    if (d == null) return 'later';
    final days =
        DateTime(
          d.year,
          d.month,
          d.day,
        ).difference(DateTime(today.year, today.month, today.day)).inHours ~/
        24;
    return days < 0
        ? 'late'
        : days == 0
        ? 'today'
        : days <= 7
        ? 'week'
        : 'later';
  }
}

class WorkProject {
  WorkProject({
    required this.id,
    required this.name,
    required this.progress,
    this.due,
    this.open = 0,
  });

  final String id;
  final String name;

  /// 0 to 100.
  final int progress;
  final DateTime? due;

  /// Tasks still open, where known.
  final int open;
}

class Work {
  Work({required this.tasks, required this.projects, this.linked = true});

  final List<WorkTask> tasks;
  final List<WorkProject> projects;

  /// Whether an admin has linked this person to an employee.
  final bool linked;
}

class WorkRepo {
  WorkRepo._();

  static WorkTask _task(aw.Row t, Map<String, String> names) => WorkTask(
    id: t.$id,
    title: PmData.title(t),
    project: names[PmData.projectId(t)] ?? '',
    status: PmData.status(t) ?? 'todo',
    due: PmData.due(t)?.toLocal(),
    assignee: PmData.assignee(t),
    logged: PmData.logged(t),
    estimate: PmData.estimate(t),
    milestone: PmData.milestoneId(t),
    row: t,
  );

  static Future<Work> load() async {
    if (kDemo) return Demo.read(() => Demo.work());
    final rows = await PmData.projects();
    final names = {for (final p in rows) p.$id: PmData.projectName(p)};
    final projects = [
      for (final p in rows)
        WorkProject(
          id: p.$id,
          name: PmData.projectName(p),
          progress: Hr.numberOf(p.data[PmData.p('progress')]).round(),
          due: Hr.dateOf(p.data[PmData.p('dueDate')])?.toLocal(),
        ),
    ];
    final me = await Hr.myEmployeeId(Pm.appId);
    if (me == null) return Work(tasks: [], projects: projects, linked: false);
    final seen = <String>{};
    final mine = [
      ...await PmData.tasks(assigneeId: me),
      ...await PmData.tasksAlsoOn(me),
    ];
    return Work(
      projects: projects,
      tasks: [
        for (final t in PmData.whole(mine))
          if (seen.add(t.$id) && PmData.isOpen(t)) _task(t, names),
      ],
    );
  }

  /// Every task of a project, for its board.
  static Future<List<WorkTask>> board(WorkProject project) async {
    if (kDemo) return Demo.read(() => Demo.board(project.id));
    final rows = await PmData.tasks(projectId: project.id);
    return [
      for (final t in PmData.whole(rows)) _task(t, {project.id: project.name}),
    ];
  }

  static Future<void> move(WorkTask task, String to) =>
      TasksRepo.setRowStatus(task.row, to);
}
