// Me: who is signed in, the workspace they are in, then settings as rows.
import 'package:elvendb/apis/core.dart';
import 'package:elvendb/apps/hr/keys.dart';
import 'package:elvendb/apps/hr/payslips_page.dart';
import 'package:elvendb/apps/hr/person_page.dart';
import 'package:elvendb/apps/hr/self_repo.dart';
import 'package:elvendb/base/files_page.dart';
import 'package:elvendb/base/tables_page.dart';
import 'package:elvendb/chat/chats_page.dart';
import 'package:elvendb/chat/usage.dart';
import 'package:elvendb/config/environment.dart';
import 'package:elvendb/dev/demo.dart';
import 'package:elvendb/dev/demo_chat.dart';
import 'package:elvendb/dev/demo_hr.dart';
import 'package:elvendb/l10n/l10n.dart';
import 'package:elvendb/ui/iconsax.dart';
import 'package:elvendb/ui/parts.dart';
import 'package:elvendb/ui/theme.dart';
import 'package:fluent_ui/fluent_ui.dart';

class MePage extends StatelessWidget {
  const MePage({super.key});

  Future<void> _pickLanguage(BuildContext context, String current) async {
    final d = Deck.of(context);
    final got = await deckSheet<String>(
      context,
      (context) => Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (final (value, label) in _languages)
            DeckRow(
              title: label,
              trailing: value == current
                  ? Icon(Iconsax.tick_circle_bold, color: d.accent)
                  : null,
              onTap: () => Navigator.pop(context, value),
            ),
        ],
      ),
    );
    if (got != null) Core.instance.changeLanguage(got);
  }

  static const _languages = [('en', 'English'), ('zh', '中文')];

  // What the demo's ElvenAI row shows, and what its sheet says.
  static const _usages = [
    (DemoUsage.free, 'Free', 'Free questions left'),
    (DemoUsage.billed, 'Billed', 'Free ones used up, billed as extra'),
    (DemoUsage.blocked, 'Blocked', 'Blocked, as someone not the admin'),
  ];

  /// Demo only: how much of the month's ElvenAI is used, so the chat
  /// can be seen each way.
  Future<void> _pickUsage(BuildContext context) async {
    final d = Deck.of(context);
    final got = await deckSheet<DemoUsage>(
      context,
      (context) => Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (final (value, _, label) in _usages)
            DeckRow(
              title: label,
              trailing: value == DemoChat.mode
                  ? Icon(Iconsax.tick_circle_bold, color: d.accent)
                  : null,
              onTap: () => Navigator.pop(context, value),
            ),
        ],
      ),
    );
    if (got != null) DemoChat.setMode(got);
  }

  @override
  Widget build(BuildContext context) {
    final d = Deck.of(context);
    final s = S.of(context);
    final core = Core.instance;
    final me = core.current;
    final dark = Deck.of(context).isDark;
    final lang = core.locale.languageCode == 'zh' ? 'zh' : 'en';
    final red = dark ? const Color(0xFFFCA5A5) : const Color(0xFFDC2626);
    final apps = kDemo ? (Demo.base ? 0 : 3) : core.container.apps.length;
    final ai = ChatUsage.offered;
    final hr = hasApp(Hr.appId);

    Widget section(String text) => Padding(
      padding: const EdgeInsets.only(top: 22, bottom: 6),
      child: Row(
        children: [
          Text(text, style: DeckText.small(d).copyWith(fontSize: 14)),
          const SizedBox(width: 14),
          Expanded(child: Container(height: 1, color: d.faint)),
        ],
      ),
    );

    return SafeArea(
      bottom: false,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(24, 20, 24, 32),
        children: [
          Semantics(
            header: true,
            child: Text(
              s.me,
              textAlign: TextAlign.center,
              style: DeckText.title(d).copyWith(fontSize: 22),
            ),
          ),
          const SizedBox(height: 22),
          Center(
            child: hr
                ? Semantics(
                    button: true,
                    label: s.hrMyProfile,
                    child: Tap(
                      onTap: () => openMyProfile(context),
                      child: PersonDisc(name: me?.displayName ?? '', size: 96),
                    ),
                  )
                : PersonDisc(name: me?.displayName ?? '', size: 96),
          ),
          const SizedBox(height: 16),
          Text(
            me?.displayName ?? '',
            textAlign: TextAlign.center,
            style: DeckText.title(d).copyWith(fontSize: 22),
          ),
          const SizedBox(height: 6),
          Text(
            me?.email ?? '',
            textAlign: TextAlign.center,
            style: DeckText.small(d).copyWith(fontSize: 15),
          ),
          const SizedBox(height: 22),
          // The workspace, on the ink.
          Container(
            padding: const EdgeInsets.fromLTRB(18, 18, 18, 18),
            decoration: BoxDecoration(
              color: dark ? d.card : d.ink,
              borderRadius: BorderRadius.circular(18),
              border: dark ? Border.all(color: d.faint) : null,
            ),
            child: Row(
              children: [
                Container(
                  width: 48,
                  height: 48,
                  decoration: const BoxDecoration(
                    color: Colors.white,
                    shape: BoxShape.circle,
                  ),
                  child: Icon(
                    Iconsax.buildings_bold,
                    size: 24,
                    color: Deck.light.accent,
                  ),
                ),
                const SizedBox(width: 16),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        core.container.name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 19,
                          fontWeight: FontWeight.w700,
                          letterSpacing: -.2,
                          color: Colors.white,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        [
                          me?.isAdmin == true ? s.admin : s.member,
                          s.appsInstalledCount(apps),
                        ].join(' · '),
                        style: const TextStyle(
                          fontSize: 14,
                          height: 1.35,
                          color: Color(0xFFCBD5E1),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          // Who the person is at work, and what they are paid.
          if (hr) ...[
            section(s.hrAtWork),
            _Row(
              icon: Iconsax.personalcard_outline,
              title: s.hrMyProfile,
              onTap: () => openMyProfile(context),
            ),
            // Not offered to a role that may not read payslips.
            if (SelfRepo.access.payslips)
              _Row(
                icon: Iconsax.receipt_item_outline,
                title: s.hrMyPayslips,
                onTap: () => openMyPayslips(context),
              ),
          ],
          // With apps installed the bar goes to them, so the workspace's
          // own tables and files are reached from here.
          if (apps > 0 || ai) section(s.workspace),
          if (ai)
            _Row(
              icon: Iconsax.magic_star_outline,
              title: s.elvenAi,
              onTap: () => openElvenAI(context),
            ),
          if (apps > 0) ...[
            _Row(
              icon: Iconsax.grid_1_outline,
              title: s.tables,
              onTap: () => Navigator.of(
                context,
              ).push(deckRoute(builder: (_) => const TablesPage(pushed: true))),
            ),
            _Row(
              icon: Iconsax.folder_2_outline,
              title: s.files,
              onTap: () => Navigator.of(
                context,
              ).push(deckRoute(builder: (_) => const FilesPage(pushed: true))),
            ),
          ],
          section(s.general),
          _Row(
            icon: Iconsax.translate_outline,
            title: s.language,
            value: _languages.firstWhere((x) => x.$1 == lang).$2,
            onTap: () => _pickLanguage(context, lang),
          ),
          _Row(
            icon: Iconsax.moon_outline,
            title: s.darkMode,
            trailing: DeckSwitch(
              value: dark,
              onChanged: (on) =>
                  core.changeMode(on ? ThemeMode.dark : ThemeMode.light),
            ),
          ),
          if (kDemo)
            _Row(
              icon: Iconsax.element_3_outline,
              title: 'Demo: no apps installed',
              trailing: DeckSwitch(value: Demo.base, onChanged: Demo.setBase),
            ),
          if (kDemo && !Demo.base)
            _Row(
              icon: Iconsax.location_outline,
              title: 'Demo: away from the office',
              trailing: DeckSwitch(value: Demo.away, onChanged: Demo.setAway),
            ),
          if (kDemo && !Demo.base)
            _Row(
              icon: Iconsax.lock_1_outline,
              title: 'Demo: self-service role',
              trailing: DeckSwitch(
                value: DemoHr.limited,
                onChanged: DemoHr.setLimited,
              ),
            ),
          if (kDemo)
            _Row(
              icon: Iconsax.magic_star_outline,
              title: 'Demo: ElvenAI',
              value: _usages.firstWhere((x) => x.$1 == DemoChat.mode).$2,
              onTap: () => _pickUsage(context),
            ),
          section(s.about),
          _Row(
            icon: Iconsax.info_circle_outline,
            title: s.aboutElven,
            value: Environment.mobile,
          ),
          _Row(
            icon: Iconsax.logout_outline,
            title: s.signOut,
            color: red,
            onTap: core.logout,
          ),
        ],
      ),
    );
  }
}

/// A row of the page: an icon, what it is, and what it is set to. Rows
/// that open something end in an arrow.
class _Row extends StatelessWidget {
  const _Row({
    required this.icon,
    required this.title,
    this.value,
    this.trailing,
    this.onTap,
    this.color,
  });

  final IconData icon;
  final String title;
  final String? value;
  final Widget? trailing;
  final VoidCallback? onTap;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final d = Deck.of(context);
    return Semantics(
      button: onTap != null,
      child: Tap(
        borderRadius: BorderRadius.circular(14),
        onTap: onTap,
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 54),
          child: Row(
            children: [
              Icon(icon, size: 24, color: color ?? d.ink),
              const SizedBox(width: 16),
              Expanded(
                child: Text(
                  title,
                  style: DeckText.body(d).copyWith(
                    fontSize: 17,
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
                    style: DeckText.body(d).copyWith(fontSize: 16),
                  ),
                ),
              ?trailing,
              if (onTap != null && color == null) ...[
                const SizedBox(width: 10),
                Icon(Iconsax.arrow_right_3_outline, size: 20, color: d.ink),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
