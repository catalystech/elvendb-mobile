// People, as the phone shows them: who works here, who is away today,
// and the signed-in person's own day (clocking in and out).
import 'package:appwrite/models.dart' as aw;
import 'package:elvendb/apps/hr/keys.dart';
import 'package:elvendb/apps/hr/leave_repo.dart';
import 'package:elvendb/apps/hr/pages/data.dart';
import 'package:elvendb/apps/hr/checkin.dart';
import 'package:elvendb/apps/hr/settings.dart';
import 'package:elvendb/dev/demo.dart';

class Person {
  Person({
    required this.id,
    required this.name,
    this.role = '',
    this.department = '',
    this.email = '',
    this.mobile = '',
    this.awayUntil,
    this.cameIn = false,
  });

  final String id;
  final String name;
  final String role;
  final String department;
  final String email;
  final String mobile;

  /// The last day of approved leave covering today; null when in.
  final DateTime? awayUntil;

  /// Has clocked in today.
  final bool cameIn;
}

/// The signed-in person's attendance today.
class ClockDay {
  ClockDay({this.cameIn, this.left, this.row, this.place});

  /// The site just checked in or out at, where a fence allowed it.
  final String? place;

  final DateTime? cameIn;
  final DateTime? left;
  final aw.Row? row;
}

class People {
  People({
    required this.everyone,
    required this.kinds,
    this.clock,
    this.linked = true,
  });

  final List<Person> everyone;

  /// The signed-in person's leave, by type.
  final List<LeaveKind> kinds;

  /// Null where the workspace keeps no attendance.
  final ClockDay? clock;
  final bool linked;

  List<Person> get present => [
    for (final p in everyone)
      if (p.cameIn && p.awayUntil == null) p,
  ];

  List<Person> get away => [
    for (final p in everyone)
      if (p.awayUntil != null) p,
  ];
}

class PeopleRepo {
  PeopleRepo._();

  static String? _c(String column) => Hr.col('attendance', column);

  static Future<People> load() async {
    if (kDemo) return Demo.people();
    final today = HrCalc.day(DateTime.now());
    final tomorrow = DateTime(today.year, today.month, today.day + 1);
    final rows = await HrData.people();
    final departments = await HrData.departmentNames();
    final leave = await HrData.leave(
      'approved',
      endsFrom: today,
      startsBefore: tomorrow,
    );
    final until = <String, DateTime>{};
    for (final r in leave) {
      final who = HrData.leaveEmployee(r);
      final to = HrData.leaveTo(r);
      if (who != null && to != null && HrData.covers(r, today)) until[who] = to;
    }
    String text(aw.Row r, String key) =>
        '${r.data[HrData.emp(key)] ?? ''}'.trim();
    final me = await Hr.myEmployeeId();
    var kinds = <LeaveKind>[];
    ClockDay? clock;
    if (me != null) {
      try {
        kinds = await LeaveRepo.kinds();
      } catch (_) {}
      if (Hr.tableOrNull('attendance') != null && _c('checkIn') != null) {
        final mine = await HrData.attendance(today, tomorrow, employeeId: me);
        final row = mine.firstOrNull;
        clock = ClockDay(
          cameIn: Hr.dateOf(row?.data[_c('checkIn')])?.toLocal(),
          left: Hr.dateOf(row?.data[_c('checkOut')])?.toLocal(),
          row: row,
        );
      }
    }
    // Everyone's attendance today, where this role may read it.
    final inToday = <String>{};
    if (Hr.tableOrNull('attendance') != null && _c('checkIn') != null) {
      try {
        for (final r in await HrData.attendance(today, tomorrow)) {
          final who = HrData.attendanceEmployee(r);
          if (who != null && r.data[_c('checkIn')] != null) inToday.add(who);
        }
      } catch (_) {}
    }
    return People(
      linked: me != null,
      kinds: kinds,
      clock: clock,
      everyone: [
        for (final r in rows)
          if (HrData.isActive(r))
            Person(
              id: r.$id,
              name: HrData.nameOf(r),
              role: text(r, 'position'),
              department:
                  departments[Hr.idOf(r.data[HrData.emp('department')])] ?? '',
              email: text(r, 'email'),
              mobile: text(r, 'mobile'),
              awayUntil: until[r.$id],
              cameIn: inToday.contains(r.$id),
            ),
      ],
    );
  }

  /// Clocks the signed-in person in, or out when they are in; saved the
  /// way the desktop's attendance page saves it.
  static Future<ClockDay> clock(ClockDay day, {Checked? checked}) async {
    final now = DateTime.now();
    final cameIn = day.cameIn ?? now;
    final left = day.cameIn == null ? null : now;
    final place = checked?.decision?.site?.name;
    if (kDemo) return ClockDay(cameIn: cameIn, left: left, place: place);
    final me = await Hr.myEmployeeId();
    if (me == null) throw StateError('not linked');
    final was = day.row?.data[_c('status')];
    final row = await HrData.write('attendance', {
      if (_c('employee') != null) _c('employee')!: me,
      if (_c('date') != null)
        _c('date')!: HrCalc.day(now).toUtc().toIso8601String(),
      if (_c('status') != null)
        _c(
          'status',
        )!: was is String && !const {'leave', 'absent', 'holiday'}.contains(was)
            ? was
            : HrSettings.current.isLate(cameIn)
            ? 'late'
            : 'present',
      if (_c('checkIn') != null)
        _c('checkIn')!: cameIn.toUtc().toIso8601String(),
      if (_c('checkOut') != null)
        _c('checkOut')!: left?.toUtc().toIso8601String(),
      if (_c('hours') != null)
        _c('hours')!: left == null ? null : HrCalc.hoursBetween(cameIn, left),
      if (checked != null)
        ...CheckIn.stamp(checked, comingIn: day.cameIn == null),
    }, row: day.row);
    return ClockDay(cameIn: cameIn, left: left, row: row, place: place);
  }
}
