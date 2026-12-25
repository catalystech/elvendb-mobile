// The app's sheet: that it comes up and gives back what was chosen,
// goes away the ways a sheet should, keeps clear of the keyboard, and
// has round shoulders.
import 'package:elvendb/l10n/l10n.dart';
import 'package:elvendb/ui/parts.dart';
import 'package:elvendb/ui/theme.dart';
import 'package:fluent_ui/fluent_ui.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';

Object? _got = 'unset';

/// A page with one thing to tap, which opens [open] and keeps what it
/// gave back.
Widget _stage(
  Future<Object?> Function(BuildContext) open, {
  double keyboard = 0,
  bool still = false,
  Brightness brightness = Brightness.light,
}) => FluentApp(
  theme: deckTheme(brightness),
  supportedLocales: S.supportedLocales,
  localizationsDelegates: const [
    S.delegate,
    GlobalWidgetsLocalizations.delegate,
    FluentLocalizations.delegate,
  ],
  builder: (context, child) => MediaQuery(
    data: MediaQuery.of(context).copyWith(
      viewInsets: EdgeInsets.only(bottom: keyboard),
      padding: EdgeInsets.only(top: 47, bottom: keyboard > 0 ? 0 : 34),
      disableAnimations: still,
    ),
    child: child!,
  ),
  home: Builder(
    builder: (context) => Center(
      child: GestureDetector(
        onTap: () async => _got = await open(context),
        child: const Text('open'),
      ),
    ),
  ),
);

Future<Object?> _fruit(BuildContext context) => deckSheet<String>(
  context,
  title: 'Fruit',
  subtitle: 'One of three',
  (context) => Column(
    mainAxisSize: MainAxisSize.min,
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      for (final f in const ['Apple', 'Pear', 'Plum'])
        SheetOption(
          title: f,
          selected: f == 'Pear',
          onTap: () => Navigator.pop(context, f),
        ),
    ],
  ),
);

Future<void> _open(WidgetTester tester, Widget stage) async {
  tester.view.physicalSize = const Size(390, 844);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  _got = 'unset';
  await tester.pumpWidget(stage);
  await tester.pumpAndSettle();
  await tester.tap(find.text('open'));
  await tester.pumpAndSettle();
}

Rect _panel(WidgetTester tester) =>
    tester.getRect(find.byType(ClipRRect).first);

void main() {
  testWidgets('opens with its head and gives back what was chosen', (
    tester,
  ) async {
    final handle = tester.ensureSemantics();
    await _open(tester, _stage(_fruit));
    expect(find.text('Fruit'), findsOneWidget);
    expect(find.text('One of three'), findsOneWidget);
    expect(find.byType(SheetHandle), findsOneWidget);
    // It stands on the bottom of the screen, as wide as it.
    final panel = _panel(tester);
    expect((panel.left, panel.right, panel.bottom), (0, 390, 844));
    // The one that stands now is said to be chosen.
    expect(
      tester.getSemantics(find.bySemanticsLabel('Pear')),
      isSemantics(isButton: true, isSelected: true, hasSelectedState: true),
    );
    await tester.tap(find.text('Plum'));
    await tester.pumpAndSettle();
    expect(_got, 'Plum');
    expect(find.text('Fruit'), findsNothing);
    handle.dispose();
  });

  testWidgets('the top corners are round and cut what is inside', (
    tester,
  ) async {
    for (final b in Brightness.values) {
      await _open(tester, _stage(_fruit, brightness: b));
      final clip = tester.widget<ClipRRect>(find.byType(ClipRRect).first);
      expect(
        clip.borderRadius,
        const BorderRadius.vertical(top: Radius.circular(sheetRadius)),
      );
      expect(clip.clipBehavior, isNot(Clip.none));
      expect(sheetRadius, inInclusiveRange(24, 28));
      // The card colour is painted inside the cut, not behind it.
      final fill = tester.widget<ColoredBox>(
        find
            .descendant(
              of: find.byType(ClipRRect).first,
              matching: find.byType(ColoredBox),
            )
            .first,
      );
      expect(
        fill.color,
        b == Brightness.dark ? Deck.dark.card : Deck.light.card,
      );
      await tester.tapAt(const Offset(195, 60));
      await tester.pumpAndSettle();
    }
  });

  testWidgets('a tap on the dimmed page puts it away', (tester) async {
    await _open(tester, _stage(_fruit));
    await tester.tapAt(const Offset(195, 60));
    await tester.pumpAndSettle();
    expect(find.text('Fruit'), findsNothing);
    expect(_got, null);
  });

  testWidgets('the way back puts it away', (tester) async {
    await _open(tester, _stage(_fruit));
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(find.text('Fruit'), findsNothing);
    expect(_got, null);
  });

  testWidgets('follows a finger down, and goes when pulled far', (
    tester,
  ) async {
    await _open(tester, _stage(_fruit));
    final top = _panel(tester).top;
    final drag = await tester.startGesture(
      tester.getCenter(find.text('Fruit')),
    );
    await drag.moveBy(const Offset(0, 30));
    await drag.moveBy(const Offset(0, 60));
    await tester.pump();
    // The slop is the recogniser's; after it the sheet is under the
    // finger.
    final moved = _panel(tester).top - top;
    expect(moved, greaterThan(50));
    expect(moved, lessThanOrEqualTo(90));
    await drag.moveBy(const Offset(0, 120));
    await tester.pump(const Duration(milliseconds: 400));
    await drag.up();
    await tester.pumpAndSettle();
    expect(find.text('Fruit'), findsNothing);
    expect(_got, null);
  });

  testWidgets('a short pull lets it back up, a flick sends it away', (
    tester,
  ) async {
    await _open(tester, _stage(_fruit));
    final top = _panel(tester).top;
    final drag = await tester.startGesture(
      tester.getCenter(find.byType(SheetHandle)),
    );
    await drag.moveBy(const Offset(0, 25));
    await drag.moveBy(const Offset(0, 25));
    await tester.pump(const Duration(milliseconds: 400));
    await drag.up();
    await tester.pumpAndSettle();
    expect(find.text('Fruit'), findsOneWidget);
    expect(_panel(tester).top, top);

    await tester.fling(find.byType(SheetHandle), const Offset(0, 60), 1800);
    await tester.pumpAndSettle();
    expect(find.text('Fruit'), findsNothing);
  });

  testWidgets('a sheet that may not go stays under a pull and a tap', (
    tester,
  ) async {
    var asked = 0;
    await _open(
      tester,
      _stage(
        (context) => deckSheet<void>(
          context,
          title: 'Sending',
          (context) => PopScope(
            canPop: false,
            onPopInvokedWithResult: (_, _) => asked++,
            child: const SizedBox(height: 80),
          ),
        ),
      ),
    );
    await tester.fling(find.text('Sending'), const Offset(0, 300), 2000);
    await tester.pumpAndSettle();
    expect(find.text('Sending'), findsOneWidget);
    await tester.tapAt(const Offset(195, 60));
    await tester.pumpAndSettle();
    expect(find.text('Sending'), findsOneWidget);
    expect(asked, 2);
  });

  testWidgets('stays above the keyboard, its button with it', (tester) async {
    Future<Object?> form(BuildContext context) => deckSheet<String>(
      context,
      title: 'Rename',
      (context) => const SheetBox(child: DeckField(hint: 'Name')),
      footer: (context) => DeckButton(
        label: 'Save',
        onPressed: () => Navigator.pop(context, 'saved'),
      ),
    );
    await _open(tester, _stage(form));
    // With no keyboard the button keeps clear of the home indicator.
    expect(tester.getRect(find.byType(DeckButton)).bottom, 844 - 34);

    await tester.tapAt(const Offset(195, 60));
    await tester.pumpAndSettle();
    await _open(tester, _stage(form, keyboard: 336));
    expect(_panel(tester).bottom, 844 - 336);
    final button = tester.getRect(find.byType(DeckButton));
    expect(button.bottom, 844 - 336 - 12);
    expect(tester.getRect(find.text('Rename')).top, greaterThan(47));
    // The head and the button are said apart.
    final handle = tester.ensureSemantics();
    expect(find.bySemanticsLabel('Rename'), findsWidgets);
    expect(
      tester.getSemantics(find.bySemanticsLabel('Save')),
      isSemantics(
        isButton: true,
        hasEnabledState: true,
        isEnabled: true,
        hasTapAction: true,
      ),
    );
    handle.dispose();
    await tester.tap(find.text('Save'));
    await tester.pumpAndSettle();
    expect(_got, 'saved');
  });

  testWidgets('never taller than nine tenths; the middle scrolls', (
    tester,
  ) async {
    await _open(
      tester,
      _stage(
        (context) => deckSheet<int>(
          context,
          title: 'Many',
          (context) => Column(
            children: [
              for (var i = 0; i < 40; i++)
                SheetOption(
                  title: 'Row $i',
                  onTap: () => Navigator.pop(context, i),
                ),
            ],
          ),
          footer: (context) => DeckButton(label: 'Done', onPressed: () {}),
        ),
      ),
    );
    final panel = _panel(tester);
    expect(panel.height, closeTo(844 * .9, .01));
    final head = tester.getRect(find.text('Many'));
    final foot = tester.getRect(find.byType(DeckButton));
    await tester.drag(find.text('Row 5'), const Offset(0, -400));
    await tester.pumpAndSettle();
    // The rows went up; the sheet, its head and its button did not.
    expect(find.text('Row 0').hitTestable(), findsNothing);
    expect(_panel(tester), panel);
    expect(tester.getRect(find.text('Many')), head);
    expect(tester.getRect(find.byType(DeckButton)), foot);
  });

  testWidgets('asks before something that cannot be taken back', (
    tester,
  ) async {
    Future<Object?> ask(BuildContext context) => deckConfirm(
      context,
      title: 'Delete the file?',
      message: 'It cannot be brought back.',
      action: 'Delete',
    );
    await _open(tester, _stage(ask));
    expect(find.text('It cannot be brought back.'), findsOneWidget);
    final buttons = tester.widgetList<DeckButton>(find.byType(DeckButton));
    expect(buttons.map((b) => (b.label, b.kind)), [
      ('Cancel', DeckButtonKind.quiet),
      ('Delete', DeckButtonKind.danger),
    ]);
    await tester.tap(find.text('Delete'));
    await tester.pumpAndSettle();
    expect(_got, true);

    await _open(tester, _stage(ask));
    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();
    expect(_got, false);
  });

  testWidgets('with less motion asked for, it is there almost at once', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    for (final still in [true, false]) {
      await tester.pumpWidget(_stage(_fruit, still: still));
      await tester.pumpAndSettle();
      await tester.tap(find.text('open'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 130));
      final settled = !tester.binding.hasScheduledFrame;
      expect(settled, still);
      await tester.pumpAndSettle();
      await tester.tapAt(const Offset(195, 60));
      await tester.pumpAndSettle();
    }
  });

  testWidgets('the dimmed page is named as the way out, and focus stays in', (
    tester,
  ) async {
    await _open(tester, _stage(_fruit));
    final barrier = tester.widget<ModalBarrier>(find.byType(ModalBarrier).last);
    expect(barrier.semanticsLabel, 'Close');
    expect(barrier.dismissible, true);
    expect(
      find.ancestor(
        of: find.text('Fruit'),
        matching: find.byType(FocusTraversalGroup),
      ),
      findsWidgets,
    );
  });
}
