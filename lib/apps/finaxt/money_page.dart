// Money: today's collections on the slab, the loans that are late or
// waiting, then what each vault holds, as cards to leaf through like
// those in a wallet. A part the person's role may not see is not there.
import 'package:elvendb/apps/finaxt/data.dart';
import 'package:elvendb/apps/finaxt/loans_page.dart';
import 'package:elvendb/apps/finaxt/money_parts.dart';
import 'package:elvendb/apps/finaxt/money_repo.dart';
import 'package:elvendb/apps/finaxt/vault_page.dart';
import 'package:elvendb/l10n/l10n.dart';
import 'package:elvendb/ui/iconsax.dart';
import 'package:elvendb/ui/paged.dart';
import 'package:elvendb/ui/parts.dart';
import 'package:elvendb/ui/theme.dart';
import 'package:fluent_ui/fluent_ui.dart';
import 'package:flutter/gestures.dart' show PointerDeviceKind;
import 'package:flutter/services.dart';

class MoneyPage extends StatefulWidget {
  const MoneyPage({super.key});

  @override
  State<MoneyPage> createState() => MoneyPageState();
}

class MoneyPageState extends State<MoneyPage> {
  Money? money;
  bool failed = false;

  /// Whose loans: null until the first read has chosen.
  bool? _everyone;
  int _asked = 0;

  @override
  void initState() {
    super.initState();
    load();
    // A payment or an approval made from a page above this one.
    MoneyRepo.changes.addListener(load);
  }

  @override
  void dispose() {
    MoneyRepo.changes.removeListener(load);
    super.dispose();
  }

  Future<void> load() async {
    final ask = ++_asked;
    try {
      final got = await MoneyRepo.load(everyone: _everyone);
      // An answer to an older question (the other scope) is dropped.
      if (!mounted || ask != _asked) return;
      setState(() {
        // A part that could not be read again keeps what is on screen.
        money = got.over(money);
        _everyone = got.everyone;
        failed = false;
      });
    } catch (_) {
      if (mounted && ask == _asked) setState(() => failed = money == null);
    }
  }

  void _scope(bool everyone) {
    if (everyone == _everyone) return;
    setState(() => _everyone = everyone);
    load();
  }

  Future<void> _open(Widget page) async {
    await Navigator.of(context).push(deckRoute(builder: (_) => page));
    load();
  }

  void _loans(LoanList list) {
    final m = money;
    final everyone = _everyone ?? false;
    _open(
      LoansPage(
        list: list,
        everyone: everyone,
        // While the other scope is still being read, the loans on
        // screen are not the ones asked for.
        book: m != null && m.everyone == everyone ? m.book : null,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final d = Deck.of(context);
    final s = S.of(context);
    final can = MoneyRepo.access;
    final m = money;
    final book = m?.book;
    final vaults = m?.vaults;
    // The scope asked for, while its answer is still on the way.
    final waiting = m != null && m.everyone != _everyone;
    Widget inset(Widget child) => Padding(
      padding: const EdgeInsets.symmetric(horizontal: 20),
      child: child,
    );

    return SafeArea(
      bottom: false,
      child: DeckRefresh(
        color: d.accent,
        onRefresh: load,
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          // The vaults' cards run to the screen's edges; the rest keeps
          // the page's margin.
          padding: const EdgeInsets.fromLTRB(0, 20, 0, 28),
          children: [
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 24),
              child: Row(
                children: [
                  Expanded(
                    child: Semantics(
                      header: true,
                      child: Text(s.money, style: DeckText.headline(d)),
                    ),
                  ),
                  if (can.loans && can.everyone && m != null)
                    _Scope(everyone: _everyone ?? false, onChanged: _scope),
                ],
              ),
            ),
            const SizedBox(height: 18),
            if (m == null)
              failed
                  ? Padding(
                      padding: const EdgeInsets.fromLTRB(20, 24, 20, 0),
                      child: MoneyRetry(onRetry: load),
                    )
                  : const Padding(
                      padding: EdgeInsets.only(top: 140),
                      child: DeckLoading(),
                    )
            else ...[
              if (m.bookFailed) inset(MoneyRetry(onRetry: load)),
              if (book != null)
                inset(
                  AnimatedOpacity(
                    opacity: waiting ? .45 : 1,
                    duration: const Duration(milliseconds: 160),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        MoneyHero(
                          book: book,
                          onTap: () => _loans(LoanList.due),
                        ),
                        const SizedBox(height: 12),
                        _Late(book: book, onOpen: _loans),
                        const SizedBox(height: 12),
                        IntrinsicHeight(
                          child: Row(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              Expanded(
                                child: _Waiting(
                                  icon: Iconsax.card_send_outline,
                                  count: book.said([LoanList.approved]),
                                  label: s.finToDisburse,
                                  onTap: () => _loans(LoanList.approved),
                                ),
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: _Waiting(
                                  icon: Iconsax.timer_outline,
                                  count: book.said([LoanList.pending]),
                                  label: s.finPendingApproval,
                                  onTap: () => _loans(LoanList.pending),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              if (can.vaults) ...[
                inset(
                  DeckSection(
                    s.finVaults,
                    trailing: vaults == null || vaults.isEmpty
                        ? null
                        : '${vaults.length}',
                  ),
                ),
                if (m.vaultsFailed)
                  inset(MoneyRetry(onRetry: load))
                else if (vaults == null || vaults.isEmpty)
                  inset(
                    Text(
                      s.finNoVaults,
                      style: DeckText.body(d).copyWith(color: d.muted),
                    ),
                  )
                else
                  _Wallet(
                    vaults: vaults,
                    onOpen: (vault, tone) =>
                        _open(VaultPage(vault: vault, tone: tone)),
                  ),
              ],
            ],
          ],
        ),
      ),
    );
  }
}

/// Mine or everyone's: a small switch that sits beside the page's name.
/// The shape of [DeckSegments], sized to its words.
class _Scope extends StatelessWidget {
  const _Scope({required this.everyone, required this.onChanged});

  final bool everyone;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    final d = Deck.of(context);
    final s = S.of(context);
    Widget side(bool value, String label) => Semantics(
      button: true,
      selected: value == everyone,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: () {
          HapticFeedback.selectionClick();
          onChanged(value);
        },
        // The track's edge is part of what can be tapped, so each side
        // is a full 44 high under the thumb.
        child: Padding(
          padding: EdgeInsets.fromLTRB(value ? 0 : 4, 4, value ? 4 : 0, 4),
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 160),
            height: 36,
            padding: const EdgeInsets.symmetric(horizontal: 14),
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: value == everyone ? d.card : d.card.withValues(alpha: 0),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Text(
              label,
              style: TextStyle(
                fontSize: 13,
                fontWeight: value == everyone
                    ? FontWeight.w700
                    : FontWeight.w500,
                color: value == everyone ? d.ink : d.muted,
              ),
            ),
          ),
        ),
      ),
    );
    return Container(
      decoration: BoxDecoration(
        color: d.sunk,
        borderRadius: BorderRadius.circular(16),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [side(false, s.finMine), side(true, s.finEveryone)],
      ),
    );
  }
}

/// The late loans by how late they are: one bar cut to their shares,
/// and a count to tap under each cut.
class _Late extends StatelessWidget {
  const _Late({required this.book, required this.onOpen});

  final LoanBook book;
  final ValueChanged<LoanList> onOpen;

  static const _steps = [
    LoanList.overdue,
    LoanList.highRisk,
    LoanList.defaulted,
    LoanList.delinquent,
  ];

  @override
  Widget build(BuildContext context) {
    final d = Deck.of(context);
    final s = S.of(context);
    final total = _steps.fold<int>(0, (n, l) => n + book.count(l));

    String span(LoanList l) => switch (l) {
      LoanList.overdue => s.finDaysRange(1, FxCalc.highRiskFrom - 1),
      LoanList.highRisk => s.finDaysRange(
        FxCalc.highRiskFrom,
        FxCalc.defaultedOver,
      ),
      LoanList.defaulted => s.finDaysRange(
        FxCalc.defaultedOver + 1,
        FxCalc.delinquentOver,
      ),
      _ => s.finDaysOver(FxCalc.delinquentOver + 1),
    };

    return Tray(
      padding: const EdgeInsets.fromLTRB(18, 18, 18, 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  s.finLateLoans,
                  style: DeckText.strong(d).copyWith(fontSize: 16),
                ),
              ),
              Text(
                book.said(_steps),
                style: DeckText.strong(d).copyWith(
                  fontSize: 16,
                  fontFeatures: const [FontFeature.tabularFigures()],
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          ClipRRect(
            borderRadius: BorderRadius.circular(4),
            child: SizedBox(
              height: 8,
              child: total == 0
                  ? ColoredBox(color: d.sunk)
                  : Row(
                      children: [
                        for (final l in _steps)
                          if (book.count(l) > 0)
                            Expanded(
                              flex: book.count(l),
                              child: Container(
                                margin: EdgeInsets.only(
                                  right:
                                      l ==
                                          _steps.lastWhere(
                                            (x) => book.count(x) > 0,
                                          )
                                      ? 0
                                      : 3,
                                ),
                                color: lateHue(d, l),
                              ),
                            ),
                      ],
                    ),
            ),
          ),
          const SizedBox(height: 16),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              for (final l in _steps)
                Expanded(
                  child: Semantics(
                    button: true,
                    child: Tap(
                      onTap: () => onOpen(l),
                      child: Padding(
                        padding: const EdgeInsets.only(right: 8),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Container(
                                  width: 8,
                                  height: 8,
                                  decoration: BoxDecoration(
                                    color: lateHue(d, l),
                                    shape: BoxShape.circle,
                                  ),
                                ),
                                const SizedBox(width: 7),
                                Text(
                                  // Delinquency is counted by account.
                                  l == LoanList.delinquent
                                      ? countText(book.delinquentAccounts)
                                      : book.said([l]),
                                  style: TextStyle(
                                    fontSize: 22,
                                    height: 1.1,
                                    fontWeight: FontWeight.w600,
                                    letterSpacing: -.6,
                                    color: d.ink,
                                    fontFeatures: const [
                                      FontFeature.tabularFigures(),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 6),
                            Text(
                              listName(s, l),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: DeckText.strong(
                                d,
                              ).copyWith(fontSize: 12.5),
                            ),
                            const SizedBox(height: 1),
                            FittedBox(
                              fit: BoxFit.scaleDown,
                              alignment: AlignmentDirectional.centerStart,
                              child: Text(
                                span(l),
                                maxLines: 1,
                                style: DeckText.small(
                                  d,
                                ).copyWith(fontSize: 11.5),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }
}

/// A count of loans waiting on a step, to tap through to them.
class _Waiting extends StatelessWidget {
  const _Waiting({
    required this.icon,
    required this.count,
    required this.label,
    required this.onTap,
  });

  final IconData icon;
  final String count;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final d = Deck.of(context);
    return Semantics(
      button: true,
      child: Tap(
        onTap: onTap,
        child: Tray(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  HueDisc(icon: icon, hue: fxHue(context)),
                  const Spacer(),
                  Icon(Iconsax.arrow_right_3_outline, size: 18, color: d.muted),
                ],
              ),
              const SizedBox(height: 18),
              Figure(count, size: 34),
              const SizedBox(height: 6),
              Text(label, style: DeckText.small(d)),
            ],
          ),
        ),
      ),
    );
  }
}

/// The vaults as the cards of a wallet: one to a page, the next one
/// showing at the edge, a drag settling on a card, and dots under them
/// saying which of how many. One vault is simply its card.
class _Wallet extends StatefulWidget {
  const _Wallet({required this.vaults, required this.onOpen});

  final List<Vault> vaults;
  final void Function(Vault vault, int tone) onOpen;

  @override
  State<_Wallet> createState() => _WalletState();
}

class _WalletState extends State<_Wallet> {
  static const _side = 20.0, _gap = 10.0, _peek = 22.0, _tall = 200.0;

  /// More vaults than this are counted in figures rather than dots.
  static const _dots = 10;

  final _scroll = ScrollController();
  double _step = 1;
  int _at = 0;

  @override
  void initState() {
    super.initState();
    _scroll.addListener(_moved);
  }

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  void _moved() {
    final p = _scroll.position;
    // The last card rests against the right margin, short of a whole
    // step, so the end of the row is the last card whatever the sum.
    final at = p.pixels >= p.maxScrollExtent - 1
        ? widget.vaults.length - 1
        : (p.pixels / _step).round().clamp(0, widget.vaults.length - 1);
    if (at == _at) return;
    HapticFeedback.selectionClick();
    setState(() => _at = at);
  }

  @override
  Widget build(BuildContext context) {
    final d = Deck.of(context);
    final vaults = widget.vaults;
    final n = vaults.length;
    final tones = vaultTones(vaults);
    Widget card(int i) {
      final tone = tones[vaults[i].id] ?? 0;
      return _VaultCard(
        vault: vaults[i],
        tone: tone,
        onTap: () => widget.onOpen(vaults[i], tone),
      );
    }

    if (n == 1) {
      return Padding(
        padding: const EdgeInsets.fromLTRB(_side, 0, _side, 14),
        child: SizedBox(height: _tall, child: card(0)),
      );
    }
    final at = _at.clamp(0, n - 1);
    return LayoutBuilder(
      builder: (context, box) {
        final wide = box.maxWidth - _side * 2 - _gap - _peek;
        _step = wide + _gap;
        return Column(
          children: [
            SizedBox(
              // Room under the cards for the shadow they throw.
              height: _tall + 26,
              child: ScrollConfiguration(
                // A mouse may drag the cards too, as a finger does.
                behavior: ScrollConfiguration.of(context).copyWith(
                  dragDevices: PointerDeviceKind.values.toSet(),
                  scrollbars: false,
                ),
                child: ListView.separated(
                  controller: _scroll,
                  scrollDirection: Axis.horizontal,
                  clipBehavior: Clip.none,
                  physics: _Settle(_step),
                  padding: const EdgeInsets.fromLTRB(_side, 0, _side, 26),
                  itemCount: n,
                  separatorBuilder: (_, _) => const SizedBox(width: _gap),
                  itemBuilder: (context, i) =>
                      SizedBox(width: wide, child: card(i)),
                ),
              ),
            ),
            Semantics(
              label: '${at + 1} / $n',
              child: ExcludeSemantics(
                child: n > _dots
                    ? Text(
                        '${at + 1} / $n',
                        style: DeckText.label(d).copyWith(
                          fontFeatures: const [FontFeature.tabularFigures()],
                        ),
                      )
                    : Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          for (var i = 0; i < n; i++)
                            AnimatedContainer(
                              duration: const Duration(milliseconds: 180),
                              curve: Curves.easeOut,
                              margin: const EdgeInsets.symmetric(horizontal: 3),
                              width: i == at ? 18 : 6,
                              height: 6,
                              decoration: BoxDecoration(
                                color: i == at
                                    ? d.ink
                                    : d.muted.withValues(alpha: .28),
                                borderRadius: BorderRadius.circular(3),
                              ),
                            ),
                        ],
                      ),
              ),
            ),
            const SizedBox(height: 6),
          ],
        );
      },
    );
  }
}

/// Lets a drag go and comes to rest on a card: the nearest, or the next
/// one the way it was thrown.
class _Settle extends ScrollPhysics {
  const _Settle(this.step, {super.parent});

  final double step;

  @override
  _Settle applyTo(ScrollPhysics? ancestor) =>
      _Settle(step, parent: buildParent(ancestor));

  @override
  Simulation? createBallisticSimulation(
    ScrollMetrics position,
    double velocity,
  ) {
    // Past either end, the usual spring brings it back.
    if ((velocity <= 0 && position.pixels <= position.minScrollExtent) ||
        (velocity >= 0 && position.pixels >= position.maxScrollExtent)) {
      return super.createBallisticSimulation(position, velocity);
    }
    final tolerance = toleranceFor(position);
    var card = position.pixels / step;
    if (velocity < -tolerance.velocity) {
      card -= .5;
    } else if (velocity > tolerance.velocity) {
      card += .5;
    }
    final to = (card.roundToDouble() * step).clamp(
      position.minScrollExtent,
      position.maxScrollExtent,
    );
    if ((to - position.pixels).abs() < tolerance.distance) return null;
    return ScrollSpringSimulation(
      spring,
      position.pixels,
      to,
      velocity,
      tolerance: tolerance,
    );
  }

  @override
  bool get allowImplicitScrolling => false;
}

/// A vault as a card: its name and where it is kept, what it holds as
/// the figure to read first, and how much of its money is out on loan.
class _VaultCard extends StatelessWidget {
  const _VaultCard({
    required this.vault,
    required this.tone,
    required this.onTap,
  });

  final Vault vault;
  final int tone;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    const on = Color(0xFFFFFFFF);
    final quiet = on.withValues(alpha: .72);
    final held = vault.balance ?? 0, out = vault.outstanding ?? 0;
    final active = vault.activeLoans;
    final where = vaultWhere(vault);
    return Semantics(
      button: true,
      child: Tap(
        onTap: onTap,
        child: VaultFace(
          tone: tone,
          raised: true,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 18, 18, 18),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            vault.name,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontSize: 17,
                              height: 1.25,
                              fontWeight: FontWeight.w600,
                              letterSpacing: -.2,
                              color: on,
                            ),
                          ),
                          if (where.isNotEmpty) ...[
                            const SizedBox(height: 3),
                            Text(
                              where,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: 12.5,
                                height: 1.3,
                                color: quiet,
                                fontFeatures: const [
                                  FontFeature.tabularFigures(),
                                ],
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                    if (vault.code.isNotEmpty) ...[
                      const SizedBox(width: 12),
                      DeckPill(
                        vault.code,
                        color: on.withValues(alpha: .16),
                        onColor: on,
                      ),
                    ],
                  ],
                ),
                const Spacer(),
                Figure(fxMoney(vault.balance), size: 34, color: on),
                const SizedBox(height: 14),
                // How much of the vault's money is out on loan. Where
                // that is not shown its room is kept, so the balance
                // stands at the same height on every card.
                if (vault.outstanding != null)
                  ClipRRect(
                    borderRadius: BorderRadius.circular(2),
                    child: DeckBar(
                      value: held + out <= 0 ? 0 : out / (held + out),
                      minHeight: 4,
                      backgroundColor: on.withValues(alpha: .2),
                      color: on,
                    ),
                  )
                else
                  const SizedBox(height: 4),
                const SizedBox(height: 10),
                // The line is one piece: where the sums are too long
                // for it, all of it is shrunk together, not one half.
                LayoutBuilder(
                  builder: (context, box) => FittedBox(
                    fit: BoxFit.scaleDown,
                    alignment: AlignmentDirectional.centerStart,
                    child: ConstrainedBox(
                      constraints: BoxConstraints(minWidth: box.maxWidth),
                      child: DefaultTextStyle.merge(
                        maxLines: 1,
                        style: TextStyle(
                          fontSize: 13,
                          height: 1.35,
                          color: quiet,
                          fontFeatures: const [FontFeature.tabularFigures()],
                        ),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            if (vault.outstanding != null)
                              Text.rich(
                                TextSpan(
                                  children: [
                                    TextSpan(text: '${s.finOutstanding}  '),
                                    TextSpan(
                                      text: fxMoney(vault.outstanding),
                                      style: const TextStyle(
                                        color: on,
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                  ],
                                ),
                              )
                            else
                              const Text(''),
                            if (active != null)
                              Padding(
                                padding: const EdgeInsetsDirectional.only(
                                  start: 14,
                                ),
                                child: Text(s.finActiveLoans(active)),
                              ),
                          ],
                        ),
                      ),
                    ),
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
