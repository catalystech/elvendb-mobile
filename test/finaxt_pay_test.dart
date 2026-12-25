// The rules for the two things the phone may do to a loan: what a
// repayment may be, exactly what the server is asked, who may pay and
// who may approve, and how the demo's book moves when it is paid on.
import 'dart:convert';

import 'package:elvendb/apps/finaxt/data.dart';
import 'package:elvendb/apps/finaxt/money_repo.dart';
import 'package:elvendb/dev/demo_finaxt.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final now = DateTime(2026, 12, 23, 12);

  PayFault? check(
    int? amount, {
    int? owed = 100000,
    int? limit = 100000,
    DateTime? paidAt,
    bool fund = true,
    bool installment = true,
  }) => FxPay.check(
    amount: amount,
    owed: owed,
    limit: limit,
    paidAt: paidAt ?? now,
    now: now,
    fund: fund,
    installment: installment,
  );

  test('an amount: more than nothing, no more than is owed', () {
    expect(check(56500), isNull);
    expect(check(1), isNull);
    // All that is left may be paid, to the last unit.
    expect(check(100000), isNull);
    expect(check(100001), PayFault.overOwed);
    expect(check(0), PayFault.notPositive);
    expect(check(-500), PayFault.notPositive);
    expect(check(null), PayFault.noAmount);
    // A loan with nothing left takes nothing.
    expect(check(1, owed: 0), PayFault.overOwed);
    // What is owed cannot be read: the amount cannot be checked.
    expect(check(56500, owed: null), PayFault.unknownOwed);
    expect(check(56500, limit: null), PayFault.unknownOwed);
  });

  test('no more than is left on the installment it goes to', () {
    // 565.00 a time, 3,955.00 still owed on the loan.
    PayFault? on(int amount, {int limit = 56500, int owed = 395500}) =>
        check(amount, owed: owed, limit: limit);
    expect(on(56500), isNull);
    expect(on(20000), isNull);
    expect(on(56501), PayFault.overInstallment);
    expect(on(395500), PayFault.overInstallment);
    expect(on(999999), PayFault.overInstallment);
    // Part paid already: what is left of it is the most.
    expect(on(6500, limit: 6500), isNull);
    expect(on(6501, limit: 6500), PayFault.overInstallment);
    // The last one, where the loan owes less than the installment
    // says: the fault names the nearer limit.
    expect(on(56000, owed: 56000), isNull);
    expect(on(56500, owed: 56000), PayFault.overOwed);
    expect(on(56500, limit: 56500, owed: 56500), isNull);
    expect(on(56501, limit: 56500, owed: 56500), PayFault.overOwed);
  });

  test('what is left on the installment', () {
    // Its own row says; one with nothing written on it is taken at
    // what the amount starts at.
    expect(const PayBasis(left: 6500, opening: 56500).limit, 6500);
    expect(const PayBasis(opening: 56500).limit, 56500);
    expect(const PayBasis().limit, isNull);
  });

  group('the loan is read again before a payment is sent', () {
    const shown = PayBasis(
      installment: 'i6',
      fund: 'v1',
      opening: 56500,
      owed: 395500,
      left: 56500,
      taken: 0,
    );
    bool holds(
      PayBasis fresh, {
      int amount = 56500,
      bool open = true,
      DateTime? paidAt,
      PayBasis was = shown,
    }) => FxPay.holds(
      shown: was,
      fresh: fresh,
      amount: amount,
      paidAt: paidAt ?? now,
      now: now,
      open: open,
    );
    PayBasis read({
      String? installment = 'i6',
      String? fund = 'v1',
      int? opening = 56500,
      int? owed = 395500,
      int? left = 56500,
      int? taken = 0,
    }) => PayBasis(
      installment: installment,
      fund: fund,
      opening: opening,
      owed: owed,
      left: left,
      taken: taken,
    );

    test('nothing has moved: it goes', () {
      expect(holds(read()), isTrue);
      expect(holds(read(), amount: 20000), isTrue);
    });

    test('a colleague paid part of the same installment: it does not', () {
      // 500.00 came in elsewhere. The installment is the same one, so
      // its id alone would let 565.00 through against 65.00 left.
      final fresh = read(opening: 6500, owed: 345500, left: 6500, taken: 50000);
      expect(holds(fresh), isFalse);
      // Not even a sum that would still fit: the person agreed to it
      // looking at other figures.
      expect(holds(fresh, amount: 5000), isFalse);
    });

    test('any one figure moving stops it', () {
      expect(holds(read(installment: 'i7')), isFalse);
      expect(holds(read(installment: null)), isFalse);
      expect(holds(read(fund: 'v2')), isFalse);
      expect(holds(read(fund: null)), isFalse);
      expect(holds(read(opening: 56000)), isFalse);
      expect(holds(read(owed: 395000)), isFalse);
      expect(holds(read(owed: null)), isFalse);
      expect(holds(read(left: 56000)), isFalse);
      expect(holds(read(taken: 500)), isFalse);
      expect(holds(read(taken: null)), isFalse);
    });

    test('the loan is no longer being repaid, or the sum does not fit', () {
      expect(holds(read(), open: false), isFalse);
      expect(holds(read(), amount: 56501), isFalse);
      expect(holds(read(), amount: 0), isFalse);
      expect(holds(read(), paidAt: DateTime(2026, 12, 24)), isFalse);
      // Figures that never could be checked stay unchecked.
      const blind = PayBasis(installment: 'i6', fund: 'v1', opening: 56500);
      expect(holds(blind, was: blind), isFalse);
      const none = PayBasis(fund: 'v1', opening: 56500, owed: 1, left: 1);
      expect(holds(none, was: none, amount: 1), isFalse);
    });
  });

  test('a typed amount is read digit by digit, never rounded', () {
    // Two decimals.
    expect(FxPay.minor('1500', 100), 150000);
    expect(FxPay.minor('1500.5', 100), 150050);
    expect(FxPay.minor('1500.50', 100), 150050);
    expect(FxPay.minor('0.07', 100), 7);
    expect(FxPay.minor('10.', 100), 1000);
    expect(FxPay.minor(' 565 ', 100), 56500);
    // A comma is the decimal mark, whatever it looks like.
    expect(FxPay.minor('12,5', 100), 1250);
    expect(FxPay.minor('1,50', 100), 150);
    // More decimals than the currency has is not an amount.
    expect(FxPay.minor('10.005', 100), isNull);
    expect(FxPay.minor('1,500', 100), isNull);
    // None.
    expect(FxPay.minor('1500', 1), 1500);
    expect(FxPay.minor('1500.', 1), 1500);
    expect(FxPay.minor('1500.5', 1), isNull);
    expect(FxPay.minor('1,5', 1), isNull);
    // Three: "1,500" is one and a half, not fifteen hundred.
    expect(FxPay.minor('1,500', 1000), 1500);
    expect(FxPay.minor('1.500', 1000), 1500);
    expect(FxPay.minor('1500', 1000), 1500000);
    expect(FxPay.minor('0.001', 1000), 1);
    expect(FxPay.minor('1.0005', 1000), isNull);
    // Sums a fraction would get wrong come out to the unit.
    expect(FxPay.minor('1.15', 100), 115);
    expect(FxPay.minor('4.35', 100), 435);
    expect(FxPay.minor('999999999999.99', 100), 99999999999999);
    // Not an amount at all.
    for (final text in [
      '',
      '.',
      '.5',
      '1.2.3',
      '1,2,3',
      '1,250.75',
      '-5',
      '+5',
      '1e3',
      '12a',
      '1 000',
      '1234567890123',
    ]) {
      expect(FxPay.minor(text, 100), isNull, reason: text);
    }
    // A scale that is not a power of ten is not guessed at.
    expect(FxPay.minor('5', 0), isNull);
    expect(FxPay.minor('5', 60), isNull);
  });

  test('the thousands are marked off', () {
    expect(FxPay.grouped('1400'), '1,400');
    expect(FxPay.grouped('1440000.50'), '1,440,000.50');
    expect(FxPay.grouped('999'), '999');
    expect(FxPay.grouped('1000.'), '1,000.');
    expect(FxPay.grouped(''), '');
  });

  group('the amount as it is typed', () {
    // The field after one edit: `|` is the cursor.
    String? edit(String was, String now, {int decimals = 2}) {
      final got = FxPay.retype(
        was: was.replaceAll('|', ''),
        wasAt: was.indexOf('|'),
        now: now.replaceAll('|', ''),
        at: now.indexOf('|'),
        decimals: decimals,
      );
      if (got == null) return null;
      return '${got.text.substring(0, got.caret)}|'
          '${got.text.substring(got.caret)}';
    }

    test('digits group as they come, the cursor keeping its place', () {
      expect(edit('|', '1|'), '1|');
      expect(edit('999|', '9999|'), '9,999|');
      expect(edit('99,999|', '99,9995|'), '999,995|');
      expect(edit('9|9,999', '95|9,999'), '95|9,999');
      expect(edit('|1,000', '5|1,000'), '5|1,000');
      expect(edit('1,000|', '1,00|'), '100|');
      expect(edit('1,|000', '1|000'), '1|,000');
      expect(edit('1,234.5|', '1,234.56|'), '1,234.56|');
      expect(edit('1|', '|'), '|');
    });

    test('one decimal mark; a typed comma is one', () {
      expect(edit('12|', '12.|'), '12.|');
      expect(edit('12|', '12,|'), '12.|');
      expect(edit('1,234|', '1,234,|'), '1,234.|');
      expect(edit('|', '.|'), '0.|');
      expect(edit('|', ',|'), '0.|');
      expect(edit('12.5|', '12.5.|'), isNull);
      expect(edit('12.5|', '12.5,|'), isNull);
      // In the middle: what follows becomes the decimals, if it fits.
      expect(edit('1|25', '1.|25'), '1.|25');
      expect(edit('1|,250', '1,|,250'), isNull);
    });

    test('no more decimals than the currency has', () {
      expect(edit('1.25|', '1.255|'), isNull);
      expect(edit('1|', '1.|', decimals: 0), isNull);
      expect(edit('1|', '1,|', decimals: 0), isNull);
      expect(edit('1.25|', '1.250|', decimals: 3), '1.250|');
      expect(edit('1|', '1,|', decimals: 3), '1.|');
      expect(edit('1.|', '1.5|', decimals: 3), '1.5|');
    });

    test('whatever else arrives', () {
      // Pasted: its commas are marks for the thousands, its letters
      // nothing.
      expect(edit('|', '¥1,250.75 |'), '1,250.75|');
      expect(edit('|', 'abc|'), '|');
      // Noughts in front mean nothing.
      expect(edit('0|', '05|'), '5|');
      expect(edit('0|', '00|'), '0|');
      expect(edit('|5', '0|5'), '|5');
      // Typed over a selection (the cursor was at its start).
      expect(edit('|1,400', '2|'), '2|');
      expect(edit('|1,400', ',|'), '0.|');
      // Too long to be a sum.
      expect(edit('123,456,789,012|', '123,456,789,0123|'), isNull);
    });
  });

  test('the desktop\'s guards come first, in its order', () {
    expect(check(null, fund: false, installment: false), PayFault.noFund);
    expect(check(0, installment: false), PayFault.notPositive);
    expect(check(500, installment: false), PayFault.noInstallment);
    expect(check(500, owed: null, installment: false), PayFault.noInstallment);
  });

  test('a payment is not dated in the future', () {
    expect(check(500, paidAt: now), isNull);
    expect(check(500, paidAt: DateTime(2026, 12, 22)), isNull);
    expect(check(500, paidAt: DateTime(2020)), isNull);
    expect(
      check(500, paidAt: now.add(const Duration(seconds: 1))),
      PayFault.future,
    );
    expect(check(500, paidAt: DateTime(2026, 12, 24)), PayFault.future);
  });

  test('when a payment is said to have been made', () {
    // Today is this very moment; an earlier day is its first moment.
    expect(FxPay.paidAt(DateTime(2026, 12, 23), now), now);
    expect(FxPay.paidAt(DateTime(2026, 12, 23, 23, 59), now), now);
    expect(
      FxPay.paidAt(DateTime(2026, 12, 20, 15, 30), now),
      DateTime(2026, 12, 20),
    );
  });

  test('what the amount starts at', () {
    // What is left on the installment it goes to, whatever the loan
    // says one installment is: the last takes up the rounding, and one
    // paid in part has less left.
    expect(FxPay.opening(installment: 56500, balance: 56500), 56500);
    expect(FxPay.opening(installment: 56500, balance: 56489), 56489);
    expect(FxPay.opening(installment: 56500, balance: 11500), 11500);
    // An installment with no balance written on it starts at the
    // loan's.
    expect(FxPay.opening(installment: 56500), 56500);
    expect(FxPay.opening(), isNull);
  });

  test('what is still owed on the loan', () {
    expect(FxPay.owed(amount: 678000, paid: 282500), 395500);
    // Nothing paid yet: the column is there and empty.
    expect(FxPay.owed(amount: 678000), 678000);
    expect(FxPay.owed(paid: 500), isNull);
    // What has been repaid could not be read: nobody can say what is
    // owed, and it is not taken to be the whole loan.
    expect(FxPay.owed(amount: 678000, known: false), isNull);
    expect(FxPay.owed(amount: 678000, paid: 282500, known: false), isNull);
  });

  test('which installment a payment goes to', () {
    final schedule = [
      (id: 'a', open: false, index: 1),
      (id: 'c', open: true, index: 3),
      (id: 'b', open: true, index: 2),
      (id: 'd', open: true, index: 4),
    ];
    // The one the loan names, when the server says it is not paid.
    expect(FxPay.current(schedule, 'c'), 'c');
    // Named but paid, unknown, or not named: the first unpaid in order.
    expect(FxPay.current(schedule, 'a'), 'b');
    expect(FxPay.current(schedule, 'zz'), 'b');
    expect(FxPay.current(schedule, null), 'b');
    expect(FxPay.current([(id: 'a', open: false, index: 1)], 'a'), isNull);
    expect(FxPay.current(const [], null), isNull);
  });

  test('who is paying, from the loan\'s account', () {
    ({String type, String id})? party(Object? account) => FxPay.party(
      account,
      typeKey: 'kind',
      individualKey: 'person',
      entityKey: 'firm',
    );
    // The link comes as an id, or as the row itself.
    expect(party({'kind': 'individual', 'person': 'p1'}), (
      type: 'individuals',
      id: 'p1',
    ));
    expect(
      party({
        'kind': 'individual',
        'person': {r'$id': 'p2', 'firstname': 'Wei'},
        'firm': 'f9',
      }),
      (type: 'individuals', id: 'p2'),
    );
    // Anything that is not an individual is a company.
    expect(party({'kind': 'entity', 'firm': 'f1', 'person': 'p9'}), (
      type: 'entities',
      id: 'f1',
    ));
    expect(
      party({
        'kind': 'company',
        'firm': {r'$id': 'f2'},
      }),
      (type: 'entities', id: 'f2'),
    );
    expect(party({'kind': null, 'firm': 'f3'}), (type: 'entities', id: 'f3'));
    // Nothing is guessed: no account, only its id, or no one behind it.
    expect(party(null), isNull);
    expect(party('a1'), isNull);
    expect(party({'kind': 'individual'}), isNull);
    expect(party({'kind': 'individual', 'person': ''}), isNull);
    expect(party({'kind': 'entity', 'person': 'p1'}), isNull);
    expect(
      FxPay.party(
        {'kind': 'individual', 'person': 'p1'},
        typeKey: null,
        individualKey: 'person',
        entityKey: 'firm',
      ),
      isNull,
    );
  });

  test('exactly what the server is asked', () {
    final person = FxPay.body(
      installId: 'install1',
      loanId: 'loan1',
      dbId: 'db1',
      amount: 56500,
      paidAt: DateTime(2026, 12, 23, 10, 12, 5, 250),
      partyType: 'individuals',
      partyId: 'p1',
      createdBy: 'user1',
      installmentId: 'inst6',
    );
    expect(person, {
      'appInstallId': 'install1',
      'loanId': 'loan1',
      'dbId': 'db1',
      'amount': 56500,
      'paidAt': '2026-12-23T10:12:05.250',
      'mode': 'installment',
      'partyType': 'individuals',
      'partyId': 'p1',
      'createdBy': 'user1',
      'currentInstallmentId': 'inst6',
    });
    // The keys in the desktop's order, the amount a whole number.
    expect(
      jsonEncode(person),
      '{"appInstallId":"install1","loanId":"loan1","dbId":"db1",'
      '"amount":56500,"paidAt":"2026-12-23T10:12:05.250",'
      '"mode":"installment","partyType":"individuals","partyId":"p1",'
      '"createdBy":"user1","currentInstallmentId":"inst6"}',
    );

    final firm = FxPay.body(
      installId: 'install1',
      loanId: 'loan8',
      dbId: 'db1',
      amount: 8400000,
      paidAt: DateTime(2026, 12, 20),
      partyType: 'entities',
      partyId: 'f1',
      createdBy: 'user1',
      installmentId: 'inst2',
    );
    expect(firm['partyType'], 'entities');
    expect(firm['partyId'], 'f1');
    expect(firm['amount'], 8400000);
    expect(firm['paidAt'], '2026-12-20T00:00:00.000');
    expect(firm.length, 10);
  });

  test('the time is the one on the wall, with no zone', () {
    // The desktop sends a local time; a time handed over in UTC is not
    // sent with a Z on it.
    final stamp = FxPay.stamp(DateTime.utc(2026, 12, 23, 10, 12));
    expect(stamp, '2026-12-23T10:12:00.000');
    expect(stamp.endsWith('Z'), isFalse);
  });

  test('the server\'s answer', () {
    expect(FxPay.reply('{"ok":true}'), const FxReply(ok: true));
    expect(FxPay.reply('{"ok":true,"loanUpdate":{"amountPaid":5}}')!.ok, true);
    expect(
      FxPay.reply('{"ok":false,"error":" Fund is closed "}'),
      const FxReply(ok: false, error: 'Fund is closed'),
    );
    // Only a plain true is a yes.
    expect(FxPay.reply('{"ok":"true"}')!.ok, isFalse);
    expect(FxPay.reply('{"ok":1}')!.ok, isFalse);
    expect(FxPay.reply('{}'), const FxReply(ok: false));
    expect(
      FxPay.reply('{"ok":false,"error":"${'x' * 500}"}')!.error.length,
      201,
    );
    // No answer that can be read: nobody knows.
    expect(FxPay.reply(''), isNull);
    expect(FxPay.reply('<html>502</html>'), isNull);
    expect(FxPay.reply('[]'), isNull);
    expect(FxPay.reply('true'), isNull);
  });

  test('who may record a payment', () {
    bool may(String status, {bool sees = true, bool adds = true}) =>
        FxPay.mayPay(status: status, seesLoans: sees, addsTransactions: adds);
    expect(may('ongoing'), isTrue);
    expect(may('overdue'), isTrue);
    for (final status in [
      'incomplete',
      'pending',
      'approved',
      'cleared',
      'terminated',
      'rejected',
      'archived',
      '',
    ]) {
      expect(may(status), isFalse, reason: status);
    }
    expect(may('ongoing', adds: false), isFalse);
    expect(may('ongoing', sees: false), isFalse);
  });

  test('who may approve', () {
    bool may(String status, {bool approver = true}) =>
        FxPay.mayApprove(status: status, approver: approver);
    expect(may('pending'), isTrue);
    for (final status in ['incomplete', 'approved', 'ongoing', 'overdue', '']) {
      expect(may(status), isFalse, reason: status);
    }
    expect(may('pending', approver: false), isFalse);
  });

  group('the demo\'s book', () {
    setUp(DemoFinaxt.reset);
    tearDown(DemoFinaxt.reset);

    Vault vault(String id) =>
        DemoFinaxt.money(true).vaults!.firstWhere((v) => v.id == id);

    test('as written: the installments come to what is owed', () {
      for (final id in ['l1', 'l3', 'l8', 'l14']) {
        final d = DemoFinaxt.loan(id);
        final left = d.schedule.fold<int>(0, (n, i) => n + (i.balance ?? 0));
        expect(left, d.loan.balance, reason: id);
        expect(d.canPay, isTrue);
        expect(d.canApprove, isFalse);
      }
      // l1 has 4,500 of its sixth installment in already.
      final d = DemoFinaxt.loan('l1');
      expect(d.loan.installment, 590000);
      expect(d.current!.index, 6);
      expect(d.current!.id, d.loan.nextId);
      expect(d.opening, 140000);
      // What a payment on it is measured against.
      expect(d.basis.installment, d.current!.id);
      expect(d.basis.fund, 'v1');
      expect(d.basis.left, 140000);
      expect(d.basis.taken, 450000);
      expect(d.basis.limit, 140000);
      expect(d.basis.owed, d.loan.balance);
      expect(d.funded, isTrue);
    });

    test('a sheet left open over a payment made elsewhere sends nothing', () {
      final shown = DemoFinaxt.loan('l14');
      bool holds(int amount) => FxPay.holds(
        shown: shown.basis,
        fresh: DemoFinaxt.loan('l14').basis,
        amount: amount,
        paidAt: now,
        now: now,
        open: true,
      );
      expect(holds(shown.opening!), isTrue);
      DemoFinaxt.pay('l14', 100000, now);
      expect(holds(shown.opening!), isFalse);
      expect(holds(1), isFalse);
    });

    test('paying what is left of an installment', () {
      final before = DemoFinaxt.loan('l1');
      final cash = vault('v1').balance!;
      final out = vault('v1').outstanding!;
      final day = DemoFinaxt.money(false).book!;

      DemoFinaxt.pay('l1', 140000, now);

      final after = DemoFinaxt.loan('l1');
      expect(after.loan.paid, before.loan.paid! + 140000);
      expect(after.loan.balance, before.loan.balance! - 140000);
      final sixth = after.schedule[5];
      expect(sixth.paid, isTrue);
      expect(sixth.open, isFalse);
      expect(sixth.balance, 0);
      expect(sixth.amountPaid, 590000);
      expect(sixth.datePaid, now);
      // The next one is now the seventh, due a month on.
      expect(after.current!.index, 7);
      expect(after.loan.nextId, after.current!.id);
      expect(after.loan.due, DateTime(2027, 1, 23));
      expect(after.opening, 590000);
      expect(after.loan.status, 'ongoing');
      // The vault holds the money, and is owed that much less.
      expect(vault('v1').balance, cash + 140000);
      expect(vault('v1').outstanding, out - 140000);
      expect(vault('v2').balance, 41275050);
      expect(DemoFinaxt.money(false).book!.collected, day.collected! + 140000);
    });

    test('a part payment leaves the installment open', () {
      final before = DemoFinaxt.loan('l14');
      DemoFinaxt.pay('l14', 100000, now);
      final after = DemoFinaxt.loan('l14');
      final third = after.schedule[2];
      expect(third.paid, isFalse);
      expect(third.partial, isTrue);
      expect(third.amountPaid, 100000);
      expect(third.balance, before.loan.installment! - 100000);
      expect(after.current!.index, 3);
      expect(after.opening, third.balance);
      expect(after.loan.paid, before.loan.paid! + 100000);
    });

    test('more than one installment runs on into the next', () {
      final one = DemoFinaxt.loan('l14').loan.installment!;
      DemoFinaxt.pay('l14', one + 2500, now);
      final after = DemoFinaxt.loan('l14');
      expect(after.schedule[2].paid, isTrue);
      expect(after.schedule[3].amountPaid, 2500);
      expect(after.current!.index, 4);
    });

    test('a payment dated earlier is not today\'s collection', () {
      final day = DemoFinaxt.money(false).book!.collected!;
      final cash = vault('v1').balance!;
      DemoFinaxt.pay('l14', 100000, DateTime(2026, 12, 20));
      expect(DemoFinaxt.money(false).book!.collected, day);
      expect(vault('v1').balance, cash + 100000);
    });

    test('catching up ends the lateness; paying it all clears the loan', () {
      // A few days late: one installment brings it up to date.
      final late = DemoFinaxt.loan('l4');
      expect(late.loan.status, 'overdue');
      DemoFinaxt.pay('l4', late.opening!, now);
      expect(DemoFinaxt.loan('l4').loan.status, 'ongoing');

      // Two behind: one installment still leaves it late.
      final far = DemoFinaxt.loan('l6');
      DemoFinaxt.pay('l6', far.opening!, now);
      expect(DemoFinaxt.loan('l6').loan.status, 'overdue');

      final active = vault('v2').activeLoans!;
      final owed = DemoFinaxt.loan('l3').loan.balance!;
      DemoFinaxt.pay('l3', owed, now);
      final done = DemoFinaxt.loan('l3');
      expect(done.loan.status, 'cleared');
      expect(done.loan.balance, 0);
      expect(done.current, isNull);
      expect(done.canPay, isFalse);
      expect(done.schedule.every((i) => i.paid), isTrue);
      expect(vault('v2').activeLoans, active - 1);
    });

    test('approving', () {
      expect(DemoFinaxt.pending().map((l) => l.id), ['l12', 'l13']);
      final before = DemoFinaxt.loan('l12');
      expect(before.canApprove, isTrue);
      expect(before.canPay, isFalse);

      expect(DemoFinaxt.approve('l12'), isTrue);
      final after = DemoFinaxt.loan('l12');
      expect(after.loan.status, 'approved');
      expect(after.canApprove, isFalse);
      expect(DemoFinaxt.pending().map((l) => l.id), ['l13']);
      final book = DemoFinaxt.money(false).book!;
      expect(book.of(LoanList.pending), isEmpty);
      expect(book.of(LoanList.approved).map((l) => l.id), contains('l12'));
      // Once is enough: a second try finds it no longer pending.
      expect(DemoFinaxt.approve('l12'), isFalse);
      // Nothing moved in the vaults.
      expect(vault('v1').balance, 128640000);
    });
  });
}
