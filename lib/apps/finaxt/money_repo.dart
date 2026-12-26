// Money, as the phone shows it: the day's collections, the loans that
// need someone, and what each vault holds. Nothing here moves money or
// changes a loan: what the phone may do to one is in loan_actions.dart,
// which tells this file when to read again.
import 'package:appwrite/appwrite.dart' show Query;
import 'package:appwrite/models.dart' as aw;
import 'package:elvendb/apis/core.dart';
import 'package:elvendb/apps/finaxt/data.dart';
import 'package:elvendb/apps/finaxt/faces.dart';
import 'package:elvendb/apps/finaxt/keys.dart';
import 'package:elvendb/apps/finaxt/loan_form.dart';
import 'package:elvendb/apps/helpers/access.dart';
import 'package:elvendb/apps/helpers/permission_resolver.dart';
import 'package:elvendb/apps/hr/keys.dart';
import 'package:elvendb/base/cells.dart';
import 'package:elvendb/base/paged_rows.dart';
import 'package:elvendb/base/search_plan.dart';
import 'package:elvendb/dev/demo.dart';
import 'package:elvendb/dev/demo_finaxt.dart';
import 'package:elvendb/models/db.dart';
import 'package:elvendb/models/roles.dart' as roles;
import 'package:elvendb/ui/paged.dart';
import 'package:flutter/foundation.dart';

/// The moment it is; fixed in the demo so its dates read as written.
DateTime fxNow() => kDemo ? DateTime(2026, 12, 23, 12) : DateTime.now();

/// An amount in minor units as a person reads it, in the currency the
/// vaults are kept in. A dash stands for an amount that is not known.
String fxMoney(int? minor) {
  if (minor == null) return '–';
  final coin = MoneyRepo.coin;
  final per = coin?.minorUnitsPerMajor ?? 100;
  var text = Cells.major(minor, per);
  // Whole amounts stand bare; one with cents shows all of them.
  final dot = text.indexOf('.');
  if (dot >= 0) text = text.padRight(dot + 1 + Cells.decimals(per), '0');
  text = Cells.grouped(text);
  return coin == null ? text : coin.withSign(text);
}

/// What this person's role lets them see of Finaxt.
class MoneyAccess {
  const MoneyAccess({
    required this.loans,
    required this.vaults,
    required this.everyone,
    required this.analytics,
    this.enter = true,
  });

  final bool loans;
  final bool vaults;

  /// Is offered the choice between their own loans and every officer's.
  final bool everyone;

  /// May see what a vault earned and spent, as on the desktop's vault
  /// dashboard.
  final bool analytics;

  /// Has anything to see here at all.
  final bool enter;
}

class Loan {
  Loan({
    required this.id,
    required this.borrower,
    required this.status,
    this.statusLabel = '',
    this.account = '',
    this.accountId,
    this.company = false,
    this.face,
    this.firmId,
    this.mobile,
    this.principal,
    this.rate,
    this.term,
    this.unit,
    this.installments,
    this.measure,
    this.compounded = false,
    this.installment,
    this.interest,
    this.amount,
    this.paid,
    this.processingFee,
    this.processingPaid,
    this.insurance,
    this.insurancePaid,
    this.officer = '',
    this.officerId,
    this.vault = '',
    this.vaultId,
    this.issued,
    this.disbursed,
    this.due,
    this.updated,
    this.nextId,
    this.row,
  });

  final String id;

  /// The person, else the company, else the account's name.
  final String borrower;
  final String status;

  /// The workspace's own word for the status; empty when it has none.
  final String statusLabel;
  final String account;
  final String? accountId;

  /// The borrower is a company, not a person.
  final bool company;

  /// The borrower's picture, when they are a person who has one.
  final String? face;

  /// The company that borrows, whose person's picture stands for it.
  final String? firmId;
  final String? mobile;

  // Amounts are minor units. A value the role may not read, or the
  // client has not mapped, is null and its line is left out.
  final int? principal;

  /// A year's rate as a fraction: 0.18 is 18%.
  final double? rate;
  final int? term;
  final String? unit;
  final int? installments;
  final String? measure;
  final bool compounded;
  final int? installment;
  final int? interest;

  /// Everything to repay: the principal and the interest.
  final int? amount;

  /// Repaid so far.
  final int? paid;
  final int? processingFee;
  final bool? processingPaid;
  final int? insurance;
  final bool? insurancePaid;
  final String officer;
  final String? officerId;
  final String vault;
  final String? vaultId;
  final DateTime? issued;

  /// Whether the money went out; null where that is not shown.
  final bool? disbursed;

  /// When the loan's next money is due.
  final DateTime? due;
  final DateTime? updated;

  /// The installment the loan names as the next to pay; it can be
  /// missing or a step behind.
  final String? nextId;

  /// The loan as read; null in the demo.
  final aw.Row? row;

  /// Still to repay, as far as this role is shown it.
  int? get balance => FxPay.owed(amount: amount, paid: paid);

  /// Not paid out yet, so nothing is owed on it.
  bool get waiting =>
      status == 'incomplete' || status == 'pending' || status == 'approved';

  /// Ended before any money went out: terminated or turned down with
  /// nothing paid out and nothing paid back, so nothing is owed on it.
  bool get neverOut =>
      (status == 'terminated' || status == 'rejected') &&
      (paid ?? 0) == 0 &&
      (disbursed == false || (disbursed == null && due == null));

  /// Nothing is owed: it waits, or ended before it was paid out.
  bool get unowed => waiting || neverOut;

  /// The sum a list shows for the loan: what is being asked for while
  /// it waits, what is still owed once it has been paid out.
  int? get figure => unowed ? principal ?? amount : balance;

  LoanList? tier(DateTime now) => FxCalc.tier(status, due, now);

  bool dueOn(DateTime now) => FxCalc.dueToday(status, due, now);

  /// Whole days late; 0 for a loan that is not overdue.
  int daysLate(DateTime now) => status == 'overdue' && due != null
      ? FxCalc.daysOverdue(due!, now).clamp(0, 1 << 31)
      : 0;
}

class Installment {
  Installment({
    this.id = '',
    required this.index,
    this.due,
    this.balance,
    this.amountPaid,
    this.paid = false,
    this.partial = false,
    this.overdue = false,
    this.datePaid,
    this.open = false,
  });

  final String id;
  final int index;
  final DateTime? due;

  /// Still to pay on this one.
  final int? balance;
  final int? amountPaid;
  final bool paid;
  final bool partial;
  final bool overdue;
  final DateTime? datePaid;

  /// The server says in so many words that this one is not paid. Read
  /// past what the role is shown, because a payment is sent against it.
  final bool open;
}

/// The loans that need someone, list by list, and the day's sums.
class LoanBook {
  LoanBook({
    required this.lists,
    required this.amountDue,
    required this.collected,
    required this.rate,
    required this.delinquentAccounts,
    this.counts,
  });

  /// The book as the server is asked for it: how many loans each list
  /// holds ([counts]), and only the loans themselves that a sum or a
  /// notice needs, which are those [due] today and those [fresh]ly
  /// overdue. The lists are read a page at a time by whoever opens one.
  factory LoanBook.counted({
    required Map<LoanList, int> counts,
    required List<Loan> due,
    List<Loan> fresh = const [],
    required int delinquentAccounts,
    Map<String, int>? paidToday,
    int stray = 0,
  }) {
    var sum = 0, onDue = 0;
    for (final loan in due) {
      sum += loan.installment ?? 0;
      onDue += paidToday?[loan.id] ?? 0;
    }
    return LoanBook(
      lists: {LoanList.due: due, LoanList.overdue: fresh},
      counts: counts,
      amountDue: sum,
      collected: paidToday?.values.fold<int>(stray, (a, b) => a + b),
      rate: paidToday == null ? null : FxCalc.rate(onDue, sum),
      delinquentAccounts: delinquentAccounts,
    );
  }

  final Map<LoanList, List<Loan>> lists;

  /// How many loans each list holds, where the server counted them and
  /// the loans themselves were left there.
  final Map<LoanList, int>? counts;

  /// What today's installments come to.
  final int amountDue;

  /// Everything paid in today; null when that could not be read.
  final int? collected;

  /// Of what was due today, the share that has come in, 0 to 100; null
  /// when nothing was due or the payments could not be read.
  final double? rate;

  /// Accounts with a loan far enough behind to count as delinquent.
  final int delinquentAccounts;

  /// The loans of [list] that this book holds. In a book read from the
  /// server that is every loan due today, the newly overdue of the
  /// overdue, and none of the rest: [count] says how many there are.
  List<Loan> of(LoanList list) => lists[list] ?? const [];

  /// How many loans are on [list].
  int count(LoanList list) => counts?[list] ?? of(list).length;

  /// [lists] together, as a person reads it. A count the server may
  /// have stopped at says "5,000+", as the list's own pager does.
  String said(Iterable<LoanList> lists) {
    var sum = 0, plus = false;
    for (final l in lists) {
      sum += count(l);
      plus |= counts != null && count(l) >= Paged.cap;
    }
    return countText(sum, plus: plus);
  }

  bool get isEmpty => LoanList.values.every((l) => count(l) == 0);

  /// Sorts [loans] into their lists as of [now]. [paidToday] is what
  /// came in today on each loan, by its id; [stray] is what came in on
  /// loans that are not among [loans]. A null [paidToday] says the
  /// payments could not be read.
  static LoanBook build(
    List<Loan> loans,
    DateTime now, {
    Map<String, int>? paidToday,
    int stray = 0,
  }) {
    final lists = {for (final l in LoanList.values) l: <Loan>[]};
    final accounts = <String>{};
    var due = 0, onDue = 0;
    for (final loan in loans) {
      if (loan.dueOn(now)) {
        lists[LoanList.due]!.add(loan);
        due += loan.installment ?? 0;
        onDue += paidToday?[loan.id] ?? 0;
      }
      final tier = loan.tier(now);
      if (tier == null) continue;
      lists[tier]!.add(loan);
      if (tier == LoanList.delinquent) accounts.add(loan.accountId ?? loan.id);
    }
    int late(Loan a, Loan b) => b.daysLate(now).compareTo(a.daysLate(now));
    int recent(Loan a, Loan b) =>
        (b.updated ?? DateTime(0)).compareTo(a.updated ?? DateTime(0));
    for (final l in [
      LoanList.overdue,
      LoanList.highRisk,
      LoanList.defaulted,
      LoanList.delinquent,
    ]) {
      lists[l]!.sort(late);
    }
    lists[LoanList.approved]!.sort(recent);
    lists[LoanList.pending]!.sort(recent);
    return LoanBook(
      lists: lists,
      amountDue: due,
      collected: paidToday?.values.fold<int>(stray, (a, b) => a + b),
      // The rate is about today's dues, so only what came in on the
      // loans due today counts towards it.
      rate: paidToday == null ? null : FxCalc.rate(onDue, due),
      delinquentAccounts: accounts.length,
    );
  }
}

class Vault {
  Vault({
    required this.id,
    required this.name,
    this.code = '',
    this.balance,
    this.outstanding,
    this.activeLoans,
    this.bank = '',
    this.accountNumber = '',
  });

  final String id;
  final String name;

  /// The currency's code, "CNY".
  final String code;
  final int? balance;

  /// Lent out and not yet repaid.
  final int? outstanding;

  /// Null when the count could not be read.
  final int? activeLoans;
  final String bank;
  final String accountNumber;
}

/// The Money page's data. A part the role may not see is null; a part
/// that could not be read is null with its flag set.
class Money {
  Money({
    this.book,
    this.vaults,
    this.everyone = false,
    this.bookFailed = false,
    this.vaultsFailed = false,
  });

  final LoanBook? book;
  final List<Vault>? vaults;

  /// Every officer's loans, not only this person's.
  final bool everyone;
  final bool bookFailed;
  final bool vaultsFailed;

  /// This reading laid over [had], the one on screen: a part that could
  /// not be read again keeps what was there, so one dropped request
  /// does not blank the page. The loans are only kept for the same
  /// scope; another officer's are not shown under the wrong name.
  Money over(Money? had) {
    final same = had != null && had.everyone == everyone;
    final oldBook = bookFailed && same ? had.book : null;
    final oldVaults = vaultsFailed ? had?.vaults : null;
    return Money(
      book: book ?? oldBook,
      vaults: vaults ?? oldVaults,
      everyone: everyone,
      bookFailed: bookFailed && oldBook == null,
      vaultsFailed: vaultsFailed && oldVaults == null,
    );
  }
}

class LoanDetail {
  LoanDetail({
    required this.loan,
    required this.schedule,
    this.scheduleFailed = false,
    this.current,
    this.basis = const PayBasis(),
    this.canPay = false,
    this.canApprove = false,
    this.canEdit = false,
    this.canSubmit = false,
    this.canTerminate = false,
    this.payout,
  });

  final Loan loan;
  final List<Installment> schedule;
  final bool scheduleFailed;

  /// The installment a payment would go to; null when all are paid, or
  /// the schedule could not be read.
  final Installment? current;

  /// What a payment on the loan is measured against.
  final PayBasis basis;

  /// What a payment starts at: the installment, or what is left of one
  /// paid in part.
  int? get opening => basis.opening;

  /// The loan has a vault for a payment to go into.
  bool get funded => basis.fund != null;

  /// This person may record a repayment on the loan, as it stands.
  final bool canPay;

  /// This person may approve the loan, as it stands.
  final bool canApprove;

  /// This person may change the loan: it is not approved yet, theirs
  /// to update, and not locked.
  final bool canEdit;

  /// This person may send the loan for approval: it is incomplete, and
  /// theirs to change.
  final bool canSubmit;

  /// This person may terminate the loan, as it stands.
  final bool canTerminate;

  /// What paying the loan out still needs; null for a loan that is not
  /// approved and waiting for its money.
  final Payout? payout;
}

/// An approved loan on its way to being paid out: where it stands, and
/// which of the steps this person may take.
class Payout {
  const Payout({
    required this.basis,
    this.vault = '',
    this.seesBalance = true,
    this.mayVault = false,
    this.mayFee = false,
    this.mayWaive = false,
    this.mayDisburse = false,
  });

  final PayoutBasis basis;

  /// The chosen vault's name; empty when none is chosen or the role is
  /// not shown it.
  final String vault;

  /// The role is shown what the vault holds.
  final bool seesBalance;

  /// May choose the vault, while it can still be chosen.
  final bool mayVault;

  /// May take the fees.
  final bool mayFee;

  /// May let a fee go.
  final bool mayWaive;

  /// May pay the loan out.
  final bool mayDisburse;

  /// What the vault holds, where this person is shown it.
  int? get balance => seesBalance ? basis.balance : null;

  /// Whether [step]'s sheet opens for this person as the loan stands.
  /// A fee waits for the vault; the payout waits for all three.
  bool opens(PayoutStep step) => switch (step) {
    PayoutStep.vault => FxOut.mayChooseVault(basis, grant: mayVault),
    PayoutStep.processing =>
      basis.fund != null && !basis.processingPaid && mayFee,
    PayoutStep.insurance =>
      basis.fund != null && !basis.insurancePaid && mayFee,
    PayoutStep.disburse => basis.next == PayoutStep.disburse && mayDisburse,
  };

  /// Whether this person can see [step] through. A fee of nothing has
  /// to be waived, which not everyone who takes fees may do: its sheet
  /// opens to say so, and that is all it does.
  bool can(PayoutStep step) => switch (step) {
    PayoutStep.processing =>
      opens(step) && (mayWaive || !FxOut.zero(basis, LoanFee.processing)),
    PayoutStep.insurance =>
      opens(step) && (mayWaive || !FxOut.zero(basis, LoanFee.insurance)),
    _ => opens(step),
  };

  /// The steps still to take, in order.
  List<PayoutStep> get left => [
    if (basis.fund == null) PayoutStep.vault,
    if (!basis.processingPaid) PayoutStep.processing,
    if (!basis.insurancePaid) PayoutStep.insurance,
    PayoutStep.disburse,
  ];

  /// The one thing to offer now: the first step left that this person
  /// can see through. Null when the next move is someone else's.
  PayoutStep? get todo {
    for (final step in left) {
      if (can(step)) return step;
    }
    return null;
  }
}

/// One month of a vault's money in and out.
class FlowMonth {
  FlowMonth(this.month, this.revenue, this.spend);

  final DateTime month;
  final int revenue;
  final int spend;
}

class VaultDetail {
  VaultDetail({required this.vault, this.flow, this.flowFailed = false});

  final Vault vault;

  /// The last twelve months, oldest first, the last being this month.
  /// Null when the role may not see them, or they could not be read.
  final List<FlowMonth>? flow;
  final bool flowFailed;
}

class MoneyRepo {
  MoneyRepo._();

  static MoneyAccess get access {
    if (kDemo) {
      return const MoneyAccess(
        loans: true,
        vaults: true,
        everyone: true,
        analytics: true,
      );
    }
    final loans = Fx.shows(Fx.loans);
    final analytics = Fx.may(Fx.analytics);
    // Balances are the desktop's: it shows the vaults only on its
    // analytics dashboard, to roles allowed that action. Being able to
    // open the funds table alone does not bring them here.
    final vaults = analytics;
    return MoneyAccess(
      loans: loans,
      vaults: vaults,
      // Those who look after more than their own loans: the admin, and
      // the roles that analyse or approve.
      everyone:
          Core.instance.current?.isAdmin == true ||
          analytics ||
          Fx.may(Fx.approve),
      analytics: analytics,
      enter: loans || vaults,
    );
  }

  /// The currency every amount is written in.
  static ColumnCurrency? get coin => kDemo ? DemoFinaxt.coin : Fx.currency;

  /// How many minor units make one of what a person types for a
  /// payment: the loans' installment column says, as in the desktop's
  /// payment box (actions/loans.dart 307-313). Null when that column
  /// has no currency, or when its scale is not the one amounts are
  /// shown in; a sum typed against a guessed scale could be out by a
  /// hundredfold, so then none is typed on the phone.
  static int? get typedScale {
    final shown = coin?.minorUnitsPerMajor;
    if (kDemo) return shown;
    final typed = Fx.installmentCurrency?.minorUnitsPerMajor;
    return typed != null && typed == shown ? typed : null;
  }

  /// The employee this person is, as loans name their officer. Finaxt
  /// gives each team member an employee row with their user id, so that
  /// is the fallback when no row is linked to them.
  static Future<String?> _me() async =>
      await Hr.myEmployeeId(Fx.appId) ?? Core.instance.current?.$id;

  /// The Money page's data: the loans and the vaults, read side by side.
  static Future<Money> load({bool? everyone}) async {
    if (kDemo) return Demo.read(() => DemoFinaxt.money(everyone ?? false));
    final reading = book(everyone: everyone);
    List<Vault>? held;
    var vaultsFailed = false;
    if (access.vaults) {
      try {
        held = await vaults();
      } catch (_) {
        vaultsFailed = true;
      }
    }
    final got = await reading;
    return Money(
      book: got.book,
      vaults: held,
      everyone: got.everyone,
      bookFailed: got.bookFailed,
      vaultsFailed: vaultsFailed,
    );
  }

  /// Counts the changes made to loans from this phone. The pages that
  /// stay open behind a loan (Home, Money) read again when it moves.
  static final changes = ValueNotifier<int>(0);

  /// A loan was paid on or approved: what was read before is stale.
  static void changed() {
    // A reading already on its way may have been taken before the
    // change; the next caller starts a new one.
    _reading.clear();
    changes.value++;
  }

  /// Readings of the loans still on their way, by the scope asked for.
  static final _reading = <bool?, Future<Money>>{};

  /// The loans alone, for the pages that show nothing of the vaults.
  /// [everyone] null lets the read choose: a person's own loans, or
  /// every officer's when they have none. Two pages asking at once (as
  /// Home and Money do at sign-in) share one reading.
  static Future<Money> book({bool? everyone}) {
    if (kDemo) return Demo.read(() => DemoFinaxt.money(everyone ?? false));
    final had = _reading[everyone];
    if (had != null) return had;
    late final Future<Money> reading;
    reading = _readBook(everyone).whenComplete(() {
      if (identical(_reading[everyone], reading)) _reading.remove(everyone);
    });
    return _reading[everyone] = reading;
  }

  static Future<Money> _readBook(bool? everyone) async {
    final can = access;
    if (!can.loans) return Money();
    var all = can.everyone && everyone == true;
    try {
      var book = await _book(all);
      // Someone with no loans of their own (an approver, a teller, an
      // admin) would look at an empty page for good, and their role
      // sees the whole table, so they get every officer's. Where the
      // choice is offered, only the first read makes it for them.
      if (!all && book.isEmpty && (everyone == null || !can.everyone)) {
        all = true;
        book = await _book(true);
      }
      return Money(book: book, everyone: all);
    } catch (_) {
      return Money(everyone: all, bookFailed: true);
    }
  }

  /// The officer to keep to: nobody when every officer's loans are
  /// asked for, else the signed-in person.
  static Future<String?> _officer(bool everyone) async {
    if (everyone) return null;
    final me = await _me();
    if (me == null) throw StateError('nobody is signed in');
    return me;
  }

  /// The day's book without the loans themselves. The server counts
  /// each list; only the loans due today are read whole, because their
  /// installments are summed, and (for a person's own) the few newly
  /// overdue that Home speaks of.
  static Future<LoanBook> _book(bool everyone) async {
    final now = fxNow();
    final officer = await _officer(everyone);
    final table = Fx.tableOrNull(Fx.loans);
    if (table == null) throw StateError('table not mapped');

    Future<List<Loan>> read(List<String>? where, {int? limit}) async {
      if (where == null) return const [];
      final queries = [...where, Query.select(FxData.loanSelect())];
      final rows = limit == null
          ? await FxData.all(table, queries)
          : (await Core.instance.tablesDB.listRows(
              databaseId: Core.instance.db,
              tableId: table.$id,
              queries: [...queries, Query.limit(limit)],
              total: false,
            )).rows;
      return [for (final r in rows) _loan(r)];
    }

    final dueKey = FxData.l('dueDate');
    final reading = (
      read(FxData.listWhere(LoanList.due, now, officer: officer)),
      Future.wait([
        for (final l in LoanList.values)
          // The drafts are a convenience: the day's book does not
          // fail for want of their count.
          l == LoanList.drafts
              ? _count(table, l, now, officer).catchError((_) => 0)
              : _count(table, l, now, officer),
      ]),
      // Home's notices are a person's own, and only the last few days'.
      officer == null || dueKey == null
          ? Future.value(const <Loan>[])
          : read(
              FxData.freshWhere(now, officer),
              limit: 100,
            ).catchError((_) => const <Loan>[]),
    ).wait;
    final (due, sums, fresh) = await reading;
    final counts = {for (final (i, l) in LoanList.values.indexed) l: sums[i]};

    Map<String, int>? paid;
    var stray = 0;
    try {
      final rows = await FxData.paidOn(now);
      final byId = {for (final l in due) l.id: l};
      // What came in on loans that are not due today, by the loan.
      final others = <String, int>{};
      paid = {};
      for (final r in rows) {
        final on = FxCalc.wall(r.data[FxData.i('datePaid')]);
        if (on == null || !FxCalc.sameDay(on, now)) continue;
        final id = FxData.id(r.data[FxData.i('loan')]);
        final loan = byId[id];
        final sum = FxCalc.collected(
          amountPaid: FxData.amount(r.data[FxData.i('amountPaid')]),
          paid: r.data[FxData.i('paid')] == true,
          installment: loan?.installment,
        );
        if (loan != null) {
          paid[loan.id] = (paid[loan.id] ?? 0) + sum;
        } else if (id != null) {
          others[id] = (others[id] ?? 0) + sum;
        }
      }
      if (officer == null) {
        // A loan paid ahead of its day, or cleared by today's payment.
        stray = others.values.fold(0, (a, b) => a + b);
      } else if (others.isNotEmpty) {
        // Only this officer's count; whose each loan is has to be asked.
        // Should that fail, what came in on today's loans still stands:
        // the sum is then short of the strays, not unknown.
        try {
          final mine = await FxData.loansAmong(others.keys.toList(), officer);
          for (final id in mine.keys) {
            stray += others[id] ?? 0;
          }
        } catch (_) {}
      }
    } catch (_) {
      paid = null;
    }
    return LoanBook.counted(
      counts: counts,
      due: due,
      fresh: fresh,
      delinquentAccounts: await _delinquent(
        table,
        now,
        officer,
        counts[LoanList.delinquent] ?? 0,
      ),
      paidToday: paid,
      stray: stray,
    );
  }

  static Future<int> _count(
    DBTable table,
    LoanList? list,
    DateTime now,
    String? officer,
  ) async {
    final where = FxData.listWhere(list, now, officer: officer);
    return where == null ? 0 : PagedRows.count(table.$id, where);
  }

  /// How many accounts the delinquent loans belong to. Read as bare
  /// links, a few hundred at most; with more than that, or when it
  /// cannot be read, the number of loans stands in.
  static Future<int> _delinquent(
    DBTable table,
    DateTime now,
    String? officer,
    int loans,
  ) async {
    const most = 500;
    final account = FxData.l('account');
    final where = FxData.listWhere(LoanList.delinquent, now, officer: officer);
    if (loans == 0 || loans > most || account == null || where == null) {
      return loans;
    }
    try {
      final res = await Core.instance.tablesDB.listRows(
        databaseId: Core.instance.db,
        tableId: table.$id,
        queries: [
          ...where,
          Query.select([r'$id', account]),
          Query.limit(most),
        ],
        total: false,
      );
      return {
        for (final r in res.rows) FxData.id(r.data[account]) ?? r.$id,
      }.length;
    } catch (_) {
      return loans;
    }
  }

  // ── a list of loans, a page at a time ──────────────────────────

  /// What a search of the loans looks in, from the indexes the tables
  /// have: the loans' own columns, and through the account to whoever
  /// borrowed. The status is left out (the lists are the way to it),
  /// as are the vault and the officer.
  static SearchPlan get loanSearch {
    if (kDemo) return const SearchPlan([SearchProbe('borrower', own: false)]);
    final table = Fx.tableOrNull(Fx.loans);
    if (table == null) return const SearchPlan([]);
    return SearchPlan.of(
      table,
      Cells.table,
      skip: {?FxData.l('status')},
      links: {?FxData.l('account')},
      hidden: Cells.hidden,
    );
  }

  /// Whether the loans' status column has an index, so that counting a
  /// list is cheap enough to do for every chip.
  static bool get countsCheap {
    if (kDemo) return true;
    final status = FxData.l('status');
    final table = Fx.tableOrNull(Fx.loans);
    if (status == null || table == null) return false;
    return table.indexes.any((i) => i.columns.contains(status));
  }

  /// Word of the loans table's kept count changing. It is never the
  /// total of a list here (every list is part of the table); a change
  /// only says it is time to count the list again.
  static LiveCount? get loansLive {
    if (kDemo) return DemoFinaxt.live;
    final table = Fx.tableOrNull(Fx.loans);
    return table == null ? null : PagedRows.live(table.$id);
  }

  /// One page of [list] (every loan that is not over, for null), or
  /// what a search of them all finds.
  static Future<PageOf<Loan>> loans(
    PageAsk ask, {
    required LoanList? list,
    required bool everyone,
    required bool total,
  }) async {
    if (kDemo) return DemoFinaxt.loans(ask, list: list, everyone: everyone);
    final now = fxNow();
    final officer = await _officer(everyone);
    final table = Fx.tableOrNull(Fx.loans);
    if (table == null) throw StateError('table not mapped');
    PageOf<Loan> shown(PageOf<aw.Row> page) => PageOf(
      [for (final r in page.rows) _loan(r)],
      total: page.total,
      unpaged: page.unpaged,
      capped: page.capped,
    );
    if (!ask.searching) {
      final where = FxData.listWhere(list, now, officer: officer);
      if (where == null) return const PageOf([], total: 0);
      return shown(
        await PagedRows.page(
          table.$id,
          ask,
          where: where,
          select: FxData.loanSelect(),
          order: FxData.listOrder(list, now),
          total: total,
        ),
      );
    }
    // A search looks through every list at once: whoever looks a
    // borrower up does not know which one they are on.
    final where = FxData.listWhere(null, now, officer: officer)!;
    final plan = loanSearch;
    if (plan.paged) {
      return shown(
        await PagedRows.page(
          table.$id,
          ask,
          where: [plan.probes.single.query(ask.search), ...where],
          select: FxData.loanSelect(),
          order: FxData.listOrder(null, now),
          total: total,
        ),
      );
    }
    return shown(
      await PagedRows.search(
        table.$id,
        plan,
        ask.search,
        where: where,
        select: FxData.loanSelect(),
      ),
    );
  }

  /// Whether the loans can be asked for by their due date, and by the
  /// sum lent: the columns are mapped and this role may read them.
  static bool get asksByDue => kDemo || Fx.seen(Fx.loans, 'dueDate') != null;

  static List<String> get _sums => [
    ?Fx.seen(Fx.loans, 'principal'),
    ?Fx.seen(Fx.loans, 'amount'),
  ];

  static bool get asksBySum => kDemo || (_sums.isNotEmpty && coin != null);

  /// The loans inside [window], for a search that names a status, a
  /// due date or how late: one page of them, narrowed to what [ask]
  /// searches for and, with [sum], to those lent or to be repaid in
  /// exactly that many minor units. The same questions the lists ask,
  /// with another window.
  static Future<PageOf<Loan>> loansIn(
    LoanWindow window,
    PageAsk ask, {
    required bool everyone,
    int? sum,
  }) async {
    if (kDemo) {
      return DemoFinaxt.loansIn(window, ask, everyone: everyone, sum: sum);
    }
    final officer = await _officer(everyone);
    final table = Fx.tableOrNull(Fx.loans);
    final status = FxData.l('status');
    if (table == null || status == null) throw StateError('not mapped');
    final due = FxData.l('dueDate');
    final inside = window.where(status: status, due: due);
    if (inside == null) throw StateError('due date not mapped');
    final by = FxData.l('officer');
    if (officer != null && by == null) throw StateError('officer not mapped');
    final sums = _sums;
    if (sum != null && sums.isEmpty) throw StateError('amounts not mapped');
    final where = [
      if (officer != null) Query.equal(by!, officer),
      ...inside,
      if (sum != null)
        sums.length == 1
            ? Query.equal(sums.single, sum)
            : Query.or([for (final c in sums) Query.equal(c, sum)]),
    ];
    PageOf<Loan> shown(PageOf<aw.Row> page) => PageOf(
      [for (final r in page.rows) _loan(r)],
      total: page.total,
      unpaged: page.unpaged,
      capped: page.capped,
    );
    final plan = loanSearch;
    if (ask.searching && !plan.paged) {
      return shown(
        await PagedRows.search(
          table.$id,
          plan,
          ask.search,
          where: where,
          select: FxData.loanSelect(),
          limit: ask.size,
        ),
      );
    }
    return shown(
      await PagedRows.page(
        table.$id,
        ask,
        where: [
          if (ask.searching) plan.probes.single.query(ask.search),
          ...where,
        ],
        select: FxData.loanSelect(),
        order: [
          if (window.byDue && due != null)
            Query.orderAsc(due)
          else
            Query.orderDesc(r'$updatedAt'),
        ],
        total: false,
      ),
    );
  }

  /// The loans of [accounts] that are not over, the latest changed
  /// first: what a borrower owes, read in one request.
  static Future<List<Loan>> loansOf(
    List<String> accounts, {
    required bool everyone,
  }) async {
    if (accounts.isEmpty) return const [];
    if (kDemo) return DemoFinaxt.loansOf(accounts, everyone: everyone);
    final officer = await _officer(everyone);
    final table = Fx.tableOrNull(Fx.loans);
    final account = Fx.seen(Fx.loans, 'account');
    if (table == null || account == null) throw StateError('not mapped');
    final res = await Core.instance.tablesDB.listRows(
      databaseId: Core.instance.db,
      tableId: table.$id,
      queries: [
        Query.equal(account, accounts.take(100).toList()),
        ...FxData.listWhere(null, fxNow(), officer: officer)!,
        Query.select(FxData.loanSelect()),
        Query.orderDesc(r'$updatedAt'),
        Query.limit(50),
      ],
      total: false,
    );
    return [for (final r in res.rows) _loan(r)];
  }

  /// How many loans [list] holds; null when that could not be counted.
  /// With [search], how many loans of every list it finds instead, as
  /// [loans] looks: null where the search is a short list of matches
  /// with no count to compare.
  static Future<int?> loanCount(
    LoanList? list, {
    required bool everyone,
    String search = '',
  }) {
    final plan = search.isEmpty ? null : loanSearch;
    if (plan != null && !plan.paged) return Future.value();
    if (kDemo) {
      return DemoFinaxt.count(
        list,
        everyone: everyone,
      ).then<int?>((n) => n, onError: (_) => null);
    }
    return () async {
      final table = Fx.tableOrNull(Fx.loans);
      if (table == null) return null;
      final now = fxNow();
      final officer = await _officer(everyone);
      if (plan == null) return _count(table, list, now, officer);
      return PagedRows.count(table.$id, [
        plan.probes.single.query(search),
        ...FxData.listWhere(null, now, officer: officer)!,
      ]);
    }().then<int?>((n) => n, onError: (_) => null);
  }

  /// The vaults, each with how many of its loans are being repaid.
  static Future<List<Vault>> vaults() async {
    if (kDemo) return DemoFinaxt.money(false).vaults!;
    final rows = await FxData.vaults();
    return Future.wait([
      for (final r in rows)
        FxData.activeLoans(
          r.$id,
        ).then<int?>((n) => n, onError: (_) => null).then((n) => _vault(r, n)),
    ]);
  }

  /// The vaults a loan can be paid out from, with what each holds
  /// where the role is shown it.
  static Future<List<Vault>> vaultChoices() async {
    if (kDemo) return Demo.read(() => DemoFinaxt.money(false).vaults!);
    final rows = await FxData.vaults();
    return [for (final r in rows) _vault(r, null)];
  }

  static Future<LoanDetail> loan(String id) async {
    if (kDemo) return Demo.read(() => DemoFinaxt.loan(id));
    final row = await FxData.loan(id);
    final loan = _loan(row);
    final payout = _payout(row, loan);
    final canApprove = FxPay.mayApprove(
      status: loan.status,
      approver: Fx.may(Fx.approve),
    );
    final canPay = FxPay.mayPay(
      status: loan.status,
      seesLoans: Fx.shows(Fx.loans),
      addsTransactions: Fx.adds(Fx.transactions),
    );
    final table = Fx.tableOrNull(Fx.loans);
    // Asked of the row as stored, so the app's lock rule sees the
    // status the server has.
    final canEdit =
        table != null &&
        LoanForms.mayChange(
          table,
          row.data,
          FxData.text(row.data[FxData.l('status')]),
        );
    final canSubmit =
        canEdit && loan.status == 'incomplete' && _writes(table, 'status');
    final canTerminate =
        table != null &&
        _writes(table, 'status') &&
        FxPay.mayTerminate(
          status: loan.status,
          terminator: Fx.may(Fx.terminate),
        );
    try {
      final rows = await FxData.schedule(id);
      final steps = [for (final r in rows) _step(r)];
      final at = FxPay.current([
        for (final s in steps) (id: s.id, open: s.open, index: s.index),
      ], loan.nextId);
      aw.Row? current;
      for (final r in rows) {
        if (r.$id == at) current = r;
      }
      return LoanDetail(
        loan: loan,
        schedule: steps,
        current: current == null ? null : _step(current),
        basis: _basis(row, current),
        canPay: canPay,
        canApprove: canApprove,
        canEdit: canEdit,
        canSubmit: canSubmit,
        canTerminate: canTerminate,
        payout: payout,
      );
    } catch (_) {
      return LoanDetail(
        loan: loan,
        schedule: const [],
        scheduleFailed: true,
        canApprove: canApprove,
        canEdit: canEdit,
        canSubmit: canSubmit,
        canTerminate: canTerminate,
        payout: payout,
      );
    }
  }

  /// Whether this person's role may write the loans' [column].
  static bool _writes(DBTable table, String column) {
    final key = FxData.l(column);
    return key != null &&
        !PermissionResolver.instance.columnDenied(
          table.$id,
          key,
          roles.Action.update,
        );
  }

  /// A company's name, from the row an account links to.
  static String firmName(Object? firm) => _firm(firm);

  /// An employee's name, from their row.
  static String personName(Object? employee) => _person(employee);

  /// Where an approved loan's payout stands, and what this person may
  /// do about it. Read as the desktop reads them, past what the role
  /// is shown: the guards have to be the true ones.
  static Payout? _payout(aw.Row row, Loan loan) {
    if (loan.status != 'approved') return null;
    Object? of(String? key) => key == null ? null : row.data[key];
    final fund = of(FxData.l('fund'));
    final held = FxData.map(fund);
    final balance = FxData.f('balance');
    final table = Fx.tableOrNull(Fx.loans);
    final column = FxData.l('fund');
    var grant = false;
    try {
      grant =
          table != null &&
          column != null &&
          AppAccessHelper.instance.canEditColumn(table.$id, column);
    } catch (_) {}
    return Payout(
      basis: PayoutBasis(
        status: loan.status,
        fund: FxData.id(fund),
        balance: balance == null ? null : FxData.amount(held?[balance]),
        principal: FxData.amount(of(FxData.l('principal'))),
        processingFee: FxData.amount(of(FxData.l('processingFee'))),
        insurance: FxData.amount(of(FxData.l('insurance'))),
        processingPaid: of(FxData.l('processingPaid')) == true,
        insurancePaid: of(FxData.l('insurancePaid')) == true,
      ),
      vault: loan.vault,
      seesBalance: Fx.seen(Fx.funds, 'balance') != null,
      mayVault: grant,
      // The desktop has no role action for taking a fee and leaves it
      // to the tables' permissions, as with a repayment.
      mayFee: Fx.shows(Fx.loans) && Fx.adds(Fx.transactions),
      mayWaive: Fx.may(Fx.waiveFees),
      mayDisburse: Fx.may(Fx.disburse),
    );
  }

  /// What a payment on [loan] is measured against, with [current] the
  /// installment it would go to. Read as the desktop reads them, past
  /// what the role is shown: the sum sent has to be the one the server
  /// expects, and the limits have to be the true ones.
  static PayBasis _basis(aw.Row loan, aw.Row? current) {
    Object? of(aw.Row? row, String? key) => key == null ? null : row?.data[key];
    final balance = FxData.amount(of(current, FxData.i('balance')));
    // What has been repaid counts as read only when its column is
    // mapped and came back holding a number or nothing at all.
    final paidKey = FxData.l('amountPaid');
    final paid = of(loan, paidKey);
    return PayBasis(
      installment: current?.$id,
      fund: FxData.id(of(loan, FxData.l('fund'))),
      opening: FxPay.opening(
        installment: FxData.amount(of(loan, FxData.l('installment'))),
        balance: balance,
      ),
      owed: FxPay.owed(
        amount: FxData.amount(of(loan, FxData.l('amount'))),
        paid: FxData.amount(paid),
        known:
            paidKey != null &&
            loan.data.containsKey(paidKey) &&
            (paid == null || FxData.amount(paid) != null),
      ),
      left: balance,
      taken: FxData.amount(of(current, FxData.i('amountPaid'))),
    );
  }

  /// The loans waiting for this person's approval; none for a role
  /// that may not approve.
  /// The loans waiting to be approved, [limit] of them from [offset]
  /// on, with how many there are in all when [total] asks.
  static Future<PageOf<Loan>> pendingPage({
    int offset = 0,
    int limit = 100,
    bool total = false,
  }) async {
    if (kDemo) {
      final all = DemoFinaxt.pending();
      return PageOf(all.skip(offset).take(limit).toList(), total: all.length);
    }
    if (!Fx.may(Fx.approve) || !Fx.shows(Fx.loans)) {
      return const PageOf([], total: 0);
    }
    final res = await FxData.pending(
      offset: offset,
      limit: limit,
      total: total,
    );
    return PageOf([
      for (final r in res.rows) _loan(r),
    ], total: total ? res.total : null);
  }

  static Future<VaultDetail> vault(String id) async {
    if (kDemo) return Demo.read(() => DemoFinaxt.vault(id));
    final row = await FxData.vault(id);
    final count = await FxData.activeLoans(
      id,
    ).then<int?>((n) => n, onError: (_) => null);
    final vault = _vault(row, count);
    // What a vault earns and spends is for those the desktop shows its
    // vault dashboard to; the rest see what it holds.
    if (!access.analytics) return VaultDetail(vault: vault);
    final now = fxNow();
    try {
      final years = await Future.wait([
        FxData.summary(id, now.year - 1, 'in'),
        FxData.summary(id, now.year - 1, 'out'),
        FxData.summary(id, now.year, 'in'),
        FxData.summary(id, now.year, 'out'),
      ]);
      return VaultDetail(
        vault: vault,
        flow: flow(now, [...years[0], ...years[2]], [...years[1], ...years[3]]),
      );
    } catch (_) {
      return VaultDetail(vault: vault, flowFailed: true);
    }
  }

  /// The twelve months ending with [now]'s, from two years of monthly
  /// totals laid end to end (last year's, then this year's).
  static List<FlowMonth> flow(
    DateTime now,
    List<int> revenue,
    List<int> spend,
  ) => [
    for (var i = now.month; i < now.month + 12; i++)
      FlowMonth(DateTime(now.year - 1, i + 1), revenue[i], spend[i]),
  ];

  // ── rows into what the pages show ──────────────────────────────

  static T? _cell<T>(Map<String, dynamic>? data, String table, String column) {
    final key = Fx.seen(table, column);
    final value = key == null ? null : data?[key];
    return value is T ? value : null;
  }

  static Loan _loan(aw.Row r) {
    final d = r.data;
    Object? cell(String column) => _cell<Object>(d, Fx.loans, column);
    final account = FxData.map(cell('account'));
    final person = FxData.map(
      _cell<Object>(account, Fx.accounts, 'individual'),
    );
    final firm = _cell<Object>(account, Fx.accounts, 'entity');
    final accountName = FxData.text(
      _cell<Object>(account, Fx.accounts, 'name'),
    );
    final mobile = FxData.text(_cell<Object>(person, Fx.individuals, 'mobile'));
    final officer = cell('officer');
    final fund = cell('fund');
    final status = FxData.text(cell('status'));
    final rate = cell('rate');
    return Loan(
      id: r.$id,
      borrower: FxCalc.borrower(
        first: FxData.text(_cell<Object>(person, Fx.individuals, 'firstname')),
        last: FxData.text(_cell<Object>(person, Fx.individuals, 'lastname')),
        entity: _firm(firm),
        account: accountName,
      ),
      // A loan with no status yet has not been finished (desktop:
      // actions/loans.dart 204-206).
      status: status.isEmpty ? 'incomplete' : status,
      statusLabel: _label(Fx.loans, 'status', status),
      account: accountName,
      accountId: FxData.id(cell('account')),
      company: person == null && firm != null,
      face: FxFaces.of(person),
      firmId: person == null ? FxData.id(firm) : null,
      mobile: mobile.isEmpty ? null : mobile,
      principal: FxData.amount(cell('principal')),
      rate: rate is num
          ? rate.toDouble()
          : rate is String
          ? double.tryParse(rate)
          : null,
      term: FxData.amount(cell('repaymentTerm')),
      unit: cell('unit') as String?,
      installments: FxData.amount(cell('installments')),
      measure: cell('measure') as String?,
      compounded: cell('compounded') == true,
      installment: FxData.amount(cell('installment')),
      interest: FxData.amount(cell('interest')),
      amount: FxData.amount(cell('amount')),
      paid: FxData.amount(cell('amountPaid')),
      processingFee: FxData.amount(cell('processingFee')),
      processingPaid: cell('processingPaid') as bool?,
      insurance: FxData.amount(cell('insurance')),
      insurancePaid: cell('insurancePaid') as bool?,
      officer: _person(officer),
      officerId: FxData.id(officer),
      vault: FxData.text(_cell<Object>(FxData.map(fund), Fx.funds, 'name')),
      vaultId: FxData.id(fund),
      issued: FxCalc.wall(cell('dateIssued')),
      disbursed: switch (cell('disbursed')) {
        final bool b => b,
        _ => null,
      },
      due: FxCalc.wall(cell('dueDate')),
      updated: FxCalc.instant(r.$updatedAt),
      nextId: FxData.id(d[FxData.l('nextPayment')]),
      row: r,
    );
  }

  /// A company's name. The app has no keys for the companies table, so
  /// this takes its `name`, else the name the table gives its rows.
  static String _firm(Object? firm) {
    final data = FxData.map(firm);
    if (data == null) return '';
    final named = FxData.text(data[Fx.col(Fx.entities, 'name') ?? 'name']);
    if (named.isNotEmpty) return named;
    try {
      final column = Fx.table(Fx.accounts).getColumnByKey(FxData.a('entity')!);
      final table = column is ColumnRelationship
          ? Cells.table(column.relatedTable)
          : null;
      if (table == null) return '';
      final id = FxData.id(firm) ?? '';
      final title = Cells.title(table, data, id);
      return title == id ? '' : title;
    } catch (_) {
      return '';
    }
  }

  /// An employee's name.
  static String _person(Object? employee) {
    final data = FxData.map(employee);
    if (data == null) return '';
    String part(String column) =>
        FxData.text(_cell<Object>(data, Fx.employees, column));
    final full = part('fullname');
    return full.isNotEmpty
        ? full
        : FxCalc.borrower(first: part('firstname'), last: part('lastname'));
  }

  /// The workspace's own word for an option; empty when it has none.
  static String _label(String table, String column, String value) {
    if (value.isEmpty) return '';
    try {
      final c = Fx.table(table).getColumnByKey(Fx.col(table, column)!);
      if ((c.options ?? const []).isEmpty) return '';
      final label = Cells.choiceLabel(c, value);
      return label == value ? '' : label;
    } catch (_) {
      return '';
    }
  }

  static Installment _step(aw.Row r) {
    Object? cell(String column) =>
        _cell<Object>(r.data, Fx.installments, column);
    // Its place and whether it is open decide where a payment goes, so
    // they are read whatever the role is shown.
    final index = FxData.i('index'), paid = FxData.i('paid');
    return Installment(
      id: r.$id,
      index: FxData.amount(index == null ? null : r.data[index]) ?? 0,
      open: paid != null && r.data[paid] == false,
      due: FxCalc.wall(cell('dueDate')),
      balance: FxData.amount(cell('balance')),
      amountPaid: FxData.amount(cell('amountPaid')),
      paid: cell('paid') == true,
      partial: cell('isPartial') == true,
      overdue: cell('overdue') == true,
      datePaid: FxCalc.wall(cell('datePaid')),
    );
  }

  static Vault _vault(aw.Row r, int? activeLoans) {
    Object? cell(String column) => _cell<Object>(r.data, Fx.funds, column);
    final currency = FxData.map(cell('currency'));
    final code = FxData.text(currency?[Fx.col(Fx.currencies, 'code')]);
    return Vault(
      id: r.$id,
      name: FxData.text(cell('name')),
      code: code.isNotEmpty ? code : Fx.currency?.currencyCode ?? '',
      balance: FxData.amount(cell('balance')),
      outstanding: FxData.amount(cell('outstanding')),
      activeLoans: activeLoans,
      bank: FxData.text(cell('bank')),
      accountNumber: FxData.text(cell('accountNumber')),
    );
  }
}
