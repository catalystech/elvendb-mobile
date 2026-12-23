// Money: today's collections on the slab, the loans that are late or
// waiting, then what each vault holds. A part the person's role may
// not see is not there.
import 'package:elvendb/apps/finaxt/data.dart';
import 'package:elvendb/apps/finaxt/loans_page.dart';
import 'package:elvendb/apps/finaxt/money_parts.dart';
import 'package:elvendb/apps/finaxt/money_repo.dart';
import 'package:elvendb/apps/finaxt/vault_page.dart';
import 'package:elvendb/l10n/l10n.dart';
import 'package:elvendb/ui/iconsax.dart';
import 'package:elvendb/ui/parts.dart';
import 'package:elvendb/ui/theme.dart';
import 'package:fluent_ui/fluent_ui.dart';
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

    return SafeArea(
      bottom: false,
      child: DeckRefresh(
        color: d.accent,
        onRefresh: load,
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.fromLTRB(20, 20, 20, 28),
          children: [
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 4),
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
                      padding: const EdgeInsets.only(top: 24),
                      child: MoneyRetry(onRetry: load),
                    )
                  : const Padding(
                      padding: EdgeInsets.only(top: 140),
                      child: DeckLoading(),
                    )
            else ...[
              if (m.bookFailed) MoneyRetry(onRetry: load),
              if (book != null)
                AnimatedOpacity(
                  opacity: waiting ? .45 : 1,
                  duration: const Duration(milliseconds: 160),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      MoneyHero(book: book, onTap: () => _loans(LoanList.due)),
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
                                count: book.of(LoanList.approved).length,
                                label: s.finToDisburse,
                                onTap: () => _loans(LoanList.approved),
                              ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: _Waiting(
                                icon: Iconsax.timer_outline,
                                count: book.of(LoanList.pending).length,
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
              if (can.vaults) ...[
                DeckSection(
                  s.finVaults,
                  trailing: vaults == null || vaults.isEmpty
                      ? null
                      : '${vaults.length}',
                ),
                if (m.vaultsFailed)
                  MoneyRetry(onRetry: load)
                else if (vaults == null || vaults.isEmpty)
                  Text(
                    s.finNoVaults,
                    style: DeckText.body(d).copyWith(color: d.muted),
                  )
                else
                  for (final v in vaults)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 12),
                      child: _VaultCard(
                        vault: v,
                        onTap: () => _open(VaultPage(vault: v)),
                      ),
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
    final total = _steps.fold<int>(0, (n, l) => n + book.of(l).length);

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
                '$total',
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
                          if (book.of(l).isNotEmpty)
                            Expanded(
                              flex: book.of(l).length,
                              child: Container(
                                margin: EdgeInsets.only(
                                  right:
                                      l ==
                                          _steps.lastWhere(
                                            (x) => book.of(x).isNotEmpty,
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
                                  '${l == LoanList.delinquent ? book.delinquentAccounts : book.of(l).length}',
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
  final int count;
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
              Figure('$count', size: 34),
              const SizedBox(height: 6),
              Text(label, style: DeckText.small(d)),
            ],
          ),
        ),
      ),
    );
  }
}

/// A vault: what it holds, and how much of its money is out on loan.
class _VaultCard extends StatelessWidget {
  const _VaultCard({required this.vault, required this.onTap});

  final Vault vault;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final d = Deck.of(context);
    final s = S.of(context);
    final hue = fxHue(context);
    final held = vault.balance ?? 0, out = vault.outstanding ?? 0;
    final active = vault.activeLoans;
    return Semantics(
      button: true,
      child: Tap(
        onTap: onTap,
        child: Tray(
          padding: const EdgeInsets.fromLTRB(18, 16, 16, 16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  HueDisc(icon: Iconsax.strongbox_outline, hue: hue),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      vault.name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: DeckText.strong(d).copyWith(fontSize: 16),
                    ),
                  ),
                  if (vault.code.isNotEmpty) ...[
                    const SizedBox(width: 10),
                    DeckPill(vault.code),
                  ],
                  const SizedBox(width: 6),
                  Icon(Iconsax.arrow_right_3_outline, size: 18, color: d.muted),
                ],
              ),
              const SizedBox(height: 16),
              Figure(fxMoney(vault.balance), size: 28),
              if (vault.outstanding != null) ...[
                const SizedBox(height: 14),
                // How much of the vault's money is out on loan.
                ClipRRect(
                  borderRadius: BorderRadius.circular(3),
                  child: DeckBar(
                    value: held + out <= 0 ? 0 : out / (held + out),
                    minHeight: 6,
                    backgroundColor: d.sunk,
                    color: hue,
                  ),
                ),
              ],
              const SizedBox(height: 10),
              Row(
                children: [
                  if (vault.outstanding != null)
                    Expanded(
                      child: Text.rich(
                        TextSpan(
                          children: [
                            TextSpan(text: '${s.finOutstanding}  '),
                            TextSpan(
                              text: fxMoney(vault.outstanding),
                              style: TextStyle(
                                color: d.ink,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ],
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: DeckText.small(d).copyWith(
                          fontFeatures: const [FontFeature.tabularFigures()],
                        ),
                      ),
                    )
                  else
                    const Spacer(),
                  if (active != null) ...[
                    const SizedBox(width: 10),
                    Text(s.finActiveLoans(active), style: DeckText.small(d)),
                  ],
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
