// Everything waiting on this person, a page at a time: the page Home's
// "See all" opens. Each kind is read from the server by the question
// Home asks, with the server's own count, so the chips and the pager
// say how many there really are.
import 'package:elvendb/apps/finaxt/loan_page.dart';
import 'package:elvendb/apps/finaxt/money_repo.dart';
import 'package:elvendb/home/feed.dart';
import 'package:elvendb/home/need_rows.dart';
import 'package:elvendb/home/needs.dart';
import 'package:elvendb/l10n/l10n.dart';
import 'package:elvendb/ui/iconsax.dart';
import 'package:elvendb/ui/paged.dart';
import 'package:elvendb/ui/paged_parts.dart';
import 'package:elvendb/ui/parts.dart';
import 'package:elvendb/ui/theme.dart';
import 'package:fluent_ui/fluent_ui.dart';

class NeedsPage extends StatefulWidget {
  const NeedsPage({super.key, this.kind, this.counts = const {}});

  /// The kind to open on; null for all of them.
  final NeedKind? kind;

  /// What the page before had counted, shown on the chips until this
  /// page has counted again.
  final Map<NeedKind, int> counts;

  @override
  State<NeedsPage> createState() => _NeedsPageState();
}

class _NeedsPageState extends State<NeedsPage> with Answering<NeedsPage> {
  late NeedKind? _kind = widget.kind;
  late var _counts = {...widget.counts};

  static const _key = 'kind';

  static NeedKind? _of(PageAsk ask) {
    final name = ask.filters[_key];
    for (final k in NeedKind.values) {
      if (k.name == name) return k;
    }
    return null;
  }

  late final _paged = PagedController<Need>(
    initial: PageAsk(filters: {_key: ?widget.kind?.name}),
    load: (ask, {required total}) async {
      final (page, counts) = await NeedsRepo.page(
        ask,
        _of(ask),
        total: total,
        counts: _counts,
      );
      if (mounted) setState(() => _counts = counts);
      return page;
    },
  );

  @override
  void initState() {
    super.initState();
    _paged.start();
    // A page of one kind counts only its own; the chips want them all.
    if (widget.kind != null) _count();
  }

  @override
  void dispose() {
    _paged.dispose();
    super.dispose();
  }

  Future<void> _count() async {
    final counts = await NeedsRepo.counts();
    if (mounted) setState(() => _counts = {..._counts, ...counts});
  }

  Future<void> _refresh() async {
    await _paged.refresh();
    if (_of(_paged.ask) != null) await _count();
  }

  void _pick(NeedKind? kind) {
    setState(() => _kind = kind);
    _paged.setFilter(_key, kind?.name);
  }

  @override
  void answered(LeaveAsk ask) {
    setState(() => _counts = Needs.less(_counts, ask.kind));
    _paged.patch((n) => n.id == ask.id, null);
    HomeFeed.moved.value++;
    // The rows after it move up, and the next page's first comes in.
    if (PagedFloat.paging(_paged) || (_paged.rows?.isEmpty ?? false)) {
      _paged.refresh();
    }
  }

  /// A loan is read before it is approved: it opens, and on the way
  /// back the list is read again in case it was.
  Future<void> _open(Loan loan) async {
    await Navigator.of(context).push(
      deckRoute(
        builder: (_) => LoanPage(loanId: loan.id, loan: loan),
      ),
    );
    if (mounted) _refresh();
  }

  String _name(S s, NeedKind kind) => switch (kind) {
    NeedKind.leave => s.leave,
    NeedKind.remote => s.remoteWork,
    NeedKind.loan => s.finLoans,
  };

  @override
  Widget build(BuildContext context) {
    final d = Deck.of(context);
    final s = S.of(context);
    // A chip for each kind that has something waiting, and for the one
    // being looked at even after its last was answered.
    final kinds = [
      for (final k in NeedKind.values)
        if ((_counts[k] ?? 0) > 0 || k == _kind) k,
    ];
    final rows = _paged.rows;

    return DeckPage(
      body: SafeArea(
        bottom: false,
        child: Column(
          children: [
            const DeckHead(),
            Expanded(
              child: PagedDock<Need>(
                controller: _paged,
                onRefresh: _refresh,
                header: Padding(
                  padding: const EdgeInsets.fromLTRB(24, 18, 24, 16),
                  child: Semantics(
                    header: true,
                    child: Text(s.needsYou, style: DeckText.headline(d)),
                  ),
                ),
                section: PagedSection<Need>(
                  controller: _paged,
                  // One kind needs no choosing between.
                  filters: kinds.length < 2
                      ? null
                      : DeckChips<NeedKind?>(
                          title: s.needsYou,
                          value: _kind,
                          onChanged: _pick,
                          choices: [
                            ChipChoice(
                              null,
                              s.pgAll,
                              count: countText(Needs.total(_counts)),
                            ),
                            for (final k in kinds)
                              ChipChoice(
                                k,
                                _name(s, k),
                                count: countText(_counts[k] ?? 0),
                              ),
                          ],
                        ),
                  empty: DeckEmpty(
                    icon: Iconsax.tick_circle_outline,
                    title: s.needsNone,
                    sub: s.needsNoneSub,
                    top: 56,
                  ),
                  itemBuilder: (context, need) => Column(
                    key: ValueKey('${need.kind.name} ${need.id}'),
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      // A hairline between rows, under the text and not
                      // under the face, as on the other flat lists.
                      if (rows != null && rows.first != need)
                        Container(
                          height: 1,
                          margin: const EdgeInsets.only(left: 56),
                          color: d.ink.withValues(alpha: d.isDark ? .12 : .08),
                        ),
                      if (need.ask case final ask?)
                        AskRow(
                          ask: ask,
                          deciding: busyId == ask.id ? deciding : null,
                          locked: deciding != null,
                          onDecide: (ok) => decide(ask, ok),
                        ),
                      if (need.loan case final loan?)
                        LoanAskRow(loan: loan, onTap: () => _open(loan)),
                    ],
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
