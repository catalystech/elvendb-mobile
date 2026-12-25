// Employee pictures: a disc drawn from a name finds the one person of
// that name, and falls back to initials when it must.
import 'dart:convert';
import 'dart:typed_data';

import 'package:elvendb/apps/shared/employee_photos.dart';
import 'package:elvendb/ui/parts.dart';
import 'package:elvendb/ui/theme.dart';
import 'package:fluent_ui/fluent_ui.dart';
import 'package:flutter_test/flutter_test.dart';

// A one-pixel PNG.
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
    EmployeePhotos.fetcher = null;
  });

  test('a name finds its one person, never one of two', () {
    EmployeePhotos.note('a', '王丽', 'file-a');
    expect(EmployeePhotos.named(' 王丽 '), 'file-a');
    EmployeePhotos.note('b', 'Grace Nakato', null);
    expect(EmployeePhotos.named('grace nakato'), isNull);
    // A second person of the same name: no picture for either.
    EmployeePhotos.note('c', '王丽', 'file-c');
    expect(EmployeePhotos.named('王丽'), isNull);
    // The same person read again changes nothing.
    EmployeePhotos.note('b', 'Grace Nakato', 'file-b');
    expect(EmployeePhotos.named('Grace Nakato'), 'file-b');
  });

  test('a picture is asked for once, and a failure is quiet', () async {
    var asked = 0;
    EmployeePhotos.fetcher = (id) async {
      asked++;
      if (id == 'bad') throw StateError('gone');
      return Uint8List.fromList(_png);
    };
    expect(await EmployeePhotos.bytes('ok'), isNotNull);
    expect(await EmployeePhotos.bytes('ok'), isNotNull);
    expect(asked, 1);
    expect(await EmployeePhotos.bytes('bad'), isNull);
    expect(await EmployeePhotos.bytes('bad'), isNull);
    expect(asked, 2);
  });

  testWidgets('the disc shows the picture over the initials', (tester) async {
    EmployeePhotos.fetcher = (_) async => Uint8List.fromList(_png);
    EmployeePhotos.note('a', 'Grace Nakato', 'file-a');
    await tester.pumpWidget(_app(const PersonDisc(name: 'Grace Nakato')));
    expect(find.text('GN'), findsOneWidget);
    await tester.pump();
    await tester.pump();
    expect(find.byType(Image), findsOneWidget);
    expect(find.text('GN'), findsOneWidget);
  });

  testWidgets('no picture, a plain disc or a failure: initials alone', (
    tester,
  ) async {
    EmployeePhotos.fetcher = (_) async => throw StateError('gone');
    EmployeePhotos.note('a', 'Grace Nakato', 'file-a');
    await tester.pumpWidget(
      _app(
        const Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            PersonDisc(name: 'Grace Nakato'),
            PersonDisc(name: 'Grace Nakato', plain: true),
            PersonDisc(name: 'Someone Else'),
          ],
        ),
      ),
    );
    await tester.pump();
    await tester.pump();
    expect(find.byType(Image), findsNothing);
    expect(find.text('GN'), findsNWidgets(2));
    expect(tester.takeException(), isNull);
  });
}
