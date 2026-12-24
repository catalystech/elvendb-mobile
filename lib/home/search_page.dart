// Search from Home: one field that looks through every table the
// person may open, the directory and the loans, and lists what it
// finds under the name of where it was found.
import 'dart:async';

import 'package:appwrite/models.dart' as aw;
import 'package:elvendb/apps/finaxt/keys.dart';
import 'package:elvendb/apps/finaxt/loan_page.dart';
import 'package:elvendb/apps/finaxt/money_parts.dart';
import 'package:elvendb/apps/finaxt/money_repo.dart';
import 'package:elvendb/apps/hr/keys.dart';
import 'package:elvendb/apps/hr/people_repo.dart';
import 'package:elvendb/apps/hr/person_page.dart';
import 'package:elvendb/base/flat.dart';
import 'package:elvendb/base/row_page.dart';
import 'package:elvendb/base/table_page.dart';
import 'package:elvendb/home/search_repo.dart';
import 'package:elvendb/home/search_rules.dart';
import 'package:elvendb/l10n/l10n.dart';
import 'package:elvendb/ui/iconsax.dart';
import 'package:elvendb/ui/paged.dart';
import 'package:elvendb/ui/parts.dart';
import 'package:elvendb/ui/shimmer.dart';
import 'package:elvendb/ui/theme.dart';
import 'package:fluent_ui/fluent_ui.dart';

class SearchPage extends StatefulWidget {
  const SearchPage({super.key});

  @override
  State<SearchPage> createState() => _SearchPageState();
}

class _SearchPageState extends State<SearchPage> {
  final _field = TextEditingController();
  final _focus = FocusNode();
  Timer? _rest;

  /// What the groups on screen answer; empty when nothing is asked.
  String _q = '';
  List<SearchGroup> _groups = const [];

  /// Typing is resting before the server is asked.
  bool _waiting = false;
  bool _running = false;
  int _asked = 0;
  int _failed = 0;

  /// Counts the searches, so an answer to an older one is dropped.
  int _gen = 0;

  late List<String> _recent = HomeSearch.recent();

  @override
  void initState() {
    super.initState();
    // Once the page has slid in, so the keyboard does not fight it.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _focus.requestFocus();
    });
  }

  @override
  void dispose() {
    _rest?.cancel();
    _field.dispose();
    _focus.dispose();
    super.dispose();
  }

  void _typed(String text) {
    _rest?.cancel();
    final q = SearchRules.query(text);
    if (q == _q) {
      // Already asked for, or already on screen.
      setState(() => _waiting = false);
      return;
    }
    if (q.isEmpty) {
      _gen++;
      setState(() {
        _q = '';
        _groups = const [];
        _waiting = _running = false;
        _asked = _failed = 0;
      });
      return;
    }
    setState(() => _waiting = true);
    _rest = Timer(Paged.debounce, () => _run(q));
  }

  Future<void> _run(String q) async {
    final gen = ++_gen;
    setState(() {
      _q = q;
      _groups = const [];
      _waiting = false;
      _running = true;
      _asked = _failed = 0;
    });
    bool wanted() => mounted && gen == _gen;
    ({int asked, int failed}) tally;
    try {
      tally = await HomeSearch.run(
        q,
        wanted: wanted,
        found: (group) => setState(() {
          // Kept in the page's order however the answers arrive.
          _groups = [..._groups, group]
            ..sort((a, b) => a.place.order.compareTo(b.place.order));
        }),
      );
    } catch (_) {
      tally = (asked: 1, failed: 1);
    }
    if (!wanted()) return;
    setState(() {
      _running = false;
      _asked = tally.asked;
      _failed = tally.failed;
    });
  }

  /// Puts [text] in the field and searches for it at once.
  void _again(String text) {
    _rest?.cancel();
    _field.value = TextEditingValue(
      text: text,
      selection: TextSelection.collapsed(offset: text.length),
    );
    final q = SearchRules.query(text);
    if (q.isEmpty) return _typed(text);
    _run(q);
  }

  void _clear() {
    _field.clear();
    _typed('');
    _focus.requestFocus();
  }

  /// A search that led somewhere is worth keeping.
  void _remember() {
    if (_q.isEmpty) return;
    HomeSearch.remember(_q);
    setState(() => _recent = HomeSearch.recent());
  }

  void _push(Widget page) {
    _remember();
    _focus.unfocus();
    Navigator.of(context).push(deckRoute(builder: (_) => page));
  }

  void _open(SearchGroup group, Object row) => switch (row) {
    final Person p => _push(PersonPage(id: p.id, listed: p)),
    final Loan l => _push(LoanPage(loanId: l.id, loan: l)),
    final aw.Row r => _push(RowPage(table: group.place.table!, row: r)),
    _ => null,
  };

  @override
  Widget build(BuildContext context) {
    final d = Deck.of(context);
    final s = S.of(context);
    final typed = _field.text;
    final short = Paged.tooShort(typed);

    final List<Widget> body;
    if (typed.trim().isEmpty) {
      body = _idle(d, s);
    } else if (short) {
      body = const [];
    } else if (_groups.isEmpty && (_running || _waiting)) {
      body = const [
        Shimmer(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [BoneSection(), BoneRows(count: 5)],
          ),
        ),
      ];
    } else if (_groups.isEmpty && _asked > 0 && _failed == _asked) {
      body = [
        DeckEmpty(
          icon: Iconsax.info_circle_outline,
          title: s.pgSearchFailed,
          top: 72,
        ),
        Center(
          child: SizedBox(
            width: 168,
            child: DeckButton(
              label: s.tryAgain,
              kind: DeckButtonKind.quiet,
              height: 46,
              radius: 16,
              onPressed: () => _run(_q),
            ),
          ),
        ),
      ];
    } else if (_groups.isEmpty) {
      body = [
        DeckEmpty(
          icon: Iconsax.search_normal_1_outline,
          title: _asked == 0 ? s.searchNowhere : s.noMatches,
          sub: _asked == 0 ? null : s.pgNoMatchesSub,
          top: 72,
        ),
        if (_failed > 0) _SomeFailed(onRetry: () => _run(_q)),
      ];
    } else {
      body = [
        for (final g in _groups) ..._group(d, s, g),
        if (!_running && _failed > 0) _SomeFailed(onRetry: () => _run(_q)),
      ];
    }

    return DeckPage(
      body: SafeArea(
        bottom: false,
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 12, 20, 6),
              child: Row(
                children: [
                  RoundButton(
                    icon: Iconsax.arrow_left_2_outline,
                    label: s.back,
                    onPressed: () => Navigator.of(context).maybePop(),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: DeckSearch(
                      hint: s.searchHomeHint,
                      controller: _field,
                      focusNode: _focus,
                      onChanged: _typed,
                      onSubmitted: (_) => _remember(),
                      busy: _running || _waiting,
                      note: short ? s.pgKeepTyping : null,
                      onClear: typed.isEmpty ? null : _clear,
                    ),
                  ),
                ],
              ),
            ),
            Expanded(
              child: ListView(
                // Dragging the results puts the keyboard away.
                keyboardDismissBehavior:
                    ScrollViewKeyboardDismissBehavior.onDrag,
                padding: EdgeInsets.fromLTRB(
                  20,
                  0,
                  20,
                  32 + MediaQuery.paddingOf(context).bottom,
                ),
                children: body,
              ),
            ),
          ],
        ),
      ),
    );
  }

  List<Widget> _idle(Deck d, S s) {
    if (_recent.isEmpty) {
      return [
        DeckEmpty(
          icon: Iconsax.search_normal_1_outline,
          title: s.searchHomeHint,
          sub: s.searchHomeSub,
          top: 72,
        ),
      ];
    }
    return [
      Padding(
        padding: const EdgeInsets.only(top: 18, bottom: 2),
        child: Row(
          children: [
            Expanded(
              child: Text(
                s.searchRecent,
                style: DeckText.small(d).copyWith(fontSize: 14),
              ),
            ),
            Semantics(
              button: true,
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: () {
                  HomeSearch.forget();
                  setState(() => _recent = const []);
                },
                // Tall enough for a thumb, though it reads as a word.
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 10),
                  child: Text(
                    s.clear,
                    style: DeckText.small(d).copyWith(
                      fontSize: 14,
                      fontWeight: FontWeight.w500,
                      color: d.accent,
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
      for (final (i, text) in _recent.indexed)
        FlatRow(
          rule: i > 0,
          onTap: () => _again(text),
          // The glass sits in the row itself, so the rule over it runs
          // the full width like the results' own.
          child: Row(
            children: [
              Icon(Iconsax.search_normal_1_outline, size: 17, color: d.muted),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  text,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: FlatText.title(
                    d,
                  ).copyWith(fontWeight: FontWeight.w500),
                ),
              ),
            ],
          ),
        ),
    ];
  }

  List<Widget> _group(Deck d, S s, SearchGroup g) {
    final place = g.place;
    final table = place.table;
    final b = Deck.brightnessOf(context);
    final name = switch (place.kind) {
      SearchKind.people => s.people,
      SearchKind.loans => s.finLoans,
      SearchKind.table => table!.name.trim(),
    };
    return [
      Padding(
        padding: const EdgeInsets.only(top: 22, bottom: 4),
        child: Row(
          children: [
            switch (place.kind) {
              SearchKind.people => HueTile(
                hue: Deck.appHue(Hr.appId, b),
                icon: Iconsax.profile_2user_outline,
                size: 28,
              ),
              SearchKind.loans => HueTile(
                hue: Deck.appHue(Fx.appId, b),
                icon: Iconsax.wallet_1_outline,
                size: 28,
              ),
              SearchKind.table => HueTile(
                hue: HueTile.of(table!.$id, d.isDark),
                letter: name.isEmpty
                    ? '?'
                    : String.fromCharCode(name.runes.first).toUpperCase(),
                size: 28,
              ),
            },
            const SizedBox(width: 10),
            Expanded(
              child: Semantics(
                header: true,
                child: Text(
                  name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: DeckText.strong(d).copyWith(fontSize: 15),
                ),
              ),
            ),
          ],
        ),
      ),
      for (final (i, row) in g.rows.indexed)
        switch (row) {
          final aw.Row r => RowTile(
            key: ValueKey('${place.key}/${r.$id}'),
            table: table!,
            row: r,
            rule: i > 0,
            onTap: () => _open(g, r),
          ),
          final Person p => _Line(
            key: ValueKey('people/${p.id}'),
            leading: PersonDisc(name: p.name, size: 40),
            title: p.name,
            sub: [p.role, p.department].where((x) => x.isNotEmpty).join(' · '),
            rule: i > 0,
            onTap: () => _open(g, p),
          ),
          final Loan l => _Line(
            key: ValueKey('loans/${l.id}'),
            leading: BorrowerDisc(loan: l, size: 40),
            title: l.borrower,
            sub: [
              l.account,
              loanStatus(s, l),
            ].where((x) => x.isNotEmpty).join(' · '),
            rule: i > 0,
            onTap: () => _open(g, l),
          ),
          _ => const SizedBox(),
        },
      // The table's own page, already searched, holds the rest.
      if (g.more && table != null)
        FlatRow(
          onTap: () => _push(TablePage(table: table, search: _q)),
          trailing: const FlatChevron(),
          child: Text(
            s.searchSeeAllIn(name),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: FlatText.title(d).copyWith(fontSize: 15, color: d.accent),
          ),
        ),
    ];
  }
}

/// A person or a loan among the results: a disc, a name and a quiet
/// second line.
class _Line extends StatelessWidget {
  const _Line({
    super.key,
    required this.leading,
    required this.title,
    required this.sub,
    required this.rule,
    required this.onTap,
  });

  final Widget leading;
  final String title;
  final String sub;
  final bool rule;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final d = Deck.of(context);
    return FlatRow(
      rule: rule,
      onTap: onTap,
      leading: leading,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: FlatText.title(d),
          ),
          if (sub.isNotEmpty) ...[
            const SizedBox(height: 1),
            Text(
              sub,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: FlatText.sub(d),
            ),
          ],
        ],
      ),
    );
  }
}

/// Said under what was found when some places did not answer.
class _SomeFailed extends StatelessWidget {
  const _SomeFailed({required this.onRetry});

  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    final d = Deck.of(context);
    return Semantics(
      button: true,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onRetry,
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 22),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Padding(
                padding: const EdgeInsets.only(top: 1),
                child: Icon(
                  Iconsax.info_circle_outline,
                  size: 16,
                  color: d.muted,
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  S.of(context).searchSomeFailed,
                  style: DeckText.small(d).copyWith(fontSize: 13),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
