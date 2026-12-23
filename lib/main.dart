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
            child: DefaultTextStyle(
              style: deckBaseText(Deck.of(context)),
              child: child!,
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
    Future.delayed(Splash.hold, () {
      if (mounted) setState(() => _held = false);
    });
  }

  @override
  Widget build(BuildContext context) => AnimatedSwitcher(
    duration: const Duration(milliseconds: 420),
    switchInCurve: Curves.easeOut,
    child: _held || !widget.ready
        ? const Splash(key: ValueKey('splash'))
        : widget.authed
        ? const Shell(key: ValueKey('shell'))
        : const SignInPage(key: ValueKey('signin')),
  );
}
