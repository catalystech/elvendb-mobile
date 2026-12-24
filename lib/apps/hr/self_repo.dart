// HR self-service: reading a person's own payslips and profile, and a
// colleague's page, each with only what the signed-in role may see.
// Tables and columns come through the install's bindings; a part that
// is not mapped, or that the role may not read, is simply left out.
import 'package:appwrite/appwrite.dart';
import 'package:appwrite/models.dart' as aw;
import 'package:elvendb/apis/core.dart';
import 'package:elvendb/apps/helpers/access.dart';
import 'package:elvendb/apps/helpers/permission_resolver.dart';
import 'package:elvendb/apps/hr/keys.dart';
import 'package:elvendb/apps/hr/leave_repo.dart';
import 'package:elvendb/apps/hr/pages/data.dart';
import 'package:elvendb/apps/hr/self.dart';
import 'package:elvendb/apps/shared/employees.dart';
import 'package:elvendb/apps/shared/person_name.dart';
import 'package:elvendb/dev/demo.dart';
import 'package:elvendb/dev/demo_hr.dart';
import 'package:elvendb/models/roles.dart' as roles;
import 'package:flutter/foundation.dart';
import 'package:intl/intl.dart';

/// What of HR's records the signed-in role may read.
class SelfAccess {
  const SelfAccess({
    this.payslips = false,
    this.lines = false,
    this.contracts = false,
    this.leave = false,
    this.attendance = false,
    this.hr = false,
    this.payroll = false,
  });

  final bool payslips;
  final bool lines;
  final bool contracts;
  final bool leave;
  final bool attendance;

  /// May change people's records: HR, who also sees what is personal.
  final bool hr;

  /// Runs the payroll, so sees other people's slips while still drafts.
  final bool payroll;
}

/// A person's own payslips, or why there are none to show.
class PayBook {
  const PayBook({
    this.slips = const [],
    this.access = true,
    this.linked = true,
  });

  final List<Payslip> slips;

  /// False where the role may not read payslips at all.
  final bool access;

  /// False where the account is not linked to an employee.
  final bool linked;
}

class SelfRepo {
  SelfRepo._();

  static String? _seen;

  /// Kept apart for each account and workspace on the phone.
  static String get _seenKey {
    final core = Core.instance;
    return 'hr.payslip.seen.${core.container.$id}.${core.current?.$id ?? ''}';
  }

  /// Moves when the newest payslip seen does, or what the person may
  /// read: Home then asks again whether a payslip is still news.
  static final changes = ValueNotifier<int>(0);

  /// The client's column for [field] of HR's table [key], when it is
  /// bound and this role is not barred from reading it. What a role may
  /// not read comes out as nothing, and the pages leave it out.
  static String? _col(String key, String field) {
    final column = Hr.col(key, field);
    final table = Hr.tableOrNull(key);
    if (column == null || table == null) return null;
    final denied = PermissionResolver.instance.columnDenied(
      table.$id,
      column,
      roles.Action.view,
    );
    return denied ? null : column;
  }

  static DateTime get today => kDemo ? DateTime(2026, 12, 23) : DateTime.now();

  static SelfAccess get access {
    if (kDemo) return DemoHr.access;
    bool view(String key) {
      final table = Hr.tableOrNull(key);
      return table != null && AppAccessHelper.instance.canView(table.$id);
    }

    var hr = false;
    try {
      final people = HrData.employees;
      hr =
          people != null &&
          AppAccessHelper.instance.canUpdate(people.$id, const {});
    } catch (_) {}
    return SelfAccess(
      payslips: view('payslips'),
      lines: view('payslipLines'),
      contracts: view('contracts'),
      leave: view('leaveRequests') && view('leaveTypes'),
      attendance: view('attendance'),
      hr: hr,
      payroll: AppAccessHelper.instance.canExecuteAction(Hr.runPayroll),
    );
  }

  /// An amount of one of HR's currency columns, written the way the
  /// desktop's HR pages write it.
  static String money(String table, String column, int? value) {
    if (value == null) return '';
    if (kDemo) return '¥${NumberFormat('#,##0.00').format(value / 100)}';
    final t = Hr.tableOrNull(table);
    if (t == null) return NumberFormat('#,##0.##').format(value);
    return Hr.money(t, Hr.col(table, column), value);
  }

  // ── payslips ─────────────────────────────────────────────────────────

  /// The signed-in person's own payslips, latest first. A failed read
  /// throws, and the page says so.
  static Future<PayBook> payslips() async {
    if (kDemo) return Demo.read(() => DemoHr.book());
    if (!access.payslips) return const PayBook(access: false);
    final me = await Hr.myEmployeeId();
    if (me == null) return const PayBook(linked: false);
    return PayBook(slips: await _kept(me, want: 12));
  }

  /// The newest of the signed-in person's payslips, when it is news to
  /// them; null otherwise, and whenever it cannot be read.
  static Future<Payslip?> fresh() async {
    if (kDemo) return DemoHr.fresh();
    try {
      if (!access.payslips) return null;
      final me = await Hr.myEmployeeId();
      if (me == null) return null;
      final latest = (await _kept(me, want: 1)).firstOrNull;
      if (latest == null) return null;
      return HrSelf.fresh(latest, DateTime.now(), seen: seen) ? latest : null;
    } catch (_) {
      return null;
    }
  }

  /// The mark of the newest payslip the person has seen, kept on the
  /// phone.
  static String? get seen =>
      kDemo ? _seen : Core.instance.prefs?.getString(_seenKey);

  /// Notes that the person has seen [slip]. Only a newer payslip moves
  /// the mark, so looking back at an old one does not make the newest
  /// news again.
  static void markSeen(Payslip slip) {
    if (!HrSelf.advances(slip, seen)) return;
    final mark = HrSelf.seenMark(slip);
    if (kDemo) {
      _seen = mark;
    } else {
      Core.instance.prefs?.setString(_seenKey, mark);
    }
    changes.value++;
  }

  /// A payslip's lines. Empty where they are not mapped or the role may
  /// not read them: the page then shows the totals alone. A failed read
  /// throws.
  static Future<List<PayLine>> lines(Payslip slip) async {
    if (kDemo) return Demo.read(() => DemoHr.lines(slip.id));
    if (!access.lines) return const [];
    String? c(String key) => _col('payslipLines', key);
    // Lines without their amounts say nothing: the totals stand alone.
    if (c('amount') == null) return const [];
    final rows = await HrData.payslipLines(slip.id);
    return [
      for (final r in rows)
        PayLine(
          '${r.data[c('name')] ?? ''}'.trim(),
          '${r.data[c('kind')] ?? ''}',
          _minor(r.data[c('amount')]),
        ),
    ];
  }

  static int? _minor(Object? value) =>
      value == null ? null : Hr.numberOf(value).round();

  static DateTime? _date(Object? value) => Hr.dateOf(value)?.toLocal();

  /// One person's payslips as the server orders them, the run on each
  /// where the role may read runs.
  static Future<List<aw.Row>> _slips(
    String employee, {
    int limit = 12,
    int offset = 0,
  }) async {
    final table = Hr.tableOrNull('payslips');
    final who = Hr.col('payslips', 'employee');
    if (table == null || who == null) return const [];
    final run = Hr.col('payslips', 'run');
    final ask = [
      Query.equal(who, employee),
      Query.orderDesc(r'$createdAt'),
      Query.limit(limit),
      if (offset > 0) Query.offset(offset),
    ];
    if (run != null && Hr.tableOrNull('payrollRuns') != null) {
      try {
        return await HrData.list(table, [
          ...ask,
          Query.select(['*', '$run.*']),
        ]);
      } catch (_) {
        // A role barred from the runs still gets its slips, unnamed.
      }
    }
    return HrData.list(table, ask);
  }

  /// The latest [want] payslips of [employee] that may be shown: settled
  /// ones, and drafts too when [drafts]. Drafts are told apart only once
  /// a row is read, so the reading goes on past them until there are
  /// enough or no more; a draft made after the last settled payslip does
  /// not shorten the list.
  static Future<List<Payslip>> _kept(
    String employee, {
    required int want,
    bool drafts = false,
  }) async {
    final page = want + 8;
    final all = <Payslip>[];
    var kept = const <Payslip>[];
    for (var n = 0; n < 4; n++) {
      final rows = await _slips(employee, limit: page, offset: n * page);
      all.addAll([for (final r in rows) _slip(r, employee)]);
      kept = HrSelf.of(all, employee, drafts: drafts);
      if (kept.length >= want || rows.length < page) break;
    }
    return kept.take(want).toList();
  }

  /// [of] is whose payslips were asked for: the server already kept to
  /// them, and a relation that comes back unfilled does not lose that.
  static Payslip _slip(aw.Row row, String of) {
    // The relations and the state are read as bound: they say whose a
    // slip is and whether it is settled, which is what keeps a draft
    // from being shown. Everything written on the page goes through
    // the role's column rules.
    String? c(String key) => _col('payslips', key);
    String? r(String key) => _col('payrollRuns', key);
    final table = Hr.tableOrNull('payslips');
    final run = switch (row.data[Hr.col('payslips', 'run')]) {
      aw.Row found => found.data,
      Map found => Map<String, dynamic>.from(found),
      _ => const <String, dynamic>{},
    };
    final status = row.data[Hr.col('payslips', 'status')];
    final runStatus = run[Hr.col('payrollRuns', 'status')];
    return Payslip(
      id: row.$id,
      employeeId: Hr.idOf(row.data[Hr.col('payslips', 'employee')]) ?? of,
      period: '${run[r('name')] ?? ''}'.trim(),
      to: _date(run[r('periodEnd')]),
      paidAt: _date(row.data[c('paidAt')]),
      payDate: _date(run[r('payDate')]),
      created: DateTime.tryParse(row.$createdAt)?.toLocal(),
      status: status is String ? status : null,
      runStatus: runStatus is String ? runStatus : null,
      statusLabel: table == null || status == null || c('status') == null
          ? ''
          : Hr.label(table, c('status'), status),
      basic: _minor(row.data[c('basic')]),
      gross: _minor(row.data[c('gross')]),
      deductions: _minor(row.data[c('deductions')]),
      net: _minor(row.data[c('net')]),
      notes: '${row.data[c('notes')] ?? ''}'.trim(),
      row: row,
    );
  }

  // ── a person ─────────────────────────────────────────────────────────

  /// The profile of the employee [id], or of the signed-in person when
  /// there is none given. Null when that person is not linked to an
  /// employee. Each part is read on its own, and one that fails or is
  /// not mapped is left out; only the person's own row must be there.
  static Future<Profile?> person([String? id]) async {
    if (kDemo) return Demo.read(() => DemoHr.person(id));
    final me = await Hr.myEmployeeId();
    final who = id ?? me;
    if (who == null) return null;
    final table = HrData.employees;
    if (table == null) throw StateError('employees not mapped');
    final row = await Core.instance.tablesDB.getRow(
      databaseId: Core.instance.db,
      tableId: table.$id,
      rowId: who,
    );
    final own = who == me;
    final can = access;

    // A field's column, when it is mapped and this viewer may see it.
    String? col(String field) {
      final column = HrData.emp(field);
      if (column == null) return null;
      final denied = PermissionResolver.instance.columnDenied(
        table.$id,
        column,
        roles.Action.view,
      );
      return HrSelf.shows(field, own: own, hr: can.hr, denied: denied)
          ? column
          : null;
    }

    String text(String field) => '${row.data[col(field)] ?? ''}'.trim();
    String label(String field) {
      final value = row.data[col(field)];
      return value == null ? '' : Hr.label(table, col(field), value);
    }

    // A name, from the name columns this viewer may read.
    String nameIn(aw.Row of) {
      String part(String field) => '${of.data[col(field)] ?? ''}'.trim();
      final full = part('fullname');
      return full.isNotEmpty
          ? full
          : PersonName.join(part('firstname'), part('lastname'));
    }

    // The number is not shown where its column is the one that links
    // the user: what it holds then is an account id.
    final user = Employees.userColumn(table.$id);
    final numberCol = col('employeeNumber');
    final number = numberCol == null || numberCol == user
        ? ''
        : HrSelf.number(
            '${row.data[numberCol] ?? ''}',
            rowId: row.$id,
            user: user == null ? null : '${row.data[user] ?? ''}',
          );

    // The parts do not wait on one another: each is asked for now and
    // gathered below. One that fails comes back as nothing.
    Future<T?> part<T>(bool wanted, Future<T?> Function() read) async {
      if (!wanted) return null;
      try {
        return await read();
      } catch (_) {
        return null;
      }
    }

    final departmentCol = col('department');
    final departmentPart = part(departmentCol != null, () async {
      final value = row.data[departmentCol];
      final name = _col('departments', 'name');
      if (value is Map && name != null && value[name] != null) {
        return '${value[name]}';
      }
      final dept = Hr.idOf(value);
      if (dept == null || name == null) return null;
      final found = await Core.instance.tablesDB.getRow(
        databaseId: Core.instance.db,
        tableId: Hr.table('departments').$id,
        rowId: dept,
      );
      return '${found.data[name] ?? ''}';
    });

    final managerCol = col('manager');
    final bossId = Hr.idOf(row.data[managerCol]) ?? '';
    final bossPart = part(bossId.trim().isNotEmpty, () {
      return Core.instance.tablesDB.getRow(
        databaseId: Core.instance.db,
        tableId: table.$id,
        rowId: bossId.trim(),
      );
    });

    // Leave and attendance are kept to the person by a filter on their
    // employee column. Where that is not bound the read would bring back
    // everyone's, so the part is left out instead.
    final kindsPart = part(
      can.leave && Hr.col('leaveRequests', 'employee') != null,
      () => _leave(who, row.data[col('gender')]),
    );

    final now = DateTime.now();
    final daysPart = part(
      can.attendance && Hr.col('attendance', 'employee') != null,
      () async {
        String? a(String key) => _col('attendance', key);
        final rows = await HrData.attendance(
          DateTime(now.year, now.month),
          DateTime(now.year, now.month + 1),
          employeeId: who,
        );
        return [
          for (final r in rows)
            if (_date(r.data[a('date')]) case final day?)
              DayMark(
                day,
                '${r.data[a('status')] ?? ''}',
                hours: Hr.numberOf(r.data[a('hours')]),
              ),
        ];
      },
    );

    final contractPart = part(can.contracts, () async {
      final rows = await HrData.ofEmployee(
        'contracts',
        who,
        orderBy: 'startDate',
        limit: 1,
      );
      final found = rows.firstOrNull;
      return found == null ? null : _contract(found);
    });

    // A person's own are never drafts; someone who runs the payroll
    // sees a colleague's while they still are.
    final slipsPart = part(
      can.payslips,
      () => _kept(who, want: 3, drafts: !own && can.payroll),
    );

    final department = await departmentPart ?? '';
    final boss = await bossPart;
    final kinds = await kindsPart;
    final days = await daysPart;
    final contract = await contractPart;
    final slips = await slipsPart;

    final status = text('status');
    return Profile(
      id: row.$id,
      name: nameIn(row),
      own: own,
      number: number,
      position: text('position'),
      department: department,
      type: text('employmentType'),
      typeLabel: label('employmentType'),
      status: status,
      statusLabel: label('status'),
      workMode: text('workMode'),
      workModeLabel: label('workMode'),
      hired: _date(row.data[col('hireDate')]),
      email: text('email'),
      mobile: text('mobile'),
      managerId: boss?.$id,
      manager: boss == null ? '' : nameIn(boss),
      dob: _date(row.data[col('dob')]),
      gender: text('gender'),
      genderLabel: label('gender'),
      address: text('address'),
      idType: text('idType'),
      idTypeLabel: label('idType'),
      idNumber: text('idNumber'),
      kinds: kinds,
      days: days,
      contract: contract,
      slips: slips,
    );
  }

  /// What is left of each kind of leave for [who] this year, from
  /// their own approved requests.
  static Future<List<LeaveKind>> _leave(String who, Object? gender) async {
    final year = DateTime.now().year;
    final (types, approved) = await (
      HrData.leaveTypes(),
      HrData.leave(
        'approved',
        employeeId: who,
        startsFrom: DateTime(year),
        startsBefore: DateTime(year + 1),
        limit: 500,
      ),
    ).wait;
    final name = _col('leaveTypes', 'name');
    final allow = _col('leaveTypes', 'daysPerYear');
    final active = Hr.col('leaveTypes', 'active');
    return [
      for (final t in types)
        if (HrData.used(approved, who, t.$id) case final used
            // A type the person has already drawn on stays, whatever
            // it is for; otherwise one meant for the other gender goes.
            when used > 0 ||
                (active == null || t.data[active] != false) &&
                    LeaveRepo.appliesTo(t, gender))
          LeaveKind(
            id: t.$id,
            name: '${t.data[name] ?? t.$id}',
            allowance: Hr.numberOf(t.data[allow]),
            used: used,
          ),
    ];
  }

  static Contract _contract(aw.Row row) {
    String? c(String key) => _col('contracts', key);
    final table = Hr.tableOrNull('contracts');
    String raw(String key) => '${row.data[c(key)] ?? ''}';
    String label(String key) {
      final value = row.data[c(key)];
      return table == null || value == null
          ? ''
          : Hr.label(table, c(key), value);
    }

    final salary = c('salary');
    return Contract(
      type: raw('type'),
      typeLabel: label('type'),
      from: _date(row.data[c('startDate')]),
      to: _date(row.data[c('endDate')]),
      salary: salary == null ? null : _minor(row.data[salary]),
      frequency: raw('payFrequency'),
      frequencyLabel: label('payFrequency'),
      status: raw('status'),
      statusLabel: label('status'),
    );
  }
}
