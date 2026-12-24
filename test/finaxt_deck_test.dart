// Where the cards of the vaults' deck lie: how each layer shrinks,
// rises and goes faint with its depth and with a swipe, that the deck
// goes round both ways, and when a swipe let go goes through. Then the
// deck itself: a swipe across changes the front card, one up or down
// scrolls the page, and a screen reader can step through it.
import 'dart:ui' show SemanticsAction;

import 'package:elvendb/apps/finaxt/money_repo.dart';
import 'package:elvendb/apps/finaxt/vault_deck.dart';
import 'package:elvendb/l10n/l10n.dart';
import 'package:elvendb/ui/theme.dart';
import 'package:fluent_ui/fluent_ui.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';

final _vaults = [
  for (var i = 0; i < 9; i++)
    Vault(
      id: 'v$i',
      name: 'Vault $i',
      code: 'CNY',
      balance: 100000 * (i + 1),
      bank: i.isEven ? 'Bank' : '',
    ),
];

final _scroll = ScrollController();

/// The deck on a phone's screen, on a page long enough to scroll, with
/// what it was asked to do noted in [opened] and [all].
Widget _stage(
  List<Vault> vaults, {
  List<String>? opened,
  List<bool>? all,
  bool still = false,
}) => FluentApp(
  theme: deckTheme(Brightness.light),
  locale: const Locale('en'),
  supportedLocales: S.supportedLocales,
  localizationsDelegates: const [
    S.delegate,
    GlobalWidgetsLocalizations.delegate,
    FluentLocalizations.delegate,
  ],
  builder: (context, child) => MediaQuery(
    data: MediaQuery.of(context).copyWith(disableAnimations: still),
    child: child!,
  ),
  home: SingleChildScrollView(
    controller: _scroll,
    child: Column(
      children: [
        VaultDeck(
          vaults: vaults,
          onOpen: (v, _) => opened?.add(v.id),
          onAll: () => all?.add(true),
        ),
        const SizedBox(height: 1200),
      ],
    ),
  ),
);

/// The front card is the one a screen reader is told of.
Finder _front(String name) => find.bySemanticsLabel(name);

void main() {
  const tall = VaultPile.tall, peek = VaultPile.peek;

  test('at most three cards show behind the front one', () {
    expect(VaultPile.behind(1), 0);
    expect(VaultPile.behind(2), 1);
    expect(VaultPile.behind(4), 3);
    expect(VaultPile.behind(5), 3);
    expect(VaultPile.behind(14), 3);
  });

  test('each card back stands higher, by less each time', () {
    expect(VaultPile.rise(0), 0);
    expect(VaultPile.rise(1), closeTo(peek, 1e-9));
    expect(VaultPile.rise(2), closeTo(peek * 1.8, 1e-9));
    expect(VaultPile.rise(3), closeTo(peek * 2.44, 1e-9));
    for (var d = 0; d < 3; d++) {
      final step = VaultPile.rise(d + 1.0) - VaultPile.rise(d.toDouble());
      final next = VaultPile.rise(d + 2.0) - VaultPile.rise(d + 1.0);
      expect(step > next && next > 0, true);
    }
  });

  test('the deck is one height from four cards up', () {
    expect(VaultPile.room(1), tall);
    expect(VaultPile.room(2), closeTo(tall + peek, 1e-9));
    final full = VaultPile.room(4);
    for (final n in [5, 9, 14, 200]) {
      expect(VaultPile.room(n), full);
    }
    // The front card ends on the deck's end, the last one starts it.
    expect(VaultPile.top(0, 9) + tall, full);
    expect(VaultPile.top(3, 9), 0);
    expect(VaultPile.top(1, 2), 0);
    // One coming in from further back waits where the last one is.
    expect(VaultPile.top(3.6, 9), 0);
    expect(VaultPile.top(4, 9), 0);
  });

  test('a card is smaller and fainter the further back it is', () {
    expect(VaultPile.scale(0), 1);
    expect(VaultPile.veil(0), 0);
    for (var d = 0.0; d < 4; d += .5) {
      expect(VaultPile.scale(d + .5) < VaultPile.scale(d), true);
      expect(VaultPile.veil(d + .5) > VaultPile.veil(d), true);
      expect(VaultPile.top(d + .5, 9) <= VaultPile.top(d, 9), true);
    }
    expect(VaultPile.scale(1), VaultPile.shrink);
    expect(VaultPile.veil(1), VaultPile.haze);
    // Every card that shows is still mostly its own colour.
    expect(VaultPile.veil(3) < .7, true);
  });

  test('the deck shows its cards whole, and the next one comes in', () {
    expect(VaultPile.seen(0, 9), 1);
    expect(VaultPile.seen(3, 9), 1);
    expect(VaultPile.seen(3.5, 9), .5);
    expect(VaultPile.seen(4, 9), 0);
    expect(VaultPile.seen(1, 2), 1);
    expect(VaultPile.seen(2, 2), 0);
  });

  test('a swipe moves every card by the same share of a place', () {
    const travel = 400.0;
    // At rest each card is at its own depth.
    expect(VaultPile.depth(2, 0, travel), 2);
    // To the left the cards come forward.
    expect(VaultPile.depth(1, -100, travel), .75);
    expect(VaultPile.depth(1, -400, travel), 0);
    expect(VaultPile.depth(4, -400, travel), 3);
    // To the right they go back, the front one too.
    expect(VaultPile.depth(0, 100, travel), .25);
    expect(VaultPile.depth(3, 400, travel), 4);
    // Never by more than one place.
    expect(VaultPile.depth(1, -900, travel), 0);
    expect(VaultPile.depth(1, 900, travel), 2);
    expect(VaultPile.depth(1, 50, 0), 1);
  });

  test('a swipe carried through is the next card at rest', () {
    const travel = 400.0;
    // The card k back, with the front one gone, lies where the card
    // k - 1 back lies in the deck that starts one further on.
    for (var k = 1; k <= 4; k++) {
      final d = VaultPile.depth(k, -travel, travel);
      expect(d, VaultPile.depth(k - 1, 0, travel));
      expect(VaultPile.top(d, 9), VaultPile.top(k - 1.0, 9));
      expect(VaultPile.scale(d), VaultPile.scale(k - 1.0));
    }
    // And half way out is half way in, seen from the next card.
    expect(
      VaultPile.depth(2, -150, travel),
      VaultPile.depth(1, -150 + travel, travel),
    );
  });

  test('the deck goes round, both ways', () {
    expect(VaultPile.wrap(0, 9), 0);
    expect(VaultPile.wrap(8, 9), 8);
    expect(VaultPile.wrap(9, 9), 0);
    expect(VaultPile.wrap(10, 9), 1);
    expect(VaultPile.wrap(-1, 9), 8);
    expect(VaultPile.wrap(-10, 9), 8);
    expect(VaultPile.wrap(1, 2), 1);
    expect(VaultPile.wrap(2, 2), 0);
    expect(VaultPile.wrap(-1, 2), 1);
    expect(VaultPile.wrap(5, 1), 0);
    expect(VaultPile.wrap(3, 0), 0);
  });

  test('letting go: far enough or fast enough, and not thrown back', () {
    const w = 350.0;
    // Not far, not fast: the card goes back.
    expect(VaultPile.decide(-40, 0, w), 0);
    expect(VaultPile.decide(40, -300, w), 0);
    // Far enough, either way.
    expect(VaultPile.decide(-w * VaultPile.far, 0, w), 1);
    expect(VaultPile.decide(w * VaultPile.far, 0, w), -1);
    expect(VaultPile.decide(-w * VaultPile.far + 1, 0, w), 0);
    // Fast enough, from anywhere on its side.
    expect(VaultPile.decide(-10, -VaultPile.fling, w), 1);
    expect(VaultPile.decide(10, VaultPile.fling, w), -1);
    expect(VaultPile.decide(0, -2000, w), 1);
    expect(VaultPile.decide(0, 2000, w), -1);
    // Thrown back toward its place, it stays, however far out it was.
    expect(VaultPile.decide(-300, 1500, w), 0);
    expect(VaultPile.decide(300, -1500, w), 0);
    // Let go far out while drifting slowly back, it still goes.
    expect(VaultPile.decide(-300, 200, w), 1);
  });

  testWidgets('a fling across changes the front card, round and back', (
    tester,
  ) async {
    final handle = tester.ensureSemantics();
    await tester.pumpWidget(_stage(_vaults));
    await tester.pumpAndSettle();
    expect(_front('Vault 0'), findsOneWidget);
    expect(find.text('1 / 9'), findsOneWidget);

    await tester.fling(find.byType(VaultDeck), const Offset(-200, 0), 1500);
    await tester.pumpAndSettle();
    expect(_front('Vault 1'), findsOneWidget);
    expect(find.text('2 / 9'), findsOneWidget);

    // The other way brings the card back, and once more the last one.
    await tester.fling(find.byType(VaultDeck), const Offset(200, 0), 1500);
    await tester.pumpAndSettle();
    expect(_front('Vault 0'), findsOneWidget);
    await tester.fling(find.byType(VaultDeck), const Offset(200, 0), 1500);
    await tester.pumpAndSettle();
    expect(_front('Vault 8'), findsOneWidget);
    expect(find.text('9 / 9'), findsOneWidget);
    await tester.fling(find.byType(VaultDeck), const Offset(-200, 0), 1500);
    await tester.pumpAndSettle();
    expect(_front('Vault 0'), findsOneWidget);
    handle.dispose();
  });

  testWidgets('a slow drag goes through only when let go far enough', (
    tester,
  ) async {
    final handle = tester.ensureSemantics();
    await tester.pumpWidget(_stage(_vaults));
    await tester.pumpAndSettle();
    final at = tester.getCenter(find.byType(VaultDeck)) - const Offset(0, 40);
    Future<void> pull(double dx) async {
      final g = await tester.startGesture(at);
      for (var i = 0; i < 10; i++) {
        await g.moveBy(Offset(dx / 10, 0));
        await tester.pump(const Duration(milliseconds: 60));
      }
      // Held still, so it is let go with no speed.
      await tester.pump(const Duration(milliseconds: 400));
      await g.up();
      await tester.pumpAndSettle();
    }

    await pull(-120);
    expect(_front('Vault 0'), findsOneWidget);
    await pull(-420);
    expect(_front('Vault 1'), findsOneWidget);
    handle.dispose();
  });

  testWidgets('a drag up scrolls the page and leaves the deck alone', (
    tester,
  ) async {
    final handle = tester.ensureSemantics();
    await tester.pumpWidget(_stage(_vaults));
    await tester.pumpAndSettle();
    expect(_scroll.offset, 0);
    await tester.drag(find.byType(VaultDeck), const Offset(0, -150));
    await tester.pumpAndSettle();
    expect(_scroll.offset > 100, true);
    expect(_front('Vault 0'), findsOneWidget);
    await tester.fling(find.byType(VaultDeck), const Offset(10, 180), 1500);
    await tester.pumpAndSettle();
    expect(_front('Vault 0'), findsOneWidget);
    handle.dispose();
  });

  testWidgets('a tap opens the front card, and See all the list', (
    tester,
  ) async {
    final opened = <String>[], all = <bool>[];
    await tester.pumpWidget(_stage(_vaults, opened: opened, all: all));
    await tester.pumpAndSettle();
    await tester.tap(find.byType(VaultDeck), warnIfMissed: false);
    expect(opened, ['v0']);
    await tester.fling(find.byType(VaultDeck), const Offset(-200, 0), 1500);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Vault 1'));
    expect(opened, ['v0', 'v1']);
    await tester.tap(find.text('See all 9'));
    expect(all, [true]);
    expect(tester.getSize(find.text('See all 9')).height <= 44, true);
  });

  testWidgets('a screen reader is told the place and can step both ways', (
    tester,
  ) async {
    final handle = tester.ensureSemantics();
    await tester.pumpWidget(_stage(_vaults, still: true));
    await tester.pumpAndSettle();
    final data = tester.getSemantics(_front('Vault 0')).getSemanticsData();
    expect(data.value, startsWith('1,000, card 1 of 9, Bank'));
    expect(data.hasAction(SemanticsAction.tap), true);
    expect(data.hasAction(SemanticsAction.increase), true);
    expect(data.hasAction(SemanticsAction.decrease), true);
    expect(data.increasedValue, 'Vault 1');
    expect(data.decreasedValue, 'Vault 8');

    tester.semantics.performAction(
      find.semantics.byLabel('Vault 0'),
      SemanticsAction.increase,
    );
    await tester.pumpAndSettle();
    expect(
      tester.getSemantics(_front('Vault 1')).getSemanticsData().value,
      contains('card 2 of 9'),
    );
    tester.semantics.performAction(
      find.semantics.byLabel('Vault 1'),
      SemanticsAction.decrease,
    );
    await tester.pumpAndSettle();
    tester.semantics.performAction(
      find.semantics.byLabel('Vault 0'),
      SemanticsAction.decrease,
    );
    await tester.pumpAndSettle();
    expect(
      tester.getSemantics(_front('Vault 8')).getSemanticsData().value,
      contains('card 9 of 9'),
    );
    expect(
      tester
          .getSemantics(find.bySemanticsLabel('See all 9'))
          .getSemanticsData()
          .hasAction(SemanticsAction.tap),
      true,
    );
    handle.dispose();
  });

  testWidgets('one vault is a card, two a card with one behind', (
    tester,
  ) async {
    final handle = tester.ensureSemantics();
    await tester.pumpWidget(_stage(_vaults.take(1).toList()));
    await tester.pumpAndSettle();
    expect(tester.getSize(find.byType(VaultDeck)).height, VaultPile.tall);
    expect(find.textContaining('See all'), findsNothing);
    final one = tester.getSemantics(_front('Vault 0')).getSemanticsData();
    expect(one.value.contains('card 1'), false);
    expect(one.hasAction(SemanticsAction.increase), false);
    await tester.fling(find.byType(VaultDeck), const Offset(-200, 0), 1500);
    await tester.pumpAndSettle();
    expect(_front('Vault 0'), findsOneWidget);

    await tester.pumpWidget(_stage(_vaults.take(2).toList()));
    await tester.pumpAndSettle();
    expect(find.text('See all 2'), findsOneWidget);
    // Two cards go round as nine do.
    for (final name in ['Vault 1', 'Vault 0', 'Vault 1']) {
      await tester.fling(find.byType(VaultDeck), const Offset(-200, 0), 1500);
      await tester.pumpAndSettle();
      expect(_front(name), findsOneWidget);
    }
    handle.dispose();
  });

  testWidgets('the deck keeps its height, and its front card, when the '
      'vaults are read again', (tester) async {
    final handle = tester.ensureSemantics();
    await tester.pumpWidget(_stage(_vaults));
    await tester.pumpAndSettle();
    final high = tester.getSize(find.byType(VaultDeck)).height;
    await tester.fling(find.byType(VaultDeck), const Offset(-200, 0), 1500);
    await tester.pump(const Duration(milliseconds: 60));
    // Part way through a swipe the page below has not moved.
    expect(tester.getSize(find.byType(VaultDeck)).height, high);
    await tester.pumpAndSettle();
    expect(tester.getSize(find.byType(VaultDeck)).height, high);
    // Read again in another order, the same vault is still in front.
    await tester.pumpWidget(_stage(_vaults.reversed.toList()));
    await tester.pumpAndSettle();
    expect(_front('Vault 1'), findsOneWidget);
    expect(find.text('8 / 9'), findsOneWidget);
    // Gone from the list, the first card takes its place; and five
    // cards take the room nine did.
    await tester.pumpWidget(_stage(_vaults.skip(4).toList()));
    await tester.pumpAndSettle();
    expect(_front('Vault 4'), findsOneWidget);
    expect(tester.getSize(find.byType(VaultDeck)).height, high);
    handle.dispose();
  });

  testWidgets('a small deck never shows one vault in two places', (
    tester,
  ) async {
    for (final n in [2, 3, 4]) {
      await tester.pumpWidget(_stage(_vaults.take(n).toList()));
      await tester.pumpAndSettle();
      for (final dx in [-60.0, 60.0]) {
        final finger = await tester.startGesture(
          tester.getCenter(find.byType(VaultDeck)),
        );
        // In steps, as a finger moves. Over the first two the card in
        // the hand is still off the screen, or has yet to leave.
        for (var i = 0; i < 7; i++) {
          await finger.moveBy(Offset(dx, 0));
          await tester.pump();
          for (var v = 0; i > 1 && v < n; v++) {
            expect(
              find.text('Vault $v').evaluate().length <= 1,
              true,
              reason: '$v twice of $n, at $dx',
            );
          }
        }
        await finger.up();
        await tester.pumpAndSettle();
        // At rest every card of the deck is there again.
        for (var v = 0; v < n; v++) {
          expect(find.text('Vault $v'), findsWidgets);
        }
      }
    }
    expect(VaultPile.again(0), 0);
    expect(VaultPile.again(-.5), 0);
    expect(VaultPile.again(1), 1);
    expect(VaultPile.again(-1), 1);
  });

  testWidgets('quick swipes one after another each count, both ways', (
    tester,
  ) async {
    final handle = tester.ensureSemantics();
    await tester.pumpWidget(_stage(_vaults));
    await tester.pumpAndSettle();
    for (var i = 0; i < 3; i++) {
      await tester.fling(find.byType(VaultDeck), const Offset(-200, 0), 1500);
      await tester.pump(const Duration(milliseconds: 30));
    }
    await tester.pumpAndSettle();
    expect(_front('Vault 3'), findsOneWidget);
    // The card before is still on its way in when the next swipe comes.
    for (var i = 0; i < 2; i++) {
      await tester.fling(find.byType(VaultDeck), const Offset(200, 0), 1500);
      await tester.pump(const Duration(milliseconds: 30));
    }
    await tester.pumpAndSettle();
    expect(_front('Vault 1'), findsOneWidget);
    handle.dispose();
  });

  testWidgets('a deck that becomes one card under a finger can be tapped', (
    tester,
  ) async {
    final opened = <String>[];
    await tester.pumpWidget(_stage(_vaults, opened: opened));
    await tester.pumpAndSettle();
    final finger = await tester.startGesture(
      tester.getCenter(find.byType(VaultDeck)),
    );
    for (var i = 0; i < 5; i++) {
      await finger.moveBy(const Offset(-30, 0));
      await tester.pump();
    }
    await tester.pumpWidget(_stage(_vaults.take(1).toList(), opened: opened));
    await finger.up();
    await tester.pumpAndSettle();
    await tester.tap(find.byType(VaultDeck));
    await tester.pumpAndSettle();
    expect(opened, ['v0']);
  });
}
