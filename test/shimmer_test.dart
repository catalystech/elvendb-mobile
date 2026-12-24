// What a page shows while it reads: the bones are built, the light over
// them runs, and it stands still for someone who asked for less motion.
import 'package:elvendb/l10n/l10n.dart';
import 'package:elvendb/ui/shimmer.dart';
import 'package:elvendb/ui/theme.dart';
import 'package:fluent_ui/fluent_ui.dart';
import 'package:flutter_test/flutter_test.dart';

Widget _page({required bool still, Widget? child}) => FluentApp(
  theme: deckTheme(Brightness.light),
  localizationsDelegates: S.localizationsDelegates,
  supportedLocales: S.supportedLocales,
  builder: (context, page) => MediaQuery(
    data: MediaQuery.of(context).copyWith(disableAnimations: still),
    child: page!,
  ),
  home: child ?? const Shimmer(child: BoneRows(count: 3)),
);

void main() {
  testWidgets('bones are built and the light runs', (tester) async {
    await tester.pumpWidget(_page(still: false));
    // Three rows, each a tile, a title and a second line.
    expect(find.byType(Bone), findsNWidgets(9));
    expect(tester.hasRunningAnimations, isTrue);

    // Kept back for a moment, so a quick read never flashes grey.
    AnimatedOpacity bones() =>
        tester.widget(find.byType(AnimatedOpacity).first);
    expect(bones().opacity, 0);
    await tester.pump(const Duration(milliseconds: 160));
    expect(bones().opacity, 1);

    // Still running a sweep later: it repeats.
    await tester.pump(Shimmer.sweep * 2);
    expect(tester.hasRunningAnimations, isTrue);
  });

  testWidgets('stands still with animations off', (tester) async {
    await tester.pumpWidget(_page(still: true));
    // Past the wait, and past the bones' own fading in.
    await tester.pump(const Duration(milliseconds: 200));
    await tester.pump(const Duration(milliseconds: 200));
    expect(find.byType(Bone), findsNWidgets(9));
    expect(tester.hasRunningAnimations, isFalse);
  });

  testWidgets('what was read fades in only after bones', (tester) async {
    // Nothing was waiting: shown at once.
    await tester.pumpWidget(
      _page(still: false, child: const Arrive(child: Text('read'))),
    );
    expect(tester.hasRunningAnimations, isFalse);

    // Bones on the page, seen: what replaces them fades in.
    await tester.pumpWidget(_page(still: true));
    // Past the wait, and past the bones' own fading in.
    await tester.pump(const Duration(milliseconds: 200));
    await tester.pump(const Duration(milliseconds: 200));
    await tester.pumpWidget(
      _page(
        still: true,
        child: const Arrive(key: ValueKey('new'), child: Text('read')),
      ),
    );
    expect(tester.hasRunningAnimations, isTrue);
    await tester.pumpAndSettle();
    expect(find.text('read'), findsOneWidget);
  });
}
