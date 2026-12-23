import 'dart:convert';

// A task as the phone shows it, and the few things done to one from a
// phone: tick a step, change status, comment, log time. Reads and writes
// go through the desktop's PmData, so both apps keep the same sums.
import 'package:shared_preferences/shared_preferences.dart';
import 'package:appwrite/appwrite.dart';
import 'package:appwrite/models.dart' as aw;
import 'package:elvendb/apis/core.dart';
import 'package:elvendb/apps/helpers/access.dart';
import 'package:elvendb/apps/hr/keys.dart';
import 'package:elvendb/apps/projects/data.dart';
import 'package:elvendb/apps/projects/keys.dart';
import 'package:elvendb/dev/demo.dart';
import 'package:flutter/foundation.dart';

class TaskStep {
  TaskStep({
    required this.id,
    required this.title,
    required this.done,
    this.row,
  });

  final String id;
  final String title;
  bool done;
  final aw.Row? row;
}

class TaskComment {
  TaskComment({required this.who, required this.at, required this.body});

  final String who;
  final DateTime at;
  final String body;
}

class TaskDetail {
  TaskDetail({
    required this.id,
    required this.title,
    required this.project,
    required this.status,
    required this.steps,
    required this.comments,
    this.due,
    this.logged = 0,
    this.canEdit = true,
    this.row,
  });

  final String id;
  final String title;
  final String project;
  String status;
  final DateTime? due;

  /// Hours logged on the task.
  double logged;
  final List<TaskStep> steps;
  final List<TaskComment> comments;
  final bool canEdit;
  final aw.Row? row;
}

class TasksRepo {
  TasksRepo._();

  static Future<TaskDetail> open(String id) async {
    if (kDemo) return Demo.task(id);
    final table = Pm.table(Pm.tasks);
    final row = await Core.instance.tablesDB.getRow(
      databaseId: Core.instance.db,
      tableId: table.$id,
      rowId: id,
      queries: [Query.select(PmData.withPeople)],
    );
    final parent = PmData.t('parent');
    final position = PmData.t('position');
    final steps = parent == null
        ? const <aw.Row>[]
        : await PmData.quiet(table, [
            Query.equal(parent, id),
            if (position != null) Query.orderAsc(position),
            Query.limit(200),
          ]);

    String? c(String key) => Pm.col(PmData.comments, key);
    final comments = c('task') == null
        ? const <aw.Row>[]
        : await PmData.quiet(Pm.tableOrNull(PmData.comments), [
            Query.equal(c('task')!, id),
            Query.select(['*', if (c('author') != null) '${c('author')}.*']),
            Query.orderAsc(r'$createdAt'),
            Query.limit(200),
          ]);

    var project = '';
    final projectId = PmData.projectId(row);
    if (projectId != null) {
      try {
        project = PmData.projectName(
          await Core.instance.tablesDB.getRow(
            databaseId: Core.instance.db,
            tableId: Pm.table(Pm.projects).$id,
            rowId: projectId,
          ),
        );
      } catch (_) {}
    }

    var canEdit = false;
    try {
      canEdit = AppAccessHelper.instance.canUpdate(table.$id, row.data);
    } catch (_) {}

    return TaskDetail(
      id: row.$id,
      title: PmData.title(row),
      project: project,
      status: PmData.status(row) ?? 'todo',
      due: PmData.due(row)?.toLocal(),
      logged: PmData.logged(row),
      canEdit: canEdit,
      row: row,
      steps: [
        for (final s in steps)
          if (PmData.status(s) != 'cancelled')
            TaskStep(
              id: s.$id,
              title: PmData.title(s),
              done: PmData.status(s) == 'done',
              row: s,
            ),
      ],
      comments: [
        for (final r in comments)
          TaskComment(
            who: PmData.person(r.data[c('author')]),
            at: DateTime.parse(r.$createdAt).toLocal(),
            body: '${r.data[c('body')] ?? ''}',
          ),
      ],
    );
  }

  /// Sets the status of a task or step [row], with its completion time,
  /// then works out its project's progress again.
  static Future<void> _status(aw.Row? row, String to) async {
    if (kDemo || row == null) return;
    final status = PmData.t('status')!;
    final completedAt = PmData.t('completedAt');
    await PmData.update(Pm.tasks, row.$id, {
      status: to,
      ?completedAt: to == 'done' ? DateTime.now().toIso8601String() : null,
    });
    row.data[status] = to;
    final projectId = PmData.projectId(row);
    if (projectId != null) Pm.refreshProgress(projectId).catchError((_) {});
  }

  static Future<void> setRowStatus(aw.Row? row, String to) => _status(row, to);

  static Future<void> setStatus(TaskDetail task, String to) =>
      _status(task.row, to);

  static Future<void> tick(TaskStep step, bool done) =>
      _status(step.row, done ? 'done' : 'todo');

  /// Adds a comment and gives it back as it will read.
  static Future<TaskComment> comment(TaskDetail task, String body) async {
    final me = Core.instance.current?.displayName ?? '';
    if (!kDemo) {
      String? c(String key) => Pm.col(PmData.comments, key);
      final author = await Hr.myEmployeeId(Pm.appId);
      await PmData.create(PmData.comments, {
        if (c('task') != null) c('task')!: task.id,
        if (c('author') != null && author != null) c('author')!: author,
        if (c('body') != null) c('body')!: body,
      });
    }
    return TaskComment(who: me, at: DateTime.now(), body: body);
  }

  /// Logs [hours] on the task for today.
  static Future<void> logTime(String taskId, double hours) async {
    if (kDemo) return;
    await PmData.logTime(
      taskId: taskId,
      hours: hours,
      date: DateTime.now(),
      employeeId: await Hr.myEmployeeId(Pm.appId),
    );
  }

  /// The words for a status, as the workspace named them.
  static String statusLabel(String status) {
    if (kDemo) return status;
    return Hr.label(Pm.table(Pm.tasks), PmData.t('status'), status);
  }
}

/// The timer. One task is timed at a time; it runs until stopped. What
/// is running is kept on the phone, so closing the app or leaving the
/// page does not lose it: the time is counted from when it started.
class TaskTimer {
  TaskTimer._();

  /// The task being timed (id, title) and when it started.
  static final running = ValueNotifier<(String, String, DateTime)?>(null);

  static bool isOn(String taskId) => running.value?.$1 == taskId;

  // One timer per person per workspace.
  static String? get _key {
    try {
      final me = Core.instance.current?.$id;
      return me == null ? null : 'timer.${Core.instance.db}.$me';
    } catch (_) {
      return null;
    }
  }

  /// Picks up a timer left running, after sign-in or a restart.
  static Future<void> restore() async {
    final key = _key;
    if (key == null) return;
    (String, String, DateTime)? found;
    try {
      final raw = (await SharedPreferences.getInstance()).getString(key);
      if (raw != null) {
        final v = jsonDecode(raw) as List;
        final at = DateTime.tryParse('${v[2]}');
        if (at != null && !at.isAfter(DateTime.now())) {
          found = ('${v[0]}', '${v[1]}', at);
        }
      }
    } catch (_) {
      // An unreadable note is the same as none.
    }
    if (key == _key) running.value = found;
  }

  static Future<void> _keep() async {
    final key = _key;
    if (key == null) return;
    final now = running.value;
    try {
      final prefs = await SharedPreferences.getInstance();
      if (now == null) {
        await prefs.remove(key);
      } else {
        await prefs.setString(
          key,
          jsonEncode([now.$1, now.$2, now.$3.toIso8601String()]),
        );
      }
    } catch (_) {
      // The timer still runs for as long as the app stays open.
    }
  }

  static void start(String id, String title) {
    running.value = (id, title, DateTime.now());
    _keep();
  }

  static Duration? stop() {
    final was = running.value;
    if (was == null) return null;
    running.value = null;
    _keep();
    return DateTime.now().difference(was.$3);
  }

  /// 1:42:08
  static String clock(Duration d) {
    String two(int n) => n.toString().padLeft(2, '0');
    return '${d.inHours}:${two(d.inMinutes % 60)}:${two(d.inSeconds % 60)}';
  }
}
