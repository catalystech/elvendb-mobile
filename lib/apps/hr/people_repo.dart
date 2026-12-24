// People, as the phone shows them: who works here, who is away today,
// and the signed-in person's own day (clocking in and out).
import 'package:appwrite/appwrite.dart' show Query;
import 'package:appwrite/models.dart' as aw;
import 'package:elvendb/apps/hr/keys.dart';
import 'package:elvendb/apps/hr/leave_repo.dart';
import 'package:elvendb/apps/hr/pages/data.dart';
import 'package:elvendb/apps/hr/checkin.dart';
import 'package:elvendb/apps/hr/settings.dart';
import 'package:elvendb/base/paged_rows.dart';
import 'package:elvendb/dev/demo.dart';
import 'package:elvendb/dev/demo_lists.dart';
import 'package:elvendb/ui/paged.dart';
import 'package:flutter/foundation.dart' show ValueNotifier;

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

  /// The people as last read. Home, People and Me each show the
  /// signed-in person's day, so a read made for one reaches them all.
  static final latest = ValueNotifier<People?>(null);

  /// Counts the reads: one begun before a clock-in may come back after
  /// the one begun since, and must not put the old day back.
  static int _asked = 0;
  static Future<People>? _reading;

  static Future<People> load() async {
    final asked = ++_asked;
    final reading = _read();
    _reading = reading;
    try {
      final got = await reading;
      if (asked == _asked) latest.value = got;
      return got;
    } finally {
      if (asked == _asked) _reading = null;
    }
  }

  /// For a page that only wants the people there: waits on a read
  /// already under way rather than making the same one beside it.
  static Future<People> ready() => _reading ?? load();

  /// Whoever signs in next starts with nothing read, and a read still
  /// out for the last person is not taken.
  static void forget() {
    _asked++;
    _reading = null;
    _departments = null;
    latest.value = null;
  }

  static Future<People> _read() async {
    if (kDemo) return Demo.read(() => Demo.people());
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

  static Map<String, String>? _departments;

  /// The columns a name is kept in, as far as this workspace maps them.
  static List<String> get _names => [
    for (final key in const ['fullname', 'firstname', 'lastname'])
      ?HrData.emp(key),
  ];

  /// How a typed name is asked of the server: by what any of the name
  /// columns contains, as the desktop's people pages ask it. A
  /// full-text index is not used even where there is one: it matches
  /// whole words, so part of a name, or a one-character family name,
  /// would find nobody.
  static String nameQuery(String text, {required List<String> names}) {
    final any = [for (final c in names) Query.contains(c, text)];
    return any.length == 1 ? any.single : Query.or(any);
  }

  /// What puts someone in the directory, and in what [ask] searches.
  static List<String> _listed(PageAsk ask) {
    final status = HrData.emp('status');
    final names = _names;
    return [
      // Working here now: active, or with no status set.
      if (status != null)
        Query.or([Query.isNull(status), Query.equal(status, 'active')]),
      if (ask.searching && names.isNotEmpty)
        nameQuery(ask.search, names: names),
    ];
  }

  /// One page of everyone who works here now, by name, with how many
  /// there are; [ask]'s search narrows it to the names that match.
  /// Who is away or in today is not read here: the page lays that over
  /// from what it already holds.
  static Future<PageOf<Person>> directory(
    PageAsk ask, {
    required bool total,
  }) async {
    if (kDemo) return DemoLists.directory(ask);
    final table = HrData.employees;
    if (table == null) return const PageOf([], total: 0);
    final name = HrData.emp('fullname');
    final page = await PagedRows.page(
      table.$id,
      ask,
      where: _listed(ask),
      // Every column, as the directory has always read them.
      select: const ['*'],
      order: [if (name != null) Query.orderAsc(name)],
      total: total,
    );
    try {
      _departments ??= await HrData.departmentNames();
    } catch (_) {}
    String text(aw.Row r, String key) =>
        '${r.data[HrData.emp(key)] ?? ''}'.trim();
    return PageOf([
      for (final r in page.rows)
        Person(
          id: r.$id,
          name: HrData.nameOf(r),
          role: text(r, 'position'),
          department:
              _departments?[Hr.idOf(r.data[HrData.emp('department')])] ?? '',
          email: text(r, 'email'),
          mobile: text(r, 'mobile'),
        ),
    ], total: page.total);
  }

  /// The directory is about to be read afresh: the departments' names,
  /// kept from page to page, are read again with it.
  static void directoryAgain() => _departments = null;

  /// How many people [ask] lists, without reading them; null when that
  /// could not be counted.
  static Future<int?> directoryCount(PageAsk ask) async {
    if (kDemo) return (await DemoLists.directory(ask.at(0))).total;
    final table = HrData.employees;
    if (table == null) return null;
    return PagedRows.count(table.$id, _listed(ask));
  }

  /// Whether the directory can be searched: a name column is mapped.
  static bool get searchable => kDemo || _names.isNotEmpty;

  /// The employees table's kept count is of everyone ever employed, so
  /// it is only word that the list may have changed, never its total.
  static LiveCount? get directoryLive => kDemo || HrData.employees == null
      ? null
      : PagedRows.live(HrData.employees!.$id);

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
