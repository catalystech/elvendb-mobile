// Asking for leave from the phone: the leave types with what is left of
// each this year, and sending the request. Counts and columns are the
// desktop's.
import 'package:appwrite/appwrite.dart';
import 'package:appwrite/models.dart' as aw;
import 'package:elvendb/apis/core.dart';
import 'package:elvendb/apps/hr/keys.dart';
import 'package:elvendb/apps/hr/pages/data.dart';
import 'package:elvendb/apps/hr/settings.dart';
import 'package:elvendb/dev/demo.dart';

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
    final (types, gender) = await (HrData.leaveTypes(), _myGender()).wait;
    final approved = await HrData.approvedIn(DateTime.now().year);
    final name = Hr.col('leaveTypes', 'name');
    final allow = Hr.col('leaveTypes', 'daysPerYear');
    final active = Hr.col('leaveTypes', 'active');
    return [
      for (final t in types)
        if ((active == null || t.data[active] != false) && appliesTo(t, gender))
          LeaveKind(
            id: t.$id,
            name: '${t.data[name] ?? t.$id}',
            allowance: Hr.numberOf(t.data[allow]),
            used: HrData.used(approved, employeeId, t.$id),
          ),
    ];
  }

  /// Whether a leave type marked for [whom] (`female`, `male`, anything
  /// else meaning everyone) is one a person of [gender] may take. A type
  /// for women or for men is kept from the other. Someone whose gender is
  /// not on record is kept from nothing, so missing details block no one.
  /// This is the desktop's rule.
  static bool applies(Object? whom, Object? gender) {
    if (whom != 'female' && whom != 'male') return true;
    return gender != 'female' && gender != 'male' || gender == whom;
  }

  /// [applies] for a leave type's row. A workspace whose leave types have
  /// no such column yet offers every type to everyone.
  static bool appliesTo(aw.Row type, Object? gender) =>
      applies(type.data[Hr.col('leaveTypes', 'appliesTo')], gender);

  /// The signed-in person's gender as their employee row has it, or null
  /// when it cannot be read; then no type is held back.
  static Future<Object?> _myGender() async {
    final table = Hr.tableOrNull('employees');
    final column = Hr.col('employees', 'gender');
    final id = employeeId;
    if (table == null || column == null || id == null || id.isEmpty) {
      return null;
    }
    try {
      final row = await Core.instance.tablesDB.getRow(
        databaseId: Core.instance.db,
        tableId: table.$id,
        rowId: id,
      );
      return row.data[column];
    } catch (_) {
      return null;
    }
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
