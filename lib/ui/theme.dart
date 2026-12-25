// The app's look: a near-white ground, white cards with generous corners
// and a hairline edge,
// heavy headlines in ink, and one indigo accent. Light is the default;
// dark keeps the same shapes on the desktop's ink colour.
import 'package:fluent_ui/fluent_ui.dart';
import 'package:shadcn_ui/shadcn_ui.dart'
    show ShadSlateColorScheme, ShadTextTheme, ShadThemeData;

class Deck {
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

  /// The warm note from the app's mark: someone away, something late.
  Color get warm => isDark ? const Color(0xFFFF9D8C) : const Color(0xFFF07A63);
  Color get warmSoft =>
      isDark ? const Color(0xFF4A2A2A) : const Color(0xFFFFE8E2);
  Color get onWarmSoft =>
      isDark ? const Color(0xFFFFC4B8) : const Color(0xFFB23A22);

  /// What cannot be taken back, said in words.
  Color get danger =>
      isDark ? const Color(0xFFFCA5A5) : const Color(0xFFDC2626);

  /// The dark block a page leads with: the ink in light, a lifted navy
  /// in dark.
  Color get slab => isDark ? const Color(0xFF1C2847) : const Color(0xFF0F172A);

  /// What lifts a white card off the page.
  List<BoxShadow> get lift => isDark
      ? const []
      : const [
          BoxShadow(
            color: Color(0x0A0F172A),
            blurRadius: 28,
            offset: Offset(0, 10),
          ),
          BoxShadow(
            color: Color(0x080F172A),
            blurRadius: 3,
            offset: Offset(0, 1),
          ),
        ];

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

  static Brightness brightnessOf(BuildContext context) =>
      FluentTheme.of(context).brightness;

  static Deck of(BuildContext context) =>
      brightnessOf(context) == Brightness.dark ? dark : light;

  bool get isDark => identical(this, dark);
}

/// Chinese, Japanese and Korean text falls to the phone's own fonts.
const deckFallback = [
  'PingFang SC',
  'Hiragino Sans',
  'Noto Sans CJK SC',
  'Noto Sans SC',
  'Apple SD Gothic Neo',
];

/// The text every page starts from.
TextStyle deckBaseText(Deck d) => TextStyle(
  fontFamily: 'Inter',
  fontFamilyFallback: deckFallback,
  fontSize: 15,
  height: 1.35,
  fontWeight: FontWeight.w400,
  color: d.ink,
  decoration: TextDecoration.none,
);

FluentThemeData deckTheme(Brightness brightness) {
  final d = brightness == Brightness.dark ? Deck.dark : Deck.light;
  return FluentThemeData(
    brightness: brightness,
    fontFamily: 'Inter',
    scaffoldBackgroundColor: d.ground,
    accentColor: AccentColor.swatch({
      'darkest': d.accent,
      'darker': d.accent,
      'dark': d.accent,
      'normal': d.accent,
      'light': d.accent,
      'lighter': d.accent,
      'lightest': d.accent,
    }),
  );
}

ShadThemeData deckShadTheme(Brightness brightness) {
  final dark = brightness == Brightness.dark;
  final d = dark ? Deck.dark : Deck.light;
  final base = dark
      ? const ShadSlateColorScheme.dark()
      : const ShadSlateColorScheme.light();
  return ShadThemeData(
    brightness: brightness,
    colorScheme: base.copyWith(
      background: d.ground,
      foreground: d.ink,
      card: d.card,
      cardForeground: d.ink,
      popover: d.card,
      popoverForeground: d.ink,
      primary: d.accent,
      primaryForeground: d.onAccent,
      muted: d.sunk,
      mutedForeground: d.muted,
      border: d.faint,
      ring: d.accent,
    ),
    textTheme: ShadTextTheme(family: 'Inter'),
    radius: BorderRadius.circular(14),
  );
}

/// The app's type sizes, so pages don't each invent their own.
class DeckText {
  DeckText._();

  static TextStyle headline(Deck d) => TextStyle(
    fontSize: 32,
    height: 1.1,
    fontWeight: FontWeight.w600,
    letterSpacing: -1.1,
    color: d.ink,
  );
  static TextStyle title(Deck d) => TextStyle(
    fontSize: 24,
    height: 1.15,
    fontWeight: FontWeight.w600,
    letterSpacing: -.6,
    color: d.ink,
  );
  static TextStyle strong(Deck d) => TextStyle(
    fontSize: 15,
    height: 1.3,
    fontWeight: FontWeight.w600,
    letterSpacing: -.1,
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
    fontWeight: FontWeight.w600,
    color: d.muted,
  );
}
