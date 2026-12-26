// What else can be done to a loan, behind the button at the head of
// its page, and the one thing there is: terminating it. That ends the
// loan in the books and nothing more, and the sheet says so before it
// is done and how it ended after.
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

/// What the sheet of a loan's other actions was left with.
enum LoanMore { terminate }

/// Shows what else can be done to [loan]. Null when the person put the
/// sheet away.
Future<LoanMore?> loanMore(BuildContext context, Loan loan) {
  final s = S.of(context);
  return deckSheet<LoanMore>(
    context,
    title: loan.borrower,
    subtitle: [
      loanStatus(s, loan),
      if (loan.amount ?? loan.principal case final sum?) fxMoney(sum),
    ].join(' · '),
    leading: BorrowerDisc(loan: loan, size: 40),
    (context) => Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SheetOption(
          icon: Iconsax.close_circle_outline,
          title: s.finTerminate,
          subtitle: s.finTerminateSub,
          danger: true,
          onTap: () => Navigator.pop(context, LoanMore.terminate),
        ),
      ],
    ),
  );
}

/// Asks whether to terminate [loan], does it, and says how it ended.
/// Gives the ending, or null when the person thought better of it.
Future<EndState?> terminateLoan(BuildContext context, Loan loan) =>
    deckSheet<EndState>(context, raw: true, (_) => _EndSheet(loan: loan));

class _EndSheet extends StatefulWidget {
  const _EndSheet({required this.loan});

  final Loan loan;

  @override
  State<_EndSheet> createState() => _EndSheetState();
}

class _EndSheetState extends State<_EndSheet> {
  bool _sending = false;
  EndState? _ended;
  final _why = TextEditingController();

  @override
  void dispose() {
    _why.dispose();
    super.dispose();
  }

  Future<void> _send() async {
    if (_sending) return;
    setState(() => _sending = true);
    HapticFeedback.mediumImpact();
    final outcome = await LoanActions.terminate(widget.loan, reason: _why.text);
    if (mounted) {
      setState(() {
        _sending = false;
        _ended = outcome;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final d = Deck.of(context);
    final s = S.of(context);
    final loan = widget.loan;
    final ended = _ended;
    if (ended != null) {
      final (title, words) = switch (ended) {
        EndState.done => (s.finTerminatedTitle, s.finTerminatedNote),
        EndState.already => (s.finTerminateAlreadyTitle, s.finTerminateAlready),
        EndState.moved => (s.finPayMovedTitle, s.finTerminateMoved),
        EndState.denied => (s.finTerminateDeniedTitle, s.finTerminateDenied),
        EndState.unsent => (s.finPayUnsentTitle, s.finTerminateUnsent),
        EndState.refused => (s.finTerminateRefusedTitle, s.finTerminateRefused),
        EndState.unknown => (s.finTerminateUnknownTitle, s.finTerminateUnknown),
      };
      final settled = ended == EndState.done || ended == EndState.already;
      // Sent and not known to be in is the one to worry about.
      final grave = ended == EndState.unknown || ended == EndState.refused;
      return SheetLayout(
        footer: DeckButton(
          label: settled ? s.done : s.finCheckLoan,
          kind: DeckButtonKind.ink,
          onPressed: () => Navigator.pop(context, ended),
        ),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: sheetInset),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const SizedBox(height: 4),
              HueDisc(
                icon: settled
                    ? Iconsax.tick_circle_outline
                    : Iconsax.info_circle_outline,
                hue: settled
                    ? d.ink
                    : grave
                    ? d.warm
                    : d.muted,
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

    Widget point(IconData icon, String text) => Padding(
      padding: const EdgeInsets.symmetric(vertical: 9),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.only(top: 1),
            child: Icon(icon, size: 20, color: d.muted),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Text(text, style: DeckText.body(d).copyWith(height: 1.4)),
          ),
        ],
      ),
    );

    return PopScope(
      canPop: !_sending,
      child: SheetLayout(
        title: s.finTerminateTitle,
        footer: SheetActions(
          primaryFlex: 2,
          secondary: DeckButton(
            label: s.cancel,
            kind: DeckButtonKind.quiet,
            onPressed: _sending ? null : () => Navigator.pop(context),
          ),
          primary: DeckButton(
            label: s.finTerminateDo,
            kind: DeckButtonKind.danger,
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
              child: LoanWho(
                loan: loan,
                line: [
                  loanStatus(s, loan),
                  if (loan.account.isNotEmpty) loan.account,
                ].join(' · '),
              ),
            ),
            const SizedBox(height: 14),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 5),
              decoration: BoxDecoration(
                color: d.sunk,
                borderRadius: BorderRadius.circular(18),
              ),
              child: Column(
                children: [
                  point(Iconsax.close_circle_outline, s.finTerminateEnds),
                  Container(height: 1, color: d.faint),
                  point(Iconsax.dollar_circle_outline, s.finTerminateKeeps),
                  Container(height: 1, color: d.faint),
                  point(Iconsax.calendar_1_outline, s.finTerminateFinal),
                ],
              ),
            ),
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 13),
              decoration: BoxDecoration(
                color: d.sunk,
                borderRadius: BorderRadius.circular(16),
              ),
              child: DeckField(
                controller: _why,
                hint: s.finTerminateWhy,
                maxLength: 200,
                textInputAction: TextInputAction.done,
              ),
            ),
            const SizedBox(height: 6),
          ],
        ),
      ),
    );
  }
}
