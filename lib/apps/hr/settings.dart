// Human Resources: what a workspace chooses for the whole app. The days
// and hours it works, when a check-in counts as late, its public
// holidays, the pay day and how amounts are written.
import 'dart:convert';

import 'package:elvendb/apis/core.dart';
import 'package:elvendb/apps/hr/keys.dart';
import 'package:elvendb/config/environment.dart';

/// Days nobody works: one day, or several in a row.
class Holiday {
  const Holiday(this.name, this.from, [DateTime? to]) : _to = to;
  final String name;
  final DateTime from;
  final DateTime? _to;
  DateTime get to => _to == null || _to.isBefore(from) ? from : _to;

  int get days => to.difference(from).inDays + 1;

  bool covers(DateTime day) {
    final d = DateTime(day.year, day.month, day.day);
    return !d.isBefore(from) && !d.isAfter(to);
  }

  static DateTime? _date(Object? text) {
    final d = DateTime.tryParse('${text ?? ''}');
    return d == null ? null : DateTime(d.year, d.month, d.day);
  }

  static String _iso(DateTime d) =>
      '${d.year.toString().padLeft(4, '0')}-'
      '${d.month.toString().padLeft(2, '0')}-'
      '${d.day.toString().padLeft(2, '0')}';

  /// Tells one holiday from another in a list.
  static String keyOf(Holiday h) => '${_iso(h.from)}.${h.name}';

  static Holiday? fromJson(Object? json) {
    if (json is! Map) return null;
    final from = _date(json['from']);
    if (from == null) return null;
    return Holiday('${json['name'] ?? ''}', from, _date(json['to']));
  }

  Map<String, dynamic> toJson() => {
    'name': name,
    'from': _iso(from),
    if (to != from) 'to': _iso(to),
  };
}

/// The pay a percentage is taken of, for one pay component: no lower
/// than [min] and no higher than [max] (minor units), when they are set.
class PayBase {
  const PayBase({this.min, this.max});
  final int? min;
  final int? max;

  bool get isEmpty => min == null && max == null;

  /// [basic] kept within the base. A max below the min is ignored.
  int of(int basic) {
    final lo = min != null && min! > 0 ? min : null;
    final hi = max != null && max! > 0 && (lo == null || max! >= lo)
        ? max
        : null;
    var base = basic;
    if (lo != null && base < lo) base = lo;
    if (hi != null && base > hi) base = hi;
    return base;
  }

  static PayBase? fromJson(Object? json) {
    if (json is! Map) return null;
    int? n(Object? v) => v is num && v > 0 ? v.round() : null;
    final base = PayBase(min: n(json['min']), max: n(json['max']));
    return base.isEmpty ? null : base;
  }

  Map<String, dynamic> toJson() => {'min': ?min, 'max': ?max};
}

class HrSettings {
  const HrSettings({
    this.workDays = const {1, 2, 3, 4, 5},
    this.dayStart = 9 * 60,
    this.dayEnd = 18 * 60,
    this.lateAfter,
    this.payDay,
    this.moneySign = true,
    this.geofence = false,
    this.holidays = const [],
    this.bases = const {},
  });

  /// The days of the week that are worked: 1 is Monday, 7 is Sunday.
  final Set<int> workDays;

  /// Minutes after midnight.
  final int dayStart;
  final int dayEnd;

  /// A check-in after this many minutes past midnight is late; null
  /// when lateness is not watched.
  final int? lateAfter;

  /// The day of the following month people are paid on; null when none
  /// is fixed.
  final int? payDay;

  /// Amounts with the currency's sign (¥18,000.00) and not its code
  /// (CNY 18,000.00).
  final bool moneySign;

  /// Whether check-ins are held to the work sites' fences. Off until
  /// the workspace turns it on.
  final bool geofence;

  final List<Holiday> holidays;

  /// Contribution bases, by pay component id.
  final Map<String, PayBase> bases;

  static int _minutes(Object? value, int fallback) =>
      value is num ? value.toInt().clamp(0, 24 * 60 - 1) : fallback;

  factory HrSettings.fromJson(Object? json) {
    if (json is! Map) return const HrSettings();
    final days = json['workDays'];
    return HrSettings(
      workDays: days is List
          ? {
              for (final d in days)
                if (d is num && d >= 1 && d <= 7) d.toInt(),
            }
          : const {1, 2, 3, 4, 5},
      dayStart: _minutes(json['dayStart'], 9 * 60),
      dayEnd: _minutes(json['dayEnd'], 18 * 60),
      lateAfter: json['lateAfter'] is num
          ? _minutes(json['lateAfter'], 0)
          : null,
      payDay: json['payDay'] is num
          ? (json['payDay'] as num).toInt().clamp(1, 31)
          : null,
      moneySign: json['moneySign'] != false,
      geofence: json['geofence'] == true,
      bases: {
        if (json['bases'] case final Map all)
          for (final e in all.entries) '${e.key}': ?PayBase.fromJson(e.value),
      },
      holidays: [
        if (json['holidays'] case final List list)
          for (final h in list) ?Holiday.fromJson(h),
      ]..sort((a, b) => a.from.compareTo(b.from)),
    );
  }

  Map<String, dynamic> toJson() => {
    'workDays': workDays.toList()..sort(),
    'dayStart': dayStart,
    'dayEnd': dayEnd,
    'lateAfter': lateAfter,
    'payDay': payDay,
    'moneySign': moneySign,
    'geofence': geofence,
    'holidays': [for (final h in holidays) h.toJson()],
    'bases': {for (final e in bases.entries) e.key: e.value.toJson()},
  };

  HrSettings copyWith({
    Set<int>? workDays,
    int? dayStart,
    int? dayEnd,
    int? Function()? lateAfter,
    int? Function()? payDay,
    bool? moneySign,
    bool? geofence,
    List<Holiday>? holidays,
    Map<String, PayBase>? bases,
  }) => HrSettings(
    workDays: workDays ?? this.workDays,
    dayStart: dayStart ?? this.dayStart,
    dayEnd: dayEnd ?? this.dayEnd,
    lateAfter: lateAfter == null ? this.lateAfter : lateAfter(),
    payDay: payDay == null ? this.payDay : payDay(),
    moneySign: moneySign ?? this.moneySign,
    geofence: geofence ?? this.geofence,
    holidays: holidays ?? this.holidays,
    bases: bases ?? this.bases,
  );

  /// The same with pay component [id] given [base], or none when it is
  /// null or empty.
  HrSettings withBase(String id, PayBase? base) => copyWith(
    bases: {
      for (final e in bases.entries)
        if (e.key != id) e.key: e.value,
      if (base != null && !base.isEmpty) id: base,
    },
  );

  // ----- what follows from them -----

  bool isHoliday(DateTime day) => holidays.any((h) => h.covers(day));

  /// A day people come in: a worked day of the week that is no holiday.
  bool isWorkingDay(DateTime day) =>
      workDays.contains(day.weekday) && !isHoliday(day);

  /// Working days from [from] to [to], both counted.
  int workingDays(DateTime from, DateTime to) {
    var day = DateTime(from.year, from.month, from.day);
    final last = DateTime(to.year, to.month, to.day);
    var count = 0;
    while (!day.isAfter(last)) {
      if (isWorkingDay(day)) count++;
      day = DateTime(day.year, day.month, day.day + 1);
    }
    return count;
  }

  /// Whether coming in at [time] is late.
  bool isLate(DateTime time) =>
      lateAfter != null && time.hour * 60 + time.minute > lateAfter!;

  /// "09:15" for 555.
  static String clock(int minutes) =>
      '${(minutes ~/ 60).toString().padLeft(2, '0')}:'
      '${(minutes % 60).toString().padLeft(2, '0')}';

  /// 555 for "09:15" or "9.15"; null when it is no time of day.
  static int? parseClock(String text) {
    final m = RegExp(r'^\s*(\d{1,2})\s*[:.]?\s*(\d{2})?\s*$').firstMatch(text);
    if (m == null) return null;
    final h = int.parse(m.group(1)!);
    final min = int.parse(m.group(2) ?? '0');
    return h > 23 || min > 59 ? null : h * 60 + min;
  }

  /// The signs of the currencies met most; others show their code.
  static const signs = {
    'CNY': '¥',
    'JPY': '¥',
    'USD': r'$',
    'EUR': '€',
    'GBP': '£',
    'INR': '₹',
    'KRW': '₩',
    'NGN': '₦',
    'UGX': 'USh ',
    'KES': 'KSh ',
    'TZS': 'TSh ',
    'ZAR': 'R ',
  };

  /// What stands before an amount in [code].
  String lead(String code) =>
      moneySign ? (signs[code.toUpperCase()] ?? '$code ') : '$code ';

  // ----- the workspace's choice -----

  static HrSettings get current =>
      HrSettings.fromJson(Hr.install?.settings['hr']);

  static Future<void> save(HrSettings value) async {
    final install = Hr.install!;
    final settings = {...install.settings, 'hr': value.toJson()};
    await Core.instance.tablesDB.updateRow(
      databaseId: Environment.core,
      tableId: Environment.appInstalls,
      rowId: install.$id,
      data: {'settings': jsonEncode(settings)},
    );
    install.settings = settings;
  }
}
