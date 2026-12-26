// Finaxt's rules and reads. The rules are the desktop's (its files are
// named beside each), kept free of the server so they can be tested;
// the reads go through the client's own column names and page through
// everything there is.
import 'dart:convert';
import 'dart:math';

import 'package:appwrite/appwrite.dart';
import 'package:appwrite/models.dart' as aw;
import 'package:elvendb/apis/core.dart';
import 'package:elvendb/apps/finaxt/keys.dart';
import 'package:elvendb/apps/shared/person_name.dart';
import 'package:elvendb/models/db.dart';

/// The lists a loan can be on.
enum LoanList {
  due,
  overdue,
  highRisk,
  defaulted,
  delinquent,
  approved,
  pending,

  /// Not sent for approval yet: begun, and still being filled in.
  drafts,
}

// ── the rules ─────────────────────────────────────────────────────

class FxCalc {
  FxCalc._();

  /// From this many days late a loan is high risk, defaulted, and its
  /// account delinquent (desktop: elements/collections.dart 146-177).
  static const highRiskFrom = 30;
  static const defaultedOver = 90;
  static const delinquentOver = 180;

  /// An overdue loan is new to the person for this many days, and Home
  /// says so; after that it is on the Money page like the rest.
  static const freshDays = 7;

  /// A stored date as it was entered. The desktop sends the time on the
  /// wall with no zone and reads it back the same way (elements/
  /// collections.dart 227-243, actions/payment.dart 315), so the zone
  /// the server puts on it is dropped, not converted.
  static DateTime? wall(Object? stored) {
    final t = switch (stored) {
      DateTime date => date,
      String text => DateTime.tryParse(text),
      _ => null,
    };
    if (t == null) return null;
    return DateTime(t.year, t.month, t.day, t.hour, t.minute, t.second);
  }

  /// A true moment, such as when a row was last changed, in the phone's
  /// own time.
  static DateTime? instant(Object? stored) => switch (stored) {
    DateTime date => date.toLocal(),
    String text => DateTime.tryParse(text)?.toLocal(),
    _ => null,
  };

  /// Whole days (of 24 hours) since [due].
  static int daysOverdue(DateTime due, DateTime now) =>
      now.difference(due).inDays;

  /// Which waiting or late list a loan is on; null for one that is on
  /// neither (a loan being repaid on time, or one that is over).
  static LoanList? tier(String? status, DateTime? due, DateTime now) {
    if (status == 'approved') return LoanList.approved;
    if (status == 'pending') return LoanList.pending;
    // A loan with no status yet has not been finished (desktop:
    // actions/loans.dart 204-206).
    if (status == null || status.isEmpty || status == 'incomplete') {
      return LoanList.drafts;
    }
    if (status != 'overdue') return null;
    if (due == null) return LoanList.overdue;
    final days = daysOverdue(due, now);
    if (days > delinquentOver) return LoanList.delinquent;
    if (days > defaultedOver) return LoanList.defaulted;
    if (days >= highRiskFrom) return LoanList.highRisk;
    return LoanList.overdue;
  }

  static bool sameDay(DateTime a, DateTime b) =>
      a.year == b.year && a.month == b.month && a.day == b.day;

  /// A loan being repaid whose next money falls due on [now]'s day.
  static bool dueToday(String? status, DateTime? due, DateTime now) =>
      due != null &&
      (status == 'ongoing' || status == 'overdue') &&
      sameDay(due, now);

  /// The share of what was due that came in, 0 to 100; null when
  /// nothing was due.
  static double? rate(int collected, int due) =>
      due <= 0 ? null : (collected / due * 100).clamp(0, 100).toDouble();

  /// "63.7%", or a dash when nothing was due.
  static String rateText(double? rate) =>
      rate == null ? '–' : '${rate.toStringAsFixed(1)}%';

  /// Who a loan is to: the person, else the company, else whatever the
  /// account is called.
  static String borrower({
    String first = '',
    String last = '',
    String entity = '',
    String account = '',
  }) {
    final person = PersonName.join(first, last);
    if (person.isNotEmpty) return person;
    if (entity.trim().isNotEmpty) return entity.trim();
    return account.trim();
  }

  /// What one payment on an installment came to. Old rows have no
  /// amount on them; a paid one of those took the whole installment.
  static int collected({
    int? amountPaid,
    bool paid = false,
    int? installment,
  }) => amountPaid ?? (paid ? installment ?? 0 : 0);

  /// An annual rate kept as a fraction, as a person reads it: 0.18 is
  /// "18%", 0.125 is "12.5%".
  static String percent(double fraction) {
    final text = (fraction * 100).toStringAsFixed(2);
    return '${text.replaceAll(RegExp(r'0+$'), '').replaceAll(RegExp(r'\.$'), '')}%';
  }
}

/// Which loans a list holds, as one rule the server is asked with and
/// the phone can apply itself: the same loans [FxCalc.tier] and
/// [FxCalc.dueToday] sort a loan onto, said as bounds on its due date.
class LoanWindow {
  const LoanWindow({
    this.statuses = const [],
    this.from,
    this.to,
    this.after,
    this.upTo,
    this.undated = false,
    this.blank = false,
  });

  /// The loans on [list] as of [now]; every loan that is not over when
  /// [list] is null.
  factory LoanWindow.of(LoanList? list, DateTime now) {
    // Whole days late are counted in 24 hours, so "30 days or more" is
    // "due no later than 30 days ago", to the second.
    DateTime ago(int days) => now.subtract(Duration(days: days));
    const late = ['overdue'];
    return switch (list) {
      null => const LoanWindow(),
      LoanList.due => LoanWindow(
        statuses: Fx.active,
        from: DateTime(now.year, now.month, now.day),
        to: DateTime(now.year, now.month, now.day, 23, 59, 59, 999),
      ),
      LoanList.overdue => LoanWindow(
        statuses: late,
        after: ago(FxCalc.highRiskFrom),
        undated: true,
      ),
      LoanList.highRisk => LoanWindow(
        statuses: late,
        upTo: ago(FxCalc.highRiskFrom),
        after: ago(FxCalc.defaultedOver + 1),
      ),
      LoanList.defaulted => LoanWindow(
        statuses: late,
        upTo: ago(FxCalc.defaultedOver + 1),
        after: ago(FxCalc.delinquentOver + 1),
      ),
      LoanList.delinquent => LoanWindow(
        statuses: late,
        upTo: ago(FxCalc.delinquentOver + 1),
      ),
      LoanList.approved => const LoanWindow(statuses: ['approved']),
      LoanList.pending => const LoanWindow(statuses: ['pending']),
      LoanList.drafts => const LoanWindow(
        statuses: ['incomplete'],
        blank: true,
      ),
    };
  }

  /// The statuses on the list; empty for every status but the ones
  /// that say a loan is over ([Fx.hidden]).
  final List<String> statuses;

  /// Due within these two, both counted in.
  final DateTime? from, to;

  /// Due later than this.
  final DateTime? after;

  /// Due no later than this.
  final DateTime? upTo;

  /// A loan with no due date is on the list all the same.
  final bool undated;

  /// A loan with no status at all is on the list too: the desktop reads
  /// one as incomplete.
  final bool blank;

  bool get _dated =>
      from != null || to != null || after != null || upTo != null;

  /// Whether a loan with this [status] and [due] date is on the list.
  bool admits(String? status, DateTime? due) {
    if (statuses.isEmpty) return !Fx.hidden.contains(status);
    final none = status == null || status.isEmpty;
    if (!(blank && none) && !statuses.contains(status)) return false;
    if (!_dated) return true;
    if (due == null) return undated;
    return (from == null || !due.isBefore(from!)) &&
        (to == null || !due.isAfter(to!)) &&
        (after == null || due.isAfter(after!)) &&
        (upTo == null || !due.isAfter(upTo!));
  }

  /// The list as queries on the client's own [status] and [due]
  /// columns. Null when nothing can be on it: a list that goes by the
  /// due date, in a workspace that has not mapped one.
  List<String>? where({required String status, required String? due}) {
    final out = [
      if (statuses.isEmpty)
        // As the desktop's own list of loans asks it.
        Query.notContains(status, Fx.hidden)
      else if (blank)
        Query.or([
          Query.isNull(status),
          Query.equal(
            status,
            statuses.length == 1 ? statuses.single : statuses,
          ),
        ])
      else
        Query.equal(status, statuses.length == 1 ? statuses.single : statuses),
    ];
    if (!_dated) return out;
    if (due == null) return undated ? out : null;
    // The time on the wall with no zone, as the desktop writes dates.
    String wall(DateTime at) => at.toIso8601String();
    final range = [
      if (from != null && to != null)
        Query.between(due, wall(from!), wall(to!)),
      if (after != null) Query.greaterThan(due, wall(after!)),
      if (upTo != null) Query.lessThanEqual(due, wall(upTo!)),
    ];
    if (undated) {
      out.add(
        Query.or([
          Query.isNull(due),
          range.length == 1 ? range.single : Query.and(range),
        ]),
      );
    } else {
      out.addAll(range);
    }
    return out;
  }

  /// Whether the list reads longest overdue first; the others read
  /// latest changed first.
  bool get byDue => statuses.isNotEmpty && _dated;
}

/// The length a loan's term and the gap between its installments are
/// counted in.
enum LoanPeriod {
  week(52, 1),
  month(12, 4),
  quarter(4, 13),
  year(1, 52);

  const LoanPeriod(this.perYear, this.weeks);

  final int perYear;

  /// How many weeks one is taken to be when installments are counted
  /// against a term (desktop: actions/loan_calculator.dart 148-159).
  final int weeks;

  /// A name the app does not know counts as months, as on the desktop.
  static LoanPeriod byName(String? name) =>
      values.firstWhere((p) => p.name == name, orElse: () => month);
}

/// The desktop's loan sums (actions/loan_calculator.dart), in minor
/// units throughout.
class LoanCalc {
  LoanCalc._();

  /// Total to repay, interest, and one installment.
  static ({int amount, int interest, int installment}) calculate({
    required int principal,
    required double rateDecimal,
    required int repaymentTerm,
    required LoanPeriod unit,
    required bool compounded,
    required int installments,
  }) {
    if (principal <= 0 || rateDecimal <= 0 || repaymentTerm <= 0) {
      return (amount: principal, interest: 0, installment: 0);
    }
    final periodic = rateDecimal / unit.perYear;
    final double grown = compounded
        ? principal * pow(1 + periodic, repaymentTerm).toDouble() - principal
        : principal * periodic * repaymentTerm;
    final interest = grown.round();
    final amount = principal + interest;
    return (
      amount: amount,
      interest: interest,
      installment: installments > 0 ? (amount / installments).round() : 0,
    );
  }

  /// Whether the sums are worked out at all: only while the loan has
  /// not been approved, and once it has a principal, a rate and a term
  /// (desktop: actions/loan_capability_handler.dart 42-57).
  static bool runs({
    required String? status,
    required int? principal,
    required double? rate,
    required int? term,
    required String? unit,
  }) =>
      (status == null || status == 'incomplete' || status == 'pending') &&
      (principal ?? 0) > 0 &&
      (rate ?? 0) > 0 &&
      (term ?? 0) > 0 &&
      unit != null;

  /// The sums when the installment is set by hand: the total is that
  /// many installments, and the interest whatever it leaves over the
  /// principal, never less than nothing (desktop: actions/
  /// loan_calculator.dart 90-113).
  static ({int amount, int interest, int installment}) manual({
    required int installment,
    required int installments,
    required int principal,
  }) {
    if (installments <= 0) {
      return (amount: principal, interest: 0, installment: installment);
    }
    final amount = installment * installments;
    final interest = amount - principal;
    return (
      amount: amount,
      interest: interest < 0 ? 0 : interest,
      installment: installment,
    );
  }

  /// The most installments, one every [measure], that fit in [term]
  /// [unit]s.
  static int mostInstallments({
    required int term,
    required LoanPeriod unit,
    required LoanPeriod measure,
  }) => term * unit.weeks ~/ measure.weeks;

  /// What is wrong with the number of installments, or null (desktop:
  /// actions/loan_calculator.dart 115-146). The desktop only remarks on
  /// it, and so does the phone: a loan is saved all the same.
  static CountFault? countFault({
    required int installments,
    required LoanPeriod measure,
    required int term,
    required LoanPeriod unit,
  }) {
    if (installments <= 0) return CountFault.notPositive;
    if (term <= 0) return null;
    final most = mostInstallments(term: term, unit: unit, measure: measure);
    if (most <= 0) return CountFault.intervalTooLong;
    if (installments > most) return CountFault.tooMany;
    return null;
  }
}

/// Why a number of installments does not sit well with a loan's term.
enum CountFault {
  /// Nought, or less.
  notPositive,

  /// One interval between installments is longer than the whole term.
  intervalTooLong,

  /// More installments than the term has room for.
  tooMany,
}

/// Why a payment may not be sent as it stands.
enum PayFault {
  /// The loan has no vault to pay into.
  noFund,

  /// Nothing typed, or not a number.
  noAmount,

  /// Zero or less.
  notPositive,

  /// The day chosen has not come yet.
  future,

  /// Every installment is paid.
  noInstallment,

  /// What is still owed on the loan, or left on the installment,
  /// cannot be read, so the amount cannot be checked against it.
  unknownOwed,

  /// More than is left on the installment it goes to.
  overInstallment,

  /// More than is still owed on the loan.
  overOwed,
}

/// What a payment is measured against: the loan's own rows as the
/// server holds them, read past what the role is shown. The sheet shows
/// these, and the same are read again just before anything is sent; a
/// payment only goes when nothing here has moved in between.
class PayBasis {
  const PayBasis({
    this.installment,
    this.fund,
    this.opening,
    this.owed,
    this.left,
    this.taken,
  });

  /// The installment a payment goes to; null when all are paid.
  final String? installment;

  /// The vault it goes into; null when the loan has none.
  final String? fund;

  /// What the amount starts at.
  final int? opening;

  /// Still owed on the whole loan; null when that cannot be read.
  final int? owed;

  /// Still to pay on the installment, and what has been paid on it, as
  /// its row has them.
  final int? left;
  final int? taken;

  /// The most one payment may be: what is left on its installment.
  /// What the server does with more than that is not known, so the
  /// phone never sends it.
  int? get limit => left ?? opening;

  @override
  bool operator ==(Object other) =>
      other is PayBasis &&
      other.installment == installment &&
      other.fund == fund &&
      other.opening == opening &&
      other.owed == owed &&
      other.left == left &&
      other.taken == taken;

  @override
  int get hashCode =>
      Object.hash(installment, fund, opening, owed, left, taken);
}

/// The rules for recording a repayment and approving a loan. The
/// request is the desktop's (actions/payment.dart 256-345); the limits
/// on the amount and the day are the phone's own, because the server's
/// answer to an overpayment or a day to come is not known.
class FxPay {
  FxPay._();

  /// A repayment is taken on a loan being repaid, by someone who may
  /// see the loan and may add transactions (the desktop has no role
  /// action for it and leaves it to the tables' permissions).
  static bool mayPay({
    required String status,
    required bool seesLoans,
    required bool addsTransactions,
  }) =>
      (status == 'ongoing' || status == 'overdue') &&
      seesLoans &&
      addsTransactions;

  /// A loan is approved while it is pending, by someone holding the
  /// approve action. The app's lock rule is not asked: the desktop
  /// keeps Submit from a locked row but offers Approve all the same
  /// (actions/loans.dart 85-102), and a rule that shuts a loan once it
  /// is submitted would otherwise leave nothing to approve.
  static bool mayApprove({required String status, required bool approver}) =>
      status == 'pending' && approver;

  /// Loans that have been ended already, or put away: there is nothing
  /// left to terminate.
  static const ended = ['terminated', 'rejected', 'archived'];

  /// Whether a loan in [status] is offered to be terminated to someone
  /// who is, or is not, a [terminator]. The desktop offers it for any
  /// saved loan to whoever holds the action (actions/loans.dart
  /// 169-190); the phone leaves out the loans it would change nothing
  /// for.
  static bool mayTerminate({
    required String status,
    required bool terminator,
  }) => terminator && !closed(status);

  /// Nothing is left to end: it has ended, or is paid off.
  static bool closed(String status) =>
      status == 'cleared' || ended.contains(status);

  /// What the server is asked to end a loan with: it sets the status,
  /// clears what was next due and late, and keeps a record. No money
  /// moves.
  static Map<String, dynamic> endBody({
    required String installId,
    required String loanId,
    required String dbId,
    String reason = '',
  }) {
    // One line, as the server keeps it.
    final why = reason.replaceAll(RegExp(r'\s+'), ' ').trim();
    return {
      'mode': 'terminate',
      'appInstallId': installId,
      'loanId': loanId,
      'dbId': dbId,
      if (why.isNotEmpty)
        'reason': why.length > 200 ? why.substring(0, 200) : why,
    };
  }

  /// What the server's answer to ending a loan comes to: 'done',
  /// 'already', 'moved', 'denied', 'refused', 'old' for a server that
  /// does not end loans yet, and null when nobody knows.
  static String? endOf(FxReply? reply) {
    if (reply == null) return null;
    if (reply.ok) return 'done';
    return switch (reply.code) {
      'already_terminated' => 'already',
      'loan_cleared' || 'loan_closed' => 'moved',
      'not_allowed' || 'wrong_workspace' => 'denied',
      'bad_mode' => 'old',
      _ => 'refused',
    };
  }

  /// What terminating writes: the status alone (actions/loans.dart
  /// 208-212). No money is moved back.
  static Map<String, dynamic> terminated(String statusColumn) => {
    statusColumn: 'terminated',
  };

  /// The installment a payment goes to: the one the loan names as next
  /// if the server says it is not paid, else the first unpaid one in
  /// order (desktop: actions/payment.dart 95-137). An installment is
  /// open when the server says in so many words that it is not paid.
  static String? current(
    List<({String id, bool open, int index})> schedule,
    String? next,
  ) {
    if (next != null) {
      for (final i in schedule) {
        if (i.id == next && i.open) return i.id;
      }
    }
    ({String id, bool open, int index})? first;
    for (final i in schedule) {
      if (i.open && (first == null || i.index < first.index)) first = i;
    }
    return first?.id;
  }

  /// What the amount starts at: what is left on the installment it
  /// goes to. The loan's own installment is not it: the last one takes
  /// up what rounding left over, one paid in part has less left, and
  /// the server refuses more than the balance. Only where the balance
  /// was never written does the loan's installment stand in for it.
  static int? opening({int? installment, int? balance}) =>
      balance ?? installment;

  /// Still owed on the whole loan: the total less what has been
  /// repaid. A loan nothing has been paid on has an empty [paid], and
  /// that is nothing paid. Null when the total cannot be read, or when
  /// [known] says the repaid sum itself could not be: then nobody can
  /// say what is owed, and it is not taken to be the whole loan.
  static int? owed({int? amount, int? paid, bool known = true}) =>
      amount == null || !known ? null : amount - (paid ?? 0);

  /// The first thing wrong with a payment, or null when it may be sent.
  /// The first four are the desktop's guards in its order; a day to
  /// come and the two limits are the phone's: no more than is left on
  /// the installment ([limit]), nor than is owed on the loan ([owed]).
  ///
  /// A [fee] is not measured against the loan: it is the sum the loan
  /// names, and only the vault, the sum and the day are looked at. One
  /// that is [waived] has no sum and no day to look at either.
  static PayFault? check({
    required int? amount,
    required int? owed,
    required int? limit,
    required DateTime paidAt,
    required DateTime now,
    bool fund = true,
    bool installment = true,
    bool fee = false,
    bool waived = false,
  }) {
    if (!fund) return PayFault.noFund;
    if (fee && waived) return null;
    if (amount == null) return PayFault.noAmount;
    if (amount <= 0) return PayFault.notPositive;
    if (paidAt.isAfter(now)) return PayFault.future;
    if (fee) return null;
    if (!installment) return PayFault.noInstallment;
    if (owed == null || limit == null) return PayFault.unknownOwed;
    // The fault names the nearer of the two limits.
    if (amount > owed && owed <= limit) return PayFault.overOwed;
    if (amount > limit) return PayFault.overInstallment;
    return null;
  }

  /// Whether a payment agreed to against [shown] may still be sent now
  /// that the loan has been read again as [fresh]: the loan is still
  /// being repaid ([open]), nothing it is measured against has moved
  /// (someone else paying on the same installment leaves its id alone
  /// but not its sums), and the amount still passes every check.
  static bool holds({
    required PayBasis shown,
    required PayBasis fresh,
    required int amount,
    required DateTime paidAt,
    required DateTime now,
    required bool open,
  }) =>
      open &&
      fresh == shown &&
      check(
            amount: amount,
            owed: fresh.owed,
            limit: fresh.limit,
            paidAt: paidAt,
            now: now,
            fund: fresh.fund != null,
            installment: fresh.installment != null,
          ) ==
          null;

  /// The most digits taken before the decimal point: enough for any
  /// loan, and few enough that the minor units stay a whole number the
  /// phone can hold exactly.
  static const wholeDigits = 12;

  /// A typed amount as minor units, with [per] of them to the unit. It
  /// is read digit by digit, never through a fraction, and never
  /// rounded: digits, then at most one mark (a point or a comma, which
  /// is always the decimal mark here and never a thousands mark), then
  /// no more decimals than the currency has. Anything else is null.
  static int? minor(String text, int per) {
    final places = _places(per);
    if (places == null) return null;
    final m = RegExp(r'^(\d+)(?:[.,](\d*))?$').firstMatch(text.trim());
    if (m == null) return null;
    final whole = m.group(1)!, part = m.group(2) ?? '';
    if (whole.length > wholeDigits || part.length > places) return null;
    final cents = part.isEmpty ? 0 : int.parse(part.padRight(places, '0'));
    return int.parse(whole) * per + cents;
  }

  /// How many decimals a currency of [per] minor units to the unit
  /// has; null when [per] is not 1, 10, 100 and so on.
  static int? _places(int per) {
    var n = 0, x = per;
    while (x >= 10 && x % 10 == 0) {
      x ~/= 10;
      n++;
    }
    return x == 1 ? n : null;
  }

  /// "1440000.5" as "1,440,000.5": the thousands marked off.
  static String grouped(String amount) {
    final dot = amount.indexOf('.');
    final whole = dot < 0 ? amount : amount.substring(0, dot);
    final marked = whole.replaceAllMapped(
      RegExp(r'\B(?=(\d{3})+(?!\d))'),
      (_) => ',',
    );
    return dot < 0 ? marked : '$marked${amount.substring(dot)}';
  }

  /// The amount field after an edit: [now] with the cursor at [at],
  /// where it held [was] with the cursor (or the start of what was
  /// selected) at [wasAt]. The thousands are marked off as the person
  /// types, so a large sum reads at a glance, and the cursor stays by
  /// the digit it was by. The commas are the field's own; one the
  /// person types is the decimal mark of their keypad and becomes the
  /// point. Null refuses the edit: a second point, more decimals than
  /// [decimals], or too many digits.
  static ({String text, int caret})? retype({
    required String was,
    required int wasAt,
    required String now,
    required int at,
    required int decimals,
  }) {
    final end = at < 0 || at > now.length ? now.length : at;
    final typedComma =
        wasAt >= 0 &&
        end == wasAt + 1 &&
        wasAt <= was.length &&
        now[end - 1] == ',' &&
        now.substring(0, wasAt) == was.substring(0, wasAt);
    final kept = StringBuffer();
    var before = 0;
    for (var i = 0; i < now.length; i++) {
      final c = now[i];
      final digit = c.compareTo('0') >= 0 && c.compareTo('9') <= 0;
      final point = c == '.' || (c == ',' && typedComma && i == end - 1);
      if (!digit && !point) continue;
      kept.write(point ? '.' : c);
      if (i < end) before++;
    }
    var raw = kept.toString();
    if (raw.isEmpty) return (text: '', caret: 0);
    final dot = raw.indexOf('.');
    if (dot >= 0) {
      if (decimals == 0 || raw.indexOf('.', dot + 1) >= 0) return null;
      if (raw.length - dot - 1 > decimals) return null;
    }
    var whole = dot < 0 ? raw : raw.substring(0, dot);
    final rest = dot < 0 ? '' : raw.substring(dot);
    // "007" is 7, and a bare point has a nought before it.
    final spare =
        whole.length - whole.replaceFirst(RegExp(r'^0+(?=\d)'), '').length;
    whole = whole.substring(spare);
    before -= before < spare ? before : spare;
    if (whole.isEmpty) {
      whole = '0';
      before++;
    }
    if (whole.length > wholeDigits) return null;
    raw = '$whole$rest';
    final text = grouped(raw);
    // The cursor goes after as many digits as it stood after.
    var caret = 0;
    for (var seen = 0; caret < text.length && seen < before; caret++) {
      if (text[caret] != ',') seen++;
    }
    return (text: text, caret: caret);
  }

  /// When a payment made on [day] is said to have been made: this very
  /// moment for today, the start of the day for an earlier one, as the
  /// desktop's date field gives them.
  static DateTime paidAt(DateTime day, DateTime now) =>
      FxCalc.sameDay(day, now) ? now : DateTime(day.year, day.month, day.day);

  /// Who is paying, from the loan's account read with the person or
  /// company behind it: the table they are in and their id. The link
  /// comes as an id or as the row itself. Null when it cannot be told,
  /// and then nothing is sent.
  static ({String type, String id})? party(
    Object? account, {
    required String? typeKey,
    required String? individualKey,
    required String? entityKey,
  }) {
    final data = FxData.map(account);
    if (data == null || typeKey == null) return null;
    final person = data[typeKey] == 'individual';
    final key = person ? individualKey : entityKey;
    final id = key == null ? null : FxData.id(data[key]);
    if (id == null || id.isEmpty) return null;
    return (type: person ? 'individuals' : 'entities', id: id);
  }

  /// The time on the wall with no zone, as the desktop sends it.
  static String stamp(DateTime at) => DateTime(
    at.year,
    at.month,
    at.day,
    at.hour,
    at.minute,
    at.second,
    at.millisecond,
    at.microsecond,
  ).toIso8601String();

  /// What the server is asked to do for a payment: an installment's
  /// repayment, or one of the two fees taken before a loan is paid out
  /// (desktop: actions/payment.dart 309-326).
  ///
  /// A repayment names its installment and carries [requestId], the
  /// name this one attempt goes by: sent again, the server answers that
  /// it has it instead of booking it twice. A fee names neither. A fee
  /// that is [waived] sends no sum, and the day only when one is given.
  static Map<String, dynamic> body({
    required String installId,
    required String loanId,
    required String dbId,
    int? amount,
    DateTime? paidAt,
    required String partyType,
    required String partyId,
    required String createdBy,
    String mode = installmentMode,
    String? installmentId,
    String? requestId,
    bool waived = false,
  }) {
    final fee = mode != installmentMode;
    if (waived && !fee) throw ArgumentError('only a fee is waived');
    if (fee == (installmentId != null)) {
      throw ArgumentError('an installment for a repayment, none for a fee');
    }
    if (!waived && (amount == null || paidAt == null)) {
      throw ArgumentError('a payment has a sum and a day');
    }
    return {
      'appInstallId': installId,
      'loanId': loanId,
      'dbId': dbId,
      if (!waived) 'amount': amount,
      if (paidAt != null) 'paidAt': stamp(paidAt),
      'mode': mode,
      'partyType': partyType,
      'partyId': partyId,
      'createdBy': createdBy,
      'currentInstallmentId': ?installmentId,
      if (!fee && requestId != null) 'requestId': requestId,
      if (waived) 'waived': true,
    };
  }

  static const installmentMode = 'installment';

  /// Whether [id] is a name the server takes for an attempt: 8 to 36
  /// letters, digits, dots, dashes and underscores, not starting with a
  /// mark.
  static bool requestIdFits(String id) =>
      RegExp(r'^[a-zA-Z0-9][a-zA-Z0-9._-]{7,35}$').hasMatch(id);

  /// The server's answer: whether it said yes, and when it said no the
  /// reason in its own words and the [code] it files the refusal under
  /// (empty from a server too old to give one). [repeated] is a yes to
  /// an attempt it already has, which is as good as any other yes.
  /// Null when the answer cannot be read at all, and then nobody knows
  /// what happened.
  static FxReply? reply(String responseBody) {
    try {
      final data = jsonDecode(responseBody);
      if (data is! Map) return null;
      final error = data['error'];
      var text = error == null ? '' : '$error'.trim();
      if (text.length > 200) text = '${text.substring(0, 200)}…';
      final code = data['code'];
      final count = data['installmentCount'];
      return FxReply(
        ok: data['ok'] == true,
        error: text,
        code: code is String ? code.trim() : '',
        repeated: data['repeated'] == true,
        owed: FxData.amount(data['owed']),
        installments: count is int ? count : null,
      );
    } catch (_) {
      return null;
    }
  }
}

/// What the server said to a payment or a payout.
class FxReply {
  const FxReply({
    required this.ok,
    this.error = '',
    this.code = '',
    this.repeated = false,
    this.owed,
    this.installments,
  });

  final bool ok;
  final String error;
  final String code;
  final bool repeated;

  /// What is in fact owed, sent along with a refusal for paying more.
  final int? owed;

  /// How many installments a payout wrote.
  final int? installments;

  @override
  bool operator ==(Object other) =>
      other is FxReply &&
      other.ok == ok &&
      other.error == error &&
      other.code == code &&
      other.repeated == repeated &&
      other.owed == owed &&
      other.installments == installments;

  @override
  int get hashCode =>
      Object.hash(ok, error, code, repeated, owed, installments);
}

/// The names one payment goes by at the server, kept while nobody knows
/// whether it went in. An attempt is told apart by its [key] (the loan
/// first, then all that was agreed to); trying the very same again
/// sends the same name, so the server books it once.
class PayAttempts {
  final _names = <String, String>{};

  /// What ties an attempt to what was agreed to: the same sum on the
  /// same installment while that installment has not moved.
  static String key({
    required String loan,
    required String installment,
    required int amount,
    required int? taken,
    required int? left,
  }) => '$loan|$installment|$amount|${taken ?? ''}|${left ?? ''}';

  /// The name for [key]: the one it already has, else a new one from
  /// [make].
  String nameFor(String key, String Function() make) =>
      _names.putIfAbsent(key, make);

  /// The server has answered for [loan], yes or no: its attempts are
  /// over, and the next payment on it is a new one.
  void settle(String loan) =>
      _names.removeWhere((key, _) => key.startsWith('$loan|'));

  int get open => _names.length;
}

// ── paying out ────────────────────────────────────────────────────

/// What stands between an approved loan and its money, in the order
/// the desktop takes them (actions/loans.dart 120-170): the vault, the
/// two fees, then the payout itself.
enum PayoutStep { vault, processing, insurance, disburse }

/// One of the two fees taken before a loan is paid out. Its [name] is
/// the mode the server knows it by.
enum LoanFee { processing, insurance }

/// Why a payout may not be sent as it stands.
enum PayoutFault {
  /// The loan is not waiting to be paid out.
  notApproved,
  noVault,
  processingUnpaid,
  insuranceUnpaid,

  /// Nothing to pay out.
  noPrincipal,

  /// The vault holds less than the loan.
  vaultShort,

  /// The day chosen has not come yet.
  future,
}

/// Why a fee may not be taken, or waived, as it stands.
enum FeeFault {
  notApproved,
  noVault,

  /// Already paid, or waived.
  paid,

  /// The fee is nothing: it can only be waived.
  zero,

  /// This person may not waive fees.
  noWaiver,
  future,
}

/// What a refusal by the server comes to.
enum Refusal {
  badRequest,
  badAmount,
  notWaivable,
  noVault,
  noPrincipal,
  alreadyDisbursed,
  notApproved,
  insuranceUnpaid,
  processingUnpaid,
  vaultShort,
  feePaid,
  wrongLoan,
  installmentPaid,
  overpayment,
  requestReused,
  notAllowed,
  wrongWorkspace,
  alreadyRecorded,
  loanClosed,
  failed,

  /// No code, or one the phone does not know: an older server, or a
  /// newer one.
  unknown;

  /// The refusal the server's [code] names.
  static Refusal of(String code) => switch (code) {
    'bad_mode' || 'bad_request' => badRequest,
    'bad_amount' => badAmount,
    'not_waivable' => notWaivable,
    'no_vault' => noVault,
    'no_principal' => noPrincipal,
    'already_disbursed' => alreadyDisbursed,
    'not_approved' => notApproved,
    'insurance_unpaid' => insuranceUnpaid,
    'processing_unpaid' => processingUnpaid,
    'vault_short' => vaultShort,
    'fee_paid' => feePaid,
    'wrong_loan' => wrongLoan,
    'installment_paid' => installmentPaid,
    'overpayment' => overpayment,
    'request_reused' => requestReused,
    'not_allowed' => notAllowed,
    'wrong_workspace' => wrongWorkspace,
    'loan_closed' => loanClosed,
    'already_recorded' => alreadyRecorded,
    'failed' => failed,
    _ => unknown,
  };

  /// What was asked for is already so: nothing went wrong, the phone
  /// was a step behind, and the loan is read again.
  bool get settled =>
      this == alreadyDisbursed ||
      this == alreadyRecorded ||
      this == feePaid ||
      this == installmentPaid;
}

/// An approved loan as its payout sees it: the loan's own row and its
/// vault's, read past what the role is shown. The checklist is drawn
/// from this, and the same is read again just before anything is sent.
class PayoutBasis {
  const PayoutBasis({
    this.status = '',
    this.fund,
    this.balance,
    this.principal,
    this.processingFee,
    this.insurance,
    this.processingPaid = false,
    this.insurancePaid = false,
  });

  final String status;

  /// The vault the money leaves from; null when none is chosen.
  final String? fund;

  /// What that vault holds; null when it cannot be read.
  final int? balance;
  final int? principal;
  final int? processingFee;
  final int? insurance;
  final bool processingPaid;
  final bool insurancePaid;

  bool get approved => status == 'approved';

  int? fee(LoanFee fee) =>
      fee == LoanFee.processing ? processingFee : insurance;

  bool paid(LoanFee fee) =>
      fee == LoanFee.processing ? processingPaid : insurancePaid;

  /// The vault may still be chosen, or changed: only until a fee has
  /// gone into one.
  bool get vaultOpen => approved && !processingPaid && !insurancePaid;

  /// The next thing to do, in order; null for a loan that is not
  /// waiting to be paid out.
  PayoutStep? get next => !approved
      ? null
      : fund == null
      ? PayoutStep.vault
      : !processingPaid
      ? PayoutStep.processing
      : !insurancePaid
      ? PayoutStep.insurance
      : PayoutStep.disburse;

  /// How many of the three things before the payout are done.
  int get done =>
      (fund == null ? 0 : 1) +
      (processingPaid ? 1 : 0) +
      (insurancePaid ? 1 : 0);

  /// The vault is known to hold less than the loan.
  bool get short =>
      balance != null && principal != null && balance! < principal!;

  /// Whether what was agreed to against this still stands now that the
  /// loan has been read again as [fresh]. What the vault holds is left
  /// out: it moves with every payment anyone takes, and each action
  /// checks it for itself.
  bool same(PayoutBasis fresh) =>
      fresh.status == status &&
      fresh.fund == fund &&
      fresh.principal == principal &&
      fresh.processingFee == processingFee &&
      fresh.insurance == insurance &&
      fresh.processingPaid == processingPaid &&
      fresh.insurancePaid == insurancePaid;
}

/// The rules for paying a loan out. The server holds every one of them
/// too; the phone keeps them so that nothing is sent it can already
/// see will be refused.
class FxOut {
  FxOut._();

  /// The vault is chosen while the loan is approved and neither fee is
  /// paid, by someone granted the change of that one column (desktop:
  /// actions/loans.dart 55-62).
  static bool mayChooseVault(PayoutBasis basis, {required bool grant}) =>
      basis.vaultOpen && grant;

  /// The first thing in the way of taking [fee], or of waiving it, or
  /// null when it may be sent. A fee that comes to nothing cannot be
  /// paid, only waived.
  static FeeFault? feeFault(
    PayoutBasis basis,
    LoanFee fee, {
    required bool waived,
    required bool mayWaive,
    required DateTime paidAt,
    required DateTime now,
  }) {
    if (!basis.approved) return FeeFault.notApproved;
    if (basis.fund == null) return FeeFault.noVault;
    if (basis.paid(fee)) return FeeFault.paid;
    if (waived) return mayWaive ? null : FeeFault.noWaiver;
    if ((basis.fee(fee) ?? 0) <= 0) return FeeFault.zero;
    if (paidAt.isAfter(now)) return FeeFault.future;
    return null;
  }

  /// A fee that comes to nothing starts out waived for someone who may
  /// waive, and is out of reach for someone who may not.
  static bool zero(PayoutBasis basis, LoanFee fee) =>
      (basis.fee(fee) ?? 0) <= 0;

  /// The first thing in the way of paying the loan out on [date], or
  /// null when it may be sent: the desktop's guards in its order
  /// (actions/disburse.dart 128-168), then the vault holding enough. A
  /// vault whose balance cannot be read is left to the server.
  static PayoutFault? fault(
    PayoutBasis basis, {
    required DateTime date,
    required DateTime now,
  }) {
    if (!basis.approved) return PayoutFault.notApproved;
    if (basis.fund == null) return PayoutFault.noVault;
    if (!basis.insurancePaid) return PayoutFault.insuranceUnpaid;
    if (!basis.processingPaid) return PayoutFault.processingUnpaid;
    if ((basis.principal ?? 0) <= 0) return PayoutFault.noPrincipal;
    if (basis.short) return PayoutFault.vaultShort;
    if (date.isAfter(now)) return PayoutFault.future;
    return null;
  }

  /// What the server is asked to do to pay a loan out (desktop:
  /// actions/disburse.dart 185-194). The sum is not sent: it is the
  /// loan's.
  static Map<String, dynamic> body({
    required String installId,
    required String loanId,
    required String dbId,
    required DateTime date,
    required String partyType,
    required String partyId,
    required String createdBy,
  }) => {
    'appInstallId': installId,
    'loanId': loanId,
    'dbId': dbId,
    'mode': 'disburse',
    'dateIssued': FxPay.stamp(date),
    'partyType': partyType,
    'partyId': partyId,
    'createdBy': createdBy,
  };
}

// ── the reads ─────────────────────────────────────────────────────

class FxData {
  FxData._();

  static String? l(String c) => Fx.col(Fx.loans, c);
  static String? i(String c) => Fx.col(Fx.installments, c);
  static String? a(String c) => Fx.col(Fx.accounts, c);
  static String? f(String c) => Fx.col(Fx.funds, c);

  static const _page = 500;

  /// Every row of [table] matching [queries], a page at a time. A table
  /// that is not mapped is an error, not an empty answer: the page asks
  /// to try again instead of showing zeros.
  static Future<List<aw.Row>> all(DBTable? table, List<String> queries) async {
    if (table == null) throw StateError('table not mapped');
    final out = <aw.Row>[];
    String? cursor;
    while (true) {
      final res = await Core.instance.tablesDB.listRows(
        databaseId: Core.instance.db,
        tableId: table.$id,
        queries: [
          ...queries,
          Query.limit(_page),
          if (cursor != null) Query.cursorAfter(cursor),
        ],
        total: false,
      );
      out.addAll(res.rows);
      if (res.rows.length < _page) return out;
      cursor = res.rows.last.$id;
    }
  }

  /// A linked row as read, whether it came as a row or as a map; null
  /// when only its id came, or nothing.
  static Map<String, dynamic>? map(Object? value) => switch (value) {
    aw.Row row => {...row.data, r'$id': row.$id},
    Map m => Map<String, dynamic>.from(m),
    _ => null,
  };

  static String? id(Object? value) => switch (value) {
    aw.Row row => row.$id,
    Map m => m[r'$id'] as String?,
    String s => s,
    _ => null,
  };

  /// An amount in minor units; null when the cell is empty.
  static int? amount(Object? value) => switch (value) {
    int n => n,
    double n => n.round(),
    String s => num.tryParse(s)?.round(),
    _ => null,
  };

  static String text(Object? value) => value == null ? '' : '$value'.trim();

  /// What a loan row brings with it: its account with the person or
  /// company behind it, its vault and its officer.
  static List<String> loanSelect() {
    final account = l('account');
    final fund = l('fund');
    final officer = l('officer');
    return [
      '*',
      if (account != null) ...[
        '$account.*',
        if (a('individual') case final c?) '$account.$c.*',
        if (a('entity') case final c?) '$account.$c.*',
      ],
      if (fund != null) '$fund.*',
      if (officer != null) '$officer.*',
    ];
  }

  /// What puts a loan on [list] (every loan that is not over, for
  /// null), for one [officer] or for all of them. Null when nothing can
  /// be on it.
  static List<String>? listWhere(
    LoanList? list,
    DateTime now, {
    String? officer,
  }) {
    final status = l('status');
    if (status == null) throw StateError('status not mapped');
    final where = LoanWindow.of(
      list,
      now,
    ).where(status: status, due: l('dueDate'));
    if (where == null || officer == null) return where;
    final by = l('officer');
    if (by == null) throw StateError('officer not mapped');
    return [Query.equal(by, officer), ...where];
  }

  /// One [officer]'s loans that went overdue in the last few days, the
  /// latest first, for Home to speak of. One with no due date counts as
  /// new, as it does on the overdue list.
  static List<String> freshWhere(DateTime now, String officer) {
    final status = l('status');
    final by = l('officer');
    final due = l('dueDate');
    if (status == null || by == null || due == null) {
      throw StateError('not mapped');
    }
    return [Query.equal(by, officer), ...freshQueries(status, due, now)];
  }

  /// [freshWhere] on the client's own [status] and [due] columns.
  static List<String> freshQueries(String status, String due, DateTime now) => [
    Query.equal(status, 'overdue'),
    Query.or([
      Query.isNull(due),
      Query.greaterThan(
        due,
        now
            .subtract(const Duration(days: FxCalc.freshDays + 1))
            .toIso8601String(),
      ),
    ]),
    // The read stops at a hundred: the newest are the ones to keep.
    Query.orderDesc(due),
  ];

  /// The order a list is read in: the longest overdue first where the
  /// list goes by the due date, else the latest changed first.
  static List<String> listOrder(LoanList? list, DateTime now) {
    final due = l('dueDate');
    return [
      if (LoanWindow.of(list, now).byDue && due != null)
        Query.orderAsc(due)
      else
        Query.orderDesc(r'$updatedAt'),
    ];
  }

  /// Which of [ids] are loans of [officer]'s, each with its installment
  /// (null where that is empty or not mapped).
  static Future<Map<String, int?>> loansAmong(
    List<String> ids,
    String officer,
  ) async {
    final by = l('officer');
    final table = Fx.tableOrNull(Fx.loans);
    if (by == null || table == null) throw StateError('not mapped');
    final sum = l('installment');
    // The server takes so many values to a query; the requests go
    // side by side.
    final answers = await Future.wait([
      for (var i = 0; i < ids.length; i += 100)
        Core.instance.tablesDB.listRows(
          databaseId: Core.instance.db,
          tableId: table.$id,
          queries: [
            Query.equal(r'$id', ids.sublist(i, min(i + 100, ids.length))),
            Query.equal(by, officer),
            Query.select([r'$id', ?sum]),
            Query.limit(100),
          ],
          total: false,
        ),
    ]);
    return {
      for (final res in answers)
        for (final r in res.rows)
          r.$id: sum == null ? null : amount(r.data[sum]),
    };
  }

  /// The first and last moment of [day] as the desktop writes them: the
  /// time on the wall, with no zone.
  static (String, String) dayBounds(DateTime day) {
    final start = DateTime(day.year, day.month, day.day);
    final end = DateTime(day.year, day.month, day.day, 23, 59, 59, 999);
    return (start.toIso8601String(), end.toIso8601String());
  }

  /// One loan with everything [loanSelect] brings.
  static Future<aw.Row> loan(String id) => Core.instance.tablesDB.getRow(
    databaseId: Core.instance.db,
    tableId: Fx.table(Fx.loans).$id,
    rowId: id,
    queries: [Query.select(loanSelect())],
  );

  /// The loans waiting to be approved, the latest first. Whoever may
  /// approve is shown every officer's. [limit] of them from [offset]
  /// on, counted by the server when [total] asks.
  static Future<aw.RowList> pending({
    int offset = 0,
    int limit = 100,
    bool total = false,
  }) async {
    final status = l('status');
    final table = Fx.tableOrNull(Fx.loans);
    if (status == null || table == null) throw StateError('not mapped');
    return Core.instance.tablesDB.listRows(
      databaseId: Core.instance.db,
      tableId: table.$id,
      queries: [
        Query.equal(status, 'pending'),
        Query.select(loanSelect()),
        Query.orderDesc(r'$updatedAt'),
        // Loans that tie keep one place from page to page.
        Query.orderAsc(r'$id'),
        Query.limit(limit),
        if (offset > 0) Query.offset(offset),
      ],
      total: total,
    );
  }

  /// A loan's installments, first to last.
  static Future<List<aw.Row>> schedule(String loanId) {
    final loan = i('loan');
    if (loan == null) throw StateError('loan not mapped');
    return all(Fx.tableOrNull(Fx.installments), [
      Query.equal(loan, loanId),
      if (i('index') case final index?) Query.orderAsc(index),
    ]);
  }

  /// Installments paid on during [day], with the loan each belongs to,
  /// so the money goes to the right one (desktop: elements/
  /// collections.dart 276-286).
  static Future<List<aw.Row>> paidOn(DateTime day) {
    final paidOn = i('datePaid');
    if (paidOn == null) throw StateError('datePaid not mapped');
    final (from, to) = dayBounds(day);
    return all(Fx.tableOrNull(Fx.installments), [
      Query.between(paidOn, from, to),
      Query.select([r'$id', paidOn, ?i('amountPaid'), ?i('paid'), ?i('loan')]),
    ]);
  }

  /// The vaults, each with its currency (desktop: elements/analytics.dart
  /// 73-119).
  static Future<List<aw.Row>> vaults() async {
    final table = Fx.tableOrNull(Fx.funds);
    if (table == null) throw StateError('table not mapped');
    final res = await Core.instance.tablesDB.listRows(
      databaseId: Core.instance.db,
      tableId: table.$id,
      queries: [
        Query.select(['*', if (f('currency') case final c?) '$c.*']),
        Query.limit(200),
      ],
    );
    return res.rows;
  }

  static Future<aw.Row> vault(String id) => Core.instance.tablesDB.getRow(
    databaseId: Core.instance.db,
    tableId: Fx.table(Fx.funds).$id,
    rowId: id,
    queries: [
      Query.select(['*', if (f('currency') case final c?) '$c.*']),
    ],
  );

  /// How many loans from a vault are being repaid (desktop:
  /// elements/analytics.dart 131-146).
  static Future<int> activeLoans(String vaultId) async {
    final fund = l('fund');
    final status = l('status');
    if (fund == null || status == null) throw StateError('not mapped');
    final res = await Core.instance.tablesDB.listRows(
      databaseId: Core.instance.db,
      tableId: Fx.table(Fx.loans).$id,
      queries: [
        Query.equal(fund, vaultId),
        Query.equal(status, Fx.active),
        Query.limit(1),
      ],
      total: true,
    );
    return res.total;
  }

  /// Whether a refusal says the row asked for is not there. The server
  /// answers 404 for a table that is not there too, and that is not a
  /// year of zeros.
  static bool missingRow(int? code, String? type) =>
      code == 404 && (type == 'row_not_found' || type == 'document_not_found');

  static const months = [
    'jan',
    'feb',
    'mar',
    'apr',
    'may',
    'jun',
    'jul',
    'aug',
    'sep',
    'oct',
    'nov',
    'dec',
  ];

  /// A vault's twelve monthly totals for [year], 'in' or 'out'. A year
  /// with no row yet is a year of zeros; any other failure is thrown,
  /// a missing table among them.
  static Future<List<int>> summary(String vaultId, int year, String way) async {
    try {
      final row = await Core.instance.tablesDB.getRow(
        databaseId: Core.instance.db,
        tableId: Fx.summaries,
        rowId: '${vaultId}_${year}_$way',
      );
      return [for (final m in months) amount(row.data[m]) ?? 0];
    } on AppwriteException catch (e) {
      if (missingRow(e.code, e.type)) return List.filled(12, 0);
      rethrow;
    }
  }
}
