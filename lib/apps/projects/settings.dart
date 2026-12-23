// Project Management: what a workspace sets for itself. How long a
// working day is, how a timer's reading is rounded, whether time is
// billable unless said otherwise, and which board columns are used.
import 'dart:convert';

import 'package:elvendb_mobile/apis/core.dart';
import 'package:elvendb_mobile/apps/projects/keys.dart';
import 'package:elvendb_mobile/config/environment.dart';

class PmSettings {
  const PmSettings({
    this.hoursPerDay = 8,
    this.daysPerWeek = 5,
    this.roundTo = 15,
    this.billable = true,
    this.review = true,
    this.colors = const {},
  });

  /// A full day of work, in hours.
  final double hoursPerDay;

  /// Working days in a week; with [hoursPerDay] it gives the week's
  /// target on the time sheet.
  final int daysPerWeek;

  /// Minutes a timer's reading is rounded to: 1, 5, 6, 10, 15, 30 or 60.
  final int roundTo;

  /// Whether logged time starts as billable.
  final bool billable;

  /// Whether the board has a Review column. Without it, tasks in review
  /// are shown under In progress.
  final bool review;

  /// A project's chosen colour (ARGB), by project id. One without is
  /// given a colour from its id.
  final Map<String, int> colors;

  static const steps = [1, 5, 6, 10, 15, 30, 60];

  double get weekTarget => hoursPerDay * daysPerWeek;

  /// The board's columns, in order.
  List<String> get columns => [
    for (final s in Pm.boardStatuses)
      if (review || s != 'review') s,
  ];

  /// The board column a task in [status] is shown in.
  String columnOf(String? status) =>
      !review && status == 'review' ? 'inProgress' : status ?? 'todo';

  /// A timer's reading as hours to log: to the nearest step, and at
  /// least one step.
  double rounded(Duration time) {
    final step = roundTo * 60;
    final n = (time.inSeconds / step).round();
    return (n < 1 ? 1 : n) * roundTo / 60;
  }

  factory PmSettings.fromJson(Object? json) {
    if (json is! Map) return const PmSettings();
    const d = PmSettings();
    final hours = json['hoursPerDay'];
    final days = json['daysPerWeek'];
    final round = json['roundTo'];
    return PmSettings(
      hoursPerDay: hours is num && hours > 0 && hours <= 24
          ? hours.toDouble()
          : d.hoursPerDay,
      daysPerWeek: days is int && days >= 1 && days <= 7 ? days : d.daysPerWeek,
      roundTo: round is int && steps.contains(round) ? round : d.roundTo,
      billable: json['billable'] is bool
          ? json['billable'] as bool
          : d.billable,
      review: json['review'] is bool ? json['review'] as bool : d.review,
      colors: {
        if (json['colors'] case final Map m)
          for (final e in m.entries)
            if (e.value is int) '${e.key}': e.value as int,
      },
    );
  }

  Map<String, dynamic> toJson() => {
    'hoursPerDay': hoursPerDay,
    'daysPerWeek': daysPerWeek,
    'roundTo': roundTo,
    'billable': billable,
    'review': review,
    if (colors.isNotEmpty) 'colors': colors,
  };

  PmSettings copyWith({
    double? hoursPerDay,
    int? daysPerWeek,
    int? roundTo,
    bool? billable,
    bool? review,
    Map<String, int>? colors,
  }) => PmSettings(
    hoursPerDay: hoursPerDay ?? this.hoursPerDay,
    daysPerWeek: daysPerWeek ?? this.daysPerWeek,
    roundTo: roundTo ?? this.roundTo,
    billable: billable ?? this.billable,
    review: review ?? this.review,
    colors: colors ?? this.colors,
  );

  /// With [projectId] given [color], or back to its own when null.
  PmSettings withColor(String projectId, int? color) => copyWith(
    colors: {
      for (final e in colors.entries)
        if (e.key != projectId) e.key: e.value,
      if (color != null) projectId: color,
    },
  );

  static PmSettings get current {
    try {
      return PmSettings.fromJson(
        Core.instance.central.getApp(Pm.appId).settings['projects'],
      );
    } catch (_) {
      return const PmSettings();
    }
  }

  static Future<void> save(PmSettings value) async {
    final install = Core.instance.central.getApp(Pm.appId);
    final settings = {...install.settings, 'projects': value.toJson()};
    await Core.instance.tablesDB.updateRow(
      databaseId: Environment.core,
      tableId: Environment.appInstalls,
      rowId: install.$id,
      data: {'settings': jsonEncode(settings)},
    );
    install.settings = settings;
  }
}
