// About: the wordmark over a quiet sea, what the phone app is, the
// facts support will ask for, and the licences of what it is built on.
import 'package:elvendb/apis/core.dart';
import 'package:elvendb/base/flat.dart';
import 'package:elvendb/config/environment.dart';
import 'package:elvendb/l10n/l10n.dart';
import 'package:elvendb/ui/iconsax.dart';
import 'package:elvendb/ui/parts.dart';
import 'package:elvendb/ui/lumen.dart';
import 'package:elvendb/ui/shimmer.dart';
import 'package:elvendb/ui/theme.dart';
import 'package:fluent_ui/fluent_ui.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_svg/flutter_svg.dart';

/// The words on the page that are worked out rather than written.
class AboutFacts {
  AboutFacts._();

  /// The year the company's copyright starts.
  static const since = 2021;

  /// The two years of the copyright line. A clock set before the first
  /// year still reads as that year, never as a span running backwards.
  static (String, String) years(DateTime now) =>
      ('$since', '${now.year < since ? since : now.year}');

  /// Where the app talks to, as a name alone: no scheme, port or path.
  static String host(String endpoint) {
    final uri = Uri.tryParse(endpoint.trim());
    if (uri != null && uri.host.isNotEmpty) return uri.host;
    // Not a full address: whatever stands before the first slash.
    final bare = endpoint.trim().replaceFirst(RegExp(r'^[a-zA-Z]+://'), '');
    return bare.split('/').first.split(':').first;
  }

  /// One line to paste to support: which app, which desktop release it
  /// goes with, on what, talking to where.
  static String support({required String platform}) => [
    '${Environment.projectName} Mobile ${Environment.mobileVersion}',
    Environment.release,
    platform,
    host(Environment.endpoint),
  ].join(' · ');
}

/// Me → About, in the order of the desktop's About: a band for what is
/// installed with its actions laid over the sea of light, a card saying
/// what the app is and which version this is, then what only the phone
/// has to say (where it is connected, as whom) and the licences.
class AboutPage extends StatelessWidget {
  const AboutPage({super.key});

  static Future<void> open(BuildContext context) =>
      Navigator.of(context).push(deckRoute(builder: (_) => const AboutPage()));

  Future<void> _copy(BuildContext context) async {
    try {
      await Clipboard.setData(
        ClipboardData(
          text: AboutFacts.support(platform: defaultTargetPlatform.name),
        ),
      );
    } catch (_) {
      // A browser that will not hand over its clipboard: say nothing
      // rather than claim a copy that did not happen.
      return;
    }
    if (context.mounted) deckToast(context, S.of(context).copied);
  }

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    final core = Core.instance;
    final me = core.authed ? core.current : null;
    final who = [
      me?.displayName ?? '',
      me?.email ?? '',
    ].where((x) => x.trim().isNotEmpty).toList();
    String? workspace;
    if (me != null) {
      try {
        workspace = core.container.name;
      } catch (_) {
        // Signed in but the workspace has not been read yet.
      }
    }
    final facts = <(String, String, String?)>[
      if (workspace != null && workspace.isNotEmpty)
        (s.workspace, workspace, null),
      if (who.isNotEmpty)
        (s.aboutSignedInAs, who.first, who.length > 1 ? who[1] : null),
      (s.aboutServer, AboutFacts.host(Environment.endpoint), null),
    ];
    return DeckPage(
      body: SafeArea(
        bottom: false,
        child: Column(
          children: [
            DeckHead(title: s.about),
            Expanded(
              child: ListView(
                padding: EdgeInsets.fromLTRB(
                  FlatRow.bleed,
                  16,
                  FlatRow.bleed,
                  32 + MediaQuery.paddingOf(context).bottom,
                ),
                children: [
                  const _Band(),
                  const SizedBox(height: 12),
                  _Card(onCopy: () => _copy(context)),
                  DeckSection(s.aboutConnection),
                  for (final (i, (label, value, sub)) in facts.indexed)
                    FlatRow(
                      rule: i > 0,
                      child: _Fact(label, value, sub: sub),
                    ),
                  FlatRow(
                    onTap: () => Navigator.of(
                      context,
                    ).push(deckRoute(builder: (_) => const LicencesPage())),
                    trailing: const FlatChevron(),
                    child: _Link(s.aboutLicences),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// The band, as on the desktop: the sea of light in the theme's
/// colours, and over its lower part the wordmark, what this is, its
/// version and the actions.
class _Band extends StatelessWidget {
  const _Band();

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    final tones = MorphStage.tonesOf(Deck.of(context).isDark);
    // Someone who asked for less motion gets the sea standing still.
    final still = MediaQuery.maybeDisableAnimationsOf(context) ?? false;
    return ClipRRect(
      borderRadius: BorderRadius.circular(22),
      child: Container(
        height: 270,
        decoration: BoxDecoration(
          color: tones.ground,
          border: Border.all(color: tones.edge),
          borderRadius: BorderRadius.circular(22),
        ),
        child: Stack(
          children: [
            Positioned.fill(
              child: ExcludeSemantics(
                child: TickerMode(
                  enabled: !still,
                  child: MorphStage(
                    shift: const AlwaysStoppedAnimation(1),
                    seaAt: .62,
                    horizonAt: .04,
                    dark: tones.dark,
                  ),
                ),
              ),
            ),
            // The sea thins out under the words, so they are read on
            // calm water.
            Positioned(
              left: 0,
              right: 0,
              bottom: 0,
              height: 210,
              child: IgnorePointer(
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      colors: [
                        tones.ground.withValues(alpha: 0),
                        tones.ground.withValues(alpha: .78),
                      ],
                      stops: const [0, .55],
                    ),
                  ),
                ),
              ),
            ),
            Positioned(
              left: 22,
              right: 22,
              bottom: 22,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  // The drawing has empty space round its letters; it is
                  // pulled left by that much so the letters stand over
                  // the word below.
                  Transform.translate(
                    offset: const Offset(-_logo * 48 / 208, 0),
                    child: SvgPicture.asset(
                      'assets/images/elven-logo-variant-${tones.dark ? 'dark' : 'light'}.svg',
                      height: _logo,
                      fit: BoxFit.contain,
                      semanticsLabel: Environment.projectName,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    s.aboutMobile,
                    style: TextStyle(
                      color: tones.text,
                      fontSize: 40,
                      height: 1.05,
                      fontWeight: FontWeight.w600,
                      letterSpacing: -1.2,
                      fontFamilyFallback: deckFallback,
                      shadows: [Shadow(color: tones.ground, blurRadius: 18)],
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    s.version(Environment.mobile),
                    style: TextStyle(
                      color: tones.soft,
                      fontSize: 14,
                      fontFamilyFallback: deckFallback,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  /// Height of the wordmark's drawing; its letters are about half of it.
  static const _logo = 26.0;
}

/// The card under the band, as on the desktop: what the app is, then
/// the version that is installed and the desktop release it goes with.
/// (The desktop also says here whether it is up to date; the phone has
/// nowhere to ask, so it says nothing.)
class _Card extends StatelessWidget {
  const _Card({required this.onCopy});

  /// Copies the line support asks for.
  final VoidCallback onCopy;

  @override
  Widget build(BuildContext context) {
    final d = Deck.of(context);
    final s = S.of(context);
    final (start, end) = AboutFacts.years(DateTime.now());
    final small = DeckText.small(d).copyWith(fontSize: 12, height: 1.5);
    final line = Container(
      height: 1,
      margin: const EdgeInsets.symmetric(vertical: 20),
      color: d.faint,
    );
    return Tray(
      padding: const EdgeInsets.all(22),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            s.aboutBlurb,
            style: DeckText.body(d).copyWith(color: d.muted, height: 1.55),
          ),
          line,
          // The version, and with a tap the line support asks for.
          Semantics(
            button: true,
            label: s.aboutCopyVersion,
            child: Tap(
              onTap: onCopy,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    s.aboutInstalled.toUpperCase(),
                    style: DeckText.label(
                      d,
                    ).copyWith(fontSize: 12, letterSpacing: 1.2),
                  ),
                  const SizedBox(height: 4),
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          Environment.mobileVersion,
                          style: DeckText.title(d).copyWith(
                            fontSize: 30,
                            fontWeight: FontWeight.w700,
                            letterSpacing: -.6,
                          ),
                        ),
                      ),
                      Icon(
                        Iconsax.copy_outline,
                        size: 20,
                        color: d.muted.withValues(alpha: .7),
                      ),
                    ],
                  ),
                  const SizedBox(height: 4),
                  Text(
                    s.aboutWorksWith(Environment.release),
                    style: DeckText.body(d).copyWith(color: d.muted),
                  ),
                ],
              ),
            ),
          ),
          line,
          // The drawing starts a little in from its edge; pulled back so
          // the mark stands over the line below.
          Transform.translate(
            offset: const Offset(-4, 0),
            child: SvgPicture.asset(
              'assets/images/logo-variant-${d.isDark ? 'light' : 'dark'}.svg',
              height: 32,
              fit: BoxFit.contain,
              excludeFromSemantics: true,
            ),
          ),
          const SizedBox(height: 10),
          // One line whatever the width: it shrinks rather than leave
          // "Ltd" alone on a second.
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Text(s.aboutCopyright(start, end), style: small),
          ),
          Text(s.aboutRights, style: small),
        ],
      ),
    );
  }
}

/// A fact: what it is in small over what it says.
class _Fact extends StatelessWidget {
  const _Fact(this.label, this.value, {this.sub});

  final String label;
  final String value;

  /// A second, quieter value: the address under the name.
  final String? sub;

  @override
  Widget build(BuildContext context) {
    final d = Deck.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(label, style: FlatText.sub(d)),
        const SizedBox(height: 2),
        Text(
          value,
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
          style: FlatText.title(d),
        ),
        if (sub != null)
          Text(
            sub!,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: FlatText.sub(d).copyWith(fontSize: 14),
          ),
      ],
    );
  }
}

/// A row that leads somewhere.
class _Link extends StatelessWidget {
  const _Link(this.title, {this.sub});

  final String title;
  final String? sub;

  @override
  Widget build(BuildContext context) {
    final d = Deck.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(title, style: FlatText.title(d)),
        if (sub != null) ...[
          const SizedBox(height: 2),
          Text(sub!, style: FlatText.sub(d)),
        ],
      ],
    );
  }
}

/// One package and the licences it comes under.
class LicencePack {
  const LicencePack(this.name, this.entries);

  final String name;
  final List<LicenseEntry> entries;
}

/// Everything the app is built on, by package, in the order of the
/// alphabet whatever the case.
Future<List<LicencePack>> readLicences() async {
  final by = <String, List<LicenseEntry>>{};
  await for (final e in LicenseRegistry.licenses) {
    for (final p in e.packages) {
      by.putIfAbsent(p, () => []).add(e);
    }
  }
  final packs = [for (final e in by.entries) LicencePack(e.key, e.value)];
  packs.sort((a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()));
  return packs;
}

/// The packages the app is built on: search, then one to open.
class LicencesPage extends StatefulWidget {
  const LicencesPage({super.key, this.source});

  /// The packages to show without reading the registry, for tests.
  @visibleForTesting
  final Future<List<LicencePack>>? source;

  @override
  State<LicencesPage> createState() => _LicencesPageState();
}

class _LicencesPageState extends State<LicencesPage> {
  final _query = TextEditingController();
  List<LicencePack>? _packs;
  bool _failed = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _query.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    try {
      final packs = await (widget.source ?? readLicences());
      if (mounted) setState(() => _packs = packs);
    } catch (_) {
      if (mounted) setState(() => _failed = true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final d = Deck.of(context);
    final s = S.of(context);
    final all = _packs;
    final q = _query.text.trim().toLowerCase();
    final shown = all == null || q.isEmpty
        ? all
        : all.where((p) => p.name.toLowerCase().contains(q)).toList();
    return DeckPage(
      body: SafeArea(
        bottom: false,
        child: Column(
          children: [
            const DeckHead(),
            Expanded(
              child: ListView.builder(
                padding: EdgeInsets.fromLTRB(
                  FlatRow.bleed,
                  18,
                  FlatRow.bleed,
                  40 + MediaQuery.paddingOf(context).bottom,
                ),
                itemCount:
                    1 + (shown?.length ?? 1) + (shown?.isEmpty == true ? 1 : 0),
                itemBuilder: (context, i) {
                  if (i == 0) {
                    return Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Semantics(
                          header: true,
                          child: Text(
                            s.aboutLicences,
                            style: DeckText.headline(d),
                          ),
                        ),
                        const SizedBox(height: 6),
                        // Kept its height while the count is unknown, so
                        // the search box does not move when it arrives.
                        Text(
                          all == null ? ' ' : s.aboutPackages(all.length),
                          style: DeckText.small(d).copyWith(fontSize: 14),
                        ),
                        const SizedBox(height: 16),
                        DeckSearch(
                          hint: s.aboutSearchPackages,
                          controller: _query,
                          onChanged: (_) => setState(() {}),
                          onClear: _query.text.isEmpty
                              ? null
                              : () => setState(_query.clear),
                        ),
                        const SizedBox(height: 8),
                      ],
                    );
                  }
                  if (shown == null) {
                    return _failed
                        ? DeckEmpty(
                            icon: Iconsax.info_circle_outline,
                            title: s.couldNotLoad,
                            top: 72,
                          )
                        : const Shimmer(
                            child: BoneRows(count: 9, leading: false),
                          );
                  }
                  if (shown.isEmpty) {
                    return DeckEmpty(
                      icon: Iconsax.search_normal_1_outline,
                      title: s.noMatches,
                      top: 72,
                    );
                  }
                  final p = shown[i - 1];
                  return Arrive(
                    key: ValueKey(p.name),
                    child: FlatRow(
                      rule: i > 1,
                      onTap: () => Navigator.of(
                        context,
                      ).push(deckRoute(builder: (_) => LicencePage(pack: p))),
                      trailing: const FlatChevron(),
                      child: _Link(
                        p.name,
                        sub: s.aboutLicenceCount(p.entries.length),
                      ),
                    ),
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// The licences of one package, as their authors laid them out.
class LicencePage extends StatelessWidget {
  const LicencePage({super.key, required this.pack});

  final LicencePack pack;

  @override
  Widget build(BuildContext context) {
    final d = Deck.of(context);
    final s = S.of(context);
    final text = DeckText.small(d).copyWith(
      fontSize: 13.5,
      height: 1.55,
      color: d.ink.withValues(alpha: .8),
    );
    return DeckPage(
      body: SafeArea(
        bottom: false,
        child: Column(
          children: [
            const DeckHead(),
            Expanded(
              // One licence is parsed as it scrolls into sight, not all
              // of a long package at once.
              child: ListView.builder(
                padding: EdgeInsets.fromLTRB(
                  FlatRow.bleed,
                  18,
                  FlatRow.bleed,
                  40 + MediaQuery.paddingOf(context).bottom,
                ),
                itemCount: 1 + pack.entries.length,
                itemBuilder: (context, i) {
                  if (i == 0) {
                    return Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Semantics(
                          header: true,
                          child: Text(
                            pack.name,
                            style: DeckText.title(d).copyWith(fontSize: 26),
                          ),
                        ),
                        const SizedBox(height: 6),
                        Text(
                          s.aboutLicenceCount(pack.entries.length),
                          style: DeckText.small(d).copyWith(fontSize: 14),
                        ),
                        const SizedBox(height: 18),
                      ],
                    );
                  }
                  return Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Container(
                        height: 1,
                        color: d.ink.withValues(alpha: d.isDark ? .12 : .08),
                      ),
                      const SizedBox(height: 18),
                      for (final p in pack.entries[i - 1].paragraphs)
                        Padding(
                          padding: EdgeInsets.only(
                            bottom: 12,
                            left: p.indent > 0 ? 16.0 * p.indent : 0,
                          ),
                          child: Text(
                            p.text,
                            textAlign:
                                p.indent == LicenseParagraph.centeredIndent
                                ? TextAlign.center
                                : TextAlign.start,
                            style: p.indent == LicenseParagraph.centeredIndent
                                ? text.copyWith(
                                    fontWeight: FontWeight.w600,
                                    color: d.ink,
                                  )
                                : text,
                          ),
                        ),
                      const SizedBox(height: 6),
                    ],
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }
}
