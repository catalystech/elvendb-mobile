// Where a check-in may be made from: the rule the phone and the desktop
// app share.
import 'package:elvendb/apps/hr/geofence.dart';
import 'package:elvendb/apps/hr/settings.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  // The office, and spots at known distances north of it: one degree of
  // latitude is about 111.2 km.
  const office = GeoSpot(29.8683, 121.5440);
  GeoSpot north(double metres) =>
      GeoSpot(office.latitude + metres / 111195, office.longitude);
  const site = WorkSite(id: 'hq', name: 'Head office', spot: office);
  const plant = WorkSite(
    id: 'plant',
    name: 'Plant',
    spot: GeoSpot(29.95, 121.70),
    radius: 300,
  );

  CheckDecision decide({
    bool on = true,
    bool remote = false,
    bool exempt = false,
    List<WorkSite> sites = const [site, plant],
    String? own,
    GeoSpot? spot,
    double? accuracy,
  }) => Geofence.decide(
    on: on,
    remote: remote,
    exempt: exempt,
    sites: sites,
    own: own,
    spot: spot,
    accuracy: accuracy,
  );

  test('distance over the ground', () {
    expect(office.metresTo(office), 0);
    expect(office.metresTo(north(100)), closeTo(100, 1));
    // Shanghai to Beijing, about 1,068 km.
    expect(
      const GeoSpot(
        31.2304,
        121.4737,
      ).metresTo(const GeoSpot(39.9042, 116.4074)),
      closeTo(1068000, 5000),
    );
  });

  test('a spot is kept as longitude then latitude', () {
    expect(office.toJson(), [121.5440, 29.8683]);
    expect(GeoSpot.fromJson([121.5440, 29.8683])!.latitude, 29.8683);
    expect(GeoSpot.fromJson([200, 10]), isNull);
    expect(GeoSpot.fromJson('x'), isNull);
    expect(GeoSpot.fromJson(null), isNull);
  });

  test('inside the fence: checked in at the site', () {
    final d = decide(spot: north(60), accuracy: 10);
    expect(d.allowed, isTrue);
    expect(d.via, CheckVia.site);
    expect(d.site!.id, 'hq');
    expect(d.distance, closeTo(60, 1));
  });

  test('outside: refused, with the nearest site and how far', () {
    final d = decide(spot: north(400), accuracy: 10);
    expect(d.allowed, isFalse);
    expect(d.refusal, CheckRefusal.outside);
    expect(d.nearest!.id, 'hq');
    expect(d.distance, closeTo(400, 2));
  });

  test('no position: refused', () {
    expect(decide().refusal, CheckRefusal.noPosition);
  });

  test('a rough reading near the edge is not trusted; a fair one is', () {
    // 120 m out of 150, give or take 40: the centre is inside.
    expect(decide(spot: north(120), accuracy: 40).via, CheckVia.site);
    // Give or take 400: could be anywhere.
    expect(
      decide(spot: north(120), accuracy: 400).refusal,
      CheckRefusal.roughPosition,
    );
    // A rough reading wholly inside a big fence still counts.
    const big = WorkSite(id: 'b', name: 'Campus', spot: office, radius: 1000);
    expect(
      decide(sites: const [big], spot: north(120), accuracy: 400).via,
      CheckVia.site,
    );
  });

  test('remote workers, exemptions and no fencing are not held to a fence', () {
    expect(decide(remote: true).via, CheckVia.remote);
    expect(decide(on: false).via, CheckVia.remote);
    expect(decide(exempt: true, spot: north(5000)).via, CheckVia.exempt);
    // Working remotely wins over an exemption: nothing to exempt.
    expect(decide(remote: true, exempt: true).via, CheckVia.remote);
  });

  test('someone with a site of their own checks in only there', () {
    // At the head office, but assigned to the plant.
    final d = decide(own: 'plant', spot: north(10), accuracy: 5);
    expect(d.refusal, CheckRefusal.outside);
    expect(d.nearest!.id, 'plant');
    // Unassigned: any site.
    expect(decide(spot: north(10), accuracy: 5).site!.id, 'hq');
    // Their site is no longer in use: any site.
    const closed = WorkSite(
      id: 'plant',
      name: 'Plant',
      spot: GeoSpot(29.95, 121.70),
      active: false,
    );
    expect(
      decide(
        sites: const [site, closed],
        own: 'plant',
        spot: north(10),
        accuracy: 5,
      ).site!.id,
      'hq',
    );
  });

  test('fencing on with no usable site: refused, for HR to finish', () {
    const unplaced = WorkSite(id: 'x', name: 'New office');
    expect(decide(sites: const []).refusal, CheckRefusal.noSites);
    expect(decide(sites: const [unplaced]).refusal, CheckRefusal.noSites);
  });

  test('fencing is off until a workspace turns it on, and is kept', () {
    expect(const HrSettings().geofence, isFalse);
    expect(HrSettings.fromJson(const {}).geofence, isFalse);
    final on = const HrSettings().copyWith(geofence: true);
    expect(HrSettings.fromJson(on.toJson()).geofence, isTrue);
  });

  test('distances read simply', () {
    expect(Geofence.distance(118.6), '119 m');
    expect(Geofence.distance(1420), '1.4 km');
  });
}
