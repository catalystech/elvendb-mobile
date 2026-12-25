// Project Management: reading the app's rows and the small sums the pages
// share (who a task is with, how late it is, what a project's tasks add up
// to by state).
import 'package:elvendb/apps/shared/person_name.dart';
import 'package:appwrite/appwrite.dart';
import 'package:appwrite/models.dart' as aw;
import 'package:elvendb/apis/core.dart';
import 'package:elvendb/apps/hr/keys.dart';
import 'package:elvendb/apps/hr/pages/data.dart' show PeopleSearch;
import 'package:elvendb/apps/projects/keys.dart';
import 'package:elvendb/apps/projects/settings.dart';
import 'package:elvendb/apps/shared/employee_photos.dart';
import 'package:elvendb/apps/shared/employees.dart';
import 'package:elvendb/models/db.dart';

import 'dart:ui' show Color;

/// How many of a set of tasks stand in each state.
class TaskMix {
  const TaskMix({
    this.todo = 0,
    this.doing = 0,
    this.review = 0,
    this.done = 0,
  });
  final int todo;
  final int doing;
  final int review;
  final int done;

  int get total => todo + doing + review + done;
  int get open => total - done;
  int get percent => total == 0 ? 0 : (done * 100 / total).round();

  /// Cancelled tasks are left out; an unknown state counts as to do.
  static TaskMix of(Iterable<String?> statuses) {
    var todo = 0, doing = 0, review = 0, done = 0;
    for (final s in statuses) {
      switch (s) {
        case 'cancelled':
          break;
        case 'done':
          done++;
        case 'review':
          review++;
        case 'inProgress':
          doing++;
        default:
          todo++;
      }
    }
    return TaskMix(todo: todo, doing: doing, review: review, done: done);
  }
}

class PmData {
  PmData._();

  static const milestones = 'milestones';
  static const comments = 'taskComments';

  static const stateColors = {
    'todo': Color(0xFF94A3B8),
    'inProgress': Color(0xFF2563EB),
    'review': Color(0xFF7C3AED),
    'done': Color(0xFF047857),
  };

  static const priorityColors = {
    'urgent': Color(0xFFB91C1C),
    'high': Color(0xFFD14343),
    'medium': Color(0xFFB45309),
    'low': Color(0xFF6B7280),
  };

  static const projectColors = [
    Color(0xFF4338CA),
    Color(0xFF0F766E),
    Color(0xFFB45309),
    Color(0xFFBE185D),
    Color(0xFF1D4ED8),
    Color(0xFF6D28D9),
  ];

  /// A project's colour: the one chosen for it, or else one from its
  /// id, always the same for the same project.
  static Color colorOf(String projectId) {
    final chosen = PmSettings.current.colors[projectId];
    if (chosen != null) return Color(chosen);
    var sum = 0;
    for (final c in projectId.codeUnits) {
      sum = (sum * 31 + c) & 0x7fffffff;
    }
    return projectColors[sum % projectColors.length];
  }

  static String? p(String c) => Pm.col(Pm.projects, c);
  static String? t(String c) => Pm.col(Pm.tasks, c);
  static String? m(String c) => Pm.col(milestones, c);
  static String? e(String c) => Pm.col(Pm.timeEntries, c);

  static DBTable? get employees => Pm.tableOrNull(Employees.tableKey);

  /// The client's column for [appColumn] of the employees table.
  static String? emp(String appColumn) {
    final table = employees;
    return table == null ? null : Employees.column(table.$id, appColumn);
  }

  /// A person's name from an employee row, or a relation holding one.
  static String person(Object? value) {
    final data = switch (value) {
      aw.Row row => row.data,
      Map map => map,
      _ => null,
    };
    if (data == null) return '';
    String at(String c) => '${data[emp(c)] ?? ''}'.trim();
    final full = at('fullname');
    final name = full.isNotEmpty
        ? full
        : PersonName.join(at('firstname'), at('lastname'));
    // So a disc drawn from this name finds the person's picture.
    EmployeePhotos.noteRow(value, name);
    return name;
  }

  // ── a project ────────────────────────────────────────────────────────

  static String projectName(aw.Row project) =>
      '${project.data[p('name')] ?? ''}'.trim();

  /// The project's code, or one made from its name ("Loan app" → "LA").
  static String projectCode(aw.Row project) {
    final code = '${project.data[p('code')] ?? ''}'.trim();
    return code.isNotEmpty ? code.toUpperCase() : codeFor(projectName(project));
  }

  /// A short code for a project called [name]: the first letters of its
  /// words, or the start of a single word; three letters at most.
  static String codeFor(String name) {
    final words = name
        .trim()
        .split(RegExp(r'[^\p{L}\p{N}]+', unicode: true))
        .where((w) => w.isNotEmpty)
        .toList();
    if (words.isEmpty) return '';
    final code = words.length == 1
        ? words.first.substring(0, words.first.length.clamp(0, 3))
        : words.take(3).map((w) => w[0]).join();
    return code.toUpperCase();
  }

  // ── a task ───────────────────────────────────────────────────────────

  static String title(aw.Row task) => '${task.data[t('title')] ?? ''}'.trim();
  static String? status(aw.Row task) => task.data[t('status')] as String?;
  static String? priority(aw.Row task) => task.data[t('priority')] as String?;
  static DateTime? due(aw.Row task) =>
      Hr.dateOf(task.data[t('dueDate')])?.toLocal();
  static DateTime? start(aw.Row task) =>
      Hr.dateOf(task.data[t('startDate')])?.toLocal();
  static String? projectId(aw.Row task) => Hr.idOf(task.data[t('project')]);
  static String? milestoneId(aw.Row task) => Hr.idOf(task.data[t('milestone')]);
  static String? assigneeId(aw.Row task) => Hr.idOf(task.data[t('assignee')]);
  static String assignee(aw.Row task) => person(task.data[t('assignee')]);

  /// A step of another task: it shows on that task, not as one of its
  /// own on boards, lists, timelines or in the counts.
  static bool isStep(aw.Row task) => parentId(task) != null;

  /// [rows] without the steps.
  static List<aw.Row> whole(List<aw.Row> rows) => [
    for (final r in rows)
      if (!isStep(r)) r,
  ];

  static String? parentId(aw.Row task) {
    final id = '${task.data[t('parent')] ?? ''}'.trim();
    return id.isEmpty ? null : id;
  }

  static double estimate(aw.Row task) =>
      Hr.numberOf(task.data[t('estimateHours')]);
  static double logged(aw.Row task) => Hr.numberOf(task.data[t('loggedHours')]);

  static bool isOpen(aw.Row task) =>
      status(task) != 'done' && status(task) != 'cancelled';

  static DateTime day(DateTime d) => DateTime(d.year, d.month, d.day);

  /// Open and due before [today].
  static bool isLate(aw.Row task, DateTime today) {
    final d = due(task);
    return isOpen(task) && d != null && day(d).isBefore(day(today));
  }

  /// Whole days from [today] to [date]; negative when it has passed.
  static int daysTo(DateTime date, DateTime today) => DateTime.utc(
    date.year,
    date.month,
    date.day,
  ).difference(DateTime.utc(today.year, today.month, today.day)).inDays;

  /// Where an open task belongs on My tasks: late, today, week or later.
  static String bucket(aw.Row task, DateTime today) {
    final d = due(task);
    if (d == null) return 'later';
    final days = daysTo(d, today);
    if (days < 0) return 'late';
    if (days == 0) return 'today';
    return days <= 7 ? 'week' : 'later';
  }

  /// Hours as people say them: 2 h, 2.5 h.
  static String hours(double n) =>
      '${n == n.roundToDouble() ? n.toInt() : n.toStringAsFixed(1)} h';

  /// The Monday of [d]'s week.
  static DateTime monday(DateTime d) =>
      day(d).subtract(Duration(days: d.weekday - 1));

  // ── reading and writing ──────────────────────────────────────────────

  static Future<List<aw.Row>> list(DBTable? table, List<String> queries) async {
    if (table == null) return const [];
    final res = await Core.instance.tablesDB.listRows(
      databaseId: Core.instance.db,
      tableId: table.$id,
      queries: queries,
    );
    return res.rows;
  }

  /// The same, giving nothing when it cannot be read.
  static Future<List<aw.Row>> quiet(DBTable? table, List<String> queries) =>
      list(table, queries).catchError((_) => const <aw.Row>[]);

  static Future<aw.Row> create(String tableKey, Map<String, dynamic> data) =>
      Core.instance.tablesDB.createRow(
        databaseId: Core.instance.db,
        tableId: Pm.table(tableKey).$id,
        rowId: ID.unique(),
        data: data,
      );

  static Future<aw.Row> update(
    String tableKey,
    String id,
    Map<String, dynamic> data,
  ) => Core.instance.tablesDB.updateRow(
    databaseId: Core.instance.db,
    tableId: Pm.table(tableKey).$id,
    rowId: id,
    data: data,
  );

  /// Tasks with their assignee, leaving out cancelled ones.
  static Future<List<aw.Row>> tasks({
    String? projectId,
    String? assigneeId,
    int limit = 500,
  }) {
    final st = t('status');
    return quiet(Pm.tableOrNull(Pm.tasks), [
      if (st != null) Query.notEqual(st, 'cancelled'),
      if (projectId != null && t('project') != null)
        Query.equal(t('project')!, projectId),
      if (assigneeId != null && t('assignee') != null)
        Query.equal(t('assignee')!, assigneeId),
      Query.select(withPeople),
      Query.orderDesc(r'$createdAt'),
      Query.limit(limit),
    ]);
  }

  /// A task's columns with the people on it: who has it, and the others
  /// (where the workspace's app has that column).
  static List<String> get withPeople => [
    '*',
    if (t('assignee') != null) '${t('assignee')}.*',
    if (t('assignees') != null) '${t('assignees')}.*',
  ];

  /// The tasks [employeeId] is on with someone else in the lead. Empty
  /// where the app has no such column, or the server cannot look by it.
  static Future<List<aw.Row>> tasksAlsoOn(String employeeId) async {
    final col = t('assignees');
    final st = t('status');
    if (col == null) return const [];
    try {
      return await list(Pm.tableOrNull(Pm.tasks), [
        Query.equal('$col.\$id', employeeId),
        if (st != null) Query.notEqual(st, 'cancelled'),
        Query.select(withPeople),
        Query.limit(200),
      ]);
    } catch (_) {
      return const [];
    }
  }

  /// The others on a task, beside who has it: their rows as read.
  static List<Object> others(aw.Row task) => [
    if (task.data[t('assignees')] case final List all)
      for (final p in all)
        if (p != null) p as Object,
  ];

  static List<String> otherIds(aw.Row task) => [
    for (final p in others(task))
      if (Hr.idOf(p) case final String id) id,
  ];

  /// Everyone on a task by name: who has it first, then the others.
  static List<String> everyoneOn(aw.Row task) => [
    if (assignee(task).isNotEmpty) assignee(task),
    for (final p in others(task))
      if (p is Map || p is aw.Row)
        if (person(p).isNotEmpty) person(p),
  ];

  static Future<List<aw.Row>> projects() => quiet(Pm.tableOrNull(Pm.projects), [
    Query.orderDesc(r'$createdAt'),
    Query.limit(200),
  ]);

  static Future<List<aw.Row>> milestonesOf(String projectId) {
    final project = m('project');
    return quiet(Pm.tableOrNull(milestones), [
      if (project != null) Query.equal(project, projectId),
      if (m('dueDate') != null) Query.orderAsc(m('dueDate')!),
      Query.limit(100),
    ]);
  }

  /// Time entries from [from] up to (not including) [to].
  static Future<List<aw.Row>> timeEntries({
    String? employeeId,
    String? taskId,
    DateTime? from,
    DateTime? to,
  }) {
    final date = e('date');
    return quiet(Pm.tableOrNull(Pm.timeEntries), [
      if (employeeId != null && e('employee') != null)
        Query.equal(e('employee')!, employeeId),
      if (taskId != null && e('task') != null) Query.equal(e('task')!, taskId),
      if (from != null && date != null)
        Query.greaterThanEqual(date, from.toIso8601String()),
      if (to != null && date != null)
        Query.lessThan(date, to.toIso8601String()),
      if (date != null) Query.orderDesc(date),
      Query.limit(500),
    ]);
  }

  /// The first few people whose name contains [text], asked of the server.
  static Future<List<aw.Row>> findPeople(String text, {int limit = 5}) async {
    final q = text.trim();
    if (q.isEmpty || employees == null) return const [];
    final found = PeopleSearch.pick(
      await PeopleSearch.rows(employees, emp, q, list),
      q,
      person,
      (e) => [
        for (final k in ['employeeNumber', 'email', 'position'])
          '${e.data[emp(k)] ?? ''}',
      ],
    );
    final status = emp('status');
    return found
        .where((e) => e.data[status] == null || e.data[status] == 'active')
        .take(limit)
        .toList();
  }

  /// A time entry of [hours] on [taskId], then the task's total again.
  static Future<void> logTime({
    required String taskId,
    required double hours,
    required DateTime date,
    String? employeeId,
    bool billable = false,
    String notes = '',
  }) async {
    await create(Pm.timeEntries, {
      if (e('task') != null) e('task')!: taskId,
      if (e('employee') != null && employeeId != null)
        e('employee')!: employeeId,
      if (e('date') != null) e('date')!: date.toIso8601String(),
      if (e('hours') != null) e('hours')!: hours,
      if (e('billable') != null) e('billable')!: billable,
      if (e('notes') != null && notes.trim().isNotEmpty)
        e('notes')!: notes.trim(),
    });
    await Pm.refreshLoggedHours(taskId).catchError((_) {});
  }
}
