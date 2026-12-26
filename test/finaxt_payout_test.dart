// The rules for taking an approved loan to its money: what the next
// step is and who may take it, the guards on a fee and on the payout,
// exactly what the server is asked, what its refusals come to, that a
// repayment tried again goes under the name it had, and how the demo's
// book moves. Then the checklist and the fee's sheet as a person sees
// them.
import 'dart:convert';

import 'package:elvendb/apps/finaxt/data.dart';
import 'package:elvendb/apps/finaxt/loan_actions.dart';
import 'package:elvendb/apps/finaxt/loan_sheets.dart';
import 'package:elvendb/apps/finaxt/money_repo.dart';
import 'package:elvendb/apps/finaxt/payout_list.dart';
import 'package:elvendb/apps/finaxt/payout_sheets.dart';
import 'package:elvendb/dev/demo_finaxt.dart';
import 'package:elvendb/dev/demo_hr.dart';
import 'package:elvendb/l10n/l10n.dart';
import 'package:elvendb/ui/theme.dart';
import 'package:fluent_ui/fluent_ui.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shadcn_ui/shadcn_ui.dart' show ShadApp, ShadAppBuilder;

PayoutBasis _basis({
  String status = 'approved',
  String? fund = 'v1',
  int? balance = 1000000,
  int? principal = 800000,
  int? processingFee = 8000,
  int? insurance = 4000,
  bool processingPaid = false,
  bool insurancePaid = false,
}) => PayoutBasis(
  status: status,
  fund: fund,
  balance: balance,
  principal: principal,
  processingFee: processingFee,
  insurance: insurance,
  processingPaid: processingPaid,
  insurancePaid: insurancePaid,
);

/// Someone who may do all of it, unless told otherwise.
Payout _payout(
  PayoutBasis basis, {
  bool mayVault = true,
  bool mayFee = true,
  bool mayWaive = true,
  bool mayDisburse = true,
}) => Payout(
  basis: basis,
  vault: basis.fund == null ? '' : 'Main vault',
  mayVault: mayVault,
  mayFee: mayFee,
  mayWaive: mayWaive,
  mayDisburse: mayDisburse,
);

LoanDetail _detail(Payout payout) => LoanDetail(
  loan: Loan(
    id: 'loan1',
    borrower: 'Ada Brooks',
    status: 'approved',
    account: 'Business loan 1187',
    principal: payout.basis.principal,
    vault: payout.vault,
    vaultId: payout.basis.fund,
  ),
  schedule: const [],
  payout: payout,
);

/// A sheet's inside, or a part of a page, on a phone's screen.
Widget _stage(Widget child, {String lang = 'en'}) => ShadApp.custom(
  theme: deckShadTheme(Brightness.light),
  appBuilder: (context) => FluentApp(
    theme: deckTheme(Brightness.light),
    locale: Locale(lang),
    supportedLocales: S.supportedLocales,
    localizationsDelegates: const [
      S.delegate,
      GlobalWidgetsLocalizations.delegate,
      FluentLocalizations.delegate,
    ],
    builder: (context, child) => ShadAppBuilder(child: child!),
    home: Builder(
      builder: (context) => ColoredBox(
        color: Deck.of(context).card,
        child: Align(
          alignment: Alignment.topCenter,
          child: Padding(padding: const EdgeInsets.all(20), child: child),
        ),
      ),
    ),
  ),
);

Future<void> _show(WidgetTester tester, Widget stage) async {
  tester.view.physicalSize = const Size(390, 844);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(stage);
  await tester.pumpAndSettle();
}

void main() {
  final now = DateTime(2026, 12, 23, 12);

  group('what comes next', () {
    test('the vault, the processing fee, the insurance fee, the payout', () {
      expect(_basis(fund: null).next, PayoutStep.vault);
      expect(_basis().next, PayoutStep.processing);
      expect(_basis(processingPaid: true).next, PayoutStep.insurance);
      expect(
        _basis(processingPaid: true, insurancePaid: true).next,
        PayoutStep.disburse,
      );
      // The insurance fee taken first leaves the processing fee next.
      expect(_basis(insurancePaid: true).next, PayoutStep.processing);
      // A loan that is not waiting for its money has no next step.
      expect(_basis(status: 'pending').next, isNull);
      expect(_basis(status: 'ongoing').next, isNull);
    });

    test('how far along it is', () {
      expect(_basis(fund: null).done, 0);
      expect(_basis().done, 1);
      expect(_basis(processingPaid: true).done, 2);
      expect(_basis(processingPaid: true, insurancePaid: true).done, 3);
    });

    test('the one thing to offer is the first this person can do', () {
      expect(_payout(_basis(fund: null)).todo, PayoutStep.vault);
      expect(_payout(_basis()).todo, PayoutStep.processing);
      final ready = _basis(processingPaid: true, insurancePaid: true);
      expect(_payout(ready).todo, PayoutStep.disburse);
      // Paying out is for those who hold the action.
      expect(_payout(ready, mayDisburse: false).todo, isNull);
      // No grant on the vault: nothing can begin, the fees wait for it.
      expect(_payout(_basis(fund: null), mayVault: false).todo, isNull);
      expect(
        _payout(_basis(fund: null), mayVault: false).left.first,
        PayoutStep.vault,
      );
      // A fee of nothing waits for someone who may waive; the other
      // fee can be taken meanwhile.
      final zero = _basis(processingFee: 0);
      expect(_payout(zero).todo, PayoutStep.processing);
      expect(_payout(zero, mayWaive: false).todo, PayoutStep.insurance);
      expect(
        _payout(
          _basis(processingFee: 0, insurance: null),
          mayWaive: false,
        ).todo,
        isNull,
      );
      // Its sheet still opens, to say why.
      expect(
        _payout(zero, mayWaive: false).opens(PayoutStep.processing),
        isTrue,
      );
      expect(
        _payout(zero, mayWaive: false).can(PayoutStep.processing),
        isFalse,
      );
      // Someone who may not take fees is offered none.
      expect(_payout(_basis(), mayFee: false).todo, isNull);
    });
  });

  group('the vault', () {
    test('chosen only while neither fee is paid, with the grant', () {
      bool may(PayoutBasis b, {bool grant = true}) =>
          FxOut.mayChooseVault(b, grant: grant);
      expect(may(_basis(fund: null)), isTrue);
      // It can be changed too, until a fee has gone into it.
      expect(may(_basis()), isTrue);
      expect(may(_basis(processingPaid: true)), isFalse);
      expect(may(_basis(insurancePaid: true)), isFalse);
      expect(may(_basis(fund: null), grant: false), isFalse);
      expect(may(_basis(status: 'pending', fund: null)), isFalse);
      expect(may(_basis(status: 'ongoing')), isFalse);
    });

    test('known to hold less than the loan', () {
      expect(_basis(balance: 799999).short, isTrue);
      expect(_basis(balance: 800000).short, isFalse);
      // A balance that cannot be read is not called short.
      expect(_basis(balance: null).short, isFalse);
    });
  });

  group('a fee', () {
    FeeFault? fault(
      PayoutBasis b, {
      LoanFee fee = LoanFee.processing,
      bool waived = false,
      bool mayWaive = false,
      DateTime? paidAt,
    }) => FxOut.feeFault(
      b,
      fee,
      waived: waived,
      mayWaive: mayWaive,
      paidAt: paidAt ?? now,
      now: now,
    );

    test('needs the loan approved, its vault set, and the fee unpaid', () {
      expect(fault(_basis()), isNull);
      expect(fault(_basis(status: 'ongoing')), FeeFault.notApproved);
      expect(fault(_basis(fund: null)), FeeFault.noVault);
      expect(fault(_basis(processingPaid: true)), FeeFault.paid);
      expect(
        fault(_basis(processingPaid: true), fee: LoanFee.insurance),
        isNull,
      );
      expect(fault(_basis(), paidAt: DateTime(2026, 12, 24)), FeeFault.future);
    });

    test('one that comes to nothing can only be waived', () {
      expect(fault(_basis(processingFee: 0)), FeeFault.zero);
      expect(fault(_basis(processingFee: null)), FeeFault.zero);
      expect(
        fault(_basis(processingFee: 0), waived: true, mayWaive: true),
        isNull,
      );
      expect(FxOut.zero(_basis(processingFee: 0), LoanFee.processing), isTrue);
      expect(FxOut.zero(_basis(), LoanFee.processing), isFalse);
    });

    test('waiving is for those who may, and still needs the vault', () {
      expect(fault(_basis(), waived: true, mayWaive: true), isNull);
      expect(fault(_basis(), waived: true), FeeFault.noWaiver);
      expect(
        fault(_basis(fund: null), waived: true, mayWaive: true),
        FeeFault.noVault,
      );
      // A waiver has no day to be wrong about.
      expect(
        fault(
          _basis(),
          waived: true,
          mayWaive: true,
          paidAt: DateTime(2026, 12, 24),
        ),
        isNull,
      );
    });

    test('is measured against nothing but itself', () {
      PayFault? check(int? amount, {bool waived = false, bool fund = true}) =>
          FxPay.check(
            amount: amount,
            owed: null,
            limit: null,
            paidAt: now,
            now: now,
            fund: fund,
            installment: false,
            fee: true,
            waived: waived,
          );
      expect(check(8000), isNull);
      expect(check(0), PayFault.notPositive);
      expect(check(null), PayFault.noAmount);
      expect(check(0, waived: true), isNull);
      expect(check(null, waived: true), isNull);
      expect(check(8000, fund: false), PayFault.noFund);
      expect(check(null, waived: true, fund: false), PayFault.noFund);
    });

    test('what the server is asked', () {
      Map<String, dynamic> body({bool waived = false}) => FxPay.body(
        installId: 'install1',
        loanId: 'loan1',
        dbId: 'db1',
        amount: waived ? null : 8000,
        paidAt: waived ? null : DateTime(2026, 12, 23, 10, 12),
        partyType: 'individuals',
        partyId: 'p1',
        createdBy: 'user1',
        mode: LoanFee.processing.name,
        waived: waived,
      );
      expect(
        jsonEncode(body()),
        '{"appInstallId":"install1","loanId":"loan1","dbId":"db1",'
        '"amount":8000,"paidAt":"2026-12-23T10:12:00.000",'
        '"mode":"processing","partyType":"individuals","partyId":"p1",'
        '"createdBy":"user1"}',
      );
      // Waived: no sum, no day, and the one word that says so.
      expect(
        jsonEncode(body(waived: true)),
        '{"appInstallId":"install1","loanId":"loan1","dbId":"db1",'
        '"mode":"processing","partyType":"individuals","partyId":"p1",'
        '"createdBy":"user1","waived":true}',
      );
      expect(LoanFee.insurance.name, 'insurance');
      // A fee names no installment and goes under no attempt's name.
      final named = FxPay.body(
        installId: 'i',
        loanId: 'l',
        dbId: 'd',
        amount: 1,
        paidAt: now,
        partyType: 'entities',
        partyId: 'f1',
        createdBy: 'u',
        mode: 'insurance',
        requestId: 'abcdefgh12345678',
      );
      expect(named.containsKey('requestId'), isFalse);
      expect(named.containsKey('currentInstallmentId'), isFalse);
      expect(named.containsKey('waived'), isFalse);
    });

    test('a request that makes no sense is never built', () {
      Map<String, dynamic> body({
        String mode = 'installment',
        String? installment,
        bool waived = false,
        int? amount = 5,
      }) => FxPay.body(
        installId: 'i',
        loanId: 'l',
        dbId: 'd',
        amount: amount,
        paidAt: now,
        partyType: 'individuals',
        partyId: 'p',
        createdBy: 'u',
        mode: mode,
        installmentId: installment,
        waived: waived,
      );
      // A repayment is not waived, and names its installment.
      expect(() => body(installment: 'i6', waived: true), throwsArgumentError);
      expect(() => body(), throwsArgumentError);
      expect(
        () => body(mode: 'processing', installment: 'i6'),
        throwsArgumentError,
      );
      // A payment with no sum is not a waiver by another name.
      expect(() => body(mode: 'processing', amount: null), throwsArgumentError);
    });
  });

  group('a repayment', () {
    Map<String, dynamic> body(String? name) => FxPay.body(
      installId: 'install1',
      loanId: 'loan1',
      dbId: 'db1',
      amount: 56489,
      paidAt: DateTime(2026, 12, 23, 10, 12),
      partyType: 'individuals',
      partyId: 'p1',
      createdBy: 'user1',
      installmentId: 'inst12',
      requestId: name,
    );

    test('goes under the name of its attempt', () {
      final sent = body('6769a1b2000c3d4e5f60');
      expect(sent['requestId'], '6769a1b2000c3d4e5f60');
      expect(sent['mode'], 'installment');
      expect(sent['currentInstallmentId'], 'inst12');
      // What is left on the installment, not the loan's installment.
      expect(sent['amount'], 56489);
      expect(sent.length, 11);
      expect(body(null).containsKey('requestId'), isFalse);
    });

    test('a name the server takes', () {
      // The kind the server's own ids are.
      expect(FxPay.requestIdFits('6769a1b2000c3d4e5f60'), isTrue);
      expect(FxPay.requestIdFits('a1234567'), isTrue);
      expect(FxPay.requestIdFits('a123456'), isFalse);
      expect(FxPay.requestIdFits('_1234567'), isFalse);
      expect(FxPay.requestIdFits('a' * 37), isFalse);
      expect(FxPay.requestIdFits('a123 4567'), isFalse);
    });

    test('tried again, it keeps its name; a new one gets a new name', () {
      final attempts = PayAttempts();
      var made = 0;
      String make() => 'name${++made}xxxx';
      String key({int amount = 56500, int? taken = 0, String loan = 'l1'}) =>
          PayAttempts.key(
            loan: loan,
            installment: 'i6',
            amount: amount,
            taken: taken,
            left: 56500,
          );

      final first = attempts.nameFor(key(), make);
      // No answer came, and the same payment is sent again.
      expect(attempts.nameFor(key(), make), first);
      expect(attempts.nameFor(key(), make), first);
      expect(made, 1);
      // Another sum, another loan, or an installment that has since
      // moved is another payment.
      expect(attempts.nameFor(key(amount: 20000), make), isNot(first));
      expect(attempts.nameFor(key(taken: 500), make), isNot(first));
      expect(attempts.nameFor(key(loan: 'l2'), make), isNot(first));
      expect(made, 4);

      // The server answered for the loan: its attempts are over, and
      // the next payment of the same sum is a new one.
      attempts.settle('l1');
      expect(attempts.open, 1);
      expect(attempts.nameFor(key(), make), isNot(first));
      // Another loan's stay open.
      expect(attempts.nameFor(key(loan: 'l2'), make), 'name4xxxx');
      // A loan whose id begins like another's is not swept up with it.
      attempts.nameFor(key(loan: 'l10'), make);
      attempts.settle('l1');
      expect(attempts.open, 2);
    });
  });

  group('the payout', () {
    final ready = _basis(processingPaid: true, insurancePaid: true);
    PayoutFault? fault(PayoutBasis b, {DateTime? date}) =>
        FxOut.fault(b, date: date ?? now, now: now);

    test('approved, vault set, both fees in, the vault holding enough', () {
      expect(fault(ready), isNull);
      expect(
        fault(
          _basis(status: 'ongoing', processingPaid: true, insurancePaid: true),
        ),
        PayoutFault.notApproved,
      );
      expect(
        fault(_basis(fund: null, processingPaid: true, insurancePaid: true)),
        PayoutFault.noVault,
      );
      expect(fault(_basis(insurancePaid: true)), PayoutFault.processingUnpaid);
      expect(fault(_basis(processingPaid: true)), PayoutFault.insuranceUnpaid);
      // The desktop names the insurance fee first.
      expect(fault(_basis()), PayoutFault.insuranceUnpaid);
      expect(
        fault(
          _basis(balance: 799999, processingPaid: true, insurancePaid: true),
        ),
        PayoutFault.vaultShort,
      );
      // To the last unit is enough.
      expect(
        fault(
          _basis(balance: 800000, processingPaid: true, insurancePaid: true),
        ),
        isNull,
      );
      // A balance the phone cannot read is the server's to judge.
      expect(
        fault(_basis(balance: null, processingPaid: true, insurancePaid: true)),
        isNull,
      );
      expect(
        fault(
          _basis(principal: null, processingPaid: true, insurancePaid: true),
        ),
        PayoutFault.noPrincipal,
      );
    });

    test('not on a day to come', () {
      expect(fault(ready, date: DateTime(2026, 12, 24)), PayoutFault.future);
      expect(fault(ready, date: DateTime(2026, 12, 1)), isNull);
    });

    test('what the server is asked: the date, and no sum', () {
      final body = FxOut.body(
        installId: 'install1',
        loanId: 'loan1',
        dbId: 'db1',
        date: DateTime(2026, 12, 20),
        partyType: 'entities',
        partyId: 'f1',
        createdBy: 'user1',
      );
      expect(
        jsonEncode(body),
        '{"appInstallId":"install1","loanId":"loan1","dbId":"db1",'
        '"mode":"disburse","dateIssued":"2026-12-20T00:00:00.000",'
        '"partyType":"entities","partyId":"f1","createdBy":"user1"}',
      );
      expect(body.containsKey('amount'), isFalse);
    });

    test('only the loan moving stops it, not the vault taking money', () {
      expect(ready.same(ready), isTrue);
      expect(
        ready.same(
          _basis(balance: 5, processingPaid: true, insurancePaid: true),
        ),
        isTrue,
      );
      expect(ready.same(_basis(processingPaid: true)), isFalse);
      expect(
        ready.same(
          _basis(fund: 'v2', processingPaid: true, insurancePaid: true),
        ),
        isFalse,
      );
      expect(
        ready.same(
          _basis(status: 'ongoing', processingPaid: true, insurancePaid: true),
        ),
        isFalse,
      );
      expect(
        ready.same(
          _basis(principal: 1, processingPaid: true, insurancePaid: true),
        ),
        isFalse,
      );
    });
  });

  group('what the server answers', () {
    const codes = {
      'bad_mode': Refusal.badRequest,
      'bad_request': Refusal.badRequest,
      'bad_amount': Refusal.badAmount,
      'not_waivable': Refusal.notWaivable,
      'no_vault': Refusal.noVault,
      'no_principal': Refusal.noPrincipal,
      'already_disbursed': Refusal.alreadyDisbursed,
      'not_approved': Refusal.notApproved,
      'insurance_unpaid': Refusal.insuranceUnpaid,
      'processing_unpaid': Refusal.processingUnpaid,
      'vault_short': Refusal.vaultShort,
      'fee_paid': Refusal.feePaid,
      'wrong_loan': Refusal.wrongLoan,
      'installment_paid': Refusal.installmentPaid,
      'overpayment': Refusal.overpayment,
      'request_reused': Refusal.requestReused,
      'not_allowed': Refusal.notAllowed,
      'wrong_workspace': Refusal.wrongWorkspace,
      'loan_closed': Refusal.loanClosed,
      'already_recorded': Refusal.alreadyRecorded,
      'failed': Refusal.failed,
    };

    test('every code it gives is known', () {
      codes.forEach((code, refusal) => expect(Refusal.of(code), refusal));
      // Each refusal the phone knows is one the server gives.
      expect({...codes.values, Refusal.unknown}, Refusal.values.toSet());
      // An older server gives none; a newer one may give another.
      expect(Refusal.of(''), Refusal.unknown);
      expect(Refusal.of('something_new'), Refusal.unknown);
    });

    test('four of them say it is already so', () {
      expect(
        {
          for (final r in Refusal.values)
            if (r.settled) r,
        },
        {
          Refusal.alreadyDisbursed,
          Refusal.alreadyRecorded,
          Refusal.feePaid,
          Refusal.installmentPaid,
        },
      );
    });

    test('every known refusal has plain words, in both languages', () {
      for (final lang in ['en', 'zh']) {
        final s = lookupS(Locale(lang));
        for (final r in Refusal.values) {
          final words = refusalWords(s, r);
          if (r == Refusal.unknown) {
            expect(words, isNull);
          } else {
            expect(words, isNotEmpty, reason: '$lang ${r.name}');
          }
        }
      }
      final s = lookupS(const Locale('en'));
      expect(
        refusalWords(s, Refusal.overpayment, owed: 56489),
        contains('564'),
      );
    });

    test('how each answer ends', () {
      PayOutcome of(String body) => PayOutcome.of(FxPay.reply(body));
      expect(of('{"ok":true,"transactionId":"t1"}').state, PayState.done);
      // An attempt the server already has is as good as any other yes.
      final again = FxPay.reply(
        '{"ok":true,"repeated":true,"transactionId":"t1"}',
      )!;
      expect(again.repeated, isTrue);
      expect(PayOutcome.of(again).state, PayState.done);
      final out = of(
        '{"ok":true,"disburseTransactionId":"t2","installmentCount":18}',
      );
      expect(out.state, PayState.done);
      expect(out.installments, 18);

      for (final code in [
        'already_disbursed',
        'already_recorded',
        'fee_paid',
        'installment_paid',
      ]) {
        expect(
          of('{"error":"x","code":"$code"}').state,
          PayState.already,
          reason: code,
        );
      }

      final over = of('{"error":"Too much","code":"overpayment","owed":56489}');
      expect(over.state, PayState.refused);
      expect(over.refusal, Refusal.overpayment);
      expect(over.owed, 56489);
      expect(over.error, 'Too much');

      // An older server: its words alone.
      final old = of('{"error":"Fund is closed"}');
      expect(old.state, PayState.refused);
      expect(old.refusal, Refusal.unknown);
      expect(old.error, 'Fund is closed');
      expect(of('{"ok":false}').state, PayState.refused);

      // No answer that can be read: nobody knows.
      expect(PayOutcome.of(null).state, PayState.unknown);
      expect(of('<html>504</html>').state, PayState.unknown);
      // Only a refusal that made no move leaves the page as it was.
      expect(const PayOutcome(PayState.unsent).untouched, isTrue);
      expect(const PayOutcome(PayState.unable).untouched, isTrue);
      expect(const PayOutcome(PayState.unknown).untouched, isFalse);
      expect(const PayOutcome(PayState.already).untouched, isFalse);
    });
  });

  group('the demo book', () {
    setUp(() {
      DemoFinaxt.reset();
      DemoHr.limited = false;
    });
    tearDown(() => DemoHr.limited = false);
    Vault vault(String id) =>
        DemoFinaxt.money(true).vaults!.firstWhere((v) => v.id == id);

    test('an approved loan starts with nothing done', () {
      final p = DemoFinaxt.loan('l10').payout!;
      expect(p.basis.fund, isNull);
      expect(p.basis.processingPaid, isFalse);
      expect(p.basis.insurancePaid, isFalse);
      expect(p.basis.processingFee, 80000);
      expect(p.basis.insurance, 40000);
      expect(p.todo, PayoutStep.vault);
      expect(DemoFinaxt.loan('l10').loan.vault, isEmpty);
      // A loan of any other state has no payout to speak of.
      expect(DemoFinaxt.loan('l12').payout, isNull);
      expect(DemoFinaxt.loan('l1').payout, isNull);
      // The book is as long as it was: three written out, eight made up.
      expect(DemoFinaxt.money(true).book!.of(LoanList.approved).length, 11);
    });

    test('a second has a processing fee of nothing', () {
      final p = DemoFinaxt.loan('l15').payout!;
      expect(p.basis.processingFee, 0);
      expect(p.basis.insurance, 15000);
      expect(FxOut.zero(p.basis, LoanFee.processing), isTrue);
    });

    test('the plain role neither waives nor pays out', () {
      expect(DemoFinaxt.loan('l10').payout!.mayWaive, isTrue);
      expect(DemoFinaxt.loan('l10').payout!.mayDisburse, isTrue);
      DemoHr.limited = true;
      final p = DemoFinaxt.loan('l10').payout!;
      expect(p.mayWaive, isFalse);
      expect(p.mayDisburse, isFalse);
      expect(p.mayVault, isTrue);
      expect(p.mayFee, isTrue);
    });

    test('vault, fees, payout: the money moves and the loan is repaid', () {
      final cash = vault('v1').balance!;
      expect(DemoFinaxt.chooseVault('l10', 'v2'), isTrue);
      // It can be changed while no fee has gone in.
      expect(DemoFinaxt.chooseVault('l10', 'v1'), isTrue);
      var d = DemoFinaxt.loan('l10');
      expect(d.payout!.basis.fund, 'v1');
      expect(d.payout!.basis.balance, cash);
      expect(d.loan.vault, '浦东营业部');
      expect(d.payout!.todo, PayoutStep.processing);

      DemoFinaxt.payFee('l10', LoanFee.processing);
      expect(vault('v1').balance, cash + 80000);
      // A fee is in: the vault stays where it is.
      expect(DemoFinaxt.chooseVault('l10', 'v2'), isFalse);
      expect(DemoFinaxt.loan('l10').payout!.todo, PayoutStep.insurance);

      // Waived: marked paid, nothing collected.
      DemoFinaxt.payFee('l10', LoanFee.insurance, waived: true);
      expect(vault('v1').balance, cash + 80000);
      d = DemoFinaxt.loan('l10');
      expect(d.payout!.basis.insurancePaid, isTrue);
      expect(d.payout!.basis.insurance, 0);
      expect(d.payout!.todo, PayoutStep.disburse);
      expect(FxOut.fault(d.payout!.basis, date: now, now: now), isNull);

      final active = vault('v1').activeLoans!;
      expect(DemoFinaxt.disburse('l10', now), 18);
      d = DemoFinaxt.loan('l10');
      expect(d.loan.status, 'ongoing');
      expect(d.payout, isNull);
      expect(d.loan.issued, DateTime(2026, 12, 23));
      expect(d.schedule.length, 18);
      expect(d.schedule.first.due, DateTime(2027, 1, 23));
      expect(d.schedule.every((i) => i.open), isTrue);
      expect(d.current!.index, 1);
      expect(d.canPay, isTrue);
      // What is offered is what is left on the installment.
      expect(d.opening, d.current!.balance);
      expect(vault('v1').balance, cash + 80000 - 8000000);
      expect(vault('v1').activeLoans, active + 1);
    });

    test('the last installment is offered at what is left of it', () {
      // The last one takes up the rounding, so it is not the loan's
      // installment, and that is what must be sent.
      final loan = DemoFinaxt.loan('l3');
      DemoFinaxt.pay('l3', loan.loan.installment!, now);
      final last = DemoFinaxt.loan('l3');
      expect(last.current!.index, 8);
      expect(last.opening, last.current!.balance);
      expect(last.opening, last.loan.balance);
    });
  });

  group('as a person sees it', () {
    testWidgets('nothing done: the vault first, the fees wait for it', (
      tester,
    ) async {
      final taken = <PayoutStep>[];
      await _show(
        tester,
        _stage(
          PayoutList(payout: _payout(_basis(fund: null)), onStep: taken.add),
        ),
      );
      expect(find.text('Vault'), findsOneWidget);
      expect(find.text('Choose where the money comes from'), findsOneWidget);
      expect(find.textContaining('Choose the vault first'), findsNWidgets(2));

      await tester.tap(find.text('Processing fee'));
      await tester.tap(find.text('Insurance fee'));
      expect(taken, isEmpty);
      await tester.tap(find.text('Vault'));
      expect(taken, [PayoutStep.vault]);
    });

    testWidgets('part done: what is paid, what is waived, what is next', (
      tester,
    ) async {
      final taken = <PayoutStep>[];
      await _show(
        tester,
        _stage(
          PayoutList(
            payout: _payout(
              _basis(processingFee: 0, processingPaid: true, balance: 700000),
            ),
            onStep: taken.add,
          ),
        ),
      );
      expect(find.textContaining('Main vault'), findsOneWidget);
      // The vault is short of the loan, and says so.
      expect(find.textContaining('less than the principal'), findsOneWidget);
      expect(find.text('Waived'), findsOneWidget);
      expect(find.textContaining('To pay'), findsOneWidget);
      // A fee is in: the vault is no longer to be changed.
      await tester.tap(find.text('Vault'));
      await tester.tap(find.text('Processing fee'));
      expect(taken, isEmpty);
      await tester.tap(find.text('Insurance fee'));
      expect(taken, [PayoutStep.insurance]);
    });

    testWidgets('waiving a fee shows nothing to pay and says so', (
      tester,
    ) async {
      await _show(
        tester,
        _stage(
          FeeSheet(detail: _detail(_payout(_basis())), fee: LoanFee.processing),
        ),
      );
      expect(find.text('Processing fee'), findsOneWidget);
      expect(find.text('80'), findsOneWidget);
      expect(find.text('Goes into Main vault'), findsOneWidget);
      expect(find.text('Continue'), findsOneWidget);
      expect(find.text('Payment date'), findsOneWidget);

      await tester.tap(find.text('Waive this fee'));
      await tester.pumpAndSettle();
      expect(find.text('0'), findsOneWidget);
      expect(find.text('80'), findsNothing);
      expect(find.text('Continue'), findsNothing);
      // The row and the button both say it now.
      expect(find.text('Waive this fee'), findsNWidgets(2));
      // A waiver is dated when it is booked.
      expect(find.text('Payment date'), findsNothing);

      await tester.tap(find.text('Waive this fee').last);
      await tester.pumpAndSettle();
      expect(find.text('Waive this fee?'), findsOneWidget);
      expect(find.textContaining('Not collected from Ada Brooks'), findsOne);
    });

    testWidgets('without the right there is no switch to waive with', (
      tester,
    ) async {
      await _show(
        tester,
        _stage(
          FeeSheet(
            detail: _detail(_payout(_basis(), mayWaive: false)),
            fee: LoanFee.insurance,
          ),
        ),
      );
      expect(find.text('Waive this fee'), findsNothing);
      expect(find.text('Continue'), findsOneWidget);
      await tester.tap(find.text('Continue'));
      await tester.pumpAndSettle();
      expect(find.text('Record this fee?'), findsOneWidget);
      expect(find.text('Record fee'), findsOneWidget);
    });

    testWidgets(
      'a fee of nothing: waived for who may, a dead end for the rest',
      (tester) async {
        final zero = _basis(processingFee: 0);
        await _show(
          tester,
          _stage(
            FeeSheet(detail: _detail(_payout(zero)), fee: LoanFee.processing),
          ),
        );
        // Waiver preselected, and it stays on.
        expect(find.text('Waive this fee'), findsNWidgets(2));
        await tester.tap(find.text('Waive this fee').first);
        await tester.pumpAndSettle();
        expect(find.text('Waive this fee'), findsNWidgets(2));
        expect(find.text('Continue'), findsNothing);

        await _show(
          tester,
          _stage(
            FeeSheet(
              key: const ValueKey('plain'),
              detail: _detail(_payout(zero, mayWaive: false)),
              fee: LoanFee.processing,
            ),
          ),
        );
        expect(
          find.text(
            'This fee is zero. Someone who may waive fees has to waive it.',
          ),
          findsOneWidget,
        );
        expect(find.text('Waive this fee'), findsNothing);
        expect(find.text('Continue'), findsNothing);
        expect(find.text('Close'), findsOneWidget);
      },
    );

    testWidgets('the payout says what it will do, and stops at a short vault', (
      tester,
    ) async {
      final ready = _basis(processingPaid: true, insurancePaid: true);
      await _show(
        tester,
        _stage(DisburseSheet(detail: _detail(_payout(ready)))),
      );
      expect(find.text('Disburse loan'), findsOneWidget);
      expect(find.text('8,000'), findsOneWidget);
      expect(find.text('Main vault'), findsOneWidget);
      // 10,000 in the vault, 2,000 left after.
      expect(find.text('10,000'), findsOneWidget);
      expect(find.text('2,000'), findsOneWidget);
      await tester.tap(find.text('Continue'));
      await tester.pumpAndSettle();
      expect(find.text('Disburse this loan?'), findsOneWidget);
      expect(
        find.textContaining('The money leaves Main vault'),
        findsOneWidget,
      );
      expect(find.text('Disburse'), findsOneWidget);

      await _show(
        tester,
        _stage(
          DisburseSheet(
            key: const ValueKey('short'),
            detail: _detail(
              _payout(
                _basis(
                  balance: 700000,
                  processingPaid: true,
                  insurancePaid: true,
                ),
              ),
            ),
          ),
        ),
      );
      expect(find.textContaining('less than the 8,000'), findsOneWidget);
      await tester.tap(find.text('Continue'));
      await tester.pumpAndSettle();
      // Nothing to confirm: the sheet has not moved on.
      expect(find.text('Disburse loan'), findsOneWidget);
    });

    testWidgets('Chinese reads the same steps', (tester) async {
      await _show(
        tester,
        _stage(PayoutList(payout: _payout(_basis())), lang: 'zh'),
      );
      expect(find.text('金库'), findsOneWidget);
      expect(find.text('手续费'), findsOneWidget);
      expect(find.text('保险费'), findsOneWidget);
      expect(find.textContaining('待收取'), findsNWidgets(2));
    });
  });
}
