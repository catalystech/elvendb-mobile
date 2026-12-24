// Where the cards of the vaults' stack lie: the rule that keeps the
// stack one height whichever card is out, and each strip a thumb high.
// Then the stack itself: what a tap on a card does, and that a screen
// reader can make one.
import 'package:elvendb/apps/finaxt/money_repo.dart';
import 'package:elvendb/apps/finaxt/vault_stack.dart';
import 'package:elvendb/l10n/l10n.dart';
import 'package:elvendb/ui/theme.dart';
import 'dart:ui' show SemanticsAction;

import 'package:fluent_ui/fluent_ui.dart';
import 'package:flutter/rendering.dart' show RenderParagraph;
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_localizations/flutter_localizations.dart';

/// [n] cards with the one at [open] out.
List<double> _out(int n, int open) => [
  for (var i = 0; i < n; i++) i == open ? 1 : 0,
];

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

/// The stack on a phone's screen, with what it was asked to do noted
/// in [opened] and [all].
Widget _stage(
  List<Vault> vaults, {
  int? most,
  List<String>? opened,
  List<bool>? all,
  double scale = 1,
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
    data: MediaQuery.of(context).copyWith(textScaler: TextScaler.linear(scale)),
    child: child!,
  ),
  home: SingleChildScrollView(
    child: VaultStack(
      vaults: vaults,
      most: most,
      onOpen: (v, _) => opened?.add(v.id),
      onAll: () => all?.add(true),
    ),
  ),
);

void main() {
  const strip = VaultPile.strip, tall = VaultPile.tall, gap = VaultPile.gap;

  test('a strip is room for a thumb, and holds its round corners', () {
    expect(strip >= 44, true);
    expect(strip >= VaultPile.lap * 2, true);
  });

  test('one card is simply a card', () {
    expect(VaultPile.tops([1]).first, 0);
    expect(VaultPile.drawn(1, last: true), tall);
    expect(VaultPile.room(1, ends: true), tall);
  });

  test('the first out: the rest are strips under it', () {
    expect(VaultPile.tops(_out(3, 0)), [
      0,
      tall + gap,
      tall + gap + strip,
      tall + gap + strip * 2,
    ]);
  });

  test('one in the middle out: strips over it and under it', () {
    expect(VaultPile.tops(_out(4, 2)), [
      0,
      strip,
      strip * 2,
      strip * 2 + tall + gap,
      strip * 3 + tall + gap,
    ]);
  });

  test('the stack is one height whichever card is out', () {
    for (final n in [2, 5, 9, 14]) {
      for (var open = 0; open < n; open++) {
        final out = _out(n, open);
        final tops = VaultPile.tops(out);
        // What would follow the stack is always in the same place.
        expect(
          tops.last,
          VaultPile.room(n, ends: false),
          reason: '$n cards, $open out',
        );
        // Where no more follow, the last card ends on the stack's end
        // with its foot, or short of it by that and the gap when out.
        final end = tops[n - 1] + VaultPile.drawn(out[n - 1], last: true);
        expect(
          end,
          VaultPile.room(n, ends: true) -
              (open == n - 1 ? gap + VaultPile.foot : 0),
        );
      }
    }
  });

  test('and stays that height while one goes back as another comes', () {
    for (final part in [.1, .37, .5, .9, 1.03]) {
      final out = [0.0, 1 - part, 0.0, part, 0.0];
      expect(
        VaultPile.tops(out).last,
        closeTo(VaultPile.room(5, ends: false), 1e-9),
      );
    }
  });

  test('every strip shows the same of its card', () {
    for (var open = 0; open < 9; open++) {
      final out = _out(9, open);
      final tops = VaultPile.tops(out);
      for (var i = 0; i < 9; i++) {
        final shows = tops[i + 1] - tops[i];
        expect(shows, i == open ? tall + gap : strip);
      }
    }
  });

  test('a strip runs on under the next card; the card out stands clear', () {
    expect(VaultPile.drawn(0, last: false), strip + VaultPile.lap);
    expect(VaultPile.drawn(1, last: true), tall);
    expect(VaultPile.drawn(1, last: false), tall);
    // Half out it is neither: the next card has only just let go.
    final half = VaultPile.drawn(.5, last: false);
    expect(half > strip + VaultPile.lap && half < tall, true);
  });

  test('the last card, with none on it, is more than a strip', () {
    final rest = VaultPile.drawn(0, last: true);
    expect(rest, strip + VaultPile.foot);
    // Taller than its two round corners, so it is a card, not a pill.
    expect(rest > VaultPile.lap * 3, true);
    // Two vaults: the card that is out, the gap, and the other's front.
    expect(VaultPile.room(2, ends: true), tall + gap + rest);
  });

  test('how many a short stack shows', () {
    expect(VaultPile.shown(1), 1);
    expect(VaultPile.shown(2), 2);
    expect(VaultPile.shown(5), 5);
    // One over is shown rather than hidden behind a link.
    expect(VaultPile.shown(6), 6);
    expect(VaultPile.shown(7), 5);
    expect(VaultPile.shown(9), 5);
    expect(VaultPile.shown(14), 5);
  });

  testWidgets('a screen reader can tap every card and the way to all', (
    tester,
  ) async {
    final handle = tester.ensureSemantics();
    final opened = <String>[], all = <bool>[];
    await tester.pumpWidget(_stage(_vaults, most: 5, opened: opened, all: all));
    await tester.pumpAndSettle();
    bool taps(String label) => tester
        .getSemantics(find.bySemanticsLabel(RegExp(label)))
        .getSemanticsData()
        .hasAction(SemanticsAction.tap);
    expect(taps('^Vault 0, '), true);
    expect(taps('^Vault 3, '), true);
    expect(taps('^See all 9'), true);
    handle.dispose();
  });

  testWidgets('a tap brings a strip out; a tap on the card out opens it', (
    tester,
  ) async {
    final opened = <String>[];
    await tester.pumpWidget(_stage(_vaults.take(3).toList(), opened: opened));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Vault 0'));
    expect(opened, ['v0']);

    // While the card is still coming out, a second tap that lands on
    // it was meant for what it has just covered, and opens nothing.
    await tester.tap(find.text('Vault 1'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));
    await tester.tap(find.text('Vault 1'));
    expect(opened, ['v0']);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Vault 1'));
    expect(opened, ['v0', 'v1']);
  });

  testWidgets('the stack keeps its height, and larger type its feet', (
    tester,
  ) async {
    for (final scale in [1.0, 1.15, 2.0]) {
      await tester.pumpWidget(_stage(_vaults.take(4).toList(), scale: scale));
      await tester.pumpAndSettle();
      expect(
        tester.getSize(find.byType(VaultStack)).height,
        VaultPile.room(4, ends: true),
      );
      // The name's line is given all the height its type asks for.
      final name = tester.renderObject<RenderParagraph>(find.text('Vault 2'));
      expect(
        name.size.height,
        name.getMaxIntrinsicHeight(double.infinity),
        reason: 'at $scale',
      );
    }
  });
}
