import 'package:elvendb/apis/core.dart';
import 'package:elvendb/auth/sign_in.dart';
import 'package:elvendb/dev/demo.dart';
import 'package:elvendb/l10n/l10n.dart';
import 'package:elvendb/shell/shell.dart';
import 'package:elvendb/ui/theme.dart';
import 'package:elvendb/config/environment.dart';
import 'package:elvendb/ui/parts.dart';
import 'package:elvendb/ui/splash.dart';
import 'package:fluent_ui/fluent_ui.dart';
import 'package:flutter/services.dart' show SystemUiOverlayStyle;
import 'package:flutter_localizations/flutter_localizations.dart'
    show GlobalWidgetsLocalizations;
import 'package:shadcn_ui/shadcn_ui.dart' show ShadApp, ShadAppBuilder;
import 'package:intl/date_symbol_data_local.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await initializeDateFormatting();
  if (kDemo) {
    DeckRoute.swipeEverywhere = const bool.fromEnvironment('ELVEN_SWIPE');
    Demo.signIn();
  } else {
    // The first frame shows straight away; the session loads behind it.
    Core.instance.initialize();
  }
  runApp(const ElvenApp());
}

class ElvenApp extends StatelessWidget {
  const ElvenApp({super.key});

  @override
  Widget build(BuildContext context) {
    final core = Core.instance;
    return ListenableBuilder(
      listenable: core,
      builder: (context, _) => ShadApp.custom(
        themeMode: core.themeMode,
        theme: deckShadTheme(Brightness.light),
        darkTheme: deckShadTheme(Brightness.dark),
        appBuilder: (context) => FluentApp(
          title: Environment.projectName,
          debugShowCheckedModeBanner: false,
          theme: deckTheme(Brightness.light),
          darkTheme: deckTheme(Brightness.dark),
          themeMode: core.themeMode,
          locale: core.locale,
          supportedLocales: S.supportedLocales,
          localizationsDelegates: const [
            S.delegate,
            GlobalWidgetsLocalizations.delegate,
            FluentLocalizations.delegate,
          ],
          builder: (context, child) => ShadAppBuilder(
            // The clock and battery at the top take the ink the theme
            // needs, on every page.
            child: AnnotatedRegion<SystemUiOverlayStyle>(
              value: FluentTheme.of(context).brightness == Brightness.dark
                  ? SystemUiOverlayStyle.light
                  : SystemUiOverlayStyle.dark,
              child: DefaultTextStyle(
                style: deckBaseText(Deck.of(context)),
                // A tap on anything that is not a control puts the
                // keyboard away, on every page. Phones do not do this
                // by themselves.
                child: GestureDetector(
                  behavior: HitTestBehavior.translucent,
                  onTap: () => FocusManager.instance.primaryFocus?.unfocus(),
                  child: child!,
                ),
              ),
            ),
          ),
          home: _Front(ready: core.ready, authed: core.authed),
        ),
      ),
    );
  }
}

/// What stands at the root: the splash until the app knows whether
/// someone is signed in (and for a moment at least), then the app,
/// faded in over it.
class _Front extends StatefulWidget {
  const _Front({required this.ready, required this.authed});
  final bool ready, authed;

  @override
  State<_Front> createState() => _FrontState();
}

class _FrontState extends State<_Front> {
  bool _held = true;

  @override
  void initState() {
    super.initState();
    // Counted from when the splash is first on the screen, not from
    // when the app began to start.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      Future.delayed(Splash.hold, () {
        if (mounted) setState(() => _held = false);
      });
    });
  }

  @override
  Widget build(BuildContext context) {
    final up = _held || !widget.ready;
    return Stack(
      fit: StackFit.expand,
      children: [
        // The app is built as soon as it can be, under the splash, so
        // its own loading runs while the splash is still showing. It
        // changes between signed in and out at once, with no fade: a
        // page of the workspace must not outlive the workspace.
        if (widget.ready)
          widget.authed
              ? const Shell(key: ValueKey('shell'))
              : const SignInPage(key: ValueKey('signin')),
        AnimatedSwitcher(
          duration: const Duration(milliseconds: 420),
          switchOutCurve: Curves.easeIn,
          child: up
              ? const Splash(key: ValueKey('splash'))
              : const SizedBox.shrink(key: ValueKey('gone')),
        ),
      ],
    );
  }
}
