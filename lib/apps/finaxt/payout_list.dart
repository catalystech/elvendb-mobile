// What stands between an approved loan and its money, in the order it
// is done: the vault, the processing fee, the insurance fee. Each row
// says where it stands and opens the sheet that deals with it.
import 'package:elvendb/apps/finaxt/data.dart';
import 'package:elvendb/apps/finaxt/money_repo.dart';
import 'package:elvendb/base/flat.dart';
import 'package:elvendb/l10n/l10n.dart';
import 'package:elvendb/ui/iconsax.dart';
import 'package:elvendb/ui/parts.dart';
import 'package:elvendb/ui/theme.dart';
import 'package:fluent_ui/fluent_ui.dart';

/// What a step of the payout is called on the page's one button.
String payoutAction(S s, Payout payout, PayoutStep step) => switch (step) {
  PayoutStep.vault =>
    payout.basis.fund == null ? s.finChooseVault : s.finChangeVault,
  PayoutStep.processing => s.finPayProcessing,
  PayoutStep.insurance => s.finPayInsurance,
  PayoutStep.disburse => s.finDisburse,
};

/// What the page says in place of its button when the next step is not
/// this person's to take.
String payoutWaits(S s, Payout payout, PayoutStep step) => switch (step) {
  PayoutStep.vault => s.finOutNeedsVault,
  PayoutStep.processing || PayoutStep.insurance =>
    FxOut.zero(
          payout.basis,
          step == PayoutStep.processing
              ? LoanFee.processing
              : LoanFee.insurance,
        )
        ? s.finOutNeedsWaiver
        : s.finOutNeedsFee,
  PayoutStep.disburse => s.finOutNeedsDisburser,
};

class PayoutList extends StatelessWidget {
  const PayoutList({super.key, required this.payout, this.onStep});

  final Payout payout;

  /// Opens the sheet for a step; null while nothing may be opened (the
  /// loan is being read again).
  final ValueChanged<PayoutStep>? onStep;

  @override
  Widget build(BuildContext context) {
    final d = Deck.of(context);
    final s = S.of(context);
    final basis = payout.basis;
    final next = basis.next;
    final late = d.isDark ? const Color(0xFFFCA5A5) : const Color(0xFFB91C1C);

    Widget row(
      PayoutStep step, {
      required IconData icon,
      required String title,
      required String line,
      required bool done,
      Color? lineColor,
    }) {
      // Only a step this person can see through invites a tap: a fee
      // of zero waits quietly for someone who may waive it.
      final open = onStep != null && payout.can(step);
      return FlatRow(
        rule: step != PayoutStep.vault,
        onTap: open ? () => onStep!(step) : null,
        leading: _Mark(
          icon: icon,
          done: done,
          next: step == next && payout.can(step),
        ),
        trailing: open ? const FlatChevron() : null,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(title, style: FlatText.title(d)),
            const SizedBox(height: 1),
            Text(
              line,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: FlatText.sub(d).copyWith(color: lineColor),
            ),
          ],
        ),
      );
    }

    Widget fee(PayoutStep step, LoanFee fee, IconData icon, String title) {
      final paid = basis.paid(fee);
      final zero = FxOut.zero(basis, fee);
      final sum = fxMoney(basis.fee(fee) ?? 0);
      return row(
        step,
        icon: icon,
        title: title,
        done: paid,
        // A fee the server holds as paid and as nothing was let go.
        line: paid
            ? (zero ? s.finWaived : '$sum · ${s.finPaid}')
            : basis.fund == null
            ? '$sum · ${s.finOutVaultFirst}'
            : '$sum · ${zero ? s.finOutToWaive : s.finOutToPay}',
      );
    }

    final held = payout.balance;
    final name = payout.vault.isEmpty ? s.finVault : payout.vault;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        row(
          PayoutStep.vault,
          icon: Iconsax.strongbox_outline,
          title: s.finVault,
          done: basis.fund != null,
          line: basis.fund == null
              ? (payout.mayVault ? s.finOutVaultTodo : s.finOutVaultNone)
              : held == null
              ? name
              : '$name · '
                    '${basis.short ? s.finOutHoldsShort(fxMoney(held)) : s.finOutHolds(fxMoney(held))}',
          lineColor: basis.fund != null && held != null && basis.short
              ? late
              : null,
        ),
        fee(
          PayoutStep.processing,
          LoanFee.processing,
          Iconsax.receipt_item_outline,
          s.finProcessingFee,
        ),
        fee(
          PayoutStep.insurance,
          LoanFee.insurance,
          Iconsax.shield_tick_outline,
          s.finInsuranceFee,
        ),
      ],
    );
  }
}

/// Where a step stands, at the head of its row: a tick once it is
/// done, its own sign in ink when it is the one to do now, and the
/// same sign gone quiet while it waits its turn.
class _Mark extends StatelessWidget {
  const _Mark({required this.icon, required this.done, required this.next});

  final IconData icon;
  final bool done;
  final bool next;

  @override
  Widget build(BuildContext context) {
    final d = Deck.of(context);
    return AnimatedContainer(
      duration: const Duration(milliseconds: 220),
      width: FlatRow.tile,
      height: FlatRow.tile,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: done
            ? d.accentSoft
            : next
            ? d.ink
            : d.sunk,
        shape: BoxShape.circle,
      ),
      child: done
          ? MarkIcon(Mark.check, color: d.onAccentSoft, size: 16)
          : Icon(icon, size: 22, color: next ? d.ground : d.muted),
    );
  }
}
