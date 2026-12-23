// Asking for leave from the phone: the leave types with what is left of
// each this year, and sending the request. Counts and columns are the
// desktop's.
import 'package:appwrite/appwrite.dart';
import 'package:elvendb_mobile/apis/core.dart';
import 'package:elvendb_mobile/apps/hr/keys.dart';
import 'package:elvendb_mobile/apps/hr/pages/data.dart';
import 'package:elvendb_mobile/apps/hr/settings.dart';
import 'package:elvendb_mobile/dev/demo.dart';

class LeaveKind {
  LeaveKind({
    required this.id,
    required this.name,
    this.allowance = 0,
    this.used = 0,
  });

  final String id;
  final String name;

  /// Days a year; 0 when the type has no limit.
  final double allowance;
  final double used;

  bool get limited => allowance > 0;
  double get left => (allowance - used).clamp(0, allowance);
}

class LeaveRepo {
  LeaveRepo._();

  /// The employee row of the person signed in; null when an admin has not
  /// linked them yet.
  static String? employeeId;

  static Future<List<LeaveKind>> kinds() async {
    if (kDemo) {
      employeeId = 'demo';
      return Demo.leaveKinds();
    }
    employeeId = await Hr.myEmployeeId();
    final types = await HrData.leaveTypes();
    final approved = await HrData.approvedIn(DateTime.now().year);
    final name = Hr.col('leaveTypes', 'name');
    final allow = Hr.col('leaveTypes', 'daysPerYear');
    final active = Hr.col('leaveTypes', 'active');
    return [
      for (final t in types)
        if (active == null || t.data[active] != false)
          LeaveKind(
            id: t.$id,
            name: '${t.data[name] ?? t.$id}',
            allowance: Hr.numberOf(t.data[allow]),
            used: HrData.used(approved, employeeId, t.$id),
          ),
    ];
  }

  static HrSettings get _settings => HrSettings.current;

  static bool isWorkingDay(DateTime day) => _settings.isWorkingDay(day);

  static int workingDays(DateTime from, DateTime to) =>
      _settings.workingDays(from, to);

  /// The first working day on or after [day].
  static DateTime nextWorkingDay(DateTime day) {
    var d = DateTime(day.year, day.month, day.day);
    for (var i = 0; i < 60 && !isWorkingDay(d); i++) {
      d = DateTime(d.year, d.month, d.day + 1);
    }
    return d;
  }

  /// The last day of [count] working days that start on [from].
  static DateTime endOf(DateTime from, int count) {
    var d = nextWorkingDay(from);
    for (var left = count - 1, i = 0; left > 0 && i < 400; i++) {
      d = DateTime(d.year, d.month, d.day + 1);
      if (isWorkingDay(d)) left--;
    }
    return d;
  }

  static Future<void> send({
    required String typeId,
    required DateTime from,
    required DateTime to,
    required double days,
    String reason = '',
  }) async {
    if (kDemo) return;
    String? c(String key) => Hr.col('leaveRequests', key);
    await Core.instance.tablesDB.createRow(
      databaseId: Core.instance.db,
      tableId: Hr.table('leaveRequests').$id,
      rowId: ID.unique(),
      data: {
        if (c('employee') != null) c('employee')!: employeeId,
        if (c('leaveType') != null) c('leaveType')!: typeId,
        if (c('startDate') != null) c('startDate')!: from.toIso8601String(),
        if (c('endDate') != null) c('endDate')!: to.toIso8601String(),
        if (c('days') != null) c('days')!: days,
        if (c('status') != null) c('status')!: 'pending',
        if (c('reason') != null && reason.trim().isNotEmpty)
          c('reason')!: reason.trim(),
      },
    );
  }
}
