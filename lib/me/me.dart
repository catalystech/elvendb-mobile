// Me: who is signed in, then the account and the app as rows to tap.
import 'package:elvendb_mobile/apis/core.dart';
import 'package:elvendb_mobile/config/environment.dart';
import 'package:elvendb_mobile/l10n/l10n.dart';
import 'package:elvendb_mobile/ui/iconsax.dart';
import 'package:elvendb_mobile/ui/parts.dart';
import 'package:elvendb_mobile/ui/theme.dart';
import 'package:flutter/material.dart';

class MePage extends StatelessWidget {
  const MePage({super.key});

  /// A sheet of choices with the current one ticked; gives the one picked.
  Future<T?> _choose<T>(
    BuildContext context,
    List<(T, String)> options,
    T current,
  ) {
    final d = Deck.of(context);
    return showModalBottomSheet<T>(
      context: context,
      backgroundColor: d.card,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
      ),
      builder: (context) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 20, 16, 12),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              for (final (value, label) in options)
                ListTile(
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(16),
                  ),
                  title: Text(
                    label,
                    style: DeckText.strong(d).copyWith(fontSize: 17),
                  ),
                  trailing: value == current
                      ? Icon(Iconsax.tick_circle_bold, color: d.accent)
                      : null,
                  onTap: () => Navigator.pop(context, value),
                ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final d = Deck.of(context);
    final s = S.of(context);
    final core = Core.instance;
    final me = core.current;
    final dark = Theme.of(context).brightness == Brightness.dark;
    final languages = const [('en', 'English'), ('zh', '中文')];
    final lang = core.locale.languageCode == 'zh' ? 'zh' : 'en';
    final modes = [
      (ThemeMode.light, s.light),
      (ThemeMode.dark, s.dark),
      (ThemeMode.system, s.system),
    ];
    final signOut = dark ? const Color(0xFFFCA5A5) : const Color(0xFFB91C1C);

    Widget heading(String text) => Padding(
      padding: const EdgeInsets.fromLTRB(4, 26, 4, 6),
      child: Text(text, style: DeckText.strong(d).copyWith(fontSize: 16)),
    );

    return SafeArea(
      bottom: false,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(20, 20, 20, 32),
        children: [
          Semantics(
            header: true,
            child: Text(
              s.me,
              textAlign: TextAlign.center,
              style: DeckText.strong(d).copyWith(fontSize: 17),
            ),
          ),
          const SizedBox(height: 26),
          Center(child: PersonDisc(name: me?.displayName ?? '', size: 112)),
          const SizedBox(height: 16),
          Text(
            me?.displayName ?? '',
            textAlign: TextAlign.center,
            style: DeckText.title(d),
          ),
          const SizedBox(height: 4),
          Text(
            me?.email ?? '',
            textAlign: TextAlign.center,
            style: DeckText.small(d).copyWith(fontSize: 14),
          ),
          if (me?.isAdmin == true) ...[
            const SizedBox(height: 12),
            Center(
              child: Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 5,
                ),
                decoration: BoxDecoration(
                  color: d.sunk,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Text(
                  s.admin,
                  style: DeckText.strong(d).copyWith(fontSize: 13),
                ),
              ),
            ),
          ],
          heading(s.account),
          _Row(
            icon: Iconsax.buildings_outline,
            title: s.workspace,
            value: core.container.name,
          ),
          _Row(
            icon: Iconsax.translate_outline,
            title: s.language,
            value: languages.firstWhere((x) => x.$1 == lang).$2,
            onTap: () async {
              final got = await _choose(context, languages, lang);
              if (got != null) core.changeLanguage(got);
            },
          ),
          _Row(
            icon: dark ? Iconsax.moon_outline : Iconsax.sun_1_outline,
            title: s.appearance,
            value: modes.firstWhere((x) => x.$1 == core.themeMode).$2,
            onTap: () async {
              final got = await _choose(context, modes, core.themeMode);
              if (got != null) core.changeMode(got);
            },
          ),
          heading(s.app),
          _Row(
            icon: Iconsax.info_circle_outline,
            title: s.about,
            value: Environment.release,
          ),
          _Row(
            icon: Iconsax.logout_outline,
            title: s.signOut,
            color: signOut,
            onTap: core.logout,
          ),
        ],
      ),
    );
  }
}

/// A row of the page: an icon on a round tile, what it is, and what it is
/// set to. Rows that open something end in an arrow.
class _Row extends StatelessWidget {
  const _Row({
    required this.icon,
    required this.title,
    this.value,
    this.onTap,
    this.color,
  });

  final IconData icon;
  final String title;
  final String? value;
  final VoidCallback? onTap;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final d = Deck.of(context);
    return Semantics(
      button: onTap != null,
      child: InkWell(
        borderRadius: BorderRadius.circular(20),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 9),
          child: Row(
            children: [
              Container(
                width: 48,
                height: 48,
                decoration: BoxDecoration(
                  color: d.card,
                  shape: BoxShape.circle,
                  border: Border.all(color: d.faint),
                ),
                child: Icon(icon, size: 22, color: color ?? d.ink),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Text(
                  title,
                  style: DeckText.body(d).copyWith(
                    fontSize: 16,
                    fontWeight: FontWeight.w600,
                    color: color ?? d.ink,
                  ),
                ),
              ),
              if (value != null)
                ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 190),
                  child: Text(
                    value!,
                    maxLines: 1,
                    textAlign: TextAlign.right,
                    overflow: TextOverflow.ellipsis,
                    style: DeckText.small(d).copyWith(fontSize: 15),
                  ),
                ),
              if (onTap != null && color == null) ...[
                const SizedBox(width: 6),
                Icon(Iconsax.arrow_right_3_outline, size: 18, color: d.muted),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
