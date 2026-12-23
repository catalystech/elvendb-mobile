import 'package:elvendb_mobile/apis/core.dart';
import 'package:elvendb_mobile/auth/sign_in.dart';
import 'package:elvendb_mobile/config/environment.dart';
import 'package:elvendb_mobile/dev/demo.dart';
import 'package:elvendb_mobile/l10n/l10n.dart';
import 'package:elvendb_mobile/shell/shell.dart';
import 'package:elvendb_mobile/ui/theme.dart';
import 'package:flutter/material.dart';
import 'package:intl/date_symbol_data_local.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await initializeDateFormatting();
  if (kDemo) {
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
      builder: (context, _) => MaterialApp(
        title: Environment.projectName,
        debugShowCheckedModeBanner: false,
        theme: deckTheme(Brightness.light),
        darkTheme: deckTheme(Brightness.dark),
        themeMode: core.themeMode,
        locale: core.locale,
        supportedLocales: S.supportedLocales,
        localizationsDelegates: S.localizationsDelegates,
        home: !core.ready
            ? const _Starting()
            : core.authed
            ? const Shell()
            : const SignInPage(),
      ),
    );
  }
}

/// The moment before the app knows whether someone is signed in.
class _Starting extends StatelessWidget {
  const _Starting();

  @override
  Widget build(BuildContext context) {
    final d = Deck.of(context);
    return Scaffold(
      body: Center(
        child: Text(
          Environment.projectName,
          style: DeckText.strong(d).copyWith(fontSize: 16, letterSpacing: .3),
        ),
      ),
    );
  }
}
