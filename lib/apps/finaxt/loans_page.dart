// Loans, one list at a time: due today, the steps of lateness, and the
// two that wait on a decision. Opened on whichever list was tapped.
import 'package:elvendb/apps/finaxt/data.dart';
import 'package:elvendb/apps/finaxt/loan_page.dart';
import 'package:elvendb/apps/finaxt/money_parts.dart';
import 'package:elvendb/apps/finaxt/money_repo.dart';
import 'package:elvendb/l10n/l10n.dart';
import 'package:elvendb/ui/iconsax.dart';
import 'package:elvendb/ui/parts.dart';
import 'package:elvendb/ui/theme.dart';
import 'package:fluent_ui/fluent_ui.dart';
import 'package:flutter/services.dart';

class LoansPage extends StatefulWidget {
  const LoansPage({
    super.key,
    required this.list,
    required this.everyone,
    this.book,
  });

  /// The list to open on.
  final LoanList list;

  /// Every officer's loans, not only this person's.
  final bool everyone;

  /// What the page before had read, shown until this one has read again.
  final LoanBook? book;

  @override
  State<LoansPage> createState() => _LoansPageState();
}

class _LoansPageState extends State<LoansPage> {
  late LoanList _list = widget.list;
  late LoanBook? _book = widget.book;
  bool _failed = false;
  final _chips = {for (final l in LoanList.values) l: GlobalKey()};

  @override
  void initState() {
    super.initState();
    _load();
    WidgetsBinding.instance.addPostFrameCallback((_) => _reveal());
  }

  Future<void> _load() async {
    try {
      final got = await MoneyRepo.book(everyone: widget.everyone);
      if (!mounted) return;
      setState(() {
        if (got.book != null) _book = got.book;
        _failed = got.book == null && _book == null;
      });
    } catch (_) {
      if (mounted) setState(() => _failed = _book == null);
    }
  }

  /// Brings the chosen list's chip into view; the later ones start off
  /// the edge of the screen.
  void _reveal() {
    final at = _chips[_list]?.currentContext;
    if (at == null) return;
    Scrollable.ensureVisible(
      at,
      alignment: .5,
      duration: const Duration(milliseconds: 220),
      curve: Curves.easeOutCubic,
    );
  }

  Future<void> _open(Loan loan) async {
    await Navigator.of(context).push(
      deckRoute(
        builder: (_) => LoanPage(loanId: loan.id, loan: loan),
      ),
    );
    _load();
  }

  @override
  Widget build(BuildContext context) {
    final d = Deck.of(context);
    final s = S.of(context);
    final book = _book;
    final loans = book?.of(_list) ?? const <Loan>[];
    // Delinquency is a matter of accounts, so that list is only offered
    // when there is one to look at.
    final lists = [
      for (final l in LoanList.values)
        if (l != LoanList.delinquent ||
            _list == l ||
            (book?.of(l).isNotEmpty ?? false))
          l,
    ];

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
                // The rows are built as they come into view: a list of
                // everyone's late loans can run to hundreds.
                child: CustomScrollView(
                  physics: const AlwaysScrollableScrollPhysics(),
                  slivers: [
                    SliverToBoxAdapter(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Padding(
                            padding: const EdgeInsets.fromLTRB(24, 18, 24, 0),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Semantics(
                                  header: true,
                                  child: Text(
                                    s.finLoans,
                                    style: DeckText.headline(d),
                                  ),
                                ),
                                const SizedBox(height: 4),
                                Text(
                                  widget.everyone ? s.finEveryone : s.finMine,
                                  style: DeckText.small(
                                    d,
                                  ).copyWith(fontSize: 14),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(height: 13),
                          ScrollConfiguration(
                            behavior: ScrollConfiguration.of(
                              context,
                            ).copyWith(scrollbars: false),
                            child: SingleChildScrollView(
                              scrollDirection: Axis.horizontal,
                              padding: const EdgeInsets.symmetric(
                                horizontal: 20,
                              ),
                              child: Row(
                                children: [
                                  for (final l in lists) ...[
                                    if (l != lists.first)
                                      const SizedBox(width: 8),
                                    _Chip(
                                      key: _chips[l],
                                      label: listName(s, l, short: true),
                                      count: book?.of(l).length,
                                      on: l == _list,
                                      onTap: () {
                                        HapticFeedback.selectionClick();
                                        setState(() => _list = l);
                                        WidgetsBinding.instance
                                            .addPostFrameCallback(
                                              (_) => _reveal(),
                                            );
                                      },
                                    ),
                                  ],
                                ],
                              ),
                            ),
                          ),
                          const SizedBox(height: 13),
                        ],
                      ),
                    ),
                    if (book == null)
                      SliverToBoxAdapter(
                        child: _failed
                            ? Padding(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 20,
                                ),
                                child: MoneyRetry(onRetry: _load),
                              )
                            : const Padding(
                                padding: EdgeInsets.only(top: 96),
                                child: DeckLoading(),
                              ),
                      )
                    else if (loans.isEmpty)
                      SliverToBoxAdapter(
                        child: DeckEmpty(
                          icon: switch (_list) {
                            LoanList.due => Iconsax.calendar_1_outline,
                            LoanList.approved => Iconsax.card_send_outline,
                            LoanList.pending => Iconsax.timer_outline,
                            _ => Iconsax.tick_circle_outline,
                          },
                          title: switch (_list) {
                            LoanList.due => s.finNoneDue,
                            LoanList.overdue => s.finNoneOverdue,
                            LoanList.highRisk => s.finNoneHighRisk,
                            LoanList.defaulted => s.finNoneDefaulted,
                            LoanList.delinquent => s.finNoneDelinquent,
                            LoanList.approved => s.finNoneApproved,
                            LoanList.pending => s.finNonePending,
                          },
                          top: 64,
                        ),
                      )
                    else
                      SliverPadding(
                        padding: const EdgeInsets.symmetric(horizontal: 20),
                        sliver: SliverList.builder(
                          itemCount: loans.length,
                          itemBuilder: (context, n) => LoanRow(
                            key: ValueKey(loans[n].id),
                            loan: loans[n],
                            onTap: () => _open(loans[n]),
                          ),
                        ),
                      ),
                    const SliverToBoxAdapter(child: SizedBox(height: 40)),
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

/// One of the lists to choose from, with how many loans are on it.
class _Chip extends StatelessWidget {
  const _Chip({
    super.key,
    required this.label,
    required this.count,
    required this.on,
    required this.onTap,
  });

  final String label;
  final int? count;
  final bool on;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final d = Deck.of(context);
    return Semantics(
      button: true,
      selected: on,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        // Drawn 38 high, tapped 44 high.
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 3),
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 160),
            height: 38,
            padding: const EdgeInsets.symmetric(horizontal: 14),
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: on ? d.ink : d.sunk,
              borderRadius: BorderRadius.circular(19),
            ),
            child: Text.rich(
              TextSpan(
                children: [
                  TextSpan(text: label),
                  if (count != null)
                    TextSpan(
                      text: '  $count',
                      style: TextStyle(
                        color: (on ? d.ground : d.muted).withValues(alpha: .8),
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                ],
              ),
              style: TextStyle(
                fontSize: 13.5,
                fontWeight: FontWeight.w600,
                color: on ? d.ground : d.ink,
                fontFeatures: const [FontFeature.tabularFigures()],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
