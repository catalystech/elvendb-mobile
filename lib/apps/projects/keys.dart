// Project Management: the client's tables and columns behind the app's
// keys, and the sums that keep tasks and projects up to date.
import 'package:appwrite/appwrite.dart';
import 'package:elvendb_mobile/apis/core.dart';
import 'package:elvendb_mobile/apps/helpers/access.dart';
import 'package:elvendb_mobile/config/apps.dart';
import 'package:elvendb_mobile/models/db.dart';

class Pm {
  Pm._();

  static String get appId => ElvenApps.PROJECTS_APP;

  static const tasks = 'tasks';
  static const projects = 'projects';
  static const timeEntries = 'timeEntries';

  /// The board's columns, in order. Cancelled tasks are not on the board.
  static const boardStatuses = ['todo', 'inProgress', 'review', 'done'];

  static DBTable table(String key) =>
      AppAccessHelper.instance.getTable(key, appId);

  /// The table behind [key], or null when it is not mapped.
  static DBTable? tableOrNull(String key) {
    try {
      return table(key);
    } catch (_) {
      return null;
    }
  }

  /// The client's column for the app's [column] of table [key]; null when
  /// it is not bound.
  static String? col(String key, String column) {
    final binding = Core.instance.central.getApp(appId).tableBindings[key];
    if (binding is! Map) return null;
    final bound = binding[column];
    return bound is String ? bound : null;
  }

  /// A project's progress, 0 to 100: the share of its tasks that are done.
  /// Cancelled tasks don't count; with no tasks left it is 0.
  static int progress(Iterable<String?> statuses) {
    final counted = statuses.where((s) => s != 'cancelled').toList();
    if (counted.isEmpty) return 0;
    final done = counted.where((s) => s == 'done').length;
    return (done * 100 / counted.length).round();
  }

  /// Every row of [tableId] matching [queries].
  static Future<List<Map<String, dynamic>>> _all(
    String tableId,
    List<String> queries,
  ) async {
    final out = <Map<String, dynamic>>[];
    String? cursor;
    while (true) {
      final res = await Core.instance.tablesDB.listRows(
        databaseId: Core.instance.db,
        tableId: tableId,
        queries: [
          ...queries,
          Query.limit(500),
          if (cursor != null) Query.cursorAfter(cursor),
        ],
      );
      out.addAll(res.rows.map((r) => r.data));
      if (res.rows.length < 500) return out;
      cursor = res.rows.last.$id;
    }
  }

  /// Works out project [projectId]'s progress from its tasks and saves it.
  static Future<void> refreshProgress(String projectId) async {
    final project = col(tasks, 'project');
    final status = col(tasks, 'status');
    final progressCol = col(projects, 'progress');
    if (project == null || status == null || progressCol == null) return;
    final rows = await _all(table(tasks).$id, [
      Query.equal(project, projectId),
      Query.select([status]),
    ]);
    await Core.instance.tablesDB.updateRow(
      databaseId: Core.instance.db,
      tableId: table(projects).$id,
      rowId: projectId,
      data: {progressCol: progress(rows.map((r) => r[status] as String?))},
    );
  }

  /// Adds up task [taskId]'s time entries and saves the total on the task.
  static Future<void> refreshLoggedHours(String taskId) async {
    final task = col(timeEntries, 'task');
    final hours = col(timeEntries, 'hours');
    final logged = col(tasks, 'loggedHours');
    if (task == null || hours == null || logged == null) return;
    final rows = await _all(table(timeEntries).$id, [
      Query.equal(task, taskId),
      Query.select([hours]),
    ]);
    final total = rows.fold<double>(
      0,
      (n, r) => n + ((r[hours] as num?)?.toDouble() ?? 0),
    );
    await Core.instance.tablesDB.updateRow(
      databaseId: Core.instance.db,
      tableId: table(tasks).$id,
      rowId: taskId,
      data: {logged: total},
    );
  }
}
