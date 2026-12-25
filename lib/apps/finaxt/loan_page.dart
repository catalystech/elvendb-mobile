// A loan: who it is to, what is left and how far along it is, its terms
// and fees, and every installment of its schedule. An approved one
// leads with what still stands between it and its money. Along the
// bottom, the one thing this person may do to it next: approve it, take
// the next step of paying it out, or take a repayment.
import 'package:elvendb/apps/finaxt/data.dart';
import 'package:elvendb/apps/finaxt/loan_form.dart';
import 'package:elvendb/apps/finaxt/loan_form_page.dart';
import 'package:elvendb/apps/finaxt/loan_form_sheets.dart';
import 'package:elvendb/apps/finaxt/loan_actions.dart';
import 'package:elvendb/apps/finaxt/loan_end.dart';
import 'package:elvendb/apps/finaxt/loan_sheets.dart';
import 'package:elvendb/apps/finaxt/payout_list.dart';
import 'package:elvendb/apps/finaxt/payout_sheets.dart';
import 'package:elvendb/apps/finaxt/money_parts.dart';
import 'package:elvendb/apps/finaxt/money_repo.dart';
import 'package:elvendb/l10n/l10n.dart';
import 'package:elvendb/ui/iconsax.dart';
import 'package:elvendb/ui/parts.dart';
import 'package:elvendb/ui/shimmer.dart';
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

  /// Something was just done to the loan and it has not been read
  /// again yet: nothing more is offered until it has.
  bool _stale = false;

  /// A sheet is up; a second tap does not open another over it.
  bool _asking = false;

  /// Counts the reads, so an answer to an older one is dropped.
  int _asked = 0;

  @override
  void initState() {
    super.initState();
    _load();
    // Whatever was done to a loan from this phone, and however the
    // sheet that did it was put away, the loan is read again before
    // anything more is offered.
    MoneyRepo.changes.addListener(_moved);
  }

  @override
  void dispose() {
    MoneyRepo.changes.removeListener(_moved);
    super.dispose();
  }

  void _moved() {
    if (!mounted) return;
    setState(() => _stale = true);
    _load();
  }

  Future<void> _load() async {
    final asked = ++_asked;
    if (_failed) setState(() => _failed = false);
    try {
      final got = await MoneyRepo.loan(widget.loanId);
      if (!mounted || asked != _asked) return;
      setState(() {
        _detail = got;
        _loan = got.loan;
        _failed = false;
        _stale = false;
      });
    } catch (_) {
      if (mounted && asked == _asked) setState(() => _failed = true);
    }
  }

  Future<void> _pay() async {
    final detail = _detail;
    if (detail == null || _asking) return;
    final s = S.of(context);
    if (!detail.funded) return deckToast(context, s.finPayNoFund);
    _asking = true;
    final ended = await recordPayment(context, detail);
    _asking = false;
    if (!mounted) return;
    // The loan is read again by _moved, which hears of every attempt.
    if (ended == PayState.done) deckToast(context, s.finPayRecorded);
    if (ended == PayState.already) deckToast(context, s.finAlreadyDone);
  }

  /// Opens the sheet for one step of paying the loan out.
  Future<void> _step(PayoutStep step) async {
    final detail = _detail;
    if (detail == null || detail.payout == null || _asking || _stale) return;
    final s = S.of(context);
    _asking = true;
    String? said;
    switch (step) {
      case PayoutStep.vault:
        final ended = await chooseVault(context, detail);
        said = switch (ended) {
          VaultState.done => s.finVaultChosen,
          VaultState.moved => s.finVaultMoved,
          VaultState.denied => s.finVaultDenied,
          VaultState.failed => s.finVaultFailed,
          null => null,
        };
        // A refusal made no write; the loan is read again all the same.
        if (ended == VaultState.denied) _moved();
      case PayoutStep.processing || PayoutStep.insurance:
        final ended = await payFee(
          context,
          detail,
          step == PayoutStep.processing
              ? LoanFee.processing
              : LoanFee.insurance,
        );
        said = switch (ended?.state) {
          PayState.done => ended!.waived ? s.finFeeWaived : s.finFeeRecorded,
          PayState.already => s.finAlreadyDone,
          _ => null,
        };
      case PayoutStep.disburse:
        // Its own sheet says how it ended; only a payout found already
        // made is said here.
        final ended = await disburseLoan(context, detail);
        said = ended == PayState.already ? s.finAlreadyDone : null;
    }
    _asking = false;
    if (said != null && mounted) deckToast(context, said);
  }

  Future<void> _approve() async {
    final loan = _loan;
    if (loan == null || _asking) return;
    final s = S.of(context);
    _asking = true;
    final ended = await approveLoan(context, loan);
    _asking = false;
    if (ended == null || !mounted) return;
    deckToast(context, switch (ended) {
      ApproveState.done => s.finApproved,
      ApproveState.moved => s.finApproveMoved,
      ApproveState.denied => s.finApproveDenied,
      ApproveState.failed => s.finApproveFailed,
    });
    // _moved reads the loan again after a write; a refusal made no
    // write, and the loan is read again all the same.
    if (ended == ApproveState.denied) _moved();
  }

  /// Opens the form on this loan. What it saves is heard of by _moved.
  Future<void> _edit() async {
    final loan = _loan;
    if (loan == null || _asking) return;
    _asking = true;
    await openEditLoan(context, loan.id);
    _asking = false;
  }

  /// What else can be done to the loan: for now, terminating it. The
  /// sheet says how that ended; the loan is read again by _moved.
  Future<void> _more() async {
    final loan = _loan;
    if (loan == null || _asking) return;
    _asking = true;
    final chosen = await loanMore(context, loan);
    if (chosen == LoanMore.terminate && mounted) {
      final ended = await terminateLoan(context, loan);
      // A refusal made no write; the loan is read again all the same.
      if (ended == EndState.denied || ended == EndState.moved) _moved();
    }
    _asking = false;
  }

  Future<void> _submit() async {
    final loan = _loan;
    if (loan == null || _asking) return;
    final s = S.of(context);
    _asking = true;
    final ended = await submitLoan(context, loan);
    _asking = false;
    if (ended == null || !mounted) return;
    deckToast(context, switch (ended) {
      SaveState.done => s.finSubmitted,
      SaveState.moved => s.finSubmitMoved,
      SaveState.denied => s.finFormDenied,
      SaveState.missing => s.finSubmitMissing,
      SaveState.unsent => s.finFormUnsent,
      SaveState.refused || SaveState.unknown => s.finSubmitFailed,
    });
    // A refusal made no write; the loan is read again all the same.
    if (ended != SaveState.done && ended != SaveState.unsent) _moved();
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

    // What can be done, once the loan has been read from the server;
    // what a list handed over is not acted on.
    Widget? action;
    if (_stale && _failed) {
      // Something was done and the loan could not be read again: what
      // is on the page is from before, and says so.
      action = MoneyRetry(onRetry: _load);
    } else if (detail != null && !_stale) {
      final payout = detail.payout;
      if (detail.canApprove) {
        action = DeckButton(
          label: s.approve,
          height: 56,
          radius: 20,
          onPressed: _approve,
        );
      } else if (detail.canSubmit) {
        action = DeckButton(
          label: s.finSubmit,
          height: 56,
          radius: 20,
          onPressed: _submit,
        );
      } else if (payout != null) {
        // One thing at a time: the first step left that this person
        // can take. Where the next move is someone else's, the page
        // says whose.
        final todo = payout.todo;
        action = todo != null
            ? DeckButton(
                label: payoutAction(s, payout, todo),
                height: 56,
                radius: 20,
                onPressed: () => _step(todo),
              )
            : Padding(
                padding: const EdgeInsets.fromLTRB(8, 6, 8, 8),
                child: Text(
                  payoutWaits(s, payout, payout.left.first),
                  textAlign: TextAlign.center,
                  style: DeckText.small(d).copyWith(height: 1.4),
                ),
              );
      } else if (detail.canPay && !detail.scheduleFailed) {
        action = detail.current != null
            ? DeckButton(
                label: s.finRecordPayment,
                height: 56,
                radius: 20,
                onPressed: _pay,
              )
            : SizedBox(
                height: 40,
                child: Center(
                  child: Text(s.finNoOutstanding, style: DeckText.small(d)),
                ),
              );
      }
    }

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
          : const BonePage(
              padding: EdgeInsets.fromLTRB(20, 4, 20, 0),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  // The borrower, then the balance and the terms.
                  SizedBox(height: 6),
                  Row(
                    children: [
                      Bone.disc(56),
                      SizedBox(width: 14),
                      Bone(width: 132, height: 16, radius: 8),
                    ],
                  ),
                  SizedBox(height: 20),
                  BoneDetail(slab: true, slabHeight: 244, facts: 4),
                ],
              ),
            );
    } else {
      final lines = loanTerms(context, loan);
      final payout = detail?.payout;
      // An approved loan's fees are steps of its payout, said there.
      final fees = [
        if (payout != null)
          ...const <(String, int, bool?)>[]
        else ...[
          if (loan.processingFee != null)
            (s.finProcessingFee, loan.processingFee!, loan.processingPaid),
          if (loan.insurance != null)
            (s.finInsuranceFee, loan.insurance!, loan.insurancePaid),
        ],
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
          padding: EdgeInsets.fromLTRB(20, 18, 20, action == null ? 40 : 28),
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
            if (payout != null) ...[
              DeckSection(s.finPayingOut, trailing: '${payout.basis.done} / 3'),
              PayoutList(payout: payout, onStep: _stale ? null : _step),
            ],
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
                  : const Shimmer(
                      child: BoneRows(count: 4, leading: false, trailing: true),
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
                // A loan not approved yet can still be put right.
                if (detail != null && detail.canEdit && !_stale) ...[
                  const SizedBox(width: 10),
                  RoundAction(
                    label: s.edit,
                    onPressed: _edit,
                    child: Icon(Iconsax.edit_2_outline, size: 20, color: d.ink),
                  ),
                ],
                // What is done rarely, and cannot be taken back, is one
                // step further away.
                if (detail != null && detail.canTerminate && !_stale) ...[
                  const SizedBox(width: 10),
                  RoundAction(
                    label: s.finMore,
                    onPressed: _more,
                    child: Icon(Iconsax.more_outline, size: 20, color: d.ink),
                  ),
                ],
              ],
            ),
            Expanded(
              child: Stack(
                children: [
                  Positioned.fill(
                    // What was read fades in where the bones were.
                    child: Arrive(key: ValueKey(loan == null), child: body),
                  ),
                  // The list runs out softly above the button.
                  if (action != null)
                    Positioned(
                      left: 0,
                      right: 0,
                      bottom: 0,
                      height: 22,
                      child: IgnorePointer(
                        child: DecoratedBox(
                          decoration: BoxDecoration(
                            gradient: LinearGradient(
                              begin: Alignment.topCenter,
                              end: Alignment.bottomCenter,
                              colors: [d.ground.withValues(alpha: 0), d.ground],
                            ),
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ),
            if (action != null)
              SafeArea(
                top: false,
                minimum: const EdgeInsets.only(bottom: 16),
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(20, 4, 20, 0),
                  child: action,
                ),
              ),
          ],
        ),
      ),
    );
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
