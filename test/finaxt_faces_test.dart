// The faces of borrowers: a person's own picture, a company's by the
// person who stands for it, and never an employee namesake's.
import 'dart:convert';
import 'dart:typed_data';

import 'package:elvendb/apps/finaxt/faces.dart';
import 'package:elvendb/apps/finaxt/money_parts.dart';
import 'package:elvendb/apps/shared/employee_photos.dart';
import 'package:elvendb/dev/demo_base.dart';
import 'package:elvendb/ui/theme.dart';
import 'package:fluent_ui/fluent_ui.dart';
import 'package:flutter_test/flutter_test.dart';

final _png = base64Decode(
  'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mNk+M9QDwADhgGAWjR9awAAAABJRU5ErkJggg==',
);

Widget _app(Widget child) => FluentApp(
  theme: deckTheme(Brightness.light),
  home: Center(child: child),
);

void main() {
  setUp(() {
    EmployeePhotos.forget();
    FxFaces.forget();
    EmployeePhotos.fetcher = (_) async => Uint8List.fromList(_png);
    FxFaces.finder = null;
  });
  tearDown(() {
    EmployeePhotos.fetcher = null;
    FxFaces.finder = null;
  });

  test('a file cell holds one id or a list of them', () {
    expect(FxFaces.first('f1'), 'f1');
    expect(FxFaces.first(['f2', 'f3']), 'f2');
    expect(FxFaces.first(''), isNull);
    expect(FxFaces.first(const []), isNull);
    expect(FxFaces.first(null), isNull);
  });

  test('a company\'s person is the one link to the people\'s table', () {
    final db = DemoBase.schema();
    final orders = db.tables.firstWhere((t) => t.$id == 'orders');
    expect(FxFaces.keyPerson(orders, 'customers'), 'customer');
    expect(FxFaces.keyPerson(orders, 'nobody'), isNull);
  });

  test('a company is asked about once, and a failure gives none', () async {
    var asked = 0;
    FxFaces.finder = (id) async {
      asked++;
      if (id == 'bad') throw StateError('gone');
      return 'face-$id';
    };
    expect(await FxFaces.firm('a'), 'face-a');
    expect(await FxFaces.firm('a'), 'face-a');
    expect(asked, 1);
    expect(await FxFaces.firm('bad'), isNull);
  });

  testWidgets('a person shows their own picture', (tester) async {
    await tester.pumpWidget(_app(const PartyFace(name: '林晓梅', face: 'f1')));
    await tester.pump();
    await tester.pump();
    expect(find.byType(Image), findsOneWidget);
  });

  testWidgets('a borrower never gets an employee namesake\'s picture', (
    tester,
  ) async {
    EmployeePhotos.note('e1', '林晓梅', 'employee-file');
    await tester.pumpWidget(_app(const PartyFace(name: '林晓梅')));
    await tester.pump();
    await tester.pump();
    expect(find.byType(Image), findsNothing);
  });

  testWidgets('a company shows its person, or its sign', (tester) async {
    FxFaces.finder = (id) async => id == 'with' ? 'f9' : null;
    await tester.pumpWidget(
      _app(
        const Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            PartyFace(name: '明远包装', company: true, firmId: 'with'),
            PartyFace(name: '恒通贸易', company: true, firmId: 'without'),
            PartyFace(name: '无名公司', company: true),
          ],
        ),
      ),
    );
    await tester.pump();
    await tester.pump();
    await tester.pump();
    expect(find.byType(Image), findsOneWidget);
    expect(find.byType(HueDisc), findsNWidgets(3));
    expect(tester.takeException(), isNull);
  });
}
