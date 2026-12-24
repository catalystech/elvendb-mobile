// One project as the phone shows it: what it is, what its tasks add up
// to, its milestones and its folder of files. Read the desktop's way, so
// the figures on both agree.
import 'package:appwrite/appwrite.dart';
import 'package:appwrite/models.dart' as aw;
import 'package:elvendb/apis/core.dart';
import 'package:elvendb/apps/hr/keys.dart';
import 'package:elvendb/apps/projects/data.dart';
import 'package:elvendb/apps/projects/keys.dart';
import 'package:elvendb/apps/projects/work_repo.dart';
import 'package:elvendb/base/files_repo.dart';
import 'package:elvendb/dev/demo.dart';
import 'package:elvendb/dev/demo_pm.dart';
import 'package:elvendb/models/storage.dart';

class Milestone {
  Milestone({
    required this.id,
    required this.name,
    this.due,
    this.done = false,
  });

  final String id;
  final String name;
  final DateTime? due;
  final bool done;
}

/// What a project's tasks add up to. Steps and cancelled tasks are not
/// among them, as on the desktop's project page.
class ProjectFigures {
  const ProjectFigures({
    required this.mix,
    required this.late,
    required this.logged,
    required this.estimate,
  });

  final TaskMix mix;

  /// Open tasks whose day has passed; one due today is not late.
  final int late;

  /// Hours logged and hours given, over the tasks.
  final double logged, estimate;

  static ProjectFigures of(List<WorkTask> tasks, DateTime today) {
    var late = 0;
    var logged = 0.0, estimate = 0.0;
    for (final t in tasks) {
      if (t.status == 'cancelled') continue;
      if (t.open && t.bucket(today) == 'late') late++;
      logged += t.logged;
      estimate += t.estimate;
    }
    return ProjectFigures(
      mix: TaskMix.of(tasks.map((t) => t.status)),
      late: late,
      logged: logged,
      estimate: estimate,
    );
  }

  /// The milestone to reach next: the one not done that is due soonest,
  /// those with no day last.
  static Milestone? next(List<Milestone> all) {
    Milestone? best;
    for (final m in all) {
      if (m.done) continue;
      if (best == null ||
          (m.due != null && (best.due == null || m.due!.isBefore(best.due!)))) {
        best = m;
      }
    }
    return best;
  }

  /// How a milestone's tasks stand.
  static TaskMix under(List<WorkTask> tasks, String milestone) => TaskMix.of([
    for (final t in tasks)
      if (t.milestone == milestone) t.status,
  ]);

  /// The folder a project's files are kept in. Worked out from the
  /// project's id, as the desktop does; it is stored nowhere.
  static String folder(String projectId) {
    final id = 'pf-$projectId';
    return id.length > 36 ? id.substring(0, 36) : id;
  }
}

class ProjectView {
  ProjectView({
    required this.id,
    required this.name,
    required this.tasks,
    this.status,
    this.statusLabel = '',
    this.start,
    this.due,
    this.budget = '',
    this.owner = '',
    this.milestones = const [],
    this.files = const [],
  });

  final String id;
  final String name;

  /// The project's state, and the workspace's own word for it (empty in
  /// the demo, where the page has the words).
  final String? status;
  final String statusLabel;
  final DateTime? start, due;

  /// The budget as money; empty when there is none.
  final String budget;

  /// Who leads it; empty when nobody is named.
  final String owner;
  final List<WorkTask> tasks;
  final List<Milestone> milestones;

  /// What is in the project's folder, newest first.
  final List<ElvenFile> files;
}

class ProjectRepo {
  ProjectRepo._();

  static Future<ProjectView> open(WorkProject project) async {
    if (kDemo) return Demo.read(() => DemoPm.project(project));
    final table = Pm.table(Pm.projects);
    final owner = PmData.p('owner');
    final row = await Core.instance.tablesDB.getRow(
      databaseId: Core.instance.db,
      tableId: table.$id,
      rowId: project.id,
      queries: [
        Query.select(['*', if (owner != null) '$owner.*']),
      ],
    );
    final name = PmData.projectName(row);
    // Without the link to a project every milestone would come back.
    final marks = PmData.m('project') == null
        ? const <aw.Row>[]
        : await PmData.milestonesOf(project.id);
    final tasks = await WorkRepo.board(
      WorkProject(id: project.id, name: name, progress: project.progress),
    );
    var files = const <ElvenFile>[];
    try {
      files = (await FilesRepo.list(ProjectFigures.folder(project.id))).files
        ..sort((a, b) => b.$createdAt.compareTo(a.$createdAt));
    } catch (_) {
      // A folder that cannot be read shows as empty.
    }
    final status = row.data[PmData.p('status')] as String?;
    final budget = row.data[PmData.p('budget')];
    return ProjectView(
      id: row.$id,
      name: name,
      status: status,
      statusLabel: Hr.label(table, PmData.p('status'), status),
      start: Hr.dateOf(row.data[PmData.p('startDate')])?.toLocal(),
      due: Hr.dateOf(row.data[PmData.p('dueDate')])?.toLocal(),
      budget: budget == null ? '' : Hr.money(table, PmData.p('budget'), budget),
      owner: owner == null ? '' : PmData.person(row.data[owner]),
      tasks: tasks,
      milestones: [
        for (final m in marks)
          Milestone(
            id: m.$id,
            name: '${m.data[PmData.m('name')] ?? ''}'.trim(),
            due: Hr.dateOf(m.data[PmData.m('dueDate')])?.toLocal(),
            done: m.data[PmData.m('done')] == true,
          ),
      ],
      files: files,
    );
  }
}
