// Human Resources: where a check-in may be made from.
//
// A workspace may fence its work sites: a place and a radius around it.
// With fencing on, someone who works on site checks in and out inside a
// site's fence. Three things lift that: the person works remotely, they
// hold an approved remote request that covers the day, or the workspace
// does not fence at all.
//
// The rule is decided here, from plain values, so the phone and the
// desktop app agree: this file is the desktop's, kept word for word. The phone reads its position; HR entering a day by
// hand is not held to a fence.
import 'dart:math' as math;

import 'package:appwrite/models.dart' as aw;
import 'package:elvendb/apps/hr/keys.dart';
import 'package:elvendb/apps/hr/settings.dart';
import 'package:elvendb/apps/shared/employees.dart';

/// A spot on the map. The server keeps one as `[longitude, latitude]`.
class GeoSpot {
  const GeoSpot(this.latitude, this.longitude);
  final double latitude;
  final double longitude;

  bool get isValid =>
      latitude.abs() <= 90 &&
      longitude.abs() <= 180 &&
      latitude.isFinite &&
      longitude.isFinite;

  static GeoSpot? fromJson(Object? value) {
    if (value is List && value.length >= 2) {
      final lng = value[0], lat = value[1];
      if (lng is num && lat is num) {
        final spot = GeoSpot(lat.toDouble(), lng.toDouble());
        return spot.isValid ? spot : null;
      }
    }
    return null;
  }

  List<double> toJson() => [longitude, latitude];

  /// "31.2304, 121.4737"
  String get text =>
      '${latitude.toStringAsFixed(4)}, ${longitude.toStringAsFixed(4)}';

  /// Metres to [other] over the ground (haversine).
  double metresTo(GeoSpot other) {
    const earth = 6371008.8;
    double rad(double d) => d * math.pi / 180;
    final dLat = rad(other.latitude - latitude);
    final dLng = rad(other.longitude - longitude);
    final a =
        math.sin(dLat / 2) * math.sin(dLat / 2) +
        math.cos(rad(latitude)) *
            math.cos(rad(other.latitude)) *
            math.sin(dLng / 2) *
            math.sin(dLng / 2);
    return 2 * earth * math.asin(math.min(1, math.sqrt(a)));
  }
}

/// A place people check in at, and the fence around it.
class WorkSite {
  const WorkSite({
    required this.id,
    required this.name,
    this.spot,
    this.radius = defaultRadius,
    this.active = true,
    this.address = '',
  });
  final String id;
  final String name;
  final String address;
  final GeoSpot? spot;

  /// Metres around [spot] that count as being there.
  final int radius;
  final bool active;

  static const table = 'workSites';
  static const defaultRadius = 150;
  static const minRadius = 30;

  /// A site fences only when it is in use and has a place.
  bool get fences => active && spot != null;

  static WorkSite fromRow(aw.Row r) {
    Object? v(String column) => r.data[Hr.col(table, column)];
    final radius = Hr.numberOf(v('radius')).round();
    return WorkSite(
      id: r.$id,
      name: '${v('name') ?? ''}'.trim(),
      address: '${v('address') ?? ''}'.trim(),
      spot: GeoSpot.fromJson(v('location')),
      radius: radius < minRadius ? defaultRadius : radius,
      active: v('active') != false,
    );
  }
}

/// How a check-in or check-out was made; kept on the attendance row.
enum CheckVia { site, remote, exempt, manual }

/// Why a check-in is refused.
enum CheckRefusal {
  /// The phone gave no position (off, or not allowed).
  noPosition,

  /// The position is too rough to tell which side of a fence it is on.
  roughPosition,

  /// Outside every fence the person may use.
  outside,

  /// Fencing is on, but no site has a place yet: HR has to finish setup.
  noSites,
}

/// The answer for one check-in or check-out.
class CheckDecision {
  const CheckDecision.allowed(this.via, {this.site, this.distance})
    : refusal = null,
      nearest = null;
  const CheckDecision.refused(this.refusal, {this.nearest, this.distance})
    : via = null,
      site = null;

  final CheckVia? via;
  final CheckRefusal? refusal;

  /// The site checked in at.
  final WorkSite? site;

  /// When refused for being outside: the closest site, to say how far.
  final WorkSite? nearest;

  /// Metres from the centre of [site] or [nearest].
  final double? distance;

  bool get allowed => via != null;
}

class Geofence {
  Geofence._();

  static const remoteRequests = 'remoteRequests';

  /// A position rougher than this (metres) is not trusted against a
  /// fence, unless the whole of it lies inside.
  static const roughest = 100.0;

  /// Decides a check-in or check-out made on [day].
  ///
  /// [on]: whether the workspace fences. [remote]: the person works
  /// remotely. [exempt]: an approved remote request covers [day].
  /// [sites]: the workspace's sites. [own]: the person's site, when they
  /// have one; they may then use only that one. [spot] and [accuracy]
  /// (metres) are what the phone read.
  static CheckDecision decide({
    required bool on,
    required bool remote,
    required bool exempt,
    required List<WorkSite> sites,
    String? own,
    GeoSpot? spot,
    double? accuracy,
  }) {
    if (!on || remote) return const CheckDecision.allowed(CheckVia.remote);
    if (exempt) return const CheckDecision.allowed(CheckVia.exempt);

    var fenced = sites.where((s) => s.fences).toList();
    if (fenced.isEmpty) {
      return const CheckDecision.refused(CheckRefusal.noSites);
    }
    // Someone with a site of their own checks in there; if that site is
    // gone or not in use, any site will do.
    final mine = fenced.where((s) => s.id == own).toList();
    if (mine.isNotEmpty) fenced = mine;

    if (spot == null || !spot.isValid) {
      return const CheckDecision.refused(CheckRefusal.noPosition);
    }
    WorkSite? nearest;
    double? least;
    for (final site in fenced) {
      final d = spot.metresTo(site.spot!);
      if (least == null || d < least) {
        least = d;
        nearest = site;
      }
    }
    final slack = accuracy == null || accuracy < 0 ? 0.0 : accuracy;
    // Inside even at the far edge of the reading's error: certainly in.
    if (least! + slack <= nearest!.radius) {
      return CheckDecision.allowed(
        CheckVia.site,
        site: nearest,
        distance: least,
      );
    }
    if (least <= nearest.radius) {
      // The reading's centre is inside but its error crosses the fence.
      return slack > roughest
          ? CheckDecision.refused(
              CheckRefusal.roughPosition,
              nearest: nearest,
              distance: least,
            )
          : CheckDecision.allowed(
              CheckVia.site,
              site: nearest,
              distance: least,
            );
    }
    return CheckDecision.refused(
      CheckRefusal.outside,
      nearest: nearest,
      distance: least,
    );
  }

  /// Whether [person] works remotely.
  static bool isRemote(aw.Row person) =>
      person.data[Hr.col(Employees.tableKey, 'workMode')] == 'remote';

  /// The id of [person]'s own site, if they have one.
  static String? siteOf(aw.Row person) =>
      Hr.idOf(person.data[Hr.col(Employees.tableKey, 'workSite')]);

  /// Whether one of [requests] (rows of remote requests) is approved,
  /// is [employeeId]'s and covers [day].
  ///
  /// A row that does not say whose it is (the server leaves a relation
  /// out unless it is asked for) counts as theirs when [theirs] is set:
  /// pass it when the rows were fetched for that one person.
  static bool isExempt(
    List<aw.Row> requests,
    String employeeId,
    DateTime day, {
    bool theirs = false,
  }) {
    String? c(String column) => Hr.col(remoteRequests, column);
    final d = DateTime(day.year, day.month, day.day);
    DateTime? date(Object? v) {
      final t = DateTime.tryParse('${v ?? ''}')?.toLocal();
      return t == null ? null : DateTime(t.year, t.month, t.day);
    }

    for (final r in requests) {
      if (r.data[c('status')] != 'approved') continue;
      final whose = Hr.idOf(r.data[c('employee')]);
      if (whose == null ? !theirs : whose != employeeId) continue;
      final from = date(r.data[c('startDate')]);
      final to = date(r.data[c('endDate')]) ?? from;
      if (from == null) continue;
      if (!d.isBefore(from) && !d.isAfter(to!)) return true;
    }
    return false;
  }

  /// Whether this workspace fences: it chose to, and the app has the
  /// table for sites.
  static bool get isOn =>
      HrSettings.current.geofence && Hr.tableOrNull(WorkSite.table) != null;

  /// "120 m" or "1.4 km".
  static String distance(double metres) => metres < 1000
      ? '${metres.round()} m'
      : '${(metres / 1000).toStringAsFixed(1)} km';
}
