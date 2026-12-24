// A vault: what it holds and what is out on loan from it and, for those
// who may see it, the last twelve months of money in and out, opening
// on this month.
import 'dart:math';

import 'package:elvendb/apps/finaxt/money_parts.dart';
import 'package:elvendb/apps/finaxt/money_repo.dart';
import 'package:elvendb/l10n/l10n.dart';
import 'package:elvendb/ui/parts.dart';
import 'package:elvendb/ui/shimmer.dart';
import 'package:elvendb/ui/theme.dart';
import 'package:fluent_ui/fluent_ui.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';

const _white = Color(0xFFFFFFFF);

class VaultPage extends StatefulWidget {
  const VaultPage({super.key, required this.vault, required this.tone});

  /// The vault as the list had it, shown until it has been read again.
  final Vault vault;

  /// The tone of the card it was opened from (see vaultTones).
  final int tone;

  @override
  State<VaultPage> createState() => _VaultPageState();
}

class _VaultPageState extends State<VaultPage> {
  VaultDetail? _detail;
  bool _failed = false;

  /// The month of the chart being read; null is the latest.
  int? _month;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final got = await MoneyRepo.vault(widget.vault.id);
      if (!mounted) return;
      setState(() {
        _detail = got;
        _failed = false;
      });
    } catch (_) {
      if (mounted) setState(() => _failed = true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final d = Deck.of(context);
    final s = S.of(context);
    final detail = _detail;
    final vault = detail?.vault ?? widget.vault;
    final flow = detail?.flow;
    final quiet = _white.withValues(alpha: .72);
    final where = [
      vault.bank,
      vault.accountNumber,
    ].where((x) => x.isNotEmpty).join(' · ');

    Widget cell(String label, String value) => Expanded(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label, style: TextStyle(fontSize: 12.5, color: quiet)),
          const SizedBox(height: 4),
          Figure(value, size: 19, color: _white),
        ],
      ),
    );

    return DeckPage(
      body: SafeArea(
        bottom: false,
        child: Column(
          children: [
            const DeckHead(),
            Expanded(
              child: DeckRefresh(
                color: d.accent,
                onRefresh: _load,
                child: ListView(
                  physics: const AlwaysScrollableScrollPhysics(),
                  padding: const EdgeInsets.fromLTRB(20, 18, 20, 40),
                  children: [
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 4),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            s.finVault,
                            style: DeckText.small(d).copyWith(fontSize: 14),
                          ),
                          const SizedBox(height: 4),
                          Semantics(
                            header: true,
                            child: Text(
                              vault.name,
                              style: DeckText.title(d).copyWith(fontSize: 26),
                            ),
                          ),
                          if (where.isNotEmpty) ...[
                            const SizedBox(height: 4),
                            Text(
                              where,
                              style: DeckText.small(d).copyWith(
                                fontSize: 14,
                                fontFeatures: const [
                                  FontFeature.tabularFigures(),
                                ],
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                    const SizedBox(height: 20),
                    VaultFace(
                      tone: widget.tone,
                      child: Padding(
                        padding: const EdgeInsets.fromLTRB(22, 20, 20, 20),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            Row(
                              children: [
                                Expanded(
                                  child: Text(
                                    s.finBalance,
                                    style: TextStyle(
                                      fontSize: 14,
                                      color: quiet,
                                    ),
                                  ),
                                ),
                                if (vault.code.isNotEmpty)
                                  DeckPill(
                                    vault.code,
                                    color: _white.withValues(alpha: .14),
                                    onColor: _white,
                                  ),
                              ],
                            ),
                            const SizedBox(height: 8),
                            Figure(
                              fxMoney(vault.balance),
                              size: 40,
                              color: _white,
                            ),
                            const SizedBox(height: 20),
                            Container(
                              height: 1,
                              color: _white.withValues(alpha: .1),
                            ),
                            const SizedBox(height: 14),
                            Row(
                              children: [
                                cell(
                                  s.finOutstanding,
                                  fxMoney(vault.outstanding),
                                ),
                                const SizedBox(width: 12),
                                cell(
                                  s.finActiveLoansLabel,
                                  vault.activeLoans == null
                                      ? '–'
                                      : NumberFormat.decimalPattern(
                                          Localizations.localeOf(
                                            context,
                                          ).toString(),
                                        ).format(vault.activeLoans),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                    ),
                    if (detail == null)
                      Padding(
                        padding: EdgeInsets.only(top: _failed ? 24 : 0),
                        child: _failed
                            ? MoneyRetry(onRetry: _load)
                            : const Shimmer(
                                child: Column(
                                  crossAxisAlignment:
                                      CrossAxisAlignment.stretch,
                                  children: [
                                    // The months of money in and out.
                                    BoneSection(),
                                    Bone(height: 180, radius: 22),
                                  ],
                                ),
                              ),
                      )
                    else if (detail.flowFailed)
                      Padding(
                        padding: const EdgeInsets.only(top: 12),
                        child: MoneyRetry(
                          onRetry: _load,
                          text: s.finFlowFailed,
                        ),
                      )
                    // Without the months (a role that may not see them)
                    // the page ends with what the vault holds.
                    else if (flow != null && flow.isNotEmpty) ...[
                      DeckSection(s.finCashFlow, trailing: s.finLast12),
                      _Flow(
                        flow: flow,
                        at: (_month ?? flow.length - 1).clamp(
                          0,
                          flow.length - 1,
                        ),
                        onPick: (i) {
                          HapticFeedback.selectionClick();
                          setState(() => _month = i);
                        },
                      ),
                    ],
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Twelve months of money in beside money out. Tapping a month reads
/// out its two sums above the bars.
class _Flow extends StatelessWidget {
  const _Flow({required this.flow, required this.at, required this.onPick});

  final List<FlowMonth> flow;
  final int at;
  final ValueChanged<int> onPick;

  static const _tall = 132.0;

  @override
  Widget build(BuildContext context) {
    final d = Deck.of(context);
    final s = S.of(context);
    final lang = Localizations.localeOf(context).languageCode;
    final top = flow.fold<int>(1, (n, m) => max(n, max(m.revenue, m.spend)));
    final month = flow[at];
    final inHue = d.accent, outHue = d.warm;

    Widget sum(Color hue, String label, int amount) => Expanded(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 8,
                height: 8,
                decoration: BoxDecoration(color: hue, shape: BoxShape.circle),
              ),
              const SizedBox(width: 7),
              Text(label, style: DeckText.small(d).copyWith(fontSize: 12.5)),
            ],
          ),
          const SizedBox(height: 4),
          Figure(fxMoney(amount), size: 18),
        ],
      ),
    );

    Widget bar(Color hue, int amount) => Container(
      width: 7,
      // A month with any money in it shows at least a sliver.
      height: amount <= 0 ? 0 : max(3, _tall * amount / top),
      decoration: BoxDecoration(
        color: hue,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(3)),
      ),
    );

    return Tray(
      padding: const EdgeInsets.fromLTRB(18, 18, 18, 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  DateFormat(
                    lang == 'zh' ? 'yyyy年M月' : 'MMMM yyyy',
                    lang,
                  ).format(month.month),
                  style: DeckText.strong(d).copyWith(fontSize: 16),
                ),
              ),
              // The card opens on the month still running.
              if (at == flow.length - 1)
                Text(s.finThisMonth, style: DeckText.small(d)),
            ],
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              sum(inHue, s.finRevenue, month.revenue),
              const SizedBox(width: 12),
              sum(outHue, s.finSpend, month.spend),
            ],
          ),
          const SizedBox(height: 18),
          Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              for (final (i, m) in flow.indexed)
                Expanded(
                  child: Semantics(
                    button: true,
                    selected: i == at,
                    label: DateFormat('MMMM yyyy', lang).format(m.month),
                    child: GestureDetector(
                      behavior: HitTestBehavior.opaque,
                      onTap: () => onPick(i),
                      child: Column(
                        children: [
                          AnimatedContainer(
                            duration: const Duration(milliseconds: 160),
                            height: _tall + 8,
                            padding: const EdgeInsets.only(top: 8),
                            decoration: BoxDecoration(
                              color: i == at
                                  ? d.sunk
                                  : d.sunk.withValues(alpha: 0),
                              borderRadius: const BorderRadius.vertical(
                                top: Radius.circular(8),
                              ),
                            ),
                            child: Row(
                              mainAxisAlignment: MainAxisAlignment.center,
                              crossAxisAlignment: CrossAxisAlignment.end,
                              children: [
                                bar(inHue, m.revenue),
                                const SizedBox(width: 2),
                                bar(outHue, m.spend),
                              ],
                            ),
                          ),
                          Container(height: 1, color: d.faint),
                          const SizedBox(height: 7),
                          Text(
                            lang == 'zh'
                                ? '${m.month.month}'
                                : DateFormat('MMMMM', lang).format(m.month),
                            style: TextStyle(
                              fontSize: 11,
                              fontWeight: i == at
                                  ? FontWeight.w700
                                  : FontWeight.w500,
                              color: i == at ? d.ink : d.muted,
                              fontFeatures: const [
                                FontFeature.tabularFigures(),
                              ],
                            ),
                          ),
                        ],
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
