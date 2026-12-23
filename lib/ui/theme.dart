// The app's look: a near-white ground, white cards with generous corners
// and a hairline edge,
// heavy headlines in ink, and one indigo accent. Light is the default;
// dark keeps the same shapes on the desktop's ink colour.
import 'package:flutter/material.dart';

class Deck extends ThemeExtension<Deck> {
  const Deck({
    required this.ground,
    required this.card,
    required this.sunk,
    required this.ink,
    required this.muted,
    required this.faint,
    required this.accent,
    required this.onAccent,
    required this.accentSoft,
    required this.onAccentSoft,
    required this.shadow,
  });

  /// The page behind everything.
  final Color ground;

  /// Cards and the floating bar.
  final Color card;

  /// A field or quiet button set into a card, and a step that is done.
  final Color sunk;

  final Color ink;
  final Color muted;

  /// Lines, empty tracks and outlines.
  final Color faint;

  final Color accent;
  final Color onAccent;
  final Color accentSoft;
  final Color onAccentSoft;
  final Color shadow;

  static const light = Deck(
    ground: Color(0xFFFAFAFA),
    card: Color(0xFFFFFFFF),
    sunk: Color(0xFFF1F3F6),
    ink: Color(0xFF0F172A),
    muted: Color(0xFF566074),
    faint: Color(0xFFE6E9EE),
    accent: Color(0xFF4F46E5),
    onAccent: Color(0xFFFFFFFF),
    accentSoft: Color(0xFFE8EAFF),
    onAccentSoft: Color(0xFF3730A3),
    shadow: Color(0x140F172A),
  );

  static const dark = Deck(
    ground: Color(0xFF0F172A),
    card: Color(0xFF1A2540),
    sunk: Color(0xFF26324D),
    ink: Color(0xFFF1F5F9),
    muted: Color(0xFF94A3B8),
    faint: Color(0xFF2A3654),
    accent: Color(0xFF818CF8),
    onAccent: Color(0xFF0F172A),
    accentSoft: Color(0xFF2B3160),
    onAccentSoft: Color(0xFFC7D2FE),
    shadow: Color(0x33000000),
  );

  /// The colour that says which app something comes from.
  static Color appHue(String appId, Brightness b) {
    final dark = b == Brightness.dark;
    return switch (appId) {
      '6a4f1c2e9b7d35a08e61' =>
        dark ? const Color(0xFF22D3EE) : const Color(0xFF0891B2),
      '6a4f1d9c4e7a12b6f083' =>
        dark ? const Color(0xFFA5B4FC) : const Color(0xFF4F46E5),
      '69e9b456b4cb33b72c96' =>
        dark ? const Color(0xFFFDE68A) : const Color(0xFFD97706),
      '697eb35a91b308412fd1' =>
        dark ? const Color(0xFFF472B6) : const Color(0xFFDB2777),
      _ => dark ? const Color(0xFF94A3B8) : const Color(0xFF566074),
    };
  }

  static Deck of(BuildContext context) => Theme.of(context).extension<Deck>()!;

  @override
  Deck copyWith() => this;

  @override
  Deck lerp(Deck? other, double t) => t < .5 || other == null ? this : other;
}

/// Chinese, Japanese and Korean text falls to the phone's own fonts.
const _cjk = [
  'PingFang SC',
  'Hiragino Sans',
  'Noto Sans CJK SC',
  'Noto Sans SC',
  'Apple SD Gothic Neo',
];

ThemeData deckTheme(Brightness brightness) {
  final d = brightness == Brightness.dark ? Deck.dark : Deck.light;
  final base = ThemeData(
    useMaterial3: true,
    brightness: brightness,
    fontFamily: 'Inter',
    fontFamilyFallback: _cjk,
    scaffoldBackgroundColor: d.ground,
    colorScheme:
        ColorScheme.fromSeed(
          seedColor: d.accent,
          brightness: brightness,
        ).copyWith(
          primary: d.accent,
          onPrimary: d.onAccent,
          surface: d.ground,
          onSurface: d.ink,
        ),
    splashFactory: NoSplash.splashFactory,
    highlightColor: Colors.transparent,
    extensions: [d],
  );
  return base.copyWith(
    textTheme: base.textTheme.apply(bodyColor: d.ink, displayColor: d.ink),
    textSelectionTheme: TextSelectionThemeData(cursorColor: d.accent),
  );
}

/// The app's type sizes, so pages don't each invent their own.
class DeckText {
  DeckText._();

  static TextStyle headline(Deck d) => TextStyle(
    fontSize: 34,
    height: 1.05,
    fontWeight: FontWeight.w800,
    letterSpacing: -1.0,
    color: d.ink,
  );
  static TextStyle title(Deck d) => TextStyle(
    fontSize: 25,
    height: 1.15,
    fontWeight: FontWeight.w700,
    letterSpacing: -.5,
    color: d.ink,
  );
  static TextStyle strong(Deck d) => TextStyle(
    fontSize: 15,
    height: 1.3,
    fontWeight: FontWeight.w700,
    color: d.ink,
  );
  static TextStyle body(Deck d) => TextStyle(
    fontSize: 15,
    height: 1.35,
    fontWeight: FontWeight.w400,
    color: d.ink,
  );
  static TextStyle small(Deck d) => TextStyle(
    fontSize: 13,
    height: 1.35,
    fontWeight: FontWeight.w400,
    color: d.muted,
  );
  static TextStyle label(Deck d) => TextStyle(
    fontSize: 13,
    height: 1.3,
    fontWeight: FontWeight.w700,
    color: d.muted,
  );
}
