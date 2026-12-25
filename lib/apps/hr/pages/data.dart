// Human Resources: reading what its pages show. Every table and column
// is looked up through the install's bindings, and a page simply leaves
// out what the client has not mapped.
import 'package:elvendb/apps/shared/person_name.dart';
import 'package:appwrite/appwrite.dart';
import 'package:appwrite/models.dart' as aw;
import 'package:elvendb/apis/core.dart';
import 'package:elvendb/apps/hr/keys.dart';
import 'package:elvendb/apps/shared/employee_photos.dart';
import 'package:elvendb/apps/shared/employees.dart';
import 'package:elvendb/models/db.dart';

/// How much of one kind of leave a person has used in a year.
class LeaveBalance {
  const LeaveBalance(this.type, this.used, this.allowance);
  final String type;
  final double used;

  /// Days a year; 0 when the leave type has no limit.
  final double allowance;

  double get left =>
      allowance <= 0 ? 0 : (allowance - used).clamp(0, allowance);
  double get fraction =>
      allowance <= 0 ? 0 : (used / allowance).clamp(0, 1).toDouble();
}

/// Finding people by what was typed. The server's own search minds
/// letter case and looks in one column, so people whose name is kept
/// as first and last name, or typed in another case, were missed: the
/// list is read once and searched here instead.
class PeopleSearch {
  PeopleSearch._();

  static List<aw.Row>? _all;
  static String? _of;
  static DateTime _at = DateTime(2000);

  /// Forget the list (after someone is added or changed).
  static void forget() => _all = null;

  /// Everyone in [table], read again when older than a minute. When
  /// there are more than fit one read, the server is asked as well.
  static Future<List<aw.Row>> rows(
    DBTable? table,
    String? Function(String) column,
    String text,
    Future<List<aw.Row>> Function(DBTable?, List<String>) list,
  ) async {
    if (table == null) return const [];
    const most = 2000;
    final stale = DateTime.now().difference(_at).inSeconds > 60;
    if (_all == null || _of != table.$id || stale) {
      _all = await list(table, [Query.limit(most)]);
      _of = table.$id;
      _at = DateTime.now();
    }
    if (_all!.length < most) return _all!;
    final names = [
      for (final k in ['fullname', 'firstname', 'lastname'])
        if (column(k) != null) column(k)!,
    ];
    if (names.isEmpty) return _all!;
    final more = await list(table, [
      names.length == 1
          ? Query.contains(names.first, text)
          : Query.or([for (final n in names) Query.contains(n, text)]),
      Query.limit(50),
    ]);
    final seen = {for (final r in _all!) r.$id};
    return [..._all!, ...more.where((r) => seen.add(r.$id))];
  }

  /// Those of [rows] that match [text] in any letter case, every word
  /// of it somewhere in the name or in [also]; names that start with it
  /// first, then by name.
  static List<aw.Row> pick(
    List<aw.Row> rows,
    String text,
    String Function(Object?) nameOf, [
    List<String> Function(aw.Row)? also,
  ]) {
    final words = text.toLowerCase().split(RegExp(r'\s+'))
      ..removeWhere((w) => w.isEmpty);
    if (words.isEmpty) return const [];
    final hits = <(aw.Row, String)>[];
    for (final r in rows) {
      final name = nameOf(r).toLowerCase();
      final hay = [
        name,
        ...?also?.call(r).map((v) => v.toLowerCase()),
      ].join(' ');
      if (words.every(hay.contains)) hits.add((r, name));
    }
    int rank(String name) => name.startsWith(words.first) ? 0 : 1;
    hits.sort(
      (a, b) => rank(a.$2) != rank(b.$2)
          ? rank(a.$2) - rank(b.$2)
          : a.$2.compareTo(b.$2),
    );
    return [for (final h in hits) h.$1];
  }
}

/// The sums behind the pages, kept apart from reading and drawing.
class HrCalc {
  HrCalc._();

  static DateTime day(DateTime d) => DateTime(d.year, d.month, d.day);

  static int daysIn(DateTime month) =>
      DateTime(month.year, month.month + 1, 0).day;

  /// Where an absence from [from] to [to] falls in [month]: its first
  /// day of the month (1-based) and how many days of it are in the
  /// month. Null when none are.
  static (int, int)? span(DateTime from, DateTime to, DateTime month) {
    final first = DateTime(month.year, month.month);
    final last = DateTime(month.year, month.month, daysIn(month));
    final a = day(from).isBefore(first) ? first : day(from);
    final b = day(to).isAfter(last) ? last : day(to);
    if (b.isBefore(a)) return null;
    return (a.day, b.day - a.day + 1);
  }

  /// How far through the working day ([start] to [end] o'clock) a time
  /// is, from 0 to 1.
  static double dayFraction(DateTime time, {int start = 7, int end = 19}) {
    final hours = time.hour + time.minute / 60;
    return ((hours - start) / (end - start)).clamp(0, 1).toDouble();
  }

  static double hoursBetween(DateTime from, DateTime to) =>
      to.isBefore(from) ? 0 : to.difference(from).inMinutes / 60;

  /// Days left of an allowance; null when the leave type has no limit.
  static double? left(double allowance, double used) =>
      allowance <= 0 ? null : allowance - used;

  /// Monday of the week [d] is in.
  static DateTime monday(DateTime d) =>
      day(d).subtract(Duration(days: d.weekday - 1));
}

class HrData {
  HrData._();

  static DBTable? get employees => Hr.tableOrNull(Employees.tableKey);

  /// The client's column of the shared employees table for [appColumn].
  static String? emp(String appColumn) {
    final table = employees;
    return table == null ? null : Employees.column(table.$id, appColumn);
  }

  /// A person's name: full name, else first and last, else the row id.
  static String nameOf(Object? employee) {
    final data = switch (employee) {
      aw.Row row => row.data,
      Map map => Map<String, dynamic>.from(map),
      _ => const <String, dynamic>{},
    };
    final full = '${data[emp('fullname')] ?? ''}'.trim();
    final both = full.isNotEmpty
        ? full
        : PersonName.join(
            '${data[emp('firstname')] ?? ''}',
            '${data[emp('lastname')] ?? ''}',
          );
    if (both.isEmpty) return Hr.idOf(employee) ?? '';
    // So a disc drawn from this name finds the person's picture.
    EmployeePhotos.noteRow(employee, both);
    return both;
  }

  /// Someone who works here now: active, or with no status set.
  static bool isActive(aw.Row employee) {
    final status = employee.data[emp('status')];
    return status == null || status == 'active';
  }

  /// Whether [employee] matches what was typed: name, position, email,
  /// number or department.
  static bool matches(aw.Row employee, String text, {String? department}) {
    final term = text.trim().toLowerCase();
    if (term.isEmpty) return true;
    final values = [
      nameOf(employee),
      for (final key in ['position', 'email', 'employeeNumber', 'mobile'])
        '${employee.data[emp(key)] ?? ''}',
      department ?? '',
    ];
    return values.any((v) => v.toLowerCase().contains(term));
  }

  static DateTime _day(DateTime d) => DateTime(d.year, d.month, d.day);

  /// Whether a leave request's dates cover [day].
  static bool covers(aw.Row request, DateTime day) {
    final from = Hr.dateOf(request.data[Hr.col('leaveRequests', 'startDate')]);
    final to = Hr.dateOf(request.data[Hr.col('leaveRequests', 'endDate')]);
    if (from == null || to == null) return false;
    final d = _day(day);
    return !_day(from.toLocal()).isAfter(d) && !_day(to.toLocal()).isBefore(d);
  }

  /// Per leave type, the days [approved] requests used against what the
  /// type allows. Types nobody used and that have no limit are left out.
  static List<LeaveBalance> balances(
    List<aw.Row> types,
    List<aw.Row> approved,
  ) {
    final typeCol = Hr.col('leaveRequests', 'leaveType');
    final daysCol = Hr.col('leaveRequests', 'days');
    final nameCol = Hr.col('leaveTypes', 'name');
    final allowCol = Hr.col('leaveTypes', 'daysPerYear');
    final used = <String, double>{};
    for (final r in approved) {
      final id = Hr.idOf(r.data[typeCol]);
      if (id != null) used[id] = (used[id] ?? 0) + Hr.numberOf(r.data[daysCol]);
    }
    return [
      for (final t in types)
        if ((used[t.$id] ?? 0) > 0 || Hr.numberOf(t.data[allowCol]) > 0)
          LeaveBalance(
            '${t.data[nameCol] ?? t.$id}',
            used[t.$id] ?? 0,
            Hr.numberOf(t.data[allowCol]),
          ),
    ];
  }

  static String days(double n) =>
      n == n.roundToDouble() ? n.toInt().toString() : n.toStringAsFixed(1);

  // ── reading ──────────────────────────────────────────────────────────

  static Future<List<aw.Row>> list(DBTable? table, List<String> queries) async {
    if (table == null) return const [];
    final res = await Core.instance.tablesDB.listRows(
      databaseId: Core.instance.db,
      tableId: table.$id,
      queries: queries,
    );
    return res.rows;
  }

  /// Creates a row of the app's table [key], or changes [row]. On a new
  /// row empty values are left out; on a change they clear the column.
  static Future<aw.Row> write(
    String key,
    Map<String, dynamic> data, {
    aw.Row? row,
  }) {
    final table = Hr.table(key);
    PeopleSearch.forget();
    return row == null
        ? Core.instance.tablesDB.createRow(
            databaseId: Core.instance.db,
            tableId: table.$id,
            rowId: ID.unique(),
            data: {...data}..removeWhere((_, v) => v == null),
          )
        : Core.instance.tablesDB.updateRow(
            databaseId: Core.instance.db,
            tableId: table.$id,
            rowId: row.$id,
            data: data,
          );
  }

  static Future<void> remove(String key, aw.Row row) =>
      Core.instance.tablesDB.deleteRow(
        databaseId: Core.instance.db,
        tableId: Hr.table(key).$id,
        rowId: row.$id,
      );

  /// The people whose full name is empty though a first or last name
  /// is there (added before the form put the two together, or from
  /// another app), with the name they should have.
  static Map<aw.Row, String> unnamed(List<aw.Row> people) {
    final full = emp('fullname');
    final first = emp('firstname');
    final last = emp('lastname');
    if (full == null || first == null || last == null) return const {};
    final out = <aw.Row, String>{};
    for (final e in people) {
      if ('${e.data[full] ?? ''}'.trim().isNotEmpty) continue;
      final name = PersonName.join(
        '${e.data[first] ?? ''}',
        '${e.data[last] ?? ''}',
      );
      if (name.isNotEmpty) out[e] = name;
    }
    return out;
  }

  /// Gives those people their full name. Returns how many were written.
  static Future<int> fillNames(List<aw.Row> people) async {
    final table = employees;
    final full = emp('fullname');
    if (table == null || full == null) return 0;
    var n = 0;
    for (final e in unnamed(people).entries) {
      try {
        await Core.instance.tablesDB.updateRow(
          databaseId: Core.instance.db,
          tableId: table.$id,
          rowId: e.key.$id,
          data: {full: e.value},
        );
        e.key.data[full] = e.value;
        n++;
      } catch (_) {}
    }
    if (n > 0) PeopleSearch.forget();
    return n;
  }

  /// Everyone, by name.
  static Future<List<aw.Row>> people() {
    final name = emp('fullname');
    return list(employees, [
      if (name != null) Query.orderAsc(name),
      Query.limit(500),
    ]);
  }

  /// The first few people working here whose name contains [text],
  /// looked up on the server so it works however many people there are.
  static Future<List<aw.Row>> findPeople(String text, {int limit = 5}) async {
    final q = text.trim();
    if (q.isEmpty || employees == null) return const [];
    final found = PeopleSearch.pick(
      await PeopleSearch.rows(employees, emp, q, list),
      q,
      nameOf,
      (e) => [
        for (final k in ['employeeNumber', 'email', 'position'])
          '${e.data[emp(k)] ?? ''}',
      ],
    );
    return found.where(isActive).take(limit).toList();
  }

  static Future<Map<String, String>> departmentNames() async {
    final nameCol = Hr.col('departments', 'name');
    final rows = await list(Hr.tableOrNull('departments'), [Query.limit(500)]);
    return {for (final r in rows) r.$id: '${r.data[nameCol] ?? r.$id}'};
  }

  /// Leave requests with [status], with the person and the leave type.
  static Future<List<aw.Row>> leave(
    String status, {
    String? employeeId,
    DateTime? endsFrom,
    DateTime? startsBefore,
    DateTime? startsFrom,
    int limit = 100,
  }) {
    final table = Hr.tableOrNull('leaveRequests');
    final statusCol = Hr.col('leaveRequests', 'status');
    final start = Hr.col('leaveRequests', 'startDate');
    final end = Hr.col('leaveRequests', 'endDate');
    final employee = Hr.col('leaveRequests', 'employee');
    final type = Hr.col('leaveRequests', 'leaveType');
    if (table == null || statusCol == null) return Future.value(const []);
    return list(table, [
      Query.equal(statusCol, status),
      if (employeeId != null && employee != null)
        Query.equal(employee, employeeId),
      if (endsFrom != null && end != null)
        Query.greaterThanEqual(end, endsFrom.toUtc().toIso8601String()),
      if (startsFrom != null && start != null)
        Query.greaterThanEqual(start, startsFrom.toUtc().toIso8601String()),
      if (startsBefore != null && start != null)
        Query.lessThan(start, startsBefore.toUtc().toIso8601String()),
      Query.select([
        '*',
        if (employee != null) '$employee.*',
        if (type != null) '$type.*',
      ]),
      if (start != null) Query.orderAsc(start),
      Query.limit(limit),
    ]);
  }

  static Future<List<aw.Row>> leaveTypes() =>
      list(Hr.tableOrNull('leaveTypes'), [Query.limit(100)]);

  /// Rows of one of the app's tables that belong to an employee, newest
  /// first.
  static Future<List<aw.Row>> ofEmployee(
    String tableKey,
    String employeeId, {
    String? orderBy,
    int limit = 6,
  }) {
    final column = Hr.col(tableKey, 'employee');
    if (column == null) return Future.value(const []);
    final order = orderBy == null ? null : Hr.col(tableKey, orderBy);
    return list(Hr.tableOrNull(tableKey), [
      Query.equal(column, employeeId),
      Query.orderDesc(order ?? r'$createdAt'),
      Query.limit(limit),
    ]);
  }

  /// Payroll runs, the latest pay date first.
  static Future<List<aw.Row>> payrollRuns({int limit = 6}) {
    final pay = Hr.col('payrollRuns', 'payDate');
    return list(Hr.tableOrNull('payrollRuns'), [
      Query.orderDesc(pay ?? r'$createdAt'),
      Query.limit(limit),
    ]);
  }

  // ── leave ────────────────────────────────────────────────────────────

  static String? leaveEmployee(aw.Row r) =>
      Hr.idOf(r.data[Hr.col('leaveRequests', 'employee')]);
  static String? leaveTypeId(aw.Row r) =>
      Hr.idOf(r.data[Hr.col('leaveRequests', 'leaveType')]);
  static DateTime? leaveFrom(aw.Row r) =>
      Hr.dateOf(r.data[Hr.col('leaveRequests', 'startDate')])?.toLocal();
  static DateTime? leaveTo(aw.Row r) =>
      Hr.dateOf(r.data[Hr.col('leaveRequests', 'endDate')])?.toLocal();
  static double leaveDays(aw.Row r) =>
      Hr.numberOf(r.data[Hr.col('leaveRequests', 'days')]);
  static String leaveTypeName(aw.Row r) {
    final type = r.data[Hr.col('leaveRequests', 'leaveType')];
    final name = Hr.col('leaveTypes', 'name');
    return type is Map && name != null ? '${type[name] ?? ''}' : '';
  }

  /// Every approved request that starts in [year].
  static Future<List<aw.Row>> approvedIn(int year) => leave(
    'approved',
    startsFrom: DateTime(year),
    startsBefore: DateTime(year + 1),
    limit: 1000,
  );

  /// Days of leave type [typeId] that [employeeId] has had approved.
  static double used(
    List<aw.Row> approved,
    String? employeeId,
    String? typeId,
  ) {
    var n = 0.0;
    for (final r in approved) {
      if (leaveEmployee(r) == employeeId && leaveTypeId(r) == typeId) {
        n += leaveDays(r);
      }
    }
    return n;
  }

  /// For a request: (days left before it, days it asks for), or null
  /// when its leave type has no yearly limit.
  static (double, double)? standing(
    aw.Row request,
    List<aw.Row> types,
    List<aw.Row> approved,
  ) {
    final typeId = leaveTypeId(request);
    final allowCol = Hr.col('leaveTypes', 'daysPerYear');
    final type = types.where((t) => t.$id == typeId).firstOrNull;
    if (type == null) return null;
    final left = HrCalc.left(
      Hr.numberOf(type.data[allowCol]),
      used(approved, leaveEmployee(request), typeId),
    );
    return left == null ? null : (left, leaveDays(request));
  }

  // ── attendance ───────────────────────────────────────────────────────

  /// Attendance rows dated from [from] up to (not including) [to].
  static Future<List<aw.Row>> attendance(
    DateTime from,
    DateTime to, {
    String? employeeId,
  }) {
    final date = Hr.col('attendance', 'date');
    final employee = Hr.col('attendance', 'employee');
    if (date == null) return Future.value(const []);
    return list(Hr.tableOrNull('attendance'), [
      Query.greaterThanEqual(date, from.toUtc().toIso8601String()),
      Query.lessThan(date, to.toUtc().toIso8601String()),
      if (employeeId != null && employee != null)
        Query.equal(employee, employeeId),
      Query.orderAsc(date),
      Query.limit(1000),
    ]);
  }

  static String? attendanceEmployee(aw.Row r) =>
      Hr.idOf(r.data[Hr.col('attendance', 'employee')]);

  // ── payroll ──────────────────────────────────────────────────────────

  /// A run's payslips, with the person on each.
  static Future<List<aw.Row>> payslips(String runId) {
    final run = Hr.col('payslips', 'run');
    final employee = Hr.col('payslips', 'employee');
    if (run == null) return Future.value(const []);
    return list(Hr.tableOrNull('payslips'), [
      Query.equal(run, runId),
      Query.select(['*', if (employee != null) '$employee.*']),
      Query.limit(1000),
    ]);
  }

  static Future<List<aw.Row>> payslipLines(String payslipId) {
    final slip = Hr.col('payslipLines', 'payslip');
    if (slip == null) return Future.value(const []);
    return list(Hr.tableOrNull('payslipLines'), [
      Query.equal(slip, payslipId),
      Query.limit(200),
    ]);
  }
}
