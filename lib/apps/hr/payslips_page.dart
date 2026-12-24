// My payslips: the latest on the slab with the months before it as
// bars, then every payslip by year. A person sees their own settled
// payslips only; where the role may not read payslips the page says who
// keeps them instead.
import 'package:elvendb/apps/finaxt/money_parts.dart' show Figure, MoneyRetry;
import 'package:elvendb/apps/hr/payslip_page.dart';
import 'package:elvendb/apps/hr/self.dart';
import 'package:elvendb/apps/hr/self_parts.dart';
import 'package:elvendb/apps/hr/self_repo.dart';
import 'package:elvendb/l10n/l10n.dart';
import 'package:elvendb/ui/iconsax.dart';
import 'package:elvendb/ui/parts.dart';
import 'package:elvendb/ui/shimmer.dart';
import 'package:elvendb/ui/theme.dart';
import 'package:fluent_ui/fluent_ui.dart';
import 'package:intl/intl.dart';

Future<void> openMyPayslips(BuildContext context) =>
    Navigator.of(context).push(deckRoute(builder: (_) => const PayslipsPage()));

class PayslipsPage extends StatefulWidget {
  const PayslipsPage({super.key});

  @override
  State<PayslipsPage> createState() => _PayslipsPageState();
}

class _PayslipsPageState extends State<PayslipsPage> {
  PayBook? _book;
  bool _failed = false;

  @override
  void initState() {
    super.initState();
    _load();
    PayPrivacy.hidden.addListener(_redraw);
  }

  @override
  void dispose() {
    PayPrivacy.hidden.removeListener(_redraw);
    super.dispose();
  }

  void _redraw() {
    if (mounted) setState(() {});
  }

  Future<void> _load() async {
    if (_failed) setState(() => _failed = false);
    try {
      final got = await SelfRepo.payslips();
      if (!mounted) return;
      setState(() {
        _book = got;
        _failed = false;
      });
      // The latest is on the slab with its figure: it has been seen.
      if (got.slips.firstOrNull case final latest?) SelfRepo.markSeen(latest);
    } catch (_) {
      if (mounted) setState(() => _failed = _book == null);
    }
  }

  void _open(Payslip slip) => Navigator.of(context).push(
    deckRoute(
      builder: (_) => PayslipPage(slip: slip, all: _book?.slips ?? [slip]),
    ),
  );

  @override
  Widget build(BuildContext context) {
    final d = Deck.of(context);
    final s = S.of(context);
    final book = _book;
    final slips = book?.slips ?? const <Payslip>[];

    // By the year each falls in, the latest year first.
    final years = <int, List<Payslip>>{};
    for (final p in slips) {
      years.putIfAbsent(p.when?.year ?? 0, () => []).add(p);
    }

    final head = Padding(
      padding: const EdgeInsets.only(bottom: 18),
      child: Semantics(
        header: true,
        child: Text(s.hrMyPayslips, style: DeckText.headline(d)),
      ),
    );

    final List<Widget> children;
    if (book == null) {
      children = [
        head,
        if (_failed)
          MoneyRetry(onRetry: _load)
        else
          const Shimmer(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                // The latest pay, then the year's slips on one card.
                BoneSlab(height: 247),
                BoneSection(width: 36),
                BoneCard(
                  radius: 22,
                  padding: EdgeInsets.symmetric(horizontal: 18, vertical: 2),
                  child: BoneRows(count: 5, leading: false, trailing: true),
                ),
              ],
            ),
          ),
      ];
    } else if (!book.access) {
      children = [
        head,
        DeckEmpty(
          icon: Iconsax.lock_1_outline,
          title: s.hrPayNoAccess,
          sub: s.hrPayNoAccessSub,
          top: 72,
        ),
      ];
    } else if (!book.linked) {
      children = [
        head,
        DeckEmpty(
          icon: Iconsax.profile_circle_outline,
          title: s.hrNotLinked,
          sub: s.notLinkedMsg,
          top: 72,
        ),
      ];
    } else if (slips.isEmpty) {
      children = [
        head,
        DeckEmpty(
          icon: Iconsax.receipt_item_outline,
          title: s.hrNoPayslips,
          sub: s.hrNoPayslipsSub,
          top: 72,
        ),
      ];
    } else {
      children = [
        head,
        Semantics(
          button: true,
          child: Tap(
            onTap: () => _open(slips.first),
            child: _Latest(slips: slips),
          ),
        ),
        for (final year in years.keys) ...[
          DeckSection(
            year == 0 ? s.other : '$year',
            trailing: '${years[year]!.length}',
          ),
          Tray(
            padding: const EdgeInsets.fromLTRB(18, 2, 12, 2),
            child: Column(
              children: [
                for (final (n, p) in years[year]!.indexed) ...[
                  if (n > 0) Container(height: 1, color: d.sunk),
                  PayslipRow(slip: p, onTap: () => _open(p)),
                ],
              ],
            ),
          ),
        ],
      ];
    }

    return DeckPage(
      body: SafeArea(
        bottom: false,
        child: Column(
          children: [
            DeckHead(actions: [if (slips.isNotEmpty) const PayEye()]),
            Expanded(
              child: DeckRefresh(
                color: d.accent,
                onRefresh: _load,
                child: ListView(
                  physics: const AlwaysScrollableScrollPhysics(),
                  padding: const EdgeInsets.fromLTRB(20, 14, 20, 40),
                  children: children,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// The latest payslip on the slab: what came home, what it is for, and
/// the last few months beside it as bars, the latest one lit.
class _Latest extends StatelessWidget {
  const _Latest({required this.slips});

  final List<Payslip> slips;

  @override
  Widget build(BuildContext context) {
    final d = Deck.of(context);
    final s = S.of(context);
    final lang = Localizations.localeOf(context).languageCode;
    final quiet = hrWhite.withValues(alpha: .66);
    final latest = slips.first;
    final when = payWhen(context, latest);
    // Oldest on the left, as a year is read.
    final months = slips.take(6).toList().reversed.toList();
    final nets = [for (final p in months) p.net ?? 0];
    final most = nets.reduce((a, b) => a > b ? a : b);
    final least = nets.reduce((a, b) => a < b ? a : b);
    // Pay moves little month to month, so the bars are drawn from the
    // lowest month up: the difference is what there is to see.
    double bar(int net) =>
        most == least ? 44 : 20 + 38 * (net - least) / (most - least);
    final hidden = PayPrivacy.hidden.value;

    return Container(
      padding: const EdgeInsets.fromLTRB(22, 20, 22, 18),
      decoration: BoxDecoration(
        color: d.slab,
        borderRadius: BorderRadius.circular(24),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  s.hrLatestNet,
                  style: TextStyle(fontSize: 14, color: quiet),
                ),
              ),
              if (latest.state != 'paid')
                DeckPill(
                  payStatus(s, latest),
                  color: hrWhite.withValues(alpha: .14),
                  onColor: hrWhite,
                ),
            ],
          ),
          const SizedBox(height: 10),
          Figure(netMoney(latest), size: 40, color: hrWhite),
          const SizedBox(height: 10),
          Text(
            [
              payPeriod(context, latest),
              when,
            ].where((x) => x.isNotEmpty).join(' · '),
            style: TextStyle(fontSize: 14, color: quiet),
          ),
          // With amounts covered the bars would say nothing, so the slab
          // closes up without them.
          if (months.length > 1 && most > 0 && !hidden) ...[
            const SizedBox(height: 22),
            SizedBox(
              // The tallest bar, the gap and the label's line.
              height: 58 + 8 + 14,
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  for (final (n, p) in months.indexed) ...[
                    if (n > 0) const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.end,
                        children: [
                          Container(
                            height: bar(p.net ?? 0),
                            decoration: BoxDecoration(
                              color: p == latest
                                  ? Deck.dark.accent
                                  : hrWhite.withValues(alpha: .16),
                              borderRadius: BorderRadius.circular(7),
                            ),
                          ),
                          const SizedBox(height: 8),
                          // One height for every label, so the lit
                          // month sits on the same line as the rest.
                          SizedBox(
                            height: 14,
                            child: Text(
                              p.when == null
                                  ? ''
                                  : DateFormat(
                                      lang == 'zh' ? 'M月' : 'MMM',
                                      lang,
                                    ).format(p.when!),
                              maxLines: 1,
                              softWrap: false,
                              style: TextStyle(
                                fontSize: 11.5,
                                height: 1.2,
                                color: p == latest ? hrWhite : quiet,
                                fontWeight: p == latest
                                    ? FontWeight.w600
                                    : FontWeight.w400,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }
}
