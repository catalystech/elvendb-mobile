// The apps this workspace has installed. Each will open its own pages.
import 'package:elvendb_mobile/apis/core.dart';
import 'package:elvendb_mobile/l10n/l10n.dart';
import 'package:elvendb_mobile/ui/parts.dart';
import 'package:elvendb_mobile/ui/theme.dart';
import 'package:flutter/material.dart';

class AppsPage extends StatelessWidget {
  const AppsPage({super.key});

  @override
  Widget build(BuildContext context) {
    final d = Deck.of(context);
    final s = S.of(context);
    final lang = Localizations.localeOf(context).languageCode;
    final apps = Core.instance.container.apps;
    return SafeArea(
      bottom: false,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(20, 24, 20, 24),
        children: [
          Semantics(
            header: true,
            child: Text(s.apps, style: DeckText.headline(d)),
          ),
          const SizedBox(height: 8),
          Text(
            apps.isEmpty ? s.noAppsInstalled : s.installedApps,
            style: DeckText.body(d).copyWith(color: d.muted),
          ),
          const SizedBox(height: 18),
          for (final install in apps)
            Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: DeckCard(
                radius: 22,
                padding: const EdgeInsets.symmetric(
                  horizontal: 18,
                  vertical: 16,
                ),
                child: Row(
                  children: [
                    Container(
                      width: 10,
                      height: 10,
                      decoration: BoxDecoration(
                        color: Deck.appHue(
                          install.app.$id,
                          Theme.of(context).brightness,
                        ),
                        shape: BoxShape.circle,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Text(
                        Core.instance.deploy.localize(install.app.name, lang),
                        style: DeckText.strong(d).copyWith(fontSize: 16),
                      ),
                    ),
                    Text(install.version, style: DeckText.small(d)),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }
}
