// Me: who is signed in, the app's language and appearance, and signing out.
import 'package:elvendb_mobile/apis/core.dart';
import 'package:elvendb_mobile/config/environment.dart';
import 'package:elvendb_mobile/l10n/l10n.dart';
import 'package:elvendb_mobile/ui/parts.dart';
import 'package:elvendb_mobile/ui/theme.dart';
import 'package:flutter/material.dart';

class MePage extends StatelessWidget {
  const MePage({super.key});

  @override
  Widget build(BuildContext context) {
    final d = Deck.of(context);
    final s = S.of(context);
    final core = Core.instance;
    final me = core.current;
    Widget section(String title, Widget child) => Padding(
      padding: const EdgeInsets.only(top: 22),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(title, style: DeckText.label(d)),
          const SizedBox(height: 10),
          child,
        ],
      ),
    );
    return SafeArea(
      bottom: false,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(20, 24, 20, 128),
        children: [
          DeckCard(
            child: Row(
              children: [
                PersonDisc(name: me?.displayName ?? '', size: 56),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        me?.displayName ?? '',
                        style: DeckText.title(d).copyWith(fontSize: 22),
                      ),
                      const SizedBox(height: 2),
                      Text(me?.email ?? '', style: DeckText.small(d)),
                      const SizedBox(height: 2),
                      Text(
                        [core.container.name, if (me?.isAdmin == true) s.admin].join(' · '),
                        style: DeckText.small(d),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          section(
            s.language,
            DeckSegments<String>(
              options: const [('en', 'English'), ('zh', '中文')],
              value: core.locale.languageCode == 'zh' ? 'zh' : 'en',
              onChanged: core.changeLanguage,
            ),
          ),
          section(
            s.appearance,
            DeckSegments<ThemeMode>(
              options: [
                (ThemeMode.light, s.light),
                (ThemeMode.dark, s.dark),
                (ThemeMode.system, s.system),
              ],
              value: core.themeMode,
              onChanged: core.changeMode,
            ),
          ),
          section(
            s.about,
            DeckCard(
              radius: 22,
              padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 16),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(Environment.projectName, style: DeckText.strong(d)),
                  Text(Environment.release, style: DeckText.small(d)),
                ],
              ),
            ),
          ),
          const SizedBox(height: 28),
          DeckButton(
            label: s.signOut,
            kind: DeckButtonKind.quiet,
            onPressed: core.logout,
          ),
        ],
      ),
    );
  }
}
