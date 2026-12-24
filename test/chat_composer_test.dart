// ElvenAI's composer: one card, with the answer style picked from the
// menu over its pill, Genius a pill of its own, and a row along its
// foot that never wraps and never squeezes Send.
import 'package:elvendb/chat/composer.dart';
import 'package:elvendb/chat/modes.dart';
import 'package:elvendb/l10n/l10n.dart';
import 'package:elvendb/ui/theme.dart';
import 'package:fluent_ui/fluent_ui.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';

ChatModes _modes = ChatModes.plain;
int _sent = 0;
int _stopped = 0;

Widget _stage({
  bool working = false,
  String locale = 'en',
  String typed = '',
}) => FluentApp(
  theme: deckTheme(Brightness.light),
  locale: Locale(locale),
  supportedLocales: S.supportedLocales,
  localizationsDelegates: const [
    S.delegate,
    GlobalWidgetsLocalizations.delegate,
    FluentLocalizations.delegate,
  ],
  home: _Host(working: working, typed: typed),
);

class _Host extends StatefulWidget {
  const _Host({required this.working, required this.typed});

  final bool working;
  final String typed;

  @override
  State<_Host> createState() => _HostState();
}

class _HostState extends State<_Host> {
  late final _box = TextEditingController(text: widget.typed);
  final _focus = FocusNode();

  @override
  void dispose() {
    _box.dispose();
    _focus.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Align(
    alignment: Alignment.bottomCenter,
    child: Padding(
      padding: const EdgeInsets.all(16),
      child: Composer(
        box: _box,
        focus: _focus,
        working: widget.working,
        ready: true,
        modes: _modes,
        // The page's own rule: press the switch, show what came of it.
        onFlip: (m) => setState(() => _modes = _modes.flip(m)),
        onSend: () => _sent++,
        onStop: () => _stopped++,
      ),
    ),
  );
}

Future<void> _size(WidgetTester tester, double width) async {
  tester.view.physicalSize = Size(width, 844);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
}

Finder _button(String label) => find.bySemanticsLabel(label);

void main() {
  setUp(() {
    _modes = ChatModes.plain;
    _sent = 0;
    _stopped = 0;
  });

  group('one choice out of the two switches', () {
    test('the style a pair of switches comes to', () {
      expect(AnswerStyle.of(ChatModes.plain), AnswerStyle.standard);
      expect(
        AnswerStyle.of(const ChatModes(reasoning: true, genius: true)),
        AnswerStyle.reasoning,
      );
      expect(
        AnswerStyle.of(const ChatModes(deepDive: true)),
        AnswerStyle.analyst,
      );
    });

    test('every style is one press from every other, Genius untouched', () {
      for (final genius in [false, true]) {
        for (final from in [
          ChatModes(genius: genius),
          ChatModes(reasoning: true, genius: genius),
          ChatModes(deepDive: true, genius: genius),
        ]) {
          for (final to in AnswerStyle.values) {
            final press = to.flipFrom(from);
            final after = press == null ? from : from.flip(press);
            expect(AnswerStyle.of(after), to);
            expect(after.genius, genius);
            expect(press == null, AnswerStyle.of(from) == to);
          }
        }
      }
    });
  });

  testWidgets('the pill names the style and its menu picks another', (
    tester,
  ) async {
    final handle = tester.ensureSemantics();
    // The test font is wider than the app's: room for both words.
    await _size(tester, 430);
    await tester.pumpWidget(_stage());
    await tester.pumpAndSettle();

    expect(find.text('Standard'), findsOneWidget);
    expect(find.text('Genius'), findsOneWidget);
    // Nothing of the menu until it is asked for.
    expect(find.text('Thinks it through step by step'), findsNothing);

    await tester.tap(_button('Answer style'));
    await tester.pumpAndSettle();
    expect(find.text('Quick, everyday answers'), findsOneWidget);
    expect(find.text('Thinks it through step by step'), findsOneWidget);
    expect(find.text('Digs deeper into your data'), findsOneWidget);
    // The menu rises over the pill, inside the screen.
    final menu = tester.getRect(
      find.ancestor(
        of: find.text('Thinks it through step by step'),
        matching: find.byType(SingleChildScrollView),
      ),
    );
    final pill = tester.getRect(find.text('Standard').first);
    expect(menu.bottom <= pill.top, true);
    expect(menu.top >= 0 && menu.right <= 430, true);

    await tester.tap(find.text('Reasoning'));
    await tester.pumpAndSettle();
    expect(_modes, const ChatModes(reasoning: true));
    expect(find.text('Thinks it through step by step'), findsNothing);
    expect(find.text('Reasoning'), findsOneWidget);
    expect(find.text('Standard'), findsNothing);

    // Analyst Mode takes Reasoning's place; Standard clears both.
    await tester.tap(_button('Answer style'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Analyst Mode'));
    await tester.pumpAndSettle();
    expect(_modes, const ChatModes(deepDive: true));
    await tester.tap(_button('Answer style'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Standard'));
    await tester.pumpAndSettle();
    expect(_modes, ChatModes.plain);
    handle.dispose();
  });

  testWidgets('a tap away closes the menu and changes nothing', (tester) async {
    final handle = tester.ensureSemantics();
    await _size(tester, 390);
    await tester.pumpWidget(_stage());
    await tester.pumpAndSettle();
    await tester.tap(_button('Answer style'));
    await tester.pumpAndSettle();
    await tester.tapAt(const Offset(195, 60));
    await tester.pumpAndSettle();
    expect(find.text('Thinks it through step by step'), findsNothing);
    expect(_modes, ChatModes.plain);
    handle.dispose();
  });

  testWidgets('Genius is its own pill and goes with any style', (tester) async {
    final handle = tester.ensureSemantics();
    await _size(tester, 390);
    _modes = const ChatModes(deepDive: true);
    await tester.pumpWidget(_stage());
    await tester.pumpAndSettle();
    await tester.tap(_button('Genius Mode'));
    await tester.pumpAndSettle();
    expect(_modes, const ChatModes(deepDive: true, genius: true));
    expect(
      tester.getSemantics(_button('Genius Mode')),
      isSemantics(isToggled: true, hasToggledState: true),
    );
    await tester.tap(_button('Genius Mode'));
    await tester.pumpAndSettle();
    expect(_modes, const ChatModes(deepDive: true));
    handle.dispose();
  });

  testWidgets('Send waits for words; Stop stands in while a reply is written', (
    tester,
  ) async {
    final handle = tester.ensureSemantics();
    await _size(tester, 390);
    await tester.pumpWidget(_stage());
    await tester.pumpAndSettle();
    await tester.tap(_button('Send'), warnIfMissed: false);
    expect(_sent, 0);
    await tester.enterText(find.byType(EditableText), 'Who is off today?');
    await tester.pump();
    await tester.tap(_button('Send'));
    expect(_sent, 1);

    await tester.pumpWidget(_stage(working: true));
    await tester.pumpAndSettle();
    expect(_button('Send'), findsNothing);
    await tester.tap(_button('Stop'));
    expect(_stopped, 1);
    // How the next one is asked can still be set meanwhile.
    await tester.tap(_button('Answer style'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Reasoning'));
    await tester.pumpAndSettle();
    await tester.tap(_button('Genius Mode'));
    await tester.pumpAndSettle();
    expect(_modes, const ChatModes(reasoning: true, genius: true));
    handle.dispose();
  });

  for (final (locale, send) in [('en', 'Send'), ('zh', '发送')]) {
    for (final width in [390.0, 320.0]) {
      testWidgets('the row holds at $width in $locale, whatever is on', (
        tester,
      ) async {
        final handle = tester.ensureSemantics();
        await _size(tester, width);
        for (final modes in const [
          ChatModes.plain,
          ChatModes(reasoning: true),
          ChatModes(deepDive: true, genius: true),
        ]) {
          _modes = modes;
          await tester.pumpWidget(
            _stage(locale: locale, typed: 'One\nTwo\nThree\nFour\nFive\nSix'),
          );
          await tester.pumpAndSettle();
          // Nothing spills, and nothing is laid out past the card.
          expect(tester.takeException(), isNull);
          final card = tester.getRect(find.byType(Composer));
          expect(card.width, width - 32);
          // Send keeps a whole finger's room at the card's end.
          final go = tester.getRect(_button(send));
          expect(go.size, const Size(44, 44));
          expect(go.right <= card.right, true);
          // The pills stand on one line with it.
          final style = tester.getRect(
            _button(locale == 'en' ? 'Answer style' : '回答方式'),
          );
          final genius = tester.getRect(
            _button(locale == 'en' ? 'Genius Mode' : '天才模式'),
          );
          expect(style.height, 44);
          expect(style.center.dy, go.center.dy);
          expect(genius.center.dy, go.center.dy);
          expect(style.left >= card.left, true);
          expect(style.right <= genius.left, true);
          expect(genius.right <= go.left, true);
          // Genius is always a finger wide, word or no word.
          expect(genius.width >= 44, true);
        }
        handle.dispose();
      });
    }
  }
}
