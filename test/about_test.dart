// About: the worked-out words (copyright years, the server's name),
// and the page itself in both themes with its facts on it.
import 'package:elvendb/apis/core.dart';
import 'package:elvendb/config/environment.dart';
import 'package:elvendb/dev/demo.dart';
import 'package:elvendb/l10n/l10n.dart';
import 'package:elvendb/me/about_page.dart';
import 'package:elvendb/ui/theme.dart';
import 'package:fluent_ui/fluent_ui.dart';
import 'package:flutter_test/flutter_test.dart';

Widget _app(Brightness b, Widget home, {Locale? locale}) => FluentApp(
  theme: deckTheme(b),
  locale: locale,
  localizationsDelegates: S.localizationsDelegates,
  supportedLocales: S.supportedLocales,
  // The sea holds one frame, so the page settles.
  builder: (context, page) => MediaQuery(
    data: MediaQuery.of(context).copyWith(disableAnimations: true),
    child: page!,
  ),
  home: home,
);

void main() {
  test('copyright years', () {
    expect(AboutFacts.years(DateTime(2026, 12, 25)), ('2021', '2026'));
    expect(AboutFacts.years(DateTime(2031)), ('2021', '2031'));
    // A clock set wrong never makes the span run backwards.
    expect(AboutFacts.years(DateTime(1970)), ('2021', '2021'));
  });

  test('the line for support names both versions and the server', () {
    final line = AboutFacts.support(platform: 'iOS');
    expect(line, contains(Environment.mobileVersion));
    expect(line, contains(Environment.release));
    expect(line, contains('iOS'));
    expect(line, isNot(contains('http')));
  });

  for (final b in Brightness.values) {
    testWidgets('the page shows its facts, ${b.name}', (tester) async {
      tester.view.physicalSize = const Size(390, 1600);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      Demo.signIn();
      addTearDown(() {
        Core.instance
          ..authed = false
          ..current = null;
      });
      await tester.pumpWidget(_app(b, const AboutPage()));
      await tester.pump();
      final s = S.of(tester.element(find.byType(AboutPage)));

      expect(find.text(s.aboutBlurb), findsOneWidget);
      expect(find.text(s.version(Environment.mobile)), findsOneWidget);
      expect(find.text(Environment.mobileVersion), findsOneWidget);
      expect(find.text(s.aboutWorksWith(Environment.release)), findsOneWidget);
      expect(find.text('兰亭贸易'), findsOneWidget);
      expect(find.text('wang.li@lanting.cn'), findsOneWidget);
      expect(find.text('finaxt.com'), findsNothing);
      expect(
        find.textContaining('© 2021 - ${DateTime.now().year}'),
        findsOneWidget,
      );
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('signed out, nothing is said about who', (tester) async {
    tester.view.physicalSize = const Size(390, 1600);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    Core.instance
      ..authed = false
      ..current = null;
    await tester.pumpWidget(
      _app(Brightness.light, const AboutPage(), locale: const Locale('zh')),
    );
    await tester.pump();
    final s = S.of(tester.element(find.byType(AboutPage)));
    expect(find.text(s.aboutSignedInAs), findsNothing);
    expect(find.text(s.workspace), findsNothing);
    expect(find.textContaining('宁波楷特列'), findsOneWidget);
  });
}
