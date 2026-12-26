// The two sheets that change a loan: recording a repayment and
// approving. Each says back in words what is about to happen before
// anything is sent, cannot be sent twice, and cannot be put away while
// the answer is awaited. The pieces they are built from are shared with
// the sheets that pay a loan out (payout_sheets.dart).
import 'package:elvendb/apps/finaxt/data.dart';
import 'package:elvendb/apps/finaxt/loan_actions.dart';
import 'package:elvendb/apps/finaxt/money_parts.dart';
import 'package:elvendb/apps/finaxt/money_repo.dart';
import 'package:elvendb/base/cells.dart';
import 'package:elvendb/l10n/l10n.dart';
import 'package:elvendb/ui/iconsax.dart';
import 'package:elvendb/ui/parts.dart';
import 'package:elvendb/ui/theme.dart';
import 'package:fluent_ui/fluent_ui.dart';
import 'package:flutter/services.dart';

/// Takes a repayment on [detail]'s loan. Gives how it ended, or null
/// when the person put the sheet away before anything was sent.
Future<PayState?> recordPayment(BuildContext context, LoanDetail detail) =>
    deckSheet<PayState>(context, raw: true, (_) => _PaySheet(detail: detail));

/// Asks whether to approve [loan] and does it. Null when the person
/// thought better of it.
Future<ApproveState?> approveLoan(BuildContext context, Loan loan) =>
    deckSheet<ApproveState>(
      context,
      raw: true,
      (_) => _ApproveSheet(loan: loan),
    );

/// What a fault in a payment is called.
String payFault(S s, PayFault fault, PayBasis basis) => switch (fault) {
  PayFault.noFund => s.finPayNoFund,
  PayFault.noAmount => s.finPayNoAmount,
  PayFault.notPositive => s.finPayNotPositive,
  PayFault.future => s.finPayFuture,
  PayFault.noInstallment => s.finNoOutstanding,
  PayFault.unknownOwed => s.finPayUnknownOwed,
  PayFault.overInstallment => s.finPayOverInstallment(fxMoney(basis.limit)),
  PayFault.overOwed => s.finPayOver(fxMoney(basis.owed)),
};

/// What a refusal by the server is called, in plain words; null for
/// one the phone has no words for, where the server's own are shown.
/// [owed] is what the server says is in fact owed, when it said.
String? refusalWords(S s, Refusal refusal, {int? owed}) => switch (refusal) {
  Refusal.badRequest => s.finCodeBadRequest,
  Refusal.badAmount => s.finCodeBadAmount,
  Refusal.notWaivable => s.finCodeNotWaivable,
  Refusal.noVault => s.finCodeNoVault,
  Refusal.noPrincipal => s.finOutNoPrincipal,
  Refusal.alreadyDisbursed => s.finCodeAlreadyDisbursed,
  Refusal.notApproved => s.finOutNotApproved,
  Refusal.insuranceUnpaid => s.finOutInsuranceUnpaid,
  Refusal.processingUnpaid => s.finOutProcessingUnpaid,
  Refusal.vaultShort => s.finOutVaultShortBare,
  Refusal.feePaid => s.finFeeAlreadyPaid,
  Refusal.wrongLoan => s.finCodeWrongLoan,
  Refusal.loanClosed => s.finCodeLoanClosed,
  Refusal.installmentPaid => s.finCodeInstallmentPaid,
  Refusal.overpayment =>
    owed == null
        ? s.finCodeOverpaymentBare
        : s.finCodeOverpayment(fxMoney(owed)),
  Refusal.requestReused => s.finCodeRequestReused,
  Refusal.notAllowed => s.finCodeNotAllowed,
  Refusal.wrongWorkspace => s.finCodeWrongWorkspace,
  Refusal.alreadyRecorded => s.finCodeAlreadyRecorded,
  Refusal.failed => s.finCodeFailed,
  Refusal.unknown => null,
};

/// The red a fault in a sheet is written in.
Color fxRed(Deck d) =>
    d.isDark ? const Color(0xFFFCA5A5) : const Color(0xFFB91C1C);

/// Who the loan is to, with a line under the name.
class LoanWho extends StatelessWidget {
  const LoanWho({super.key, required this.loan, required this.line});

  final Loan loan;
  final String line;

  @override
  Widget build(BuildContext context) {
    final d = Deck.of(context);
    return Row(
      children: [
        BorrowerDisc(loan: loan),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                loan.borrower,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: DeckText.strong(d).copyWith(fontSize: 16, height: 1.25),
              ),
              if (line.isNotEmpty)
                Text(
                  line,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: DeckText.small(d).copyWith(
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                ),
            ],
          ),
        ),
      ],
    );
  }
}

enum _Stage { form, confirm, ended }

class _PaySheet extends StatefulWidget {
  const _PaySheet({required this.detail});

  final LoanDetail detail;

  @override
  State<_PaySheet> createState() => _PaySheetState();
}

class _PaySheetState extends State<_PaySheet> with WidgetsBindingObserver {
  final _field = TextEditingController();
  final _focus = FocusNode();
  var _stage = _Stage.form;
  bool _partial = false;
  bool _sending = false;
  PayFault? _fault;
  PayOutcome? _outcome;

  /// What is to be sent, fixed when the form is left.
  int _amount = 0;
  late DateTime _day = fxNow();

  /// Minor units to one of what is typed; null when no sum may be
  /// typed on the phone.
  final int? _scale = MoneyRepo.typedScale;

  LoanDetail get _d => widget.detail;

  @override
  void initState() {
    super.initState();
    _field.text = _typed(_d.opening);
    // With no sum to start from, the person has to type one.
    _partial = _d.opening == null && _scale != null;
    if (_d.opening == null && _scale == null) _fault = PayFault.unknownOwed;
    // The form closes up while the keyboard leaves it little room.
    _focus.addListener(_redraw);
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _field.dispose();
    _focus.dispose();
    super.dispose();
  }

  @override
  void didChangeMetrics() => _redraw();

  void _redraw() {
    if (mounted) setState(() {});
  }

  /// The height left for the sheet above the keyboard. Asked of the
  /// screen itself: the sheet is told there is no keyboard, having
  /// already moved out of its way.
  double get _room {
    final screen = MediaQueryData.fromView(View.of(context));
    return screen.size.height - screen.viewInsets.bottom - screen.padding.top;
  }

  /// An amount as the field holds it: no sign, the thousands marked
  /// off, cents in full.
  String _typed(int? minor) {
    if (minor == null) return '';
    final per = MoneyRepo.coin?.minorUnitsPerMajor ?? 100;
    final text = Cells.major(minor, per);
    final dot = text.indexOf('.');
    return FxPay.grouped(
      dot < 0 ? text : text.padRight(dot + 1 + Cells.decimals(per), '0'),
    );
  }

  void _setPartial(bool on) {
    setState(() {
      _partial = (on || _d.opening == null) && _scale != null;
      _fault = null;
      if (!_partial) _field.text = _typed(_d.opening);
    });
    if (_partial) {
      _focus.requestFocus();
      _field.selection = TextSelection(
        baseOffset: 0,
        extentOffset: _field.text.length,
      );
    } else {
      _focus.unfocus();
    }
  }

  Future<void> _pickDay() async {
    final now = fxNow();
    final picked = await pickDay(
      context,
      title: S.of(context).finPayDate,
      initial: _day,
      // Nothing is repaid before the loan was paid out.
      first: _d.loan.issued ?? DateTime(now.year - 1, now.month, now.day),
      last: now,
    );
    if (picked == null || !mounted) return;
    setState(() {
      _day = picked;
      _fault = null;
    });
  }

  void _review() {
    final now = fxNow();
    final scale = _scale;
    final basis = _d.basis;
    // The commas are the field's own marks for the thousands.
    final amount = !_partial
        ? basis.opening
        : scale == null
        ? null
        : FxPay.minor(_field.text.replaceAll(',', ''), scale);
    final fault = basis.opening == null && scale == null
        ? PayFault.unknownOwed
        : FxPay.check(
            amount: amount,
            owed: basis.owed,
            limit: basis.limit,
            paidAt: FxPay.paidAt(_day, now),
            now: now,
            fund: basis.fund != null,
            installment: basis.installment != null,
          );
    // A fault leaves the cursor where it is, to type the sum again.
    if (fault != null) return setState(() => _fault = fault);
    _focus.unfocus();
    setState(() {
      _amount = amount!;
      _fault = null;
      _stage = _Stage.confirm;
    });
  }

  Future<void> _send() async {
    // One tap, one payment: a second finds the first still going.
    if (_sending) return;
    setState(() => _sending = true);
    HapticFeedback.mediumImpact();
    final outcome = await LoanActions.pay(
      detail: _d,
      amount: _amount,
      paidAt: FxPay.paidAt(_day, fxNow()),
    );
    if (!mounted) return;
    // In, or found to be in already: either way the page behind reads
    // the loan again and says which.
    if (outcome.state == PayState.done || outcome.state == PayState.already) {
      return Navigator.pop(context, outcome.state);
    }
    setState(() {
      _sending = false;
      _outcome = outcome;
      _stage = _Stage.ended;
    });
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      // Not put away while the answer is awaited. Once a payment has
      // ended badly the sheet closes only with how it ended, whether by
      // its button, the dimmed page behind or the back button, so the
      // page under it always hears.
      canPop: !_sending && _stage != _Stage.ended,
      onPopInvokedWithResult: (popped, _) {
        final outcome = _outcome;
        if (popped || _stage != _Stage.ended || outcome == null) return;
        Navigator.pop(context, outcome.state);
      },
      child: AnimatedSize(
        duration: const Duration(milliseconds: 220),
        curve: Curves.easeOutCubic,
        alignment: Alignment.topCenter,
        child: switch (_stage) {
          _Stage.form => _form(context),
          _Stage.confirm => _confirm(context),
          _Stage.ended => _ended(context),
        },
      ),
    );
  }

  Widget _form(BuildContext context) {
    final d = Deck.of(context);
    final s = S.of(context);
    final loan = _d.loan;
    final step = _d.current;
    final now = fxNow();
    final count = loan.installments;
    final coin = MoneyRepo.coin;
    final sign = coin?.sign ?? '';
    final after = coin?.symbolAfter ?? false;
    final figure = TextStyle(
      fontSize: 34,
      height: 1.15,
      fontWeight: FontWeight.w600,
      letterSpacing: -1.1,
      color: d.ink,
      fontFeatures: const [FontFeature.tabularFigures()],
    );
    final signText = Text(sign, style: figure);
    final basis = _d.basis;
    final partPaid = step != null && (step.partial || _partial);
    final notes = [
      if (partPaid && basis.limit != null)
        s.finLeftOnInstallment(fxMoney(basis.limit)),
      if (basis.owed != null) s.finOwedOnLoan(fxMoney(basis.owed)),
    ];
    // While a sum is typed the keyboard takes half the screen. Who the
    // loan is to, and on the shortest phones the date, step aside so
    // the button stays in sight; they are back when the keyboard goes,
    // which a touch anywhere off the sum sees to.
    final room = _focus.hasFocus ? _room : double.infinity;
    final snug = room < 540, tight = room < 460;
    final scale = _scale;

    return SheetLayout(
      title: s.finRecordPayment,
      footer: _keep(DeckButton(label: s.finContinue, onPressed: _review)),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (!snug) ...[
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: sheetInset),
              child: LoanWho(
                loan: loan,
                line: [
                  if (step != null)
                    count != null && count > 0
                        ? s.finInstallmentOf(step.index, count)
                        : s.finInstallmentNo(step.index),
                  if (step?.due != null) s.finDueOn(fxDay(context, step!.due!)),
                ].join(' · '),
              ),
            ),
            const SizedBox(height: 16),
          ],
          _keep(
            AnimatedContainer(
              duration: const Duration(milliseconds: 180),
              padding: const EdgeInsets.fromLTRB(18, 14, 18, 16),
              decoration: BoxDecoration(
                color: d.sunk,
                borderRadius: BorderRadius.circular(18),
                // The edge says the sum can be typed over.
                border: Border.all(
                  color: _partial ? d.accent : d.sunk,
                  width: 1.5,
                ),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(s.finAmount, style: DeckText.label(d)),
                  const SizedBox(height: 6),
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.baseline,
                    textBaseline: TextBaseline.alphabetic,
                    children: [
                      if (sign.isNotEmpty && !after) ...[
                        signText,
                        SizedBox(width: sign.length > 1 ? 8 : 2),
                      ],
                      Expanded(
                        child: _partial && scale != null
                            ? DeckField(
                                controller: _field,
                                focusNode: _focus,
                                hint: '0',
                                style: figure,
                                autocorrect: false,
                                suggestions: false,
                                keyboardType:
                                    const TextInputType.numberWithOptions(
                                      decimal: true,
                                    ),
                                inputFormatters: [_Sum(Cells.decimals(scale))],
                                textInputAction: TextInputAction.done,
                                onChanged: (_) {
                                  if (_fault != null) {
                                    setState(() => _fault = null);
                                  }
                                },
                                onSubmitted: (_) => _review(),
                              )
                            : Text(
                                _field.text.isEmpty ? '–' : _field.text,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: figure,
                              ),
                      ),
                      if (sign.isNotEmpty && after) ...[
                        const SizedBox(width: 8),
                        signText,
                      ],
                    ],
                  ),
                  if (notes.isNotEmpty) ...[
                    const SizedBox(height: 8),
                    Text(
                      notes.join('\n'),
                      style: DeckText.small(d).copyWith(
                        height: 1.45,
                        fontFeatures: const [FontFeature.tabularFigures()],
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
          const SizedBox(height: 6),
          // The switch means nothing when there is no sum to depart from,
          // or none may be typed here.
          if (basis.opening != null && scale != null)
            _keep(
              LoanOption(
                title: s.finPartial,
                sub: s.finPartialSub,
                onTap: () => _setPartial(!_partial),
                trailing: DeckSwitch(value: _partial, onChanged: _setPartial),
              ),
            ),
          if (!tight)
            LoanOption(
              title: s.finPayDate,
              onTap: _pickDay,
              trailing: Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 8,
                ),
                decoration: BoxDecoration(
                  color: d.accentSoft,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Text(
                  sameDay(_day, now)
                      ? '${s.today} · ${fxDay(context, _day)}'
                      : fxDay(context, _day),
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                    color: d.onAccentSoft,
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                ),
              ),
            ),
          if (_fault != null)
            Padding(
              padding: const EdgeInsets.fromLTRB(sheetInset, 6, sheetInset, 0),
              child: Text(
                payFault(s, _fault!, basis),
                style: DeckText.small(
                  d,
                ).copyWith(color: fxRed(d), fontWeight: FontWeight.w500),
              ),
            ),
          const SizedBox(height: 2),
        ],
      ),
    );
  }

  /// A part of the form that belongs with the sum: touching it leaves
  /// the keyboard up. A touch anywhere else puts the keyboard away,
  /// which the number pad of an iPhone has no key for.
  Widget _keep(Widget child) =>
      TextFieldTapRegion(onTapOutside: (_) => _focus.unfocus(), child: child);

  Widget _confirm(BuildContext context) {
    final d = Deck.of(context);
    final s = S.of(context);
    final loan = _d.loan;
    final step = _d.current!;
    final amount = fxMoney(_amount);
    final date = fxDay(context, _day);
    return SheetLayout(
      title: s.finPayConfirmTitle,
      footer: SheetActions(
        primaryFlex: 2,
        secondary: DeckButton(
          label: s.back,
          kind: DeckButtonKind.quiet,
          onPressed: _sending
              ? null
              : () => setState(() => _stage = _Stage.form),
        ),
        primary: DeckButton(
          label: s.finRecordPayment,
          busy: _sending,
          onPressed: _send,
        ),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Container(
            padding: const EdgeInsets.fromLTRB(18, 16, 18, 16),
            decoration: BoxDecoration(
              color: d.sunk,
              borderRadius: BorderRadius.circular(18),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Figure(amount, size: 34),
                const SizedBox(height: 10),
                Text(
                  sameDay(_day, fxNow())
                      ? s.finPayConfirmToday(loan.borrower, date)
                      : s.finPayConfirm(loan.borrower, date),
                  style: DeckText.body(d).copyWith(fontSize: 16, height: 1.4),
                ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(sheetInset, 12, sheetInset, 4),
            child: Text(
              loan.vault.isEmpty
                  ? s.finPayConfirmNoteBare(step.index)
                  : s.finPayConfirmNote(step.index, loan.vault),
              style: DeckText.small(d).copyWith(height: 1.45),
            ),
          ),
        ],
      ),
    );
  }

  /// A payment that did not end with the server saying it is in.
  Widget _ended(BuildContext context) {
    final s = S.of(context);
    final outcome = _outcome!;
    return LoanEnded(
      outcome: outcome,
      unknown: (s.finPayUnknownTitle, s.finPayUnknown),
      refused: s.finPayRefusedTitle,
      moved: s.finPayMoved,
      unsent: s.finPayUnsent,
      unable: (s.finPayUnableTitle, s.finPayUnable),
      onClose: () => Navigator.pop(context, outcome.state),
    );
  }
}

/// How something sent for a loan ended, when it did not end with the
/// server saying yes: what happened, the reason in plain words where
/// the phone has them and in the server's own where it has not, and
/// one way on, back to the loan.
class LoanEnded extends StatelessWidget {
  const LoanEnded({
    super.key,
    required this.outcome,
    required this.unknown,
    required this.refused,
    required this.moved,
    required this.unsent,
    required this.unable,
    required this.onClose,
  });

  final PayOutcome outcome;

  /// The title and the words for an answer that never came.
  final (String, String) unknown;

  /// The title over a refusal.
  final String refused;
  final String moved;
  final String unsent;
  final (String, String) unable;
  final VoidCallback onClose;

  @override
  Widget build(BuildContext context) {
    final d = Deck.of(context);
    final s = S.of(context);
    // The phone's own words for the refusal; where it has none (an
    // older server gives only its reason) the server's are shown.
    final known = outcome.state == PayState.refused
        ? refusalWords(s, outcome.refusal, owed: outcome.owed)
        : null;
    final quoted = known == null ? outcome.error : '';
    final (title, words) = switch (outcome.state) {
      PayState.moved => (s.finPayMovedTitle, moved),
      PayState.unsent => (s.finPayUnsentTitle, unsent),
      PayState.unable => unable,
      PayState.refused => (
        refused,
        fxSentences(context, [
          if (known != null) known else if (quoted.isEmpty) s.finPayRefused,
          s.finCheckLoanFirst,
        ]),
      ),
      _ => unknown,
    };
    // Sent and not known to be in is the one to worry about.
    final grave =
        outcome.state == PayState.unknown || outcome.state == PayState.refused;
    return SheetLayout(
      footer: DeckButton(
        label: s.finCheckLoan,
        kind: DeckButtonKind.ink,
        onPressed: onClose,
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: sheetInset),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const SizedBox(height: 4),
            HueDisc(
              icon: Iconsax.info_circle_outline,
              hue: grave ? d.warm : d.muted,
              size: 44,
            ),
            const SizedBox(height: 14),
            Semantics(
              header: true,
              child: Text(
                title,
                style: DeckText.title(d).copyWith(fontSize: 20),
              ),
            ),
            if (quoted.isNotEmpty) ...[
              const SizedBox(height: 12),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
                decoration: BoxDecoration(
                  color: d.sunk,
                  borderRadius: BorderRadius.circular(14),
                ),
                // The server's own words, as it sent them.
                child: Text(
                  quoted,
                  style: DeckText.body(d).copyWith(fontSize: 14, height: 1.4),
                ),
              ),
            ],
            const SizedBox(height: 10),
            Text(
              words,
              style: DeckText.body(d).copyWith(color: d.muted, height: 1.45),
            ),
            const SizedBox(height: 6),
          ],
        ),
      ),
    );
  }
}

/// A choice in the sheet: what it is, a line about it, and its control.
class LoanOption extends StatelessWidget {
  const LoanOption({
    super.key,
    required this.title,
    this.sub,
    required this.trailing,
    required this.onTap,
  });

  final String title;
  final String? sub;
  final Widget trailing;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final d = Deck.of(context);
    return Tap(
      onTap: onTap,
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 56),
        child: Padding(
          padding: const EdgeInsets.symmetric(
            horizontal: sheetInset,
            vertical: 8,
          ),
          child: Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(title, style: DeckText.strong(d)),
                    if (sub != null) Text(sub!, style: DeckText.small(d)),
                  ],
                ),
              ),
              const SizedBox(width: 12),
              trailing,
            ],
          ),
        ),
      ),
    );
  }
}

/// Keeps the sum readable as it is typed: digits and one decimal
/// point, the thousands marked off.
class _Sum extends TextInputFormatter {
  _Sum(this.decimals);

  /// How many decimals the currency has.
  final int decimals;

  @override
  TextEditingValue formatEditUpdate(
    TextEditingValue oldValue,
    TextEditingValue newValue,
  ) {
    final got = FxPay.retype(
      was: oldValue.text,
      wasAt: oldValue.selection.start,
      now: newValue.text,
      at: newValue.selection.end,
      decimals: decimals,
    );
    if (got == null) return oldValue;
    return TextEditingValue(
      text: got.text,
      selection: TextSelection.collapsed(offset: got.caret),
    );
  }
}

class _ApproveSheet extends StatefulWidget {
  const _ApproveSheet({required this.loan});

  final Loan loan;

  @override
  State<_ApproveSheet> createState() => _ApproveSheetState();
}

class _ApproveSheetState extends State<_ApproveSheet> {
  bool _sending = false;

  Future<void> _send() async {
    if (_sending) return;
    setState(() => _sending = true);
    HapticFeedback.mediumImpact();
    final outcome = await LoanActions.approve(widget.loan);
    if (mounted) Navigator.pop(context, outcome);
  }

  @override
  Widget build(BuildContext context) {
    final d = Deck.of(context);
    final s = S.of(context);
    final loan = widget.loan;
    // What is being agreed to; the interest and the single installment
    // are on the page behind.
    final keep = {
      s.finPrincipal,
      s.finAnnualRate,
      s.finTerm,
      s.finInstallments,
    };
    final lines = [
      for (final line in loanTerms(context, loan))
        if (keep.contains(line.$1)) line,
      if (loan.amount != null) (s.finTotal, fxMoney(loan.amount)),
    ];
    return PopScope(
      canPop: !_sending,
      child: SheetLayout(
        title: s.finApproveTitle,
        footer: SheetActions(
          primaryFlex: 2,
          secondary: DeckButton(
            label: s.cancel,
            kind: DeckButtonKind.quiet,
            onPressed: _sending ? null : () => Navigator.pop(context),
          ),
          primary: DeckButton(
            label: s.approve,
            busy: _sending,
            onPressed: _send,
          ),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: sheetInset),
              child: LoanWho(loan: loan, line: loan.account),
            ),
            if (lines.isNotEmpty) ...[
              const SizedBox(height: 16),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 18,
                  vertical: 6,
                ),
                decoration: BoxDecoration(
                  color: d.sunk,
                  borderRadius: BorderRadius.circular(18),
                ),
                child: Column(
                  children: [
                    for (final (label, value) in lines)
                      Padding(
                        padding: const EdgeInsets.symmetric(vertical: 9),
                        child: Row(
                          children: [
                            Text(
                              label,
                              style: DeckText.body(d).copyWith(color: d.muted),
                            ),
                            const SizedBox(width: 16),
                            Expanded(
                              child: Text(
                                value,
                                textAlign: TextAlign.right,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: DeckText.strong(d).copyWith(
                                  fontFeatures: const [
                                    FontFeature.tabularFigures(),
                                  ],
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                  ],
                ),
              ),
            ],
            Padding(
              padding: const EdgeInsets.fromLTRB(sheetInset, 12, sheetInset, 4),
              child: Text(
                s.finApproveNote,
                style: DeckText.small(d).copyWith(height: 1.45),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
