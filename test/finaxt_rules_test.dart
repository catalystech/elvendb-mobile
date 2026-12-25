// Finaxt's rules, which the phone shares with the desktop app: how late
// a loan must be for each list, what counts as due today, the day's
// collection rate, the loan sums, and whose name a loan goes by.
import 'package:elvendb/apps/finaxt/data.dart';
import 'package:elvendb/apps/finaxt/money_repo.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final now = DateTime(2026, 12, 23, 12);
  DateTime ago(int days, [int hours = 0]) =>
      now.subtract(Duration(days: days, hours: hours));

  test('lateness, list by list', () {
    expect(FxCalc.tier('approved', null, now), LoanList.approved);
    expect(FxCalc.tier('pending', null, now), LoanList.pending);
    // Only a loan marked overdue is late, whatever its date says.
    expect(FxCalc.tier('ongoing', ago(200), now), isNull);
    expect(FxCalc.tier('cleared', ago(200), now), isNull);
    // A loan with no status is read as incomplete, as on the desktop.
    expect(FxCalc.tier(null, null, now), LoanList.drafts);
    expect(FxCalc.tier('incomplete', null, now), LoanList.drafts);
    expect(FxCalc.tier('overdue', null, now), LoanList.overdue);
    expect(FxCalc.tier('overdue', ago(0, 3), now), LoanList.overdue);
    expect(FxCalc.tier('overdue', ago(29, 23), now), LoanList.overdue);
    expect(FxCalc.tier('overdue', ago(30), now), LoanList.highRisk);
    expect(FxCalc.tier('overdue', ago(90), now), LoanList.highRisk);
    expect(FxCalc.tier('overdue', ago(91), now), LoanList.defaulted);
    expect(FxCalc.tier('overdue', ago(180), now), LoanList.defaulted);
    expect(FxCalc.tier('overdue', ago(181), now), LoanList.delinquent);
  });

  test('days overdue are whole days of 24 hours', () {
    expect(FxCalc.daysOverdue(ago(0, 23), now), 0);
    expect(FxCalc.daysOverdue(ago(1), now), 1);
    expect(FxCalc.daysOverdue(ago(44, 5), now), 44);
  });

  test('due today', () {
    final morning = DateTime(2026, 12, 23, 0, 0, 1);
    final night = DateTime(2026, 12, 23, 23, 59, 59);
    expect(FxCalc.dueToday('ongoing', morning, now), isTrue);
    expect(FxCalc.dueToday('overdue', night, now), isTrue);
    expect(
      FxCalc.dueToday('ongoing', DateTime(2026, 12, 22, 23, 59), now),
      isFalse,
    );
    expect(FxCalc.dueToday('ongoing', DateTime(2026, 12, 24), now), isFalse);
    expect(FxCalc.dueToday('ongoing', DateTime(2025, 12, 23), now), isFalse);
    expect(FxCalc.dueToday('ongoing', null, now), isFalse);
    // A loan not paid out yet, or over, has nothing due.
    expect(FxCalc.dueToday('approved', morning, now), isFalse);
    expect(FxCalc.dueToday('cleared', morning, now), isFalse);
  });

  test('a stored date is the time on the wall, whatever the zone', () {
    // The desktop sends 18:30 with no zone and the server hands it back
    // as 18:30 UTC: it is still 23 December at 18:30, wherever the
    // phone is.
    final due = FxCalc.wall('2026-12-23T18:30:00.000+00:00')!;
    expect(due, DateTime(2026, 12, 23, 18, 30));
    expect(due.isUtc, isFalse);
    expect(FxCalc.dueToday('ongoing', due, now), isTrue);
    // A date kept at midnight does not slip into the day before.
    expect(
      FxCalc.wall('2026-12-23T00:00:00.000+00:00'),
      DateTime(2026, 12, 23),
    );
    expect(
      FxCalc.wall(DateTime.utc(2026, 12, 23, 23, 59)),
      DateTime(2026, 12, 23, 23, 59),
    );
    expect(FxCalc.wall('2026-12-23T09:00:00'), DateTime(2026, 12, 23, 9));
    expect(FxCalc.wall('soon'), isNull);
    expect(FxCalc.wall(null), isNull);
    // When a row was changed is a true moment, and is converted.
    final changed = DateTime.utc(2026, 12, 23, 18, 30);
    expect(FxCalc.instant(changed.toIso8601String()), changed.toLocal());
    expect(FxCalc.instant(changed)!.isUtc, isFalse);
  });

  test('a day\'s bounds are sent as the wall says, with no zone', () {
    final (from, to) = FxData.dayBounds(DateTime(2026, 12, 23, 12));
    expect(from, '2026-12-23T00:00:00.000');
    expect(to, '2026-12-23T23:59:59.999');
  });

  test('only a missing row is a year of zeros', () {
    expect(FxData.missingRow(404, 'row_not_found'), isTrue);
    expect(FxData.missingRow(404, 'document_not_found'), isTrue);
    expect(FxData.missingRow(404, 'table_not_found'), isFalse);
    expect(FxData.missingRow(404, 'collection_not_found'), isFalse);
    expect(FxData.missingRow(404, null), isFalse);
    expect(FxData.missingRow(401, 'row_not_found'), isFalse);
  });

  test('collection rate', () {
    expect(FxCalc.rate(0, 0), isNull);
    expect(FxCalc.rate(500, 0), isNull);
    expect(FxCalc.rate(0, 1000), 0);
    expect(FxCalc.rate(650000, 1020000), closeTo(63.725, .001));
    expect(FxCalc.rate(1000, 1000), 100);
    expect(FxCalc.rate(2500, 1000), 100);
    expect(FxCalc.rateText(null), '–');
    expect(FxCalc.rateText(FxCalc.rate(650000, 1020000)), '63.7%');
    expect(FxCalc.rateText(100), '100.0%');
  });

  test('what a payment came to', () {
    expect(FxCalc.collected(amountPaid: 4500, paid: false), 4500);
    expect(FxCalc.collected(amountPaid: 0, paid: true, installment: 900), 0);
    // An old row with no amount on it: paid in full, or nothing.
    expect(FxCalc.collected(paid: true, installment: 900), 900);
    expect(FxCalc.collected(paid: true), 0);
    expect(FxCalc.collected(), 0);
  });

  test('an annual rate as a percentage', () {
    expect(FxCalc.percent(.18), '18%');
    expect(FxCalc.percent(.125), '12.5%');
    expect(FxCalc.percent(.0825), '8.25%');
    expect(FxCalc.percent(0), '0%');
    expect(FxCalc.percent(1), '100%');
  });

  test('amounts: whole ones bare, cents in full', () {
    expect(fxMoney(128640000), '1,286,400');
    expect(fxMoney(41275050), '412,750.50');
    expect(fxMoney(41281334), '412,813.34');
    expect(fxMoney(0), '0');
    expect(fxMoney(-150050), '-1,500.50');
    // Not known is not the same as nothing.
    expect(fxMoney(null), '–');
  });

  test('loan sums', () {
    var sums = LoanCalc.calculate(
      principal: 6000000,
      rateDecimal: .18,
      repaymentTerm: 12,
      unit: LoanPeriod.month,
      compounded: false,
      installments: 12,
    );
    expect(sums, (amount: 7080000, interest: 1080000, installment: 590000));

    // Compounding is by the term's own unit.
    sums = LoanCalc.calculate(
      principal: 50000000,
      rateDecimal: .11,
      repaymentTerm: 2,
      unit: LoanPeriod.year,
      compounded: true,
      installments: 8,
    );
    expect(sums.interest, 11605000);
    expect(sums.amount, 61605000);
    expect(sums.installment, 7700625);

    // Weeks, with an installment that does not divide evenly.
    sums = LoanCalc.calculate(
      principal: 100000,
      rateDecimal: .26,
      repaymentTerm: 8,
      unit: LoanPeriod.week,
      compounded: false,
      installments: 3,
    );
    expect(sums.interest, 4000);
    expect(sums.installment, 34667);

    // Nothing to work out: the principal comes back as it is.
    for (final (p, r, t) in [(0, .1, 6), (1000, 0.0, 6), (1000, .1, 0)]) {
      expect(
        LoanCalc.calculate(
          principal: p,
          rateDecimal: r,
          repaymentTerm: t,
          unit: LoanPeriod.month,
          compounded: false,
          installments: 6,
        ),
        (amount: p, interest: 0, installment: 0),
      );
    }
    expect(
      LoanCalc.calculate(
        principal: 1000,
        rateDecimal: .12,
        repaymentTerm: 12,
        unit: LoanPeriod.month,
        compounded: false,
        installments: 0,
      ).installment,
      0,
    );
  });

  test('periods', () {
    expect(LoanPeriod.byName('week').perYear, 52);
    expect(LoanPeriod.byName('month').perYear, 12);
    expect(LoanPeriod.byName('quarter').perYear, 4);
    expect(LoanPeriod.byName('year').perYear, 1);
    expect(LoanPeriod.byName('fortnight'), LoanPeriod.month);
    expect(LoanPeriod.byName(null), LoanPeriod.month);
  });

  test('whose name a loan goes by', () {
    expect(FxCalc.borrower(first: 'Grace', last: 'Nakato'), 'Grace Nakato');
    // Chinese names: family name first, no space.
    expect(FxCalc.borrower(first: '伟', last: '张'), '张伟');
    expect(FxCalc.borrower(first: '文', last: '欧阳'), '欧阳文');
    expect(FxCalc.borrower(first: ' Grace ', last: ''), 'Grace');
    // A person comes before the company, and both before the account.
    expect(
      FxCalc.borrower(first: '伟', last: '张', entity: '海通物流', account: 'A-1'),
      '张伟',
    );
    expect(FxCalc.borrower(entity: ' 海通物流 ', account: 'A-1'), '海通物流');
    expect(FxCalc.borrower(account: 'A-1'), 'A-1');
    expect(FxCalc.borrower(), '');
  });

  test('the book: lists, the day\'s dues and what came in', () {
    Loan loan(
      String id,
      String status, {
      DateTime? due,
      int installment = 100000,
      String? account,
    }) => Loan(
      id: id,
      borrower: id,
      status: status,
      due: due,
      installment: installment,
      amount: 1200000,
      accountId: account,
    );
    final loans = [
      loan('due1', 'ongoing', due: DateTime(2026, 12, 23, 9)),
      loan('due2', 'overdue', due: DateTime(2026, 12, 23), installment: 50000),
      loan('on', 'ongoing', due: DateTime(2027, 1, 8)),
      loan('late6', 'overdue', due: ago(6)),
      loan('late19', 'overdue', due: ago(19)),
      loan('risk', 'overdue', due: ago(44)),
      loan('gone', 'overdue', due: ago(120)),
      loan('lost1', 'overdue', due: ago(200), account: 'acc'),
      loan('lost2', 'overdue', due: ago(300), account: 'acc'),
      loan('ok', 'approved'),
      loan('ask', 'pending'),
    ];
    final book = LoanBook.build(
      loans,
      now,
      paidToday: {'due1': 60000, 'late19': 30000},
      stray: 5000,
    );
    List<String> ids(LoanList l) => [for (final x in book.of(l)) x.id];
    expect(ids(LoanList.due), ['due1', 'due2']);
    // The latest first; a loan due today and marked overdue is on both.
    expect(ids(LoanList.overdue), ['late19', 'late6', 'due2']);
    expect(ids(LoanList.highRisk), ['risk']);
    expect(ids(LoanList.defaulted), ['gone']);
    expect(ids(LoanList.delinquent), ['lost2', 'lost1']);
    expect(book.delinquentAccounts, 1);
    expect(ids(LoanList.approved), ['ok']);
    expect(ids(LoanList.pending), ['ask']);
    expect(book.amountDue, 150000);
    // Everything that came in counts as collected; the rate is about
    // the loans due today alone.
    expect(book.collected, 95000);
    expect(book.rate, 40);
    expect(book.isEmpty, isFalse);

    final unread = LoanBook.build(loans, now);
    expect(unread.collected, isNull);
    expect(unread.rate, isNull);
    expect(unread.amountDue, 150000);
    expect(LoanBook.build(const [], now, paidToday: const {}).isEmpty, isTrue);
  });

  test('a loan not paid out yet shows what is asked for', () {
    Loan loan(String status, {int paid = 0}) => Loan(
      id: status,
      borrower: status,
      status: status,
      principal: 1500000,
      amount: 1635000,
      paid: paid,
    );
    expect(loan('pending').waiting, isTrue);
    expect(loan('approved').waiting, isTrue);
    expect(loan('incomplete').waiting, isTrue);
    expect(loan('pending').figure, 1500000);
    expect(loan('ongoing').waiting, isFalse);
    expect(loan('ongoing', paid: 272500).figure, 1362500);
    expect(loan('overdue', paid: 272500).figure, 1362500);
    // With the principal hidden from the role, the total stands in.
    expect(
      Loan(id: 'x', borrower: 'x', status: 'pending', amount: 1635000).figure,
      1635000,
    );
  });

  test('a part that could not be read again keeps what was on screen', () {
    final book = LoanBook.build(const [], now, paidToday: const {});
    final vaults = [Vault(id: 'v', name: 'v')];
    final had = Money(book: book, vaults: vaults);

    var got = Money(bookFailed: true, vaultsFailed: true).over(had);
    expect(got.book, same(book));
    expect(got.vaults, same(vaults));
    expect(got.bookFailed, isFalse);
    expect(got.vaultsFailed, isFalse);

    // Another scope's loans are not kept under the wrong name.
    got = Money(everyone: true, bookFailed: true).over(had);
    expect(got.book, isNull);
    expect(got.bookFailed, isTrue);
    expect(got.everyone, isTrue);

    // Nothing on screen yet: the failure shows.
    got = Money(bookFailed: true, vaultsFailed: true).over(null);
    expect(got.bookFailed, isTrue);
    expect(got.vaultsFailed, isTrue);

    // What was read replaces what was there.
    final fresh = LoanBook.build(const [], now, paidToday: const {});
    got = Money(book: fresh, vaults: const []).over(had);
    expect(got.book, same(fresh));
    expect(got.vaults, isEmpty);
  });

  test('the last twelve months, from two years end to end', () {
    final last = [for (var m = 1; m <= 12; m++) m];
    final this_ = [for (var m = 1; m <= 12; m++) 100 + m];
    final flow = MoneyRepo.flow(
      DateTime(2026, 3, 9),
      [...last, ...this_],
      [...this_, ...last],
    );
    expect(flow.length, 12);
    expect(flow.first.month, DateTime(2025, 4));
    expect(flow.first.revenue, 4);
    expect(flow.first.spend, 104);
    expect(flow.last.month, DateTime(2026, 3));
    expect(flow.last.revenue, 103);
    expect(flow.last.spend, 3);
    final december = MoneyRepo.flow(DateTime(2026, 12, 23), [
      ...last,
      ...this_,
    ], List.filled(24, 0));
    expect(december.first.month, DateTime(2026, 1));
    expect(december.first.revenue, 101);
    expect(december.last.revenue, 112);
  });
}
