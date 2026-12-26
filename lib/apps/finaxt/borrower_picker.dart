// Choosing who a loan goes to. The list is of people and companies,
// never of bare accounts: someone with one account is chosen with one
// tap, someone with several opens where they are and shows theirs, and
// someone with none can have one opened for them.
import 'dart:async';

import 'package:elvendb/apps/finaxt/borrower_page.dart';
import 'package:elvendb/apps/finaxt/holders.dart';
import 'package:elvendb/apps/finaxt/loan_form.dart';
import 'package:elvendb/apps/finaxt/money_parts.dart';
import 'package:elvendb/l10n/l10n.dart';
import 'package:elvendb/ui/iconsax.dart';
import 'package:elvendb/ui/parts.dart';
import 'package:elvendb/ui/shimmer.dart';
import 'package:elvendb/ui/theme.dart';
import 'package:fluent_ui/fluent_ui.dart';
import 'package:flutter/services.dart';

/// Chooses the account a loan goes to, by who holds it. Null when the
/// person backed out.
Future<LoanParty?> pickBorrower(
  BuildContext context, {
  required LoanDesk desk,
  required String title,
  String? chosen,
}) => Navigator.of(context).push<LoanParty>(
  deckRoute(
    fullscreenDialog: true,
    builder: (_) => BorrowerPicker(desk: desk, title: title, chosen: chosen),
  ),
);

class BorrowerPicker extends StatefulWidget {
  const BorrowerPicker({
    super.key,
    required this.desk,
    required this.title,
    this.chosen,
  });

  final LoanDesk desk;
  final String title;

  /// The account the loan names already.
  final String? chosen;

  @override
  State<BorrowerPicker> createState() => _BorrowerPickerState();
}

class _BorrowerPickerState extends State<BorrowerPicker> {
  /// Who was found, and what had been typed when they were.
  List<Holder>? _found;
  String _shown = '';

  /// How many loans each account has, once that is known.
  Map<String, int> _loans = const {};
  bool _busy = false;
  bool _failed = false;
  String _text = '';
  int _asked = 0;
  Timer? _wait;
  HolderKind _kind = HolderKind.all;

  /// The holder whose accounts are laid open.
  String? _open;

  late final bool _adds = _or(() => widget.desk.addsBorrowers, false);
  late final ({bool person, bool company}) _opens = _or(
    () => widget.desk.opens,
    (person: false, company: false),
  );

  static T _or<T>(T Function() ask, T otherwise) {
    try {
      return ask();
    } catch (_) {
      return otherwise;
    }
  }

  @override
  void initState() {
    super.initState();
    _find();
  }

  @override
  void dispose() {
    _wait?.cancel();
    super.dispose();
  }

  void _typed(String text) {
    if (text.trim() == _text) return;
    _text = text.trim();
    _wait?.cancel();
    _wait = Timer(const Duration(milliseconds: 350), _find);
  }

  Future<void> _find() async {
    final asked = ++_asked;
    final text = _text;
    setState(() => _busy = true);
    try {
      final got = await widget.desk.holders(text);
      // An answer to an older search is dropped.
      if (!mounted || asked != _asked) return;
      setState(() {
        _found = got;
        _shown = text;
        _loans = const {};
        _busy = false;
        _failed = false;
        _open = Holders.opened(got) ?? _holding(got);
      });
      unawaited(_count(got, asked));
    } catch (_) {
      if (!mounted || asked != _asked) return;
      setState(() {
        _found = null;
        _busy = false;
        _failed = true;
      });
    }
  }

  /// The holder of several accounts the chosen one is among.
  String? _holding(List<Holder> found) {
    for (final h in found) {
      if (h.accounts.length > 1 &&
          h.accounts.any((a) => a.id == widget.chosen)) {
        return h.key;
      }
    }
    return null;
  }

  /// How many loans the accounts that are listed one by one have: one
  /// request, after the list is up, and nothing said when it fails.
  Future<void> _count(List<Holder> found, int asked) async {
    final ids = [
      for (final h in found)
        if (h.accounts.length > 1)
          for (final a in h.accounts) a.id,
    ];
    if (ids.isEmpty) return;
    try {
      final counts = await widget.desk.loanCounts(ids);
      if (!mounted || asked != _asked || counts == null) return;
      setState(() => _loans = counts);
    } catch (_) {}
  }

  bool _canOpen(Holder h) =>
      h.known && (h.company ? _opens.company : _opens.person);

  void _choose(Holder h, HolderAccount a) {
    HapticFeedback.selectionClick();
    Navigator.of(context).pop(Holders.party(h, a));
  }

  void _toggle(Holder h) {
    HapticFeedback.selectionClick();
    setState(() => _open = _open == h.key ? null : h.key);
  }

  /// Adds someone new, who is then the one chosen.
  Future<void> _new() async {
    HapticFeedback.selectionClick();
    FocusManager.instance.primaryFocus?.unfocus();
    final made = await openNewBorrower(context, desk: widget.desk.borrowers);
    if (made != null && mounted) Navigator.of(context).pop(made);
  }

  /// Opens an account for [h], which is then the one chosen.
  Future<void> _account(Holder h) async {
    HapticFeedback.selectionClick();
    FocusManager.instance.primaryFocus?.unfocus();
    final made = await openNewAccount(context, h, desk: widget.desk.borrowers);
    if (made != null && mounted) Navigator.of(context).pop(made);
  }

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    final found = _found;
    final Widget body;
    if (_busy || (found == null && !_failed)) {
      body = _Listed(
        lead: _adds ? _AddRow(onTap: _new) : null,
        child: const Shimmer(
          child: Padding(
            padding: EdgeInsets.fromLTRB(12, 22, 12, 0),
            child: BoneRows(count: 7, disc: true),
          ),
        ),
      );
    } else if (found == null) {
      body = Padding(
        padding: const EdgeInsets.fromLTRB(20, 16, 20, 0),
        child: Align(
          alignment: Alignment.topCenter,
          child: MoneyRetry(onRetry: _find),
        ),
      );
    } else {
      final sections = Holders.sections(
        found,
        kind: _kind,
        searching: _shown.isNotEmpty,
        opens: _canOpen,
      );
      body = sections.isEmpty
          ? _Nobody(searching: _shown.isNotEmpty, onNew: _adds ? _new : null)
          : _list(context, sections);
    }
    return DeckPage(
      body: SafeArea(
        bottom: false,
        child: Column(
          children: [
            DeckHead(close: true, title: widget.title),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 16, 20, 0),
              child: DeckSearch(hint: s.finSearchBorrower, onChanged: _typed),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 10, 20, 6),
              child: DeckSegments<HolderKind>(
                value: _kind,
                onChanged: (kind) => setState(() => _kind = kind),
                options: [
                  (HolderKind.all, s.finHoldersAll),
                  (HolderKind.people, s.finHoldersPeople),
                  (HolderKind.companies, s.finHoldersCompanies),
                ],
              ),
            ),
            Expanded(child: body),
          ],
        ),
      ),
    );
  }

  Widget _list(BuildContext context, List<HolderSection> sections) {
    final s = S.of(context);
    final query = _shown;
    final rows = <Widget>[if (_adds) _AddRow(onTap: _new)];
    // Only what is typed with a figure in it can be part of a mobile or
    // of an account's number; a name is lit up in the name alone.
    final figures = RegExp(r'\d').hasMatch(query) ? query : '';
    Holder? above;
    for (final section in sections) {
      if (section.headed) {
        rows.add(
          _Heading(
            label: switch (section.group) {
              HolderGroup.people => s.finHoldersPeople,
              HolderGroup.companies => s.finHoldersCompanies,
              HolderGroup.none => s.finNoAccountYet,
            },
            // With nothing typed these are only the latest, and how
            // many of those there are says nothing.
            count: query.isEmpty ? null : section.holders.length,
          ),
        );
      }
      // Under a heading the first row has no hairline over it.
      if (section.headed) above = null;
      for (final h in section.holders) {
        // Nor is there one against the card of whoever is laid open.
        // Under no heading the list runs on unbroken.
        final rule =
            (above != null || (!section.headed && rows.isNotEmpty)) &&
            (above == null || above.key != _open) &&
            h.key != _open;
        above = h;
        final line = Holders.line(h, owner: s.finOwnerIs);
        if (h.accounts.length > 1) {
          rows.add(
            _Unfolding(
              key: ValueKey(h.key),
              holder: h,
              line: line,
              query: query,
              figures: figures,
              open: _open == h.key,
              rule: rule,
              chosen: widget.chosen,
              loans: _loans,
              onToggle: () => _toggle(h),
              onChoose: (a) => _choose(h, a),
              onAccount: _canOpen(h) ? () => _account(h) : null,
            ),
          );
          continue;
        }
        final one = h.accounts.firstOrNull;
        final on = one != null && one.id == widget.chosen;
        rows.add(
          Padding(
            key: ValueKey(h.key),
            padding: const EdgeInsets.symmetric(horizontal: _edge),
            child: Semantics(
              selected: on ? true : null,
              child: _Row(
                rule: rule,
                onTap: one == null ? () => _account(h) : () => _choose(h, one),
                leading: _Face(h),
                trailing: one == null
                    ? DeckPill(
                        s.finOpenAccount,
                        color: Deck.of(context).accentSoft,
                        onColor: Deck.of(context).onAccentSoft,
                      )
                    : on
                    ? const _Tick()
                    : const _Chevron(),
                child: _Who(
                  name: h.name,
                  line: line,
                  query: query,
                  figures: figures,
                ),
              ),
            ),
          ),
        );
      }
    }
    return ListView(
      keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
      padding: const EdgeInsets.fromLTRB(_gutter, 0, _gutter, 28),
      children: rows,
    );
  }
}

/// The list keeps a narrow margin of its own, and every row stands in
/// from it; the card of a holder laid open runs out to the margin, so
/// what is on it stays exactly where it was.
const _gutter = 8.0;
const _edge = 12.0;

/// The width a row's picture takes, and the room after it: where a
/// row's words begin.
const _tile = 44.0;
const _lead = 14.0;

/// The way to add someone, over whatever else the list holds.
class _Listed extends StatelessWidget {
  const _Listed({required this.lead, required this.child});

  final Widget? lead;
  final Widget child;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(horizontal: _gutter),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        ?lead,
        Expanded(child: ClipRect(child: child)),
      ],
    ),
  );
}

/// A row lying straight on the page, as the app's lists have them: a
/// picture, two lines, something at the end, a hairline over it from
/// where the words begin, and a wash under the finger. [dense] is the
/// lower row of an account under its holder.
class _Row extends StatefulWidget {
  const _Row({
    required this.child,
    required this.leading,
    this.trailing,
    this.onTap,
    this.rule = true,
    this.dense = false,
  });

  final Widget child;
  final Widget leading;
  final Widget? trailing;
  final VoidCallback? onTap;
  final bool rule;
  final bool dense;

  @override
  State<_Row> createState() => _RowState();
}

class _RowState extends State<_Row> {
  bool _down = false;

  void _set(bool v) {
    if (mounted && _down != v) setState(() => _down = v);
  }

  @override
  Widget build(BuildContext context) {
    final d = Deck.of(context);
    final w = widget;
    return Stack(
      clipBehavior: Clip.none,
      children: [
        Positioned(
          left: -(_gutter + _edge),
          right: -(_gutter + _edge),
          top: 0,
          bottom: 0,
          child: IgnorePointer(
            child: AnimatedOpacity(
              opacity: _down ? 1 : 0,
              duration: Duration(milliseconds: _down ? 40 : 220),
              child: ColoredBox(
                color: d.ink.withValues(alpha: d.isDark ? .07 : .045),
              ),
            ),
          ),
        ),
        if (w.rule)
          Positioned(
            top: 0,
            left: _tile + _lead,
            right: 0,
            child: Container(
              height: 1,
              color: d.ink.withValues(alpha: d.isDark ? .12 : .08),
            ),
          ),
        Semantics(
          button: w.onTap != null,
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: w.onTap,
            onTapDown: (_) => _set(true),
            onTapUp: (_) => _set(false),
            onTapCancel: () => _set(false),
            child: Padding(
              padding: EdgeInsets.symmetric(vertical: w.dense ? 10 : 12),
              child: ConstrainedBox(
                constraints: BoxConstraints(minHeight: w.dense ? 38 : _tile),
                child: Row(
                  children: [
                    SizedBox(
                      width: _tile,
                      child: Center(child: w.leading),
                    ),
                    const SizedBox(width: _lead),
                    Expanded(child: w.child),
                    if (w.trailing != null) ...[
                      const SizedBox(width: 12),
                      w.trailing!,
                    ],
                  ],
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}

class _Face extends StatelessWidget {
  const _Face(this.holder);

  final Holder holder;

  @override
  Widget build(BuildContext context) => PartyFace(
    name: holder.name,
    company: holder.company,
    face: holder.face,
    firmId: holder.firmId,
    size: _tile,
  );
}

/// A holder's two lines: who they are, and how they are told apart.
class _Who extends StatelessWidget {
  const _Who({
    required this.name,
    required this.line,
    required this.query,
    required this.figures,
  });

  final String name;
  final String line;

  /// What was typed, and the same where it could be part of a number.
  final String query;
  final String figures;

  @override
  Widget build(BuildContext context) {
    final d = Deck.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Marked(
          name,
          query: query,
          style: DeckText.strong(
            d,
          ).copyWith(fontSize: 16, height: 1.3, letterSpacing: -.2),
        ),
        if (line.isNotEmpty)
          Marked(
            line,
            query: figures,
            style: DeckText.small(d).copyWith(
              height: 1.4,
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
          ),
      ],
    );
  }
}

/// One line of words with the part that was typed lit up behind it: a
/// soft marker, as a pen would leave.
class Marked extends StatelessWidget {
  const Marked(this.text, {super.key, required this.query, this.style});

  final String text;
  final String query;
  final TextStyle? style;

  @override
  Widget build(BuildContext context) {
    final d = Deck.of(context);
    final style = DefaultTextStyle.of(context).style.merge(this.style);
    final words = Text(
      text,
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
      style: style,
    );
    final marks = query.trim().isEmpty
        ? const <(int, int)>[]
        : Holders.marks(text, query);
    if (marks.isEmpty) return words;
    return CustomPaint(
      painter: _MarkPainter(
        text: text,
        style: style,
        marks: marks,
        // A pale yellow on paper; on the dark ground the same pen laid
        // thin, so the words over it keep their own colour.
        color: d.isDark ? const Color(0x47FACC15) : const Color(0xFFFFEFB3),
        direction: Directionality.of(context),
        scaler: MediaQuery.textScalerOf(context),
        locale: Localizations.maybeLocaleOf(context),
      ),
      child: words,
    );
  }
}

class _MarkPainter extends CustomPainter {
  _MarkPainter({
    required this.text,
    required this.style,
    required this.marks,
    required this.color,
    required this.direction,
    required this.scaler,
    required this.locale,
  });

  final String text;
  final TextStyle style;
  final List<(int, int)> marks;
  final Color color;
  final TextDirection direction;
  final TextScaler scaler;
  final Locale? locale;

  @override
  void paint(Canvas canvas, Size size) {
    // Laid out as the words over it are, to find where the part is.
    final laid = TextPainter(
      text: TextSpan(text: text, style: style),
      textDirection: direction,
      textScaler: scaler,
      locale: locale,
      maxLines: 1,
      ellipsis: '\u2026',
    )..layout(maxWidth: size.width);
    final paint = Paint()..color = color;
    for (final (from, to) in marks) {
      final boxes = laid.getBoxesForSelection(
        TextSelection(baseOffset: from, extentOffset: to),
      );
      for (final box in boxes) {
        canvas.drawRRect(
          RRect.fromLTRBR(
            box.left - 1,
            box.top + 1,
            (box.right + 1).clamp(0, size.width + 1),
            box.bottom - 1,
            const Radius.circular(4),
          ),
          paint,
        );
      }
    }
    laid.dispose();
  }

  @override
  bool shouldRepaint(_MarkPainter old) =>
      old.text != text ||
      old.style != style ||
      old.color != color ||
      old.scaler != scaler ||
      old.marks.length != marks.length ||
      [for (final (i, m) in marks.indexed) m != old.marks[i]].contains(true);
}

/// What is under a heading, and how many.
class _Heading extends StatelessWidget {
  const _Heading({required this.label, required this.count});

  final String label;

  /// How many are under it; null says nothing.
  final int? count;

  @override
  Widget build(BuildContext context) {
    final d = Deck.of(context);
    final style = DeckText.small(d).copyWith(
      fontWeight: FontWeight.w500,
      fontFeatures: const [FontFeature.tabularFigures()],
    );
    return Padding(
      padding: const EdgeInsets.fromLTRB(_edge, 18, _edge, 2),
      child: Semantics(
        header: true,
        child: Row(
          children: [
            Expanded(child: Text(label, style: style)),
            if (count != null) Text('$count', style: style),
          ],
        ),
      ),
    );
  }
}

/// The row is the one chosen.
class _Tick extends StatelessWidget {
  const _Tick();

  @override
  Widget build(BuildContext context) {
    final d = Deck.of(context);
    return Container(
      width: 22,
      height: 22,
      decoration: BoxDecoration(color: d.accent, shape: BoxShape.circle),
      child: Center(child: MarkIcon(Mark.check, color: d.onAccent, size: 14)),
    );
  }
}

class _Chevron extends StatelessWidget {
  const _Chevron();

  @override
  Widget build(BuildContext context) => SizedBox(
    width: 22,
    child: Align(
      alignment: Alignment.centerRight,
      child: Icon(
        Iconsax.arrow_right_3_outline,
        size: 16,
        color: Deck.of(context).muted.withValues(alpha: .6),
      ),
    ),
  );
}

/// The first row of the list: the way to add someone who is not on it.
class _AddRow extends StatelessWidget {
  const _AddRow({required this.onTap});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final d = Deck.of(context);
    final s = S.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: _edge),
      child: _Row(
        rule: false,
        onTap: onTap,
        leading: Container(
          width: _tile,
          height: _tile,
          decoration: BoxDecoration(
            color: d.accentSoft,
            shape: BoxShape.circle,
          ),
          child: Icon(Iconsax.add_outline, size: 22, color: d.onAccentSoft),
        ),
        trailing: const _Chevron(),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              s.finNewBorrower,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: DeckText.strong(d).copyWith(
                fontSize: 16,
                height: 1.3,
                letterSpacing: -.2,
                color: d.accent,
              ),
            ),
            Text(
              s.finNewBorrowerSub,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: DeckText.small(d).copyWith(height: 1.4),
            ),
          ],
        ),
      ),
    );
  }
}

/// Someone with several accounts: their row, which opens where it is
/// onto each of their accounts and the way to open another. Laid open
/// it is lifted on a card.
class _Unfolding extends StatelessWidget {
  const _Unfolding({
    super.key,
    required this.holder,
    required this.line,
    required this.query,
    required this.figures,
    required this.open,
    required this.rule,
    required this.chosen,
    required this.loans,
    required this.onToggle,
    required this.onChoose,
    required this.onAccount,
  });

  final Holder holder;
  final String line;
  final String query;
  final String figures;
  final bool open;
  final bool rule;
  final String? chosen;
  final Map<String, int> loans;
  final VoidCallback onToggle;
  final ValueChanged<HolderAccount> onChoose;

  /// Opens one more account for them; null when this person may not.
  final VoidCallback? onAccount;

  static const _radius = 16.0;

  @override
  Widget build(BuildContext context) {
    final d = Deck.of(context);
    final s = S.of(context);
    final h = holder;
    final within = h.accounts.any((a) => a.id == chosen);
    final under = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final a in h.accounts)
          Semantics(
            selected: a.id == chosen ? true : null,
            child: _Row(
              dense: true,
              onTap: () => onChoose(a),
              leading: const SizedBox.shrink(),
              trailing: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if ((loans[a.id] ?? 0) > 0) ...[
                    DeckPill(s.finLoansCount(loans[a.id]!), onColor: d.muted),
                    const SizedBox(width: 6),
                  ],
                  a.id == chosen ? const _Tick() : const _Chevron(),
                ],
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Marked(
                    a.name.isEmpty ? h.name : a.name,
                    query: a.hit ? query : '',
                    style: DeckText.strong(d).copyWith(height: 1.3),
                  ),
                  if (a.number.isNotEmpty)
                    Marked(
                      LoanForms.grouped(a.number),
                      query: a.hit ? query : '',
                      style: DeckText.small(d).copyWith(
                        height: 1.4,
                        fontFeatures: const [FontFeature.tabularFigures()],
                      ),
                    ),
                ],
              ),
            ),
          ),
        if (onAccount != null)
          _Row(
            dense: true,
            onTap: onAccount,
            leading: Container(
              width: 28,
              height: 28,
              decoration: BoxDecoration(
                color: d.accentSoft,
                shape: BoxShape.circle,
              ),
              child: Icon(Iconsax.add_outline, size: 16, color: d.onAccentSoft),
            ),
            child: Text(
              s.finNewAccountFor(h.name),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: DeckText.strong(d).copyWith(color: d.accent),
            ),
          ),
      ],
    );
    return TweenAnimationBuilder<double>(
      tween: Tween(end: open ? 1 : 0),
      duration: const Duration(milliseconds: 260),
      curve: Curves.easeOutCubic,
      builder: (context, t, _) {
        return Padding(
          padding: EdgeInsets.symmetric(vertical: 8 * t),
          child: DecoratedBox(
            decoration: BoxDecoration(
              color: d.card.withValues(alpha: t),
              borderRadius: BorderRadius.circular(_radius),
              border: Border.all(color: d.faint.withValues(alpha: t)),
              boxShadow: [
                for (final shade in d.lift)
                  BoxShadow(
                    color: shade.color.withValues(alpha: shade.color.a * t),
                    blurRadius: shade.blurRadius,
                    offset: shade.offset,
                  ),
              ],
            ),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(_radius),
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: _edge),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Semantics(
                      expanded: open,
                      child: _Row(
                        rule: rule && t == 0,
                        onTap: onToggle,
                        leading: _Face(h),
                        trailing: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            if (within && t < 1) ...[
                              Opacity(opacity: 1 - t, child: const _Tick()),
                              const SizedBox(width: 8),
                            ],
                            DeckPill(
                              s.finAccountsCount(h.accounts.length),
                              onColor: d.muted,
                            ),
                            SizedBox(
                              width: 22,
                              child: Align(
                                alignment: Alignment.centerRight,
                                child: Transform.rotate(
                                  angle: 3.141592653589793 * t,
                                  child: Icon(
                                    Iconsax.arrow_down_1_outline,
                                    size: 16,
                                    color: d.muted.withValues(alpha: .6),
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ),
                        child: _Who(
                          name: h.name,
                          line: line,
                          query: query,
                          figures: figures,
                        ),
                      ),
                    ),
                    if (t > 0)
                      ClipRect(
                        child: Align(
                          alignment: Alignment.topCenter,
                          heightFactor: t,
                          child: Opacity(opacity: t, child: under),
                        ),
                      ),
                  ],
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}

/// Nobody was found: said in the middle of the page, with the way to
/// add them.
class _Nobody extends StatelessWidget {
  const _Nobody({required this.searching, required this.onNew});

  final bool searching;
  final VoidCallback? onNew;

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    return LayoutBuilder(
      builder: (context, box) => SingleChildScrollView(
        keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
        child: ConstrainedBox(
          constraints: BoxConstraints(minHeight: box.maxHeight),
          child: Align(
            alignment: const Alignment(0, -.4),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                DeckEmpty(
                  icon: Iconsax.search_normal_1_outline,
                  title: s.finNobodyFound,
                  sub: !searching
                      ? null
                      : onNew == null
                      ? s.finNobodyFoundSub
                      : s.finNobodyFoundAdd,
                  top: 24,
                ),
                if (onNew != null)
                  SizedBox(
                    width: 200,
                    child: DeckButton(
                      label: s.finNewBorrower,
                      kind: DeckButtonKind.quiet,
                      height: 48,
                      radius: 16,
                      onPressed: onNew,
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
