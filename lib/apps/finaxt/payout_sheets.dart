// The three sheets that take an approved loan to its money: choosing
// the vault it comes from, taking (or waiving) each of its two fees,
// and paying it out. Like the repayment sheet, each says back what is
// about to happen before anything is sent, cannot be sent twice, and
// cannot be put away while the answer is awaited.
import 'package:elvendb/apps/finaxt/data.dart';
import 'package:elvendb/apps/finaxt/loan_actions.dart';
import 'package:elvendb/apps/finaxt/loan_sheets.dart';
import 'package:elvendb/apps/finaxt/money_parts.dart';
import 'package:elvendb/apps/finaxt/money_repo.dart';
import 'package:elvendb/l10n/l10n.dart';
import 'package:elvendb/ui/iconsax.dart';
import 'package:elvendb/ui/parts.dart';
import 'package:elvendb/ui/theme.dart';
import 'package:fluent_ui/fluent_ui.dart';
import 'package:flutter/services.dart';

/// Chooses the vault [detail]'s loan is paid out from. Null when the
/// sheet was put away with nothing chosen.
Future<VaultState?> chooseVault(BuildContext context, LoanDetail detail) =>
    deckSheet<VaultState>(
      context,
      raw: true,
      (_) => VaultSheet(detail: detail),
    );

/// How a fee's sheet ended: what became of it, and whether it was
/// waived rather than taken.
typedef FeeEnd = ({PayState state, bool waived});

/// Takes, or waives, [fee] of [detail]'s loan. Null when the person
/// put the sheet away before anything was sent.
Future<FeeEnd?> payFee(BuildContext context, LoanDetail detail, LoanFee fee) =>
    deckSheet<FeeEnd>(
      context,
      raw: true,
      (_) => FeeSheet(detail: detail, fee: fee),
    );

/// Pays [detail]'s loan out. Null when the person thought better of it.
Future<PayState?> disburseLoan(BuildContext context, LoanDetail detail) =>
    deckSheet<PayState>(
      context,
      raw: true,
      (_) => DisburseSheet(detail: detail),
    );

String feeName(S s, LoanFee fee) =>
    fee == LoanFee.processing ? s.finProcessingFee : s.finInsuranceFee;

/// A day as a sheet's date pill says it.
String _dayWords(BuildContext context, DateTime day) {
  final s = S.of(context);
  return sameDay(day, fxNow())
      ? '${s.today} · ${fxDay(context, day)}'
      : fxDay(context, day);
}

/// The pill a day is shown in, and tapped to change.
class _DayPill extends StatelessWidget {
  const _DayPill(this.day);

  final DateTime day;

  @override
  Widget build(BuildContext context) {
    final d = Deck.of(context);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: d.accentSoft,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Text(
        _dayWords(context, day),
        style: TextStyle(
          fontSize: 14,
          fontWeight: FontWeight.w600,
          color: d.onAccentSoft,
          fontFeatures: const [FontFeature.tabularFigures()],
        ),
      ),
    );
  }
}

/// A sum on the sheet's soft box: what it is, the figure, and what is
/// under it.
class _SumBox extends StatelessWidget {
  const _SumBox({required this.label, required this.sum, this.below});

  final String label;
  final int? sum;
  final Widget? below;

  @override
  Widget build(BuildContext context) {
    final d = Deck.of(context);
    return Container(
      padding: const EdgeInsets.fromLTRB(18, 14, 18, 16),
      decoration: BoxDecoration(
        color: d.sunk,
        borderRadius: BorderRadius.circular(18),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(label, style: DeckText.label(d)),
          const SizedBox(height: 6),
          // The figure changes when a fee is waived: one fades into
          // the other where it stands.
          AnimatedSwitcher(
            duration: const Duration(milliseconds: 180),
            layoutBuilder: (now, before) => Stack(
              alignment: AlignmentDirectional.centerStart,
              children: [...before, ?now],
            ),
            child: Figure(fxMoney(sum), key: ValueKey(sum), size: 34),
          ),
          ?below,
        ],
      ),
    );
  }
}

/// A line of red under a sheet's choices, saying what is in the way.
class _Fault extends StatelessWidget {
  const _Fault(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    final d = Deck.of(context);
    return Padding(
      padding: const EdgeInsets.fromLTRB(sheetInset, 8, sheetInset, 0),
      child: Text(
        text,
        style: DeckText.small(
          d,
        ).copyWith(color: fxRed(d), fontWeight: FontWeight.w500, height: 1.4),
      ),
    );
  }
}

/// The quiet words under a confirmation: where the money goes, and
/// that it cannot be taken back.
class _Note extends StatelessWidget {
  const _Note(this.text);

  final String text;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(sheetInset, 12, sheetInset, 4),
    child: Text(
      text,
      style: DeckText.small(Deck.of(context)).copyWith(height: 1.45),
    ),
  );
}

// ── the vault ─────────────────────────────────────────────────────

class VaultSheet extends StatefulWidget {
  const VaultSheet({super.key, required this.detail, this.vaults});

  final LoanDetail detail;

  /// The vaults to choose from, where they are already in hand; read
  /// from the server otherwise.
  final List<Vault>? vaults;

  @override
  State<VaultSheet> createState() => _VaultSheetState();
}

class _VaultSheetState extends State<VaultSheet> {
  late List<Vault>? _vaults = widget.vaults;
  bool _failed = false;

  /// The vault being saved; nothing else is taken meanwhile.
  String? _saving;

  @override
  void initState() {
    super.initState();
    if (_vaults == null) _load();
  }

  Future<void> _load() async {
    if (_failed) setState(() => _failed = false);
    try {
      final got = await MoneyRepo.vaultChoices();
      if (mounted) setState(() => _vaults = got);
    } catch (_) {
      if (mounted) setState(() => _failed = true);
    }
  }

  Future<void> _choose(Vault vault) async {
    if (_saving != null) return;
    // The one it already has: nothing to save.
    if (vault.id == widget.detail.payout?.basis.fund) {
      return Navigator.pop(context);
    }
    setState(() => _saving = vault.id);
    HapticFeedback.selectionClick();
    final ended = await LoanActions.chooseVault(
      detail: widget.detail,
      vaultId: vault.id,
    );
    if (mounted) Navigator.pop(context, ended);
  }

  @override
  Widget build(BuildContext context) {
    final d = Deck.of(context);
    final s = S.of(context);
    final basis = widget.detail.payout?.basis ?? const PayoutBasis();
    final vaults = _vaults;
    final Widget body;
    if (vaults == null) {
      body = _failed
          ? Padding(
              padding: const EdgeInsets.fromLTRB(0, 4, 0, 12),
              child: MoneyRetry(onRetry: _load),
            )
          : const SizedBox(height: 120, child: DeckLoading());
    } else if (vaults.isEmpty) {
      body = Padding(
        padding: const EdgeInsets.fromLTRB(sheetInset, 4, sheetInset, 20),
        child: Text(
          s.finNoVaults,
          style: DeckText.body(d).copyWith(color: d.muted),
        ),
      );
    } else {
      body = Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (final v in vaults)
            _VaultOption(
              vault: v,
              selected: v.id == basis.fund,
              short:
                  v.balance != null &&
                  basis.principal != null &&
                  v.balance! < basis.principal!,
              saving: _saving == v.id,
              onTap: _saving == null ? () => _choose(v) : null,
            ),
          const SizedBox(height: 6),
        ],
      );
    }
    return PopScope(
      canPop: _saving == null,
      child: SheetLayout(
        title: basis.fund == null ? s.finChooseVault : s.finChangeVault,
        subtitle: basis.principal == null
            ? null
            : s.finChooseVaultSub(fxMoney(basis.principal)),
        close: true,
        child: body,
      ),
    );
  }
}

/// One vault to choose: its name, what it holds, a word when that is
/// less than the loan, and a tick on the one the loan has now.
class _VaultOption extends StatelessWidget {
  const _VaultOption({
    required this.vault,
    required this.selected,
    required this.short,
    required this.saving,
    required this.onTap,
  });

  final Vault vault;
  final bool selected;
  final bool short;
  final bool saving;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final d = Deck.of(context);
    final s = S.of(context);
    return Semantics(
      button: true,
      selected: selected ? true : null,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 1),
        child: Tap(
          onTap: onTap,
          child: Container(
            constraints: const BoxConstraints(minHeight: 62),
            padding: const EdgeInsets.symmetric(
              horizontal: sheetInset,
              vertical: 9,
            ),
            decoration: BoxDecoration(
              color: selected ? d.sunk : null,
              borderRadius: BorderRadius.circular(16),
            ),
            child: Row(
              children: [
                HueDisc(
                  icon: Iconsax.strongbox_outline,
                  hue: fxHue(context),
                  size: 40,
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        vault.name,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: DeckText.body(d).copyWith(
                          fontSize: 16,
                          height: 1.3,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      if (vault.balance != null)
                        Text(
                          fxMoney(vault.balance),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: DeckText.small(d).copyWith(
                            fontFeatures: const [FontFeature.tabularFigures()],
                          ),
                        ),
                    ],
                  ),
                ),
                if (short) ...[
                  const SizedBox(width: 10),
                  DeckPill(
                    s.finVaultShort,
                    color: d.warmSoft,
                    onColor: d.onWarmSoft,
                  ),
                ],
                if (saving) ...[
                  const SizedBox(width: 12),
                  SizedBox(
                    width: 22,
                    height: 22,
                    child: DeckRing(strokeWidth: 2.4, color: d.muted),
                  ),
                ] else if (selected) ...[
                  const SizedBox(width: 12),
                  Container(
                    width: 22,
                    height: 22,
                    decoration: BoxDecoration(
                      color: d.accent,
                      shape: BoxShape.circle,
                    ),
                    child: Center(
                      child: MarkIcon(Mark.check, color: d.onAccent, size: 14),
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}

// ── a fee ─────────────────────────────────────────────────────────

enum _Stage { form, confirm, ended }

class FeeSheet extends StatefulWidget {
  const FeeSheet({super.key, required this.detail, required this.fee});

  final LoanDetail detail;
  final LoanFee fee;

  @override
  State<FeeSheet> createState() => _FeeSheetState();
}

class _FeeSheetState extends State<FeeSheet> {
  var _stage = _Stage.form;
  bool _sending = false;
  FeeFault? _fault;
  PayOutcome? _outcome;
  late DateTime _day = fxNow();

  Payout get _p => widget.detail.payout!;

  /// The fee comes to nothing, so it can only be waived.
  late final bool _zero = FxOut.zero(_p.basis, widget.fee);

  /// Let go rather than taken. A fee of nothing starts out so for
  /// whoever may waive.
  late bool _waived = _zero && _p.mayWaive;

  /// Nothing this person can do here: the fee is nothing and they may
  /// not waive.
  bool get _stuck => _zero && !_p.mayWaive;

  int get _sum => _waived ? 0 : _p.basis.fee(widget.fee) ?? 0;

  void _setWaived(bool on) {
    // A fee of nothing stays waived.
    if (_zero || !_p.mayWaive) return;
    setState(() {
      _waived = on;
      _fault = null;
    });
  }

  Future<void> _pickDay() async {
    final now = fxNow();
    final picked = await pickDay(
      context,
      title: S.of(context).finFeeDate,
      initial: _day,
      first: DateTime(now.year - 1, now.month, now.day),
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
    final fault = FxOut.feeFault(
      _p.basis,
      widget.fee,
      waived: _waived,
      mayWaive: _p.mayWaive,
      paidAt: FxPay.paidAt(_day, now),
      now: now,
    );
    if (fault != null) return setState(() => _fault = fault);
    setState(() {
      _fault = null;
      _stage = _Stage.confirm;
    });
  }

  Future<void> _send() async {
    // One tap, one fee: a second finds the first still going.
    if (_sending) return;
    setState(() => _sending = true);
    HapticFeedback.mediumImpact();
    final outcome = await LoanActions.fee(
      detail: widget.detail,
      fee: widget.fee,
      waived: _waived,
      paidAt: FxPay.paidAt(_day, fxNow()),
    );
    if (!mounted) return;
    if (outcome.state == PayState.done || outcome.state == PayState.already) {
      return Navigator.pop<FeeEnd>(context, (
        state: outcome.state,
        waived: _waived,
      ));
    }
    setState(() {
      _sending = false;
      _outcome = outcome;
      _stage = _Stage.ended;
    });
  }

  void _close() =>
      Navigator.pop<FeeEnd>(context, (state: _outcome!.state, waived: _waived));

  String _faultWords(S s, FeeFault fault) => switch (fault) {
    FeeFault.notApproved => s.finOutNotApproved,
    FeeFault.noVault => s.finOutVaultFirst,
    FeeFault.paid => s.finFeeAlreadyPaid,
    FeeFault.zero => s.finFeeZero,
    FeeFault.noWaiver => s.finNoWaiver,
    FeeFault.future => s.finOutFuture,
  };

  @override
  Widget build(BuildContext context) {
    return PopScope(
      // Not put away while the answer is awaited; once it has ended
      // badly the sheet closes only with how it ended, so the page
      // under it always hears.
      canPop: !_sending && _stage != _Stage.ended,
      onPopInvokedWithResult: (popped, _) {
        if (popped || _stage != _Stage.ended || _outcome == null) return;
        _close();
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
    final loan = widget.detail.loan;
    return SheetLayout(
      title: feeName(s, widget.fee),
      footer: _stuck
          ? DeckButton(
              label: s.close,
              kind: DeckButtonKind.quiet,
              onPressed: () => Navigator.pop(context),
            )
          : DeckButton(
              label: _waived ? s.finWaiveFee : s.finContinue,
              onPressed: _review,
            ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: sheetInset),
            child: LoanWho(loan: loan, line: loan.account),
          ),
          const SizedBox(height: 16),
          _SumBox(
            label: s.finAmount,
            sum: _sum,
            below: Padding(
              padding: const EdgeInsets.only(top: 8),
              child: Text(
                _waived || _stuck
                    ? s.finWaiveNote
                    : loan.vault.isEmpty
                    ? s.finVault
                    : s.finFeeInto(loan.vault),
                style: DeckText.small(d).copyWith(height: 1.45),
              ),
            ),
          ),
          const SizedBox(height: 6),
          if (_stuck)
            Padding(
              padding: const EdgeInsets.fromLTRB(sheetInset, 8, sheetInset, 6),
              child: Text(
                s.finFeeZero,
                style: DeckText.body(d).copyWith(color: d.muted, height: 1.45),
              ),
            )
          else ...[
            if (_p.mayWaive)
              LoanOption(
                title: s.finWaiveFee,
                sub: _zero ? s.finWaiveOnly : s.finWaiveSub,
                onTap: () => _setWaived(!_waived),
                trailing: DeckSwitch(value: _waived, onChanged: _setWaived),
              ),
            // A waiver is dated the moment the server books it.
            if (!_waived)
              LoanOption(
                title: s.finFeeDate,
                onTap: _pickDay,
                trailing: _DayPill(_day),
              ),
          ],
          if (_fault != null) _Fault(_faultWords(s, _fault!)),
          const SizedBox(height: 2),
        ],
      ),
    );
  }

  Widget _confirm(BuildContext context) {
    final d = Deck.of(context);
    final s = S.of(context);
    final loan = widget.detail.loan;
    final date = fxDay(context, _day);
    return SheetLayout(
      title: _waived ? s.finWaiveConfirmTitle : s.finFeeConfirmTitle,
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
          label: _waived ? s.finWaiveFee : s.finFeeRecord,
          busy: _sending,
          onPressed: _send,
        ),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _SumBox(
            label: feeName(s, widget.fee),
            sum: _sum,
            below: Padding(
              padding: const EdgeInsets.only(top: 10),
              child: Text(
                _waived
                    ? s.finWaiveConfirm(loan.borrower)
                    : sameDay(_day, fxNow())
                    ? s.finPayConfirmToday(loan.borrower, date)
                    : s.finPayConfirm(loan.borrower, date),
                style: DeckText.body(d).copyWith(fontSize: 16, height: 1.4),
              ),
            ),
          ),
          _Note(
            _waived
                ? s.finWaiveConfirmNote
                : s.finFeeConfirmNote(
                    loan.vault.isEmpty ? s.finVault : loan.vault,
                  ),
          ),
        ],
      ),
    );
  }

  Widget _ended(BuildContext context) {
    final s = S.of(context);
    return LoanEnded(
      outcome: _outcome!,
      unknown: (s.finFeeUnknownTitle, s.finFeeUnknown),
      refused: s.finOutRefusedTitle,
      moved: s.finOutMoved,
      unsent: s.finOutUnsent,
      unable: (s.finOutUnableTitle, s.finOutUnable),
      onClose: _close,
    );
  }
}

// ── the payout ────────────────────────────────────────────────────

enum _OutStage { form, confirm, done, ended }

class DisburseSheet extends StatefulWidget {
  const DisburseSheet({super.key, required this.detail});

  final LoanDetail detail;

  @override
  State<DisburseSheet> createState() => _DisburseSheetState();
}

class _DisburseSheetState extends State<DisburseSheet> {
  var _stage = _OutStage.form;
  bool _sending = false;
  PayOutcome? _outcome;
  late DateTime _day = fxNow();

  Payout get _p => widget.detail.payout!;

  /// What is in the way, as the loan stood when the sheet came up.
  PayoutFault? get _fault {
    final now = fxNow();
    return FxOut.fault(_p.basis, date: FxPay.paidAt(_day, now), now: now);
  }

  String get _vault {
    final name = widget.detail.loan.vault;
    return name.isEmpty ? S.of(context).finVault : name;
  }

  Future<void> _pickDay() async {
    final now = fxNow();
    final picked = await pickDay(
      context,
      title: S.of(context).finDisburseDate,
      initial: _day,
      first: DateTime(now.year - 1, now.month, now.day),
      last: now,
    );
    if (picked == null || !mounted) return;
    setState(() => _day = picked);
  }

  Future<void> _send() async {
    // One tap, one payout: a second finds the first still going.
    if (_sending) return;
    setState(() => _sending = true);
    HapticFeedback.mediumImpact();
    final outcome = await LoanActions.disburse(
      detail: widget.detail,
      date: FxPay.paidAt(_day, fxNow()),
    );
    if (!mounted) return;
    // Found paid out already: the page behind says so, calmly.
    if (outcome.state == PayState.already) {
      return Navigator.pop(context, PayState.already);
    }
    if (outcome.state == PayState.done) HapticFeedback.lightImpact();
    setState(() {
      _sending = false;
      _outcome = outcome;
      _stage = outcome.state == PayState.done
          ? _OutStage.done
          : _OutStage.ended;
    });
  }

  void _close() => Navigator.pop(context, _outcome!.state);

  String _faultWords(S s, PayoutFault fault) => switch (fault) {
    PayoutFault.notApproved => s.finOutNotApproved,
    PayoutFault.noVault => s.finOutVaultFirst,
    PayoutFault.processingUnpaid => s.finOutProcessingUnpaid,
    PayoutFault.insuranceUnpaid => s.finOutInsuranceUnpaid,
    PayoutFault.noPrincipal => s.finOutNoPrincipal,
    PayoutFault.vaultShort =>
      _p.balance == null
          ? s.finOutVaultShortBare
          : s.finOutVaultShort(
              _vault,
              fxMoney(_p.balance),
              fxMoney(_p.basis.principal),
            ),
    PayoutFault.future => s.finOutFuture,
  };

  @override
  Widget build(BuildContext context) {
    final over = _stage == _OutStage.done || _stage == _OutStage.ended;
    return PopScope(
      // Not put away while the answer is awaited; once there is one
      // the sheet closes only with it, however it is closed.
      canPop: !_sending && !over,
      onPopInvokedWithResult: (popped, _) {
        if (popped || !over || _outcome == null) return;
        _close();
      },
      child: AnimatedSize(
        duration: const Duration(milliseconds: 220),
        curve: Curves.easeOutCubic,
        alignment: Alignment.topCenter,
        child: switch (_stage) {
          _OutStage.form => _form(context),
          _OutStage.confirm => _confirm(context),
          _OutStage.done => _done(context),
          _OutStage.ended => _ended(context),
        },
      ),
    );
  }

  Widget _form(BuildContext context) {
    final d = Deck.of(context);
    final s = S.of(context);
    final loan = widget.detail.loan;
    final basis = _p.basis;
    final held = _p.balance;
    final fault = _fault;
    final after = held == null || basis.principal == null
        ? null
        : held - basis.principal!;
    final lines = [
      (s.finVault, _vault, null),
      if (held != null) (s.finOutBalanceNow, fxMoney(held), null),
      if (after != null)
        (s.finOutBalanceAfter, fxMoney(after), after < 0 ? fxRed(d) : null),
    ];
    return SheetLayout(
      title: s.finDisburseTitle,
      footer: DeckButton(
        label: s.finContinue,
        onPressed: fault == null
            ? () => setState(() => _stage = _OutStage.confirm)
            : null,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: sheetInset),
            child: LoanWho(loan: loan, line: loan.account),
          ),
          const SizedBox(height: 16),
          _SumBox(
            label: s.finPrincipal,
            sum: basis.principal,
            below: Column(
              children: [
                const SizedBox(height: 14),
                Container(
                  height: 1,
                  color: d.ink.withValues(alpha: d.isDark ? .12 : .08),
                ),
                const SizedBox(height: 6),
                for (final (label, value, hue) in lines)
                  Padding(
                    padding: const EdgeInsets.only(top: 8),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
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
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: DeckText.strong(d).copyWith(
                              color: hue,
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
          const SizedBox(height: 6),
          LoanOption(
            title: s.finDisburseDate,
            onTap: _pickDay,
            trailing: _DayPill(_day),
          ),
          if (fault != null) _Fault(_faultWords(s, fault)),
          const SizedBox(height: 2),
        ],
      ),
    );
  }

  Widget _confirm(BuildContext context) {
    final d = Deck.of(context);
    final s = S.of(context);
    final loan = widget.detail.loan;
    final date = fxDay(context, _day);
    return SheetLayout(
      title: s.finDisburseConfirmTitle,
      footer: SheetActions(
        primaryFlex: 2,
        secondary: DeckButton(
          label: s.back,
          kind: DeckButtonKind.quiet,
          onPressed: _sending
              ? null
              : () => setState(() => _stage = _OutStage.form),
        ),
        primary: DeckButton(
          label: s.finDisburse,
          busy: _sending,
          onPressed: _send,
        ),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _SumBox(
            label: s.finPrincipal,
            sum: _p.basis.principal,
            below: Padding(
              padding: const EdgeInsets.only(top: 10),
              child: Text(
                sameDay(_day, fxNow())
                    ? s.finDisburseConfirmToday(loan.borrower, date)
                    : s.finDisburseConfirm(loan.borrower, date),
                style: DeckText.body(d).copyWith(fontSize: 16, height: 1.4),
              ),
            ),
          ),
          _Note(
            loan.vault.isEmpty
                ? s.finDisburseConfirmNoteBare
                : s.finDisburseConfirmNote(loan.vault),
          ),
        ],
      ),
    );
  }

  /// The server said the loan is paid out.
  Widget _done(BuildContext context) {
    final d = Deck.of(context);
    final s = S.of(context);
    final loan = widget.detail.loan;
    final sum = fxMoney(_p.basis.principal);
    final count = _outcome?.installments ?? loan.installments;
    return SheetLayout(
      footer: DeckButton(
        label: s.done,
        kind: DeckButtonKind.ink,
        onPressed: _close,
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: sheetInset),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const SizedBox(height: 4),
            Container(
              width: 44,
              height: 44,
              decoration: BoxDecoration(
                color: d.accentSoft,
                shape: BoxShape.circle,
              ),
              child: Center(
                child: MarkIcon(Mark.check, color: d.onAccentSoft, size: 18),
              ),
            ),
            const SizedBox(height: 14),
            Semantics(
              header: true,
              child: Text(
                s.finDisbursedTitle,
                style: DeckText.title(d).copyWith(fontSize: 20),
              ),
            ),
            const SizedBox(height: 10),
            Text(
              fxSentences(context, [
                loan.vault.isEmpty
                    ? s.finDisbursedBodyBare(sum, loan.borrower)
                    : s.finDisbursedBody(sum, loan.vault, loan.borrower),
                count != null && count > 0
                    ? s.finDisbursedSchedule(count)
                    : s.finDisbursedPlain,
              ]),
              style: DeckText.body(d).copyWith(color: d.muted, height: 1.45),
            ),
            const SizedBox(height: 6),
          ],
        ),
      ),
    );
  }

  Widget _ended(BuildContext context) {
    final s = S.of(context);
    return LoanEnded(
      outcome: _outcome!,
      unknown: (s.finDisburseUnknownTitle, s.finDisburseUnknown),
      refused: s.finOutRefusedTitle,
      moved: s.finOutMoved,
      unsent: s.finOutUnsent,
      unable: (s.finOutUnableTitle, s.finOutUnable),
      onClose: _close,
    );
  }
}
