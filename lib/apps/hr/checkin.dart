// Human Resources: checking in from the phone where the workspace fences
// its work sites. This gathers what the rule in geofence.dart needs (the
// person, their requests, the sites, and the phone's position when it
// comes to that) and puts the question to it.
import 'dart:async';

import 'package:appwrite/appwrite.dart';
import 'package:appwrite/models.dart' as aw;
import 'package:elvendb/apis/core.dart';
import 'package:elvendb/apps/hr/geofence.dart';
import 'package:elvendb/apps/hr/keys.dart';
import 'package:elvendb/apps/hr/pages/data.dart';
import 'package:elvendb/apps/shared/employees.dart';
import 'package:elvendb/dev/demo.dart';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:geolocator/geolocator.dart';

/// Why the phone gave no position.
enum NoPosition {
  /// Location is switched off for the whole phone.
  off,

  /// The person has not let the app read it.
  denied,

  /// They said no for good: only the phone's settings can change it.
  deniedForever,

  /// The position comes from an app that makes one up.
  mocked,

  /// Nothing came back in time.
  timeout,
}

/// What the phone read: a spot, or why not.
class Reading {
  const Reading.at(this.spot, this.accuracy) : problem = null;
  const Reading.none(NoPosition this.problem) : spot = null, accuracy = null;

  final GeoSpot? spot;
  final double? accuracy;
  final NoPosition? problem;
}

class Locator {
  Locator._();

  /// Reads where the phone is, asking leave to if it has not been given.
  /// Only a fresh reading will do: one kept from earlier could be from
  /// somewhere else.
  static Future<Reading> read() async {
    if (kDemo) {
      return Reading.at(
        Demo.away ? const GeoSpot(29.8721, 121.5440) : Demo.office,
        12,
      );
    }
    try {
      if (!await Geolocator.isLocationServiceEnabled()) {
        return const Reading.none(NoPosition.off);
      }
      var leave = await Geolocator.checkPermission();
      if (leave == LocationPermission.denied) {
        leave = await Geolocator.requestPermission();
      }
      if (leave == LocationPermission.denied) {
        return const Reading.none(NoPosition.denied);
      }
      if (leave == LocationPermission.deniedForever) {
        return const Reading.none(NoPosition.deniedForever);
      }
      final at = await Geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(
          accuracy: LocationAccuracy.high,
          timeLimit: Duration(seconds: 20),
        ),
      );
      if (at.isMocked) return const Reading.none(NoPosition.mocked);
      return Reading.at(GeoSpot(at.latitude, at.longitude), at.accuracy);
    } on TimeoutException {
      return const Reading.none(NoPosition.timeout);
    } on LocationServiceDisabledException {
      return const Reading.none(NoPosition.off);
    } on PermissionDeniedException {
      return const Reading.none(NoPosition.denied);
    } catch (_) {
      return const Reading.none(NoPosition.timeout);
    }
  }

  /// Opens the phone's settings where [problem] is put right.
  static Future<void> settings(NoPosition problem) async {
    if (kDemo || kIsWeb) return;
    if (problem == NoPosition.off) {
      await Geolocator.openLocationSettings();
    } else {
      await Geolocator.openAppSettings();
    }
  }
}

/// The answer for one check-in or check-out, with what led to it.
class Checked {
  const Checked(this.decision, {this.reading});

  /// Null where the workspace does not fence: nothing is asked, and
  /// nothing about where is kept.
  final CheckDecision? decision;

  /// What the phone read, where it was asked.
  final Reading? reading;

  bool get allowed => decision?.allowed ?? true;
}

class CheckIn {
  CheckIn._();

  /// Whether people here can ask to check in away from the site.
  static bool get canAsk =>
      kDemo ||
      (Geofence.isOn &&
          Hr.tableOrNull(Geofence.remoteRequests) != null &&
          Hr.col(Geofence.remoteRequests, 'employee') != null);

  /// Decides a check-in or check-out made now by the employee [me].
  ///
  /// The phone's position is read only when the answer turns on it:
  /// someone working remotely, or with an approved request for today, is
  /// never asked where they are.
  static Future<Checked> decide(String me) async {
    final today = DateTime.now();
    if (kDemo) {
      final first = _rule(spot: null);
      if (first.refusal != CheckRefusal.noPosition) return Checked(first);
      final reading = await Locator.read();
      return Checked(
        _rule(spot: reading.spot, accuracy: reading.accuracy),
        reading: reading,
      );
    }
    if (!Geofence.isOn) return const Checked(null);

    final employees = Hr.table(Employees.tableKey);
    final person = await Core.instance.tablesDB.getRow(
      databaseId: Core.instance.db,
      tableId: employees.$id,
      rowId: me,
    );
    final remote = Geofence.isRemote(person);
    var exempt = false;
    if (!remote) {
      try {
        exempt = Geofence.isExempt(await requests(me), me, today);
      } catch (_) {}
    }
    var sites = const <WorkSite>[];
    if (!remote && !exempt) {
      sites = [
        for (final r in await HrData.list(Hr.tableOrNull(WorkSite.table), [
          Query.limit(500),
        ]))
          WorkSite.fromRow(r),
      ];
    }
    CheckDecision rule({GeoSpot? spot, double? accuracy}) => Geofence.decide(
      on: true,
      remote: remote,
      exempt: exempt,
      sites: sites,
      own: Geofence.siteOf(person),
      spot: spot,
      accuracy: accuracy,
    );

    final first = rule();
    if (first.refusal != CheckRefusal.noPosition) return Checked(first);
    final reading = await Locator.read();
    return Checked(
      rule(spot: reading.spot, accuracy: reading.accuracy),
      reading: reading,
    );
  }

  static CheckDecision _rule({GeoSpot? spot, double? accuracy}) =>
      Geofence.decide(
        on: true,
        remote: false,
        exempt: Demo.remoteApproved,
        sites: Demo.sites,
        spot: spot,
        accuracy: accuracy,
      );

  /// The remote requests of the employee [me], newest first.
  static Future<List<aw.Row>> requests(String me) {
    final mine = Hr.col(Geofence.remoteRequests, 'employee');
    return HrData.list(Hr.tableOrNull(Geofence.remoteRequests), [
      if (mine != null) Query.equal(mine, me),
      Query.orderDesc(r'$createdAt'),
      Query.limit(100),
    ]);
  }

  /// What a check-in or check-out adds to the day's row: how it was
  /// made, where from when the fence was what allowed it, and at which
  /// site on the way in.
  static Map<String, dynamic> stamp(Checked checked, {required bool comingIn}) {
    final decision = checked.decision;
    final via = decision?.via;
    if (via == null) return const {};
    String? c(String column) => Hr.col('attendance', column);
    final spot = via == CheckVia.site ? checked.reading?.spot : null;
    return {
      ?c(comingIn ? 'checkInVia' : 'checkOutVia'): via.name,
      if (spot != null)
        ?c(comingIn ? 'checkInPlace' : 'checkOutPlace'): spot.toJson(),
      if (comingIn && decision?.site != null) ?c('site'): decision!.site!.id,
    };
  }
}

/// A request to check in away from the work site for some days.
class RemoteAsk {
  const RemoteAsk({
    required this.id,
    required this.from,
    required this.to,
    required this.status,
    this.reason = '',
    this.row,
  });

  final String id;
  final DateTime from;
  final DateTime to;

  /// pending, approved, rejected or cancelled.
  final String status;
  final String reason;
  final aw.Row? row;

  static String? _c(String column) => Hr.col(Geofence.remoteRequests, column);

  static DateTime? _day(Object? v) {
    final t = DateTime.tryParse('${v ?? ''}')?.toLocal();
    return t == null ? null : DateTime(t.year, t.month, t.day);
  }

  static RemoteAsk? fromRow(aw.Row r) {
    final from = _day(r.data[_c('startDate')]);
    if (from == null) return null;
    return RemoteAsk(
      id: r.$id,
      from: from,
      to: _day(r.data[_c('endDate')]) ?? from,
      status: '${r.data[_c('status')] ?? 'pending'}',
      reason: '${r.data[_c('reason')] ?? ''}'.trim(),
      row: r,
    );
  }

  /// The signed-in person's requests, newest first.
  static Future<List<RemoteAsk>> mine() async {
    if (kDemo) return [...Demo.remoteAsks];
    final me = await Hr.myEmployeeId();
    if (me == null) return const [];
    return [for (final r in await CheckIn.requests(me)) ?fromRow(r)];
  }

  /// Asks for [from] to [to], for the signed-in person. Saved as the
  /// desktop saves one, always as pending.
  static Future<void> send(DateTime from, DateTime to, String reason) async {
    if (kDemo) {
      Demo.remoteAsks.insert(
        0,
        RemoteAsk(
          id: 'r${Demo.remoteAsks.length}',
          from: from,
          to: to,
          status: 'pending',
          reason: reason.trim(),
        ),
      );
      return;
    }
    final me = await Hr.myEmployeeId();
    if (me == null) throw StateError('not linked');
    String iso(DateTime d) =>
        DateTime(d.year, d.month, d.day).toUtc().toIso8601String();
    await HrData.write(Geofence.remoteRequests, {
      ?_c('employee'): me,
      ?_c('startDate'): iso(from),
      ?_c('endDate'): iso(to),
      ?_c('status'): 'pending',
      ?_c('reason'): reason.trim().isEmpty ? null : reason.trim(),
    });
  }

  /// Takes back a request that has not been decided.
  static Future<void> cancel(RemoteAsk ask) async {
    if (kDemo) {
      Demo.remoteAsks.removeWhere((a) => a.id == ask.id);
      return;
    }
    final status = _c('status');
    if (status == null || ask.row == null) throw StateError('no status');
    await HrData.write(Geofence.remoteRequests, {
      status: 'cancelled',
    }, row: ask.row);
  }
}
