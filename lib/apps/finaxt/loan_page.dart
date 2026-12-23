// A loan, to read: who it is to, what is left and how far along it is,
// its terms and fees, and every installment of its schedule.
import 'package:elvendb/apps/finaxt/data.dart';
import 'package:elvendb/apps/finaxt/money_parts.dart';
import 'package:elvendb/apps/finaxt/money_repo.dart';
import 'package:elvendb/l10n/l10n.dart';
import 'package:elvendb/ui/iconsax.dart';
import 'package:elvendb/ui/parts.dart';
import 'package:elvendb/ui/theme.dart';
import 'package:fluent_ui/fluent_ui.dart';
import 'package:flutter/services.dart';

const _white = Color(0xFFFFFFFF);

class LoanPage extends StatefulWidget {
  const LoanPage({super.key, required this.loanId, this.loan});

  final String loanId;

  /// The loan as the list had it, shown until it has been read again.
  final Loan? loan;

  @override
  State<LoanPage> createState() => _LoanPageState();
}

class _LoanPageState extends State<LoanPage> {
  late Loan? _loan = widget.loan;
  LoanDetail? _detail;
  bool _failed = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final got = await MoneyRepo.loan(widget.loanId);
      if (!mounted) return;
      setState(() {
        _detail = got;
        _loan = got.loan;
        _failed = false;
      });
    } catch (_) {
      if (mounted) setState(() => _failed = true);
    }
  }

  void _copy(String number) {
    Clipboard.setData(ClipboardData(text: number));
    deckToast(context, S.of(context).copied);
  }

  @override
  Widget build(BuildContext context) {
    final d = Deck.of(context);
    final s = S.of(context);
    final loan = _loan;
    final detail = _detail;
    final (pill, onPill) = statusPill(d, loan?.status ?? '');

    final Widget body;
    if (loan == null) {
      body = _failed
          ? Padding(
              padding: const EdgeInsets.fromLTRB(20, 40, 20, 0),
              child: Align(
                alignment: Alignment.topCenter,
                child: MoneyRetry(onRetry: _load),
              ),
            )
          : const DeckLoading();
    } else {
      final lines = _terms(context, loan);
      final fees = [
        if (loan.processingFee != null)
          (s.finProcessingFee, loan.processingFee!, loan.processingPaid),
        if (loan.insurance != null)
          (s.finInsuranceFee, loan.insurance!, loan.insurancePaid),
      ];
      final facts = [
        if (loan.account.isNotEmpty) (s.account, loan.account),
        if (loan.officer.isNotEmpty) (s.finOfficer, loan.officer),
        if (loan.vault.isNotEmpty) (s.finVault, loan.vault),
        if (loan.issued != null) (s.finIssued, fxDay(context, loan.issued!)),
      ];
      final schedule = detail?.schedule ?? const <Installment>[];
      final done = schedule.where((i) => i.paid).length;
      body = DeckRefresh(
        color: d.accent,
        onRefresh: _load,
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.fromLTRB(20, 18, 20, 40),
          children: [
            Row(
              children: [
                BorrowerDisc(loan: loan, size: 56),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Semantics(
                        header: true,
                        child: Text(
                          loan.borrower,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: DeckText.title(d).copyWith(fontSize: 22),
                        ),
                      ),
                      const SizedBox(height: 3),
                      // No dialler is wired into the app yet, so the
                      // number can be selected, or copied in one tap;
                      // the button says copy, not call.
                      if (loan.mobile != null)
                        SelectableText(
                          loan.mobile!,
                          maxLines: 1,
                          style: DeckText.small(d).copyWith(
                            fontSize: 14,
                            fontFeatures: const [FontFeature.tabularFigures()],
                          ),
                        )
                      else if (loan.account.isNotEmpty)
                        Text(
                          loan.account,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: DeckText.small(d).copyWith(fontSize: 14),
                        ),
                    ],
                  ),
                ),
                if (loan.mobile != null) ...[
                  const SizedBox(width: 12),
                  RoundAction(
                    label: s.finCopyNumber,
                    onPressed: () => _copy(loan.mobile!),
                    child: Icon(Iconsax.copy_outline, size: 20, color: d.ink),
                  ),
                ],
              ],
            ),
            const SizedBox(height: 20),
            _Owed(loan: loan),
            if (lines.isNotEmpty) ...[
              DeckSection(s.finTerms),
              _Lines([for (final (label, value) in lines) _Line(label, value)]),
            ],
            if (fees.isNotEmpty) ...[
              DeckSection(s.finFees),
              _Lines([
                for (final (label, amount, paid) in fees)
                  _Line(
                    label,
                    fxMoney(amount),
                    mark: paid == null
                        ? null
                        : paid
                        ? DeckPill(s.finPaid)
                        : DeckPill(
                            s.finNotPaid,
                            color: d.warmSoft,
                            onColor: d.onWarmSoft,
                          ),
                  ),
              ]),
            ],
            if (facts.isNotEmpty) ...[
              DeckSection(s.details),
              _Lines([for (final (label, value) in facts) _Line(label, value)]),
            ],
            DeckSection(
              s.finSchedule,
              trailing: schedule.isEmpty ? null : '$done / ${schedule.length}',
            ),
            if (detail == null)
              _failed
                  ? MoneyRetry(onRetry: _load)
                  : const Padding(
                      padding: EdgeInsets.only(top: 24),
                      child: DeckLoading(),
                    )
            else if (detail.scheduleFailed)
              MoneyRetry(onRetry: _load, text: s.finScheduleFailed)
            else if (schedule.isEmpty)
              Text(
                s.finNoSchedule,
                style: DeckText.body(d).copyWith(color: d.muted),
              )
            else
              Tray(
                padding: const EdgeInsets.symmetric(
                  horizontal: 18,
                  vertical: 4,
                ),
                child: Column(
                  children: [
                    for (final (n, step) in schedule.indexed) ...[
                      if (n > 0) Container(height: 1, color: d.sunk),
                      _Step(step: step),
                    ],
                  ],
                ),
              ),
          ],
        ),
      );
    }

    return DeckPage(
      body: SafeArea(
        bottom: false,
        child: Column(
          children: [
            DeckHead(
              actions: [
                if (loan != null)
                  DeckPill(loanStatus(s, loan), color: pill, onColor: onPill),
              ],
            ),
            Expanded(child: body),
          ],
        ),
      ),
    );
  }

  /// The terms the role may read, as label and value.
  List<(String, String)> _terms(BuildContext context, Loan loan) {
    final s = S.of(context);
    String span(int n, String? unit) => switch (LoanPeriod.byName(unit)) {
      LoanPeriod.week => s.finWeeks(n),
      LoanPeriod.month => s.finMonths(n),
      LoanPeriod.quarter => s.finQuarters(n),
      LoanPeriod.year => s.finYears(n),
    };
    final every = switch (loan.measure) {
      'week' => s.finWeekly,
      'month' => s.finMonthly,
      'quarter' => s.finQuarterly,
      'year' => s.finYearly,
      _ => '',
    };
    return [
      if (loan.principal != null) (s.finPrincipal, fxMoney(loan.principal)),
      if (loan.rate != null)
        (
          s.finAnnualRate,
          [
            FxCalc.percent(loan.rate!),
            if (loan.compounded) s.finCompound,
          ].join(' · '),
        ),
      if (loan.term != null) (s.finTerm, span(loan.term!, loan.unit)),
      if (loan.installments != null)
        (
          s.finInstallments,
          [
            '${loan.installments}',
            every,
          ].where((x) => x.isNotEmpty).join(' · '),
        ),
      if (loan.installment != null)
        (s.finInstallment, fxMoney(loan.installment)),
      if (loan.interest != null) (s.finInterest, fxMoney(loan.interest)),
      if (loan.amount != null) (s.finTotal, fxMoney(loan.amount)),
    ];
  }
}

/// What is still owed, on the slab, with how much of the loan has come
/// back and when the next of it is due. A loan not paid out yet owes
/// nothing, so its slab says what is asked for and what it will cost.
class _Owed extends StatelessWidget {
  const _Owed({required this.loan});

  final Loan loan;

  @override
  Widget build(BuildContext context) {
    final d = Deck.of(context);
    final s = S.of(context);
    final quiet = _white.withValues(alpha: .66);
    final total = loan.amount, paid = loan.paid ?? 0;
    final late = loan.status == 'overdue';
    final now = fxNow();
    final days = loan.daysLate(now);
    final due = loan.due;
    final waiting = loan.waiting;
    // A date already gone by is not the next one.
    final past =
        due != null && due.isBefore(DateTime(now.year, now.month, now.day));
    final cells = [
      if (waiting) ...[
        if (loan.principal != null && total != null)
          (s.finTotal, fxMoney(total)),
        if (loan.installment != null)
          (s.finInstallment, fxMoney(loan.installment)),
      ] else if (due != null) ...[
        (
          past ? s.finDueSince : s.finNextDue,
          sameDay(due, now) ? s.today : fxDay(context, due),
        ),
        if (loan.installment != null)
          (s.finInstallment, fxMoney(loan.installment)),
      ],
    ];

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
                  !waiting
                      ? s.finCurrentBalance
                      : loan.principal != null
                      ? s.finPrincipal
                      : s.finTotal,
                  style: TextStyle(fontSize: 14, color: quiet),
                ),
              ),
              if (late)
                DeckPill(
                  s.finDaysOverdue(days),
                  color: const Color(0xFFFFC4B8).withValues(alpha: .16),
                  onColor: const Color(0xFFFFC4B8),
                ),
            ],
          ),
          const SizedBox(height: 10),
          Figure(fxMoney(loan.figure), size: 40, color: _white),
          if (!waiting && total != null && total > 0) ...[
            const SizedBox(height: 18),
            ClipRRect(
              borderRadius: BorderRadius.circular(3),
              child: DeckBar(
                value: (paid / total).clamp(0, 1).toDouble(),
                minHeight: 6,
                backgroundColor: _white.withValues(alpha: .14),
                color: fxHue(context),
              ),
            ),
            const SizedBox(height: 10),
            Text(
              s.finPaidOf(fxMoney(paid), fxMoney(total)),
              style: TextStyle(
                fontSize: 13,
                color: quiet,
                fontFeatures: const [FontFeature.tabularFigures()],
              ),
            ),
          ],
          if (cells.isNotEmpty) ...[
            const SizedBox(height: 18),
            Container(height: 1, color: _white.withValues(alpha: .1)),
            const SizedBox(height: 14),
            Row(
              children: [
                for (final (n, (label, value)) in cells.indexed) ...[
                  if (n > 0) const SizedBox(width: 12),
                  cell(label, value),
                ],
              ],
            ),
          ],
        ],
      ),
    );
  }
}

/// A group of labelled values on one card, a hairline between each.
class _Lines extends StatelessWidget {
  const _Lines(this.lines);

  final List<_Line> lines;

  @override
  Widget build(BuildContext context) {
    final d = Deck.of(context);
    return Tray(
      padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 4),
      child: Column(
        children: [
          for (final (n, line) in lines.indexed) ...[
            if (n > 0) Container(height: 1, color: d.sunk),
            line,
          ],
        ],
      ),
    );
  }
}

class _Line extends StatelessWidget {
  const _Line(this.label, this.value, {this.mark});

  final String label;
  final String value;

  /// A state to show after the value: a fee paid or not.
  final Widget? mark;

  @override
  Widget build(BuildContext context) {
    final d = Deck.of(context);
    return ConstrainedBox(
      constraints: const BoxConstraints(minHeight: 48),
      child: Row(
        children: [
          Text(label, style: DeckText.body(d).copyWith(color: d.muted)),
          const SizedBox(width: 16),
          Expanded(
            child: Text(
              value,
              textAlign: TextAlign.right,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: DeckText.strong(
                d,
              ).copyWith(fontFeatures: const [FontFeature.tabularFigures()]),
            ),
          ),
          if (mark != null) ...[const SizedBox(width: 10), mark!],
        ],
      ),
    );
  }
}

/// One installment: its place in the order, when it is due, what it
/// comes to, and what has happened to it.
class _Step extends StatelessWidget {
  const _Step({required this.step});

  final Installment step;

  @override
  Widget build(BuildContext context) {
    final d = Deck.of(context);
    final s = S.of(context);
    final red = d.isDark ? const Color(0xFFFCA5A5) : const Color(0xFFB91C1C);
    final due = step.due;
    final now = fxNow();
    final late =
        !step.paid &&
        (step.overdue ||
            (due != null &&
                due.isBefore(DateTime(now.year, now.month, now.day))));
    final part = !step.paid && (step.partial || (step.amountPaid ?? 0) > 0);

    final notes = [
      if (step.paid)
        step.datePaid == null
            ? s.finRepaid
            : s.finPaidOn(fxDay(context, step.datePaid!))
      else ...[
        if (late) s.overdue,
        if (part) s.finPaidSoFar(fxMoney(step.amountPaid)),
      ],
    ];
    final amount = step.paid ? step.amountPaid ?? step.balance : step.balance;

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 11),
      child: Row(
        children: [
          Container(
            width: 30,
            height: 30,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: step.paid
                  ? d.sunk
                  : late
                  ? red.withValues(alpha: .1)
                  : null,
              border: step.paid || late ? null : Border.all(color: d.faint),
              shape: BoxShape.circle,
            ),
            child: step.paid
                ? MarkIcon(Mark.check, color: d.muted, size: 13)
                : Text(
                    '${step.index}',
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                      color: late ? red : d.ink,
                      fontFeatures: const [FontFeature.tabularFigures()],
                    ),
                  ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  due == null ? '${step.index}' : fxDay(context, due),
                  style: DeckText.strong(d).copyWith(
                    color: step.paid ? d.muted : d.ink,
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                ),
                if (notes.isNotEmpty)
                  Text(
                    notes.join(' · '),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: DeckText.small(d).copyWith(
                      color: late ? red : d.muted,
                      fontWeight: late ? FontWeight.w500 : FontWeight.w400,
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(width: 10),
          if (amount != null)
            Text(
              fxMoney(amount),
              style: DeckText.strong(d).copyWith(
                color: step.paid ? d.muted : d.ink,
                fontFeatures: const [FontFeature.tabularFigures()],
              ),
            ),
        ],
      ),
    );
  }
}
