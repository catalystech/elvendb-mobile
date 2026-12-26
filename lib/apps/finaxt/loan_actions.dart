// What the phone may do to a loan: approve one that is pending; choose
// the vault of an approved one, take or waive its two fees and pay it
// out; record a repayment; and terminate it. All of it touches real
// money, so each looks at the loan again just before it acts, acts
// once, and never tries again on its own.
import 'dart:async';
import 'dart:convert';

import 'package:appwrite/appwrite.dart' show AppwriteException, ID;
import 'package:elvendb/apis/core.dart';
import 'package:elvendb/apps/finaxt/data.dart';
import 'package:elvendb/apps/finaxt/keys.dart';
import 'package:elvendb/apps/finaxt/money_repo.dart';
import 'package:elvendb/config/environment.dart';
import 'package:elvendb/dev/demo.dart';
import 'package:elvendb/dev/demo_finaxt.dart';
import 'package:elvendb/dev/demo_hr.dart';

/// How a payment, a fee or a payout ended.
enum PayState {
  /// The server said it is in.
  done,

  /// The server said it was in already: someone else did it, or an
  /// earlier try went through after all. Nothing is wrong.
  already,

  /// Not sent: the loan was looked at again and is not as it was
  /// (someone else acted on it, or it has moved on).
  moved,

  /// Not sent: the loan could not be looked at again just now.
  unsent,

  /// Not sent, and trying again will not help: who the loan is to, or
  /// what the request needs, cannot be read from the loan on the phone.
  unable,

  /// Sent, and the server said no.
  refused,

  /// Sent, and no answer that can be read came back. It may or may not
  /// have been recorded.
  unknown,
}

class PayOutcome {
  const PayOutcome(
    this.state, {
    this.error = '',
    this.refusal = Refusal.unknown,
    this.owed,
    this.installments,
  });

  /// What the server's answer comes to. No answer that can be read is
  /// "nobody knows"; a refusal that only says the thing is already so
  /// is not a failure.
  factory PayOutcome.of(FxReply? reply) {
    if (reply == null) return const PayOutcome(PayState.unknown);
    if (reply.ok) {
      return PayOutcome(PayState.done, installments: reply.installments);
    }
    final refusal = Refusal.of(reply.code);
    return PayOutcome(
      refusal.settled ? PayState.already : PayState.refused,
      error: reply.error,
      refusal: refusal,
      owed: reply.owed,
    );
  }

  final PayState state;

  /// The server's own reason for refusing; empty when it gave none.
  final String error;

  /// What the server filed its refusal under; unknown from a server
  /// that gives only its words.
  final Refusal refusal;

  /// What is in fact owed, when the server refused for paying more.
  final int? owed;

  /// How many installments a payout wrote, when the server said.
  final int? installments;

  /// Nothing reached the server, and nothing was found changed.
  bool get untouched => state == PayState.unsent || state == PayState.unable;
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

/// How choosing a vault ended.
enum VaultState {
  done,

  /// The loan is no longer waiting for a vault: it has moved on, or a
  /// fee has gone in.
  moved,

  /// This person may not choose it after all.
  denied,
  failed,
}

/// How terminating a loan ended.
enum EndState {
  done,

  /// Someone else terminated it first. Nothing is wrong.
  already,

  /// Not sent: the loan has been rejected or put away since.
  moved,

  /// This person may not terminate it after all.
  denied,

  /// Not sent: the loan could not be looked at again just now, or
  /// another write is still going.
  unsent,

  /// Sent, and the server said no.
  refused,

  /// Sent, and no answer came back; the loan read again does not say
  /// it is terminated, or could not be read.
  unknown,
}

class LoanActions {
  LoanActions._();

  /// One write at a time, whatever the screen lets through.
  static bool _busy = false;

  /// How long the server gets to answer. Its own limit for a function
  /// that answers in the same call is shorter.
  static const _patience = Duration(seconds: 45);

  /// The repayments nobody knows the end of, by the name each was sent
  /// under. Kept only while the app runs.
  static final _attempts = PayAttempts();

  /// Runs [act] alone, and tells the pages when what they hold may be
  /// stale: after anything that may have reached the server, or that
  /// found the loan changed.
  static Future<PayOutcome> _once(Future<PayOutcome> Function() act) async {
    if (_busy) return const PayOutcome(PayState.unsent);
    _busy = true;
    try {
      final outcome = await act();
      if (!outcome.untouched) MoneyRepo.changed();
      return outcome;
    } finally {
      _busy = false;
    }
  }

  /// Records [amount] (minor units), paid at [paidAt], against the
  /// installment [detail] names as current.
  static Future<PayOutcome> pay({
    required LoanDetail detail,
    required int amount,
    required DateTime paidAt,
  }) => _once(() => _pay(detail, amount, paidAt));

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

    final who = _who(fresh);
    if (who == null) return const PayOutcome(PayState.unable);
    // The name this attempt goes by. A try that nobody knows the end of
    // keeps its name, so the same payment sent again is booked once.
    final key = PayAttempts.key(
      loan: who.loanId,
      installment: installment,
      amount: amount,
      taken: fresh.basis.taken,
      left: fresh.basis.left,
    );
    final Map<String, dynamic> body;
    try {
      body = FxPay.body(
        installId: who.installId,
        loanId: who.loanId,
        dbId: who.dbId,
        amount: amount,
        paidAt: paidAt,
        partyType: who.type,
        partyId: who.id,
        createdBy: who.me,
        installmentId: installment,
        requestId: _attempts.nameFor(key, ID.unique),
      );
    } catch (_) {
      return const PayOutcome(PayState.unable);
    }
    final outcome = await _send(body);
    // An answer, yes or no, ends the attempt; silence leaves it open.
    if (outcome.state != PayState.unknown) _attempts.settle(who.loanId);
    return outcome;
  }

  /// Takes [fee] of [detail]'s loan into its vault, dated [paidAt], or
  /// lets it go when [waived].
  static Future<PayOutcome> fee({
    required LoanDetail detail,
    required LoanFee fee,
    required bool waived,
    required DateTime paidAt,
  }) => _once(() => _fee(detail, fee, waived, paidAt));

  static Future<PayOutcome> _fee(
    LoanDetail detail,
    LoanFee fee,
    bool waived,
    DateTime paidAt,
  ) async {
    final shown = detail.payout;
    if (shown == null) return const PayOutcome(PayState.moved);
    final LoanDetail fresh;
    try {
      fresh = await MoneyRepo.loan(detail.loan.id);
    } catch (_) {
      return const PayOutcome(PayState.unsent);
    }
    final now = fresh.payout;
    if (now == null ||
        !shown.basis.same(now.basis) ||
        !now.mayFee ||
        FxOut.feeFault(
              now.basis,
              fee,
              waived: waived,
              mayWaive: now.mayWaive,
              paidAt: paidAt,
              now: fxNow(),
            ) !=
            null) {
      return const PayOutcome(PayState.moved);
    }
    if (kDemo) {
      await Future<void>.delayed(const Duration(milliseconds: 1000));
      DemoFinaxt.payFee(detail.loan.id, fee, waived: waived);
      return const PayOutcome(PayState.done);
    }

    final who = _who(fresh);
    if (who == null) return const PayOutcome(PayState.unable);
    final Map<String, dynamic> body;
    try {
      body = FxPay.body(
        installId: who.installId,
        loanId: who.loanId,
        dbId: who.dbId,
        amount: waived ? null : now.basis.fee(fee),
        // A waiver is dated when the server books it.
        paidAt: waived ? null : paidAt,
        partyType: who.type,
        partyId: who.id,
        createdBy: who.me,
        mode: fee.name,
        waived: waived,
      );
    } catch (_) {
      return const PayOutcome(PayState.unable);
    }
    final outcome = await _send(body);
    if (outcome.state != PayState.unknown) return outcome;
    // Nobody knows: the loan is looked at once more, and says.
    final after = await _after(detail.loan.id);
    return after?.payout?.basis.paid(fee) == true
        ? const PayOutcome(PayState.done)
        : outcome;
  }

  /// Pays [detail]'s loan out on [date]: the principal leaves its
  /// vault and the server writes the schedule.
  static Future<PayOutcome> disburse({
    required LoanDetail detail,
    required DateTime date,
  }) => _once(() => _disburse(detail, date));

  static Future<PayOutcome> _disburse(LoanDetail detail, DateTime date) async {
    final shown = detail.payout;
    if (shown == null) return const PayOutcome(PayState.moved);
    final LoanDetail fresh;
    try {
      fresh = await MoneyRepo.loan(detail.loan.id);
    } catch (_) {
      return const PayOutcome(PayState.unsent);
    }
    final now = fresh.payout;
    // Approved still, the vault set, both fees in, and the vault
    // holding enough: all of it as the server has it this moment.
    if (now == null ||
        !shown.basis.same(now.basis) ||
        !now.mayDisburse ||
        FxOut.fault(now.basis, date: date, now: fxNow()) != null) {
      return const PayOutcome(PayState.moved);
    }
    if (kDemo) {
      await Future<void>.delayed(const Duration(milliseconds: 1400));
      return PayOutcome(
        PayState.done,
        installments: DemoFinaxt.disburse(detail.loan.id, date),
      );
    }

    final who = _who(fresh);
    if (who == null) return const PayOutcome(PayState.unable);
    final outcome = await _send(
      FxOut.body(
        installId: who.installId,
        loanId: who.loanId,
        dbId: who.dbId,
        date: date,
        partyType: who.type,
        partyId: who.id,
        createdBy: who.me,
      ),
    );
    if (outcome.state != PayState.unknown) return outcome;
    // No answer in time. It is not sent again: the loan is read once
    // more, and if it is being repaid the payout went through.
    final after = await _after(detail.loan.id);
    return after != null && Fx.active.contains(after.loan.status)
        ? PayOutcome(PayState.done, installments: after.schedule.length)
        : outcome;
  }

  /// The loan as it is after a request nobody heard back from; null
  /// when it cannot be read either.
  static Future<LoanDetail?> _after(String id) async {
    try {
      return await MoneyRepo.loan(id).timeout(_patience);
    } catch (_) {
      return null;
    }
  }

  /// What every request names: the app's install, the loan, who it is
  /// to and who is asking. Null when any of it cannot be read, and then
  /// nothing is sent.
  static ({
    String installId,
    String loanId,
    String dbId,
    String type,
    String id,
    String me,
  })?
  _who(LoanDetail fresh) {
    final row = fresh.loan.row;
    final me = Core.instance.current?.$id;
    final party = FxPay.party(
      row?.data[FxData.l('account')],
      typeKey: FxData.a('type'),
      individualKey: FxData.a('individual'),
      entityKey: FxData.a('entity'),
    );
    if (row == null || me == null || party == null) return null;
    try {
      return (
        installId: Core.instance.central.getApp(Fx.appId).$id,
        loanId: row.$id,
        dbId: row.$databaseId,
        type: party.type,
        id: party.id,
        me: me,
      );
    } catch (_) {
      return null;
    }
  }

  /// Sends [body] to the server, once. From here the request may reach
  /// it whatever comes back, so every failure is "nobody knows" unless
  /// the server itself said no.
  static Future<PayOutcome> _send(Map<String, dynamic> body) async {
    try {
      final res = await Core.instance.functions
          .createExecution(
            functionId: Environment.finaxtTransact,
            body: jsonEncode(body),
            xasync: false,
          )
          .timeout(_patience);
      return PayOutcome.of(FxPay.reply(res.responseBody));
    } catch (_) {
      return const PayOutcome(PayState.unknown);
    }
  }

  /// Sets the vault [detail]'s loan is paid out from: that one column
  /// alone, as the desktop's Select vault does (actions/loans.dart
  /// 232-252).
  static Future<VaultState> chooseVault({
    required LoanDetail detail,
    required String vaultId,
  }) async {
    if (_busy) return VaultState.failed;
    _busy = true;
    try {
      final outcome = await _chooseVault(detail, vaultId);
      // Even a write that seemed to fail may have landed.
      if (outcome != VaultState.denied) MoneyRepo.changed();
      return outcome;
    } finally {
      _busy = false;
    }
  }

  static Future<VaultState> _chooseVault(
    LoanDetail detail,
    String vaultId,
  ) async {
    try {
      // Read again just before writing: the loan may have been paid
      // out, or a fee taken into the vault it had, since the page was
      // read.
      final fresh = await MoneyRepo.loan(detail.loan.id);
      final now = fresh.payout;
      if (now == null || !now.basis.vaultOpen) return VaultState.moved;
      if (!now.mayVault) return VaultState.denied;
      if (kDemo) {
        await Future<void>.delayed(const Duration(milliseconds: 700));
        return DemoFinaxt.chooseVault(detail.loan.id, vaultId)
            ? VaultState.done
            : VaultState.moved;
      }
      final column = FxData.l('fund');
      final table = Fx.tableOrNull(Fx.loans);
      if (column == null || table == null) return VaultState.failed;
      await Core.instance.tablesDB
          .updateRow(
            databaseId: Core.instance.db,
            tableId: table.$id,
            rowId: detail.loan.id,
            data: {column: vaultId},
          )
          .timeout(_patience);
      return VaultState.done;
    } catch (_) {
      return VaultState.failed;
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

  /// What a loan read again as [status] says about terminating it: an
  /// ending when nothing is to be sent, null to go ahead.
  static EndState? endGuard(String status, {required bool terminator}) {
    if (!terminator) return EndState.denied;
    if (status == 'terminated') return EndState.already;
    if (FxPay.closed(status)) return EndState.moved;
    return null;
  }

  /// Terminates [loan]: its status alone, as the desktop's Terminate
  /// does. Money already paid out or collected stays where it is.
  static Future<EndState> terminate(Loan loan, {String reason = ''}) async {
    if (_busy) return EndState.unsent;
    _busy = true;
    try {
      final outcome = await _terminate(loan, reason);
      // Whatever came back, the loan may not be as the pages have it.
      if (outcome != EndState.unsent) MoneyRepo.changed();
      return outcome;
    } finally {
      _busy = false;
    }
  }

  static Future<EndState> _terminate(Loan loan, String reason) async {
    if (kDemo) {
      await Future<void>.delayed(const Duration(milliseconds: 1000));
      if (DemoHr.limited) return EndState.denied;
      return DemoFinaxt.terminate(loan.id) ? EndState.done : EndState.already;
    }
    final status = FxData.l('status');
    final table = Fx.tableOrNull(Fx.loans);
    if (status == null || table == null) return EndState.unsent;
    // Read again just before writing: someone else may have ended it
    // since the page was read.
    final String now;
    try {
      final fresh = await FxData.loan(loan.id).timeout(_patience);
      now = FxData.text(fresh.data[status]);
    } catch (_) {
      return EndState.unsent;
    }
    final stop = endGuard(now, terminator: Fx.may(Fx.terminate));
    if (stop != null) return stop;
    // The server ends it where it can: it also clears what was due and
    // keeps a record. One that cannot yet is given the status alone, as
    // the desktop does.
    final said = await _end(loan.id, reason);
    switch (said) {
      case 'done':
        return EndState.done;
      case 'already':
        return EndState.already;
      case 'moved':
        return EndState.moved;
      case 'denied':
        return EndState.denied;
      case 'refused':
        return EndState.refused;
      case null:
        return _ended(loan.id, status);
    }
    try {
      await Core.instance.tablesDB
          .updateRow(
            databaseId: Core.instance.db,
            tableId: table.$id,
            rowId: loan.id,
            data: FxPay.terminated(status),
          )
          .timeout(_patience);
      return EndState.done;
    } on AppwriteException catch (e) {
      if (e.code != null) return EndState.refused;
    } catch (_) {}
    return _ended(loan.id, status);
  }

  /// Asks the server to end the loan, once; null when no answer came.
  static Future<String?> _end(String loanId, String reason) async {
    final String installId;
    try {
      installId = Core.instance.central.getApp(Fx.appId).$id;
    } catch (_) {
      return 'old';
    }
    try {
      final res = await Core.instance.functions
          .createExecution(
            functionId: Environment.finaxtTransact,
            body: jsonEncode(
              FxPay.endBody(
                installId: installId,
                loanId: loanId,
                dbId: Core.instance.db,
                reason: reason,
              ),
            ),
            xasync: false,
          )
          .timeout(_patience);
      return FxPay.endOf(FxPay.reply(res.responseBody));
    } catch (_) {
      return null;
    }
  }

  /// No answer. It is not sent again: the loan is read once more, and
  /// says.
  static Future<EndState> _ended(String loanId, String status) async {
    try {
      final after = await FxData.loan(loanId).timeout(_patience);
      if (FxData.text(after.data[status]) == 'terminated') {
        return EndState.done;
      }
    } catch (_) {}
    return EndState.unknown;
  }
}
