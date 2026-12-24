// One payslip: net pay on the slab with how much of gross it is, then
// what was earned, what was taken, and what the employer paid on top.
// Every figure is shown as the payroll stored it; nothing is worked
// out again here.
import 'package:elvendb/apis/core.dart';
import 'package:elvendb/apps/finaxt/money_parts.dart' show Figure, MoneyRetry;
import 'package:elvendb/apps/hr/self.dart';
import 'package:elvendb/apps/hr/self_parts.dart';
import 'package:elvendb/apps/hr/self_repo.dart';
import 'package:elvendb/l10n/l10n.dart';
import 'package:elvendb/ui/iconsax.dart';
import 'package:elvendb/ui/parts.dart';
import 'package:elvendb/ui/shimmer.dart';
import 'package:elvendb/ui/theme.dart';
import 'package:fluent_ui/fluent_ui.dart';

class PayslipPage extends StatefulWidget {
  const PayslipPage({
    super.key,
    required this.slip,
    this.all = const [],
    this.name,
  });

  final Payslip slip;

  /// The list it was opened from, latest first, to step through.
  final List<Payslip> all;

  /// Whose it is, when it is not the signed-in person's own.
  final String? name;

  @override
  State<PayslipPage> createState() => _PayslipPageState();
}

class _PayslipPageState extends State<PayslipPage> {
  late Payslip _slip = widget.slip;
  PaySheet? _sheet;
  bool _failed = false;

  /// Counts the reads, so the lines of a slip stepped away from are
  /// dropped.
  int _asked = 0;

  final _scroll = ScrollController();

  @override
  void initState() {
    super.initState();
    _load();
    PayPrivacy.hidden.addListener(_redraw);
  }

  @override
  void dispose() {
    PayPrivacy.hidden.removeListener(_redraw);
    _scroll.dispose();
    super.dispose();
  }

  void _redraw() {
    if (mounted) setState(() {});
  }

  Future<void> _load() async {
    final asked = ++_asked;
    if (_failed) setState(() => _failed = false);
    // A person who opens their own payslip has seen it. Only a newer
    // one than the last seen moves the mark.
    if (widget.name == null) SelfRepo.markSeen(_slip);
    try {
      final lines = await SelfRepo.lines(_slip);
      if (!mounted || asked != _asked) return;
      setState(() {
        _sheet = PaySheet.of(lines);
        _failed = false;
      });
    } catch (_) {
      if (mounted && asked == _asked) setState(() => _failed = true);
    }
  }

  void _step(Payslip to) {
    setState(() {
      _slip = to;
      _sheet = null;
      _failed = false;
    });
    // The step buttons are at the foot: the next payslip is read from
    // its title and net pay, not from where the last one ended.
    if (_scroll.hasClients) _scroll.jumpTo(0);
    _load();
  }

  @override
  Widget build(BuildContext context) {
    final d = Deck.of(context);
    final s = S.of(context);
    final slip = _slip;
    final sheet = _sheet;
    final at = widget.all.indexWhere((p) => p.id == slip.id);
    final newer = at > 0 ? widget.all[at - 1] : null;
    final older = at >= 0 && at + 1 < widget.all.length
        ? widget.all[at + 1]
        : null;
    final who = widget.name ?? Core.instance.current?.displayName ?? '';

    String minus(String text) => text.isEmpty ? '' : '− $text';

    return DeckPage(
      body: SafeArea(
        bottom: false,
        child: Column(
          children: [
            const DeckHead(actions: [PayEye()]),
            Expanded(
              child: ListView(
                controller: _scroll,
                padding: const EdgeInsets.fromLTRB(20, 14, 20, 40),
                children: [
                  Text(
                    [s.hrPayslip, who].where((x) => x.isNotEmpty).join(' · '),
                    style: DeckText.small(d).copyWith(fontSize: 14),
                  ),
                  const SizedBox(height: 4),
                  Semantics(
                    header: true,
                    child: Text(
                      payPeriod(context, slip),
                      style: DeckText.title(d).copyWith(fontSize: 26),
                    ),
                  ),
                  const SizedBox(height: 18),
                  _Net(slip: slip),
                  DeckSection(s.hrEarnings),
                  FactCard([
                    if (slip.basic != null &&
                        (slip.basic! > 0 || sheet == null))
                      FactLine(
                        s.hrBasicPay,
                        payMoney(slip.basic, column: 'basic'),
                        figure: true,
                      ),
                    for (final l in sheet?.earned ?? const <PayLine>[])
                      FactLine(l.name, lineMoney(l.amount), figure: true),
                    if (slip.gross != null)
                      FactLine(
                        s.hrGrossPay,
                        payMoney(slip.gross, column: 'gross'),
                        strong: true,
                        figure: true,
                      ),
                  ]),
                  if (sheet == null)
                    Padding(
                      padding: const EdgeInsets.only(top: 22),
                      child: _failed
                          ? MoneyRetry(onRetry: _load)
                          : const Shimmer(
                              child: BoneCard(
                                radius: 22,
                                padding: EdgeInsets.symmetric(horizontal: 18),
                                child: BoneRows(
                                  count: 4,
                                  leading: false,
                                  sub: false,
                                  trailing: true,
                                ),
                              ),
                            ),
                    )
                  else
                    ...arrive([
                      // As on the desktop: the block is there only when
                      // there are lines to list.
                      if (sheet.taken.isNotEmpty) ...[
                        DeckSection(s.hrDeductions),
                        FactCard([
                          for (final l in sheet.taken)
                            FactLine(
                              l.name,
                              minus(lineMoney(l.amount)),
                              figure: true,
                            ),
                          if (slip.deductions != null)
                            FactLine(
                              s.hrTotalDeductions,
                              minus(
                                payMoney(slip.deductions, column: 'deductions'),
                              ),
                              strong: true,
                              figure: true,
                            ),
                        ]),
                      ],
                      if (sheet.employer.isNotEmpty) ...[
                        DeckSection(s.hrEmployerPaid),
                        FactCard([
                          for (final l in sheet.employer)
                            FactLine(l.name, lineMoney(l.amount), figure: true),
                          FactLine(
                            s.hrEmployerTotal,
                            lineMoney(sheet.employerTotal),
                            strong: true,
                            figure: true,
                          ),
                        ]),
                        Padding(
                          padding: const EdgeInsets.fromLTRB(4, 10, 4, 0),
                          child: Text(
                            s.hrEmployerNote,
                            style: DeckText.small(d),
                          ),
                        ),
                      ],
                    ]),
                  if (slip.notes.isNotEmpty) ...[
                    DeckSection(s.hrNotes),
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 4),
                      child: Text(slip.notes, style: DeckText.body(d)),
                    ),
                  ],
                  if (newer != null || older != null) ...[
                    const SizedBox(height: 28),
                    Row(
                      children: [
                        Expanded(
                          child: older == null
                              ? const SizedBox()
                              : _Step(
                                  label: s.hrOlder,
                                  slip: older,
                                  back: true,
                                  onTap: () => _step(older),
                                ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: newer == null
                              ? const SizedBox()
                              : _Step(
                                  label: s.hrNewer,
                                  slip: newer,
                                  onTap: () => _step(newer),
                                ),
                        ),
                      ],
                    ),
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Net pay on the slab, the share of gross that came home as a bar,
/// and under a rule when it was paid, gross and deductions.
class _Net extends StatelessWidget {
  const _Net({required this.slip});

  final Payslip slip;

  @override
  Widget build(BuildContext context) {
    final d = Deck.of(context);
    final s = S.of(context);
    final quiet = hrWhite.withValues(alpha: .66);
    final share = PaySheet.takeHome(slip);
    final paid = slip.paid;
    final cells = [
      if (paid != null)
        (
          slip.paidAt != null || slip.state == 'paid' ? s.hrPaidOn : s.hrPayDay,
          hrDay(context, paid),
        ),
      if (slip.gross != null)
        (s.hrGross, payMoney(slip.gross, column: 'gross')),
      if (slip.deductions != null)
        (s.hrDeductions, payMoney(slip.deductions, column: 'deductions')),
    ];

    return Container(
      padding: const EdgeInsets.fromLTRB(22, 20, 22, 20),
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
                  s.hrNetPay,
                  style: TextStyle(fontSize: 14, color: quiet),
                ),
              ),
              if (slip.state.isNotEmpty)
                DeckPill(
                  payStatus(s, slip),
                  color: slip.state == 'draft'
                      ? const Color(0xFFFFC4B8).withValues(alpha: .16)
                      : hrWhite.withValues(alpha: .14),
                  onColor: slip.state == 'draft'
                      ? const Color(0xFFFFC4B8)
                      : hrWhite,
                ),
            ],
          ),
          const SizedBox(height: 10),
          Figure(netMoney(slip), size: 40, color: hrWhite),
          if (share != null && !PayPrivacy.hidden.value) ...[
            const SizedBox(height: 18),
            ClipRRect(
              borderRadius: BorderRadius.circular(3),
              child: DeckBar(
                value: share,
                minHeight: 6,
                backgroundColor: hrWhite.withValues(alpha: .14),
                color: Deck.dark.accent,
              ),
            ),
            const SizedBox(height: 10),
            Text(
              s.hrTakeHome((share * 100).round()),
              style: TextStyle(
                fontSize: 13,
                color: quiet,
                fontFeatures: const [FontFeature.tabularFigures()],
              ),
            ),
          ],
          if (cells.isNotEmpty) ...[
            const SizedBox(height: 18),
            Container(height: 1, color: hrWhite.withValues(alpha: .1)),
            const SizedBox(height: 14),
            _Cells(cells),
          ],
        ],
      ),
    );
  }
}

/// The facts under the net figure, side by side. Their values are set
/// at one size: where the longest does not fit its cell they all come
/// down together, so a large amount does not sit smaller than the date
/// beside it.
class _Cells extends StatelessWidget {
  const _Cells(this.cells);

  final List<(String, String)> cells;

  static const _gap = 12.0;
  static const _size = 16.0;

  static TextStyle _style(double size) => TextStyle(
    fontSize: size,
    height: 1.05,
    fontWeight: FontWeight.w600,
    letterSpacing: -size * .035,
    color: hrWhite,
    fontFeatures: const [FontFeature.tabularFigures()],
  );

  @override
  Widget build(BuildContext context) {
    final quiet = hrWhite.withValues(alpha: .66);
    final scaler = MediaQuery.textScalerOf(context);
    // Measured in the face the page is set in, or the fit is wrong.
    final base = DefaultTextStyle.of(context).style;
    return LayoutBuilder(
      builder: (context, box) {
        final room = (box.maxWidth - _gap * (cells.length - 1)) / cells.length;
        var widest = 0.0;
        for (final (_, value) in cells) {
          final painter = TextPainter(
            text: TextSpan(text: value, style: base.merge(_style(_size))),
            textDirection: TextDirection.ltr,
            textScaler: scaler,
            maxLines: 1,
          )..layout();
          if (painter.width > widest) widest = painter.width;
          painter.dispose();
        }
        // A little under the exact fit, against rounding.
        final size = widest > room ? _size * room / widest * .98 : _size;
        return Row(
          children: [
            for (final (n, (label, value)) in cells.indexed) ...[
              if (n > 0) const SizedBox(width: _gap),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      label,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(fontSize: 12.5, color: quiet),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      value,
                      maxLines: 1,
                      softWrap: false,
                      overflow: TextOverflow.clip,
                      style: _style(size),
                    ),
                  ],
                ),
              ),
            ],
          ],
        );
      },
    );
  }
}

/// A step to the payslip before or after this one.
class _Step extends StatelessWidget {
  const _Step({
    required this.label,
    required this.slip,
    required this.onTap,
    this.back = false,
  });

  final String label;
  final Payslip slip;
  final VoidCallback onTap;
  final bool back;

  @override
  Widget build(BuildContext context) {
    final d = Deck.of(context);
    final arrow = Icon(
      back ? Iconsax.arrow_left_2_outline : Iconsax.arrow_right_3_outline,
      size: 18,
      color: d.muted,
    );
    final words = Expanded(
      child: Column(
        crossAxisAlignment: back
            ? CrossAxisAlignment.start
            : CrossAxisAlignment.end,
        children: [
          Text(label, style: DeckText.small(d)),
          const SizedBox(height: 2),
          Text(
            payPeriod(context, slip),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: DeckText.strong(d),
          ),
        ],
      ),
    );
    return Semantics(
      button: true,
      child: Tap(
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.fromLTRB(12, 12, 12, 12),
          decoration: BoxDecoration(
            color: d.sunk,
            borderRadius: BorderRadius.circular(18),
          ),
          child: Row(
            children: back
                ? [arrow, const SizedBox(width: 8), words]
                : [words, const SizedBox(width: 8), arrow],
          ),
        ),
      ),
    );
  }
}
