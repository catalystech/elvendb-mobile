// The two things the phone may do to a loan: record a repayment, and
// approve one that is pending. Both touch real money, so each looks at
// the loan again just before it acts, acts once, and never tries again
// on its own.
import 'dart:async';
import 'dart:convert';

import 'package:elvendb/apis/core.dart';
import 'package:elvendb/apps/finaxt/data.dart';
import 'package:elvendb/apps/finaxt/keys.dart';
import 'package:elvendb/apps/finaxt/money_repo.dart';
import 'package:elvendb/config/environment.dart';
import 'package:elvendb/dev/demo.dart';
import 'package:elvendb/dev/demo_finaxt.dart';

/// How a payment ended.
enum PayState {
  /// The server said it is in.
  done,

  /// Not sent: the loan was looked at again and is not as it was
  /// (someone else paid on it, or it is no longer being repaid).
  moved,

  /// Not sent: the loan could not be looked at again just now.
  unsent,

  /// Not sent, and trying again will not help: who is paying, or what
  /// the request needs, cannot be read from the loan on the phone.
  unable,

  /// Sent, and the server said no.
  refused,

  /// Sent, and no answer that can be read came back. It may or may not
  /// have been recorded.
  unknown,
}

class PayOutcome {
  const PayOutcome(this.state, [this.error = '']);

  final PayState state;

  /// The server's own reason for refusing; empty when it gave none.
  final String error;
}

/// How an approval ended.
enum ApproveState {
  done,

  /// The loan is no longer pending: someone else got to it first.
  moved,

  /// This person may not approve it after all.
  denied,
  failed,
}

class LoanActions {
  LoanActions._();

  /// One write at a time, whatever the screen lets through.
  static bool _busy = false;

  /// How long the server gets to answer. Its own limit for a function
  /// that answers in the same call is shorter.
  static const _patience = Duration(seconds: 45);

  /// Records [amount] (minor units), paid at [paidAt], against the
  /// installment [detail] names as current.
  static Future<PayOutcome> pay({
    required LoanDetail detail,
    required int amount,
    required DateTime paidAt,
  }) async {
    if (_busy) return const PayOutcome(PayState.unsent);
    _busy = true;
    try {
      final outcome = await _pay(detail, amount, paidAt);
      // Anything that may have reached the server, or found the loan
      // changed, makes what the pages hold stale.
      final untouched =
          outcome.state == PayState.unsent || outcome.state == PayState.unable;
      if (!untouched) MoneyRepo.changed();
      return outcome;
    } finally {
      _busy = false;
    }
  }

  static Future<PayOutcome> _pay(
    LoanDetail detail,
    int amount,
    DateTime paidAt,
  ) async {
    // The loan once more, in case someone else has acted on it since
    // the page was read.
    final LoanDetail fresh;
    try {
      fresh = await MoneyRepo.loan(detail.loan.id);
    } catch (_) {
      return const PayOutcome(PayState.unsent);
    }
    if (fresh.scheduleFailed) return const PayOutcome(PayState.unsent);
    // What the person agreed to was measured against the first reading.
    // If any of it has moved (the installment, what is left on it, what
    // the loan owes, the vault), or the amount no longer fits, nothing
    // is sent and they look again.
    final holds = FxPay.holds(
      shown: detail.basis,
      fresh: fresh.basis,
      amount: amount,
      paidAt: paidAt,
      now: fxNow(),
      open: fresh.canPay,
    );
    final installment = fresh.basis.installment;
    if (!holds || installment == null) {
      return const PayOutcome(PayState.moved);
    }
    if (kDemo) {
      await Future<void>.delayed(const Duration(milliseconds: 1100));
      DemoFinaxt.pay(detail.loan.id, amount, paidAt);
      return const PayOutcome(PayState.done);
    }

    final row = fresh.loan.row;
    final me = Core.instance.current?.$id;
    final party = FxPay.party(
      row?.data[FxData.l('account')],
      typeKey: FxData.a('type'),
      individualKey: FxData.a('individual'),
      entityKey: FxData.a('entity'),
    );
    if (row == null || me == null || party == null) {
      return const PayOutcome(PayState.unable);
    }
    final String body;
    try {
      body = jsonEncode(
        FxPay.body(
          installId: Core.instance.central.getApp(Fx.appId).$id,
          loanId: row.$id,
          dbId: row.$databaseId,
          amount: amount,
          paidAt: paidAt,
          partyType: party.type,
          partyId: party.id,
          createdBy: me,
          installmentId: installment,
        ),
      );
    } catch (_) {
      return const PayOutcome(PayState.unable);
    }

    // From here the request may reach the server whatever comes back,
    // so every failure is "nobody knows" unless the server itself said
    // no. It is sent once.
    try {
      final res = await Core.instance.functions
          .createExecution(
            functionId: Environment.finaxtTransact,
            body: body,
            xasync: false,
          )
          .timeout(_patience);
      final reply = FxPay.reply(res.responseBody);
      if (reply == null) return const PayOutcome(PayState.unknown);
      return reply.ok
          ? const PayOutcome(PayState.done)
          : PayOutcome(PayState.refused, reply.error);
    } catch (_) {
      return const PayOutcome(PayState.unknown);
    }
  }

  /// Moves a pending loan to approved: the status column alone, as the
  /// desktop's Approve does (actions/loans.dart 208-212).
  static Future<ApproveState> approve(Loan loan) async {
    if (_busy) return ApproveState.failed;
    _busy = true;
    try {
      final outcome = await _approve(loan);
      // Even a write that seemed to fail may have landed.
      if (outcome != ApproveState.denied) MoneyRepo.changed();
      return outcome;
    } finally {
      _busy = false;
    }
  }

  static Future<ApproveState> _approve(Loan loan) async {
    if (kDemo) {
      await Future<void>.delayed(const Duration(milliseconds: 900));
      return DemoFinaxt.approve(loan.id)
          ? ApproveState.done
          : ApproveState.moved;
    }
    final status = FxData.l('status');
    final table = Fx.tableOrNull(Fx.loans);
    if (status == null || table == null) return ApproveState.failed;
    if (!Fx.may(Fx.approve)) return ApproveState.denied;
    try {
      // Read again just before writing: someone else may have approved,
      // or sent it back, since the page was read.
      final fresh = await FxData.loan(loan.id);
      if (FxData.text(fresh.data[status]) != 'pending') {
        return ApproveState.moved;
      }
      await Core.instance.tablesDB
          .updateRow(
            databaseId: Core.instance.db,
            tableId: table.$id,
            rowId: loan.id,
            data: {status: 'approved'},
          )
          .timeout(_patience);
      return ApproveState.done;
    } catch (_) {
      return ApproveState.failed;
    }
  }
}
