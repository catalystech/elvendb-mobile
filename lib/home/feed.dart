// What Home shows: the things waiting on the person, and what is due.
// Each installed app adds its own; a role that may not do something
// never sees it offered.
import 'package:appwrite/appwrite.dart';
import 'package:appwrite/models.dart' as aw;
import 'package:elvendb/apis/core.dart';
import 'package:elvendb/apps/helpers/access.dart';
import 'package:elvendb/apps/hr/checkin.dart';
import 'package:elvendb/apps/hr/geofence.dart';
import 'package:elvendb/apps/hr/keys.dart';
import 'package:elvendb/apps/hr/pages/data.dart';
import 'package:elvendb/apps/projects/data.dart';
import 'package:elvendb/apps/projects/keys.dart';

/// A leave request waiting for this person to approve or decline.
class LeaveAsk {
  LeaveAsk({
    required this.id,
    required this.person,
    required this.days,
    required this.type,
    this.from,
    this.to,
    this.reason = '',
    this.row,
    this.remote = false,
  });

  final String id;
  final String person;
  final double days;
  final String type;
  final DateTime? from;
  final DateTime? to;
  final String reason;

  /// The request as read; null in the demo.
  final aw.Row? row;

  /// A request to check in away from the work site, not for leave.
  final bool remote;
}

/// A task of this person's that is due today or late.
class DueTask {
  DueTask({
    required this.id,
    required this.title,
    required this.project,
    required this.late,
    this.stepsDone = 0,
    this.steps = 0,
  });

  final String id;
  final String title;
  final String project;
  final bool late;
  final int stepsDone;
  final int steps;
}

class HomeFeed {
  HomeFeed({this.asks = const [], this.due = const [], this.failed = false});

  final List<LeaveAsk> asks;
  final List<DueTask> due;

  /// Something could not be read; what is here may not be everything.
  final bool failed;

  static Future<HomeFeed> load() async {
    var failed = false;
    var asks = <LeaveAsk>[];
    var due = <DueTask>[];
    final central = Core.instance.central;
    if (central.appInstalled(Hr.appId)) {
      try {
        asks = await _leaveAsks();
      } catch (_) {
        failed = true;
      }
      try {
        asks = [...asks, ...await _remoteAsks()];
      } catch (_) {
        failed = true;
      }
    }
    if (central.appInstalled(Pm.appId)) {
      try {
        due = await _dueTasks();
      } catch (_) {
        failed = true;
      }
    }
    return HomeFeed(asks: asks, due: due, failed: failed);
  }

  static Future<List<LeaveAsk>> _leaveAsks() async {
    if (!AppAccessHelper.instance.canExecuteAction(Hr.approveLeave)) {
      return const [];
    }
    final rows = await HrData.leave('pending');
    final me = await Hr.myEmployeeId();
    final admin = Core.instance.current?.isAdmin == true;
    final reason = Hr.col('leaveRequests', 'reason');
    return [
      for (final r in rows)
        // Nobody decides their own request, except the workspace's admin.
        if (admin || me == null || HrData.leaveEmployee(r) != me)
          LeaveAsk(
            id: r.$id,
            person: HrData.nameOf(r.data[Hr.col('leaveRequests', 'employee')]),
            days: HrData.leaveDays(r),
            type: HrData.leaveTypeName(r),
            from: HrData.leaveFrom(r),
            to: HrData.leaveTo(r),
            reason: reason == null ? '' : '${r.data[reason] ?? ''}'.trim(),
            row: r,
          ),
    ];
  }

  /// Requests to check in away from the site that wait for an answer.
  static Future<List<LeaveAsk>> _remoteAsks() async {
    const key = Geofence.remoteRequests;
    final table = Hr.tableOrNull(key);
    final status = Hr.col(key, 'status');
    if (table == null || status == null) return const [];
    if (!AppAccessHelper.instance.canExecuteAction(Hr.approveLeave)) {
      return const [];
    }
    final rows = await HrData.list(table, [
      Query.equal(status, 'pending'),
      if (Hr.col(key, 'employee') case final person?)
        Query.select(['*', '$person.*']),
      Query.orderDesc(r'$createdAt'),
      Query.limit(100),
    ]);
    final me = await Hr.myEmployeeId();
    final admin = Core.instance.current?.isAdmin == true;
    return [
      for (final r in rows)
        if (RemoteAsk.fromRow(r) case final ask?)
          if (admin ||
              me == null ||
              Hr.idOf(r.data[Hr.col(key, 'employee')]) != me)
            LeaveAsk(
              id: r.$id,
              person: HrData.nameOf(r.data[Hr.col(key, 'employee')]),
              days: RemoteAsk.span(ask.from, ask.to).toDouble(),
              type: '',
              from: ask.from,
              to: ask.to,
              reason: ask.reason,
              row: r,
              remote: true,
            ),
    ];
  }

  static Future<List<DueTask>> _dueTasks() async {
    final me = await Hr.myEmployeeId(Pm.appId);
    if (me == null) return const [];
    final mine = await PmData.tasks(assigneeId: me);
    final also = await PmData.tasksAlsoOn(me);
    final seen = <String>{};
    final today = DateTime.now();
    final open = [
      for (final t in PmData.whole([...mine, ...also]))
        if (seen.add(t.$id) && PmData.isOpen(t))
          if (const {'late', 'today'}.contains(PmData.bucket(t, today))) t,
    ];
    if (open.isEmpty) return const [];

    final names = <String, String>{
      for (final p in await PmData.projects()) p.$id: PmData.projectName(p),
    };

    // A task's steps are tasks whose parent it is.
    final done = <String, int>{}, all = <String, int>{};
    final parent = PmData.t('parent');
    if (parent != null) {
      try {
        final steps = await PmData.list(Pm.tableOrNull(Pm.tasks), [
          Query.equal(parent, [for (final t in open) t.$id]),
          Query.limit(500),
        ]);
        for (final s in steps) {
          final of = PmData.parentId(s);
          if (of == null || PmData.status(s) == 'cancelled') continue;
          all[of] = (all[of] ?? 0) + 1;
          if (PmData.status(s) == 'done') done[of] = (done[of] ?? 0) + 1;
        }
      } catch (_) {}
    }

    final out = [
      for (final t in open)
        DueTask(
          id: t.$id,
          title: PmData.title(t),
          project: names[PmData.projectId(t)] ?? '',
          late: PmData.isLate(t, today),
          stepsDone: done[t.$id] ?? 0,
          steps: all[t.$id] ?? 0,
        ),
    ];
    out.sort((a, b) => (b.late ? 1 : 0) - (a.late ? 1 : 0));
    return out;
  }
}
