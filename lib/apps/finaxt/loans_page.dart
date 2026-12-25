// Loans, one list at a time: due today, the steps of lateness, the two
// that wait on a decision, and all of them. Each list is read from the
// server a page at a time, and a search looks through them all.
import 'package:elvendb/apps/finaxt/data.dart';
import 'package:elvendb/apps/finaxt/loan_form.dart';
import 'package:elvendb/apps/finaxt/loan_form_page.dart';
import 'package:elvendb/apps/finaxt/loan_page.dart';
import 'package:elvendb/apps/finaxt/money_parts.dart';
import 'package:elvendb/apps/finaxt/money_repo.dart';
import 'package:elvendb/l10n/l10n.dart';
import 'package:elvendb/ui/iconsax.dart';
import 'package:elvendb/ui/paged.dart';
import 'package:elvendb/ui/paged_parts.dart';
import 'package:elvendb/ui/parts.dart';
import 'package:elvendb/ui/shimmer.dart';
import 'package:elvendb/ui/theme.dart';
import 'package:fluent_ui/fluent_ui.dart';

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

  /// What the page before had counted, shown on the chips until this
  /// page has counted again.
  final LoanBook? book;

  @override
  State<LoansPage> createState() => _LoansPageState();
}

class _LoansPageState extends State<LoansPage> {
  /// Null is every loan that is not over.
  late LoanList? _list = widget.list;

  /// How many loans each list holds; a list not counted yet has none.
  late final _counts = <LoanList?, int>{
    if (widget.book case final book?)
      for (final l in LoanList.values) l: book.count(l),
  };

  late final _paged = PagedController<Loan>(
    initial: PageAsk(filters: {_key: widget.list.name}),
    load: (ask, {required total}) => MoneyRepo.loans(
      ask,
      list: _of(ask),
      everyone: widget.everyone,
      total: total,
    ),
    // The table's count is never a list's total; a change in it says
    // the list is worth counting again.
    live: MoneyRepo.loansLive,
    // A search is counted as it was asked, over every list. A list is
    // counted only where that is cheap; otherwise the page just says
    // the loans have changed.
    count: (ask) async => ask.searching || MoneyRepo.countsCheap
        ? MoneyRepo.loanCount(
            _of(ask),
            everyone: widget.everyone,
            search: ask.search,
          )
        : null,
  );

  static const _key = 'list';
  static const _all = 'all';

  /// The list a question is about.
  static LoanList? _of(PageAsk ask) {
    final name = ask.filters[_key];
    for (final l in LoanList.values) {
      if (l.name == name) return l;
    }
    return null;
  }

  int _changes = MoneyRepo.changes.value;

  @override
  void initState() {
    super.initState();
    _paged.addListener(_read);
    _paged.start();
    _count();
  }

  @override
  void dispose() {
    _paged.dispose();
    super.dispose();
  }

  /// A page has come in: its total is its list's count.
  void _read() {
    final total = _paged.total;
    final ask = _paged.ask;
    if (!mounted || ask.searching || _paged.unpaged || total == null) return;
    final list = _of(ask);
    final was = _counts[list];
    if (was == total) return;
    setState(() => _counts[list] = total);
    // A list that moved has moved "All" with it, and perhaps a
    // neighbour: the chips are counted again.
    if (was != null) _count(again: true);
  }

  /// Counts every list for the chips. Where the status column has no
  /// index each count reads the whole table, so then only what the page
  /// before did not hand over is counted, and the list on screen keeps
  /// its count from its own pages.
  Future<void> _count({bool again = false}) {
    if (again) _counted++;
    // One counting at a time, so an older answer never lands on a newer
    // one: whoever asks while one is out waits for it, and one more
    // follows if any of them wanted every list again.
    if (_counting case final out?) {
      _recount |= again;
      return out;
    }
    late final Future<void> out;
    out = _countNow(again).whenComplete(() {
      if (identical(_counting, out)) _counting = null;
      if (_recount && mounted) {
        _recount = false;
        _count(again: true);
      }
    });
    return _counting = out;
  }

  Future<void>? _counting;
  bool _recount = false;

  /// How many times every list was asked to be counted again.
  int _counted = 0;

  Future<void> _countNow(bool again) async {
    final cheap = MoneyRepo.countsCheap;
    final lists = <LoanList?>[
      for (final l in [...LoanList.values, null])
        if ((cheap && (again || l == null || !_counts.containsKey(l))) ||
            (!cheap && l != null && !_counts.containsKey(l)))
          l,
    ];
    await Future.wait([
      for (final l in lists)
        MoneyRepo.loanCount(l, everyone: widget.everyone).then((n) {
          if (n != null && mounted) setState(() => _counts[l] = n);
        }),
    ]);
  }

  Future<void> _refresh() async {
    // The page first: where its total has moved, [_read] counts the
    // chips, and they are not counted twice.
    final before = _counted;
    await _paged.refresh();
    if (_counted == before) await _count(again: true);
  }

  void _pick(LoanList? list) {
    setState(() => _list = list);
    _paged.setFilter(_key, list?.name ?? _all);
  }

  Future<void> _open(Loan loan) async {
    await Navigator.of(context).push(
      deckRoute(
        builder: (_) => LoanPage(loanId: loan.id, loan: loan),
      ),
    );
    if (!mounted) return;
    // Back on the same page of the same list, read again where it
    // stands; the counts only when a payment or an approval moved them.
    final before = _counted;
    await _paged.refresh();
    if (!mounted) return;
    if (_changes != MoneyRepo.changes.value) {
      _changes = MoneyRepo.changes.value;
      if (_counted == before) _count(again: true);
    }
  }

  /// Opens the form on a new loan; back from it, or from the loan it
  /// made, the list and its counts are read again.
  Future<void> _add() async {
    await openNewLoan(context);
    if (!mounted || _changes == MoneyRepo.changes.value) return;
    _changes = MoneyRepo.changes.value;
    final before = _counted;
    await _paged.refresh();
    if (mounted && _counted == before) _count(again: true);
  }

  @override
  Widget build(BuildContext context) {
    final d = Deck.of(context);
    final s = S.of(context);
    final adds = LoanForms.canAdd;
    // Delinquency is a matter of accounts, so that list is only offered
    // when there is one to look at; and the drafts to whoever can write
    // a loan, or has one to look at.
    final lists = <LoanList?>[
      for (final l in LoanList.values)
        if (_list == l ||
            (_counts[l] ?? 0) > 0 ||
            (l != LoanList.delinquent && (l != LoanList.drafts || adds)))
          l,
      null,
    ];
    final list = _list;

    return DeckPage(
      body: SafeArea(
        bottom: false,
        child: Column(
          children: [
            DeckHead(
              actions: [
                if (adds)
                  RoundAction(
                    label: s.finNewLoan,
                    filled: true,
                    color: d.slab,
                    onPressed: _add,
                    child: const Icon(
                      Iconsax.add_outline,
                      size: 22,
                      color: Color(0xFFFFFFFF),
                    ),
                  ),
              ],
            ),
            Expanded(
              child: PagedDock<Loan>(
                controller: _paged,
                onRefresh: _refresh,
                header: Padding(
                  padding: const EdgeInsets.fromLTRB(24, 18, 24, 16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Semantics(
                        header: true,
                        child: Text(s.finLoans, style: DeckText.headline(d)),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        widget.everyone ? s.finEveryone : s.finMine,
                        style: DeckText.small(d).copyWith(fontSize: 14),
                      ),
                    ],
                  ),
                ),
                section: PagedSection<Loan>(
                  controller: _paged,
                  skeleton: const BoneCards(count: 5, tall: true),
                  searchHint: MoneyRepo.loanSearch.any
                      ? s.finSearchLoans
                      : null,
                  filters: DeckChips<LoanList?>(
                    title: s.finLoans,
                    value: list,
                    onChanged: _pick,
                    choices: [
                      for (final l in lists)
                        ChipChoice(
                          l,
                          l == null ? s.pgAll : listName(s, l, short: true),
                          count: switch (_counts[l]) {
                            final n? => cappedCount(n, Paged.cap),
                            null => null,
                          },
                        ),
                    ],
                  ),
                  empty: DeckEmpty(
                    icon: switch (list) {
                      LoanList.due => Iconsax.calendar_1_outline,
                      LoanList.approved => Iconsax.card_send_outline,
                      LoanList.pending => Iconsax.timer_outline,
                      LoanList.drafts => Iconsax.edit_2_outline,
                      null => Iconsax.document_text_outline,
                      _ => Iconsax.tick_circle_outline,
                    },
                    title: switch (list) {
                      LoanList.due => s.finNoneDue,
                      LoanList.overdue => s.finNoneOverdue,
                      LoanList.highRisk => s.finNoneHighRisk,
                      LoanList.defaulted => s.finNoneDefaulted,
                      LoanList.delinquent => s.finNoneDelinquent,
                      LoanList.approved => s.finNoneApproved,
                      LoanList.pending => s.finNonePending,
                      LoanList.drafts => s.finNoDrafts,
                      null => s.finNoLoans,
                    },
                    top: 56,
                  ),
                  itemBuilder: (context, loan) => LoanRow(
                    key: ValueKey(loan.id),
                    loan: loan,
                    onTap: () => _open(loan),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
