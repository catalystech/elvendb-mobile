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
import 'package:elvendb/apps/helpers/permission_resolver.dart';
import 'package:elvendb/apps/projects/keys.dart';
import 'package:elvendb/apps/projects/settings.dart';
import 'package:elvendb/base/files_repo.dart';
import 'package:elvendb/dev/demo.dart';
import 'package:elvendb/dev/demo_pm.dart';
import 'package:elvendb/l10n/l10n.dart';
import 'package:elvendb/models/roles.dart' as roles;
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

/// Time someone logged on a task.
class TimeEntry {
  TimeEntry({required this.day, required this.hours, this.note = ''});

  final DateTime day;
  final double hours;
  final String note;
}

/// Time typed in by hand, as the hours that get logged.
class LogTime {
  LogTime._();

  /// The most one entry may hold, as on the desktop.
  static const most = 24.0;

  /// What was typed as hours and minutes, rounded to the workspace's
  /// step; null when it is not a time, is nothing, or is over a day.
  /// Hours may carry a fraction ("1.5", "1,5"); minutes are whole.
  static double? hours(String hours, String minutes, PmSettings set) {
    final h = hours.trim().replaceAll(',', '.');
    final m = minutes.trim();
    if (h.isEmpty && m.isEmpty) return null;
    final whole = h.isEmpty ? 0.0 : double.tryParse(h);
    final part = m.isEmpty ? 0 : int.tryParse(m);
    if (whole == null || part == null) return null;
    if (whole < 0 || part < 0 || part > 59) return null;
    final typed = whole + part / 60;
    if (typed <= 0 || typed > most) return null;
    final rounded = set.rounded(Duration(seconds: (typed * 3600).round()));
    return rounded > most ? most : rounded;
  }

  /// 45 min, 2 h, 1 h 30 min.
  static String text(double hours, S s) {
    final m = (hours * 60).round();
    if (m < 60) return s.pmMin(m);
    return m % 60 == 0 ? s.pmHr(m ~/ 60) : s.pmHrMin(m ~/ 60, m % 60);
  }

  /// The day as it is stored: midnight on the phone's own clock, written
  /// with no zone. The desktop writes it the same way, so the two agree.
  static DateTime day(DateTime picked) => PmData.day(picked);

  /// The day a stored entry is shown on, read back the desktop's way.
  static DateTime? read(Object? stored) {
    final at = Hr.dateOf(stored)?.toLocal();
    return at == null ? null : PmData.day(at);
  }
}

/// The files a task holds: its cell is a list of file ids, in the order
/// they were added, and is always written whole.
class Attachments {
  Attachments._();

  static List<String> ids(Object? cell) => [
    if (cell is List)
      for (final x in cell)
        if (x != null && '$x'.isNotEmpty) '$x',
  ];

  static List<String> added(Object? cell, String id) {
    final now = ids(cell);
    return now.contains(id) ? now : [...now, id];
  }

  static List<String> removed(Object? cell, String id) => [
    for (final x in ids(cell))
      if (x != id) x,
  ];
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
    this.estimate = 0,
    this.canEdit = true,
    this.canLog = true,
    this.canAttach = true,
    this.files,
    this.folder,
    List<TimeEntry>? entries,
    this.row,
  }) : entries = entries ?? [];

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

  /// Hours the task was given; 0 when it has no estimate.
  double estimate;

  /// Whether this person may log time: the timer and logging by hand.
  final bool canLog;

  /// Time logged on the task, newest day first.
  final List<TimeEntry> entries;

  /// The ids of the files on the task; null when the workspace's tasks
  /// hold no files, or this person may not see them.
  List<String>? files;

  /// Whether files may be added and removed.
  final bool canAttach;

  /// The folder the task's files are kept in.
  final String? folder;
  final aw.Row? row;
}

class TasksRepo {
  TasksRepo._();

  /// The most time entries read for one task.
  static const entryLimit = 500;

  static Future<TaskDetail> open(String id) async {
    if (kDemo) return Demo.read(() => DemoPm.task(id));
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

    // Time: anyone who may add an entry may log, whatever they may do
    // to the task itself.
    final time = Pm.tableOrNull(Pm.timeEntries);
    var canLog = false;
    try {
      canLog = time != null && AppAccessHelper.instance.canCreate(time.$id);
    } catch (_) {}
    final logs = time == null || PmData.e('task') == null
        ? const <aw.Row>[]
        : await PmData.timeEntries(taskId: id);

    // Files: a column of the task, so changing them is changing the task.
    final held = PmData.t('attachments');
    List<String>? files;
    String? folder;
    var canAttach = false;
    if (held != null) {
      try {
        final rules = PermissionResolver.instance;
        if (!rules.columnDenied(table.$id, held, roles.Action.view)) {
          files = Attachments.ids(row.data[held]);
          folder = table.getColumnByKey(held).bucket;
          canAttach =
              canEdit &&
              !rules.columnDenied(table.$id, held, roles.Action.update);
        }
      } catch (_) {}
    }

    return TaskDetail(
      id: row.$id,
      title: PmData.title(row),
      project: project,
      status: PmData.status(row) ?? 'todo',
      due: PmData.due(row)?.toLocal(),
      logged: PmData.logged(row),
      estimate: PmData.estimate(row),
      canEdit: canEdit,
      canLog: canLog,
      canAttach: canAttach,
      files: files,
      folder: folder,
      entries: [
        for (final r in logs)
          if (LogTime.read(r.data[PmData.e('date')]) case final day?)
            TimeEntry(
              day: day,
              hours: Hr.numberOf(r.data[PmData.e('hours')]),
              note: '${r.data[PmData.e('notes')] ?? ''}'.trim(),
            ),
      ],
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

  /// Logs the [hours] a timer ran on the task, for today. Stored the
  /// same way as time typed in by hand, so both read back on one day.
  static Future<void> logTime(TaskDetail task, double hours) =>
      logByHand(task, hours, DateTime.now());

  /// Logs [hours] typed in by hand for [day], billable or not as the
  /// workspace has set, the way the desktop's own dialog does.
  static Future<void> logByHand(
    TaskDetail task,
    double hours,
    DateTime day, {
    String note = '',
  }) async {
    if (kDemo) return DemoPm.log(task, hours, LogTime.day(day), note);
    await PmData.logTime(
      taskId: task.id,
      hours: hours,
      date: LogTime.day(day),
      employeeId: await Hr.myEmployeeId(Pm.appId),
      billable: PmSettings.current.billable,
      notes: note,
    );
  }

  // The task's files as the server has them now. The cell is written
  // whole, so a list read a while ago could drop what someone just added.
  static Future<Object?> _held(String taskId, String column) async {
    final row = await Core.instance.tablesDB.getRow(
      databaseId: Core.instance.db,
      tableId: Pm.table(Pm.tasks).$id,
      rowId: taskId,
      queries: [
        Query.select([column]),
      ],
    );
    return row.data[column];
  }

  /// Puts the uploaded file [fileId] on the task. If the task cannot be
  /// saved the file is taken away again, so none is left that nothing
  /// holds.
  static Future<void> attach(TaskDetail task, String fileId) async {
    if (kDemo) {
      task.files = Attachments.added(task.files, fileId);
      return;
    }
    try {
      final column = PmData.t('attachments')!;
      final now = Attachments.added(await _held(task.id, column), fileId);
      await PmData.update(Pm.tasks, task.id, {column: now});
      task.files = now;
    } catch (_) {
      FilesRepo.remove(fileId);
      rethrow;
    }
  }

  /// Takes the file [fileId] off the task, then deletes it. The task
  /// first: an id with no file behind it is worse than a file kept a
  /// moment longer.
  static Future<void> detach(TaskDetail task, String fileId) async {
    if (!kDemo) {
      final column = PmData.t('attachments')!;
      final now = Attachments.removed(await _held(task.id, column), fileId);
      await PmData.update(Pm.tasks, task.id, {column: now});
      task.files = now;
    } else {
      task.files = Attachments.removed(task.files, fileId);
    }
    FilesRepo.remove(fileId);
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
