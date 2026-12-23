// Finaxt's rules and reads. The rules are the desktop's (its files are
// named beside each), kept free of the server so they can be tested;
// the reads go through the client's own column names and page through
// everything there is.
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

/// The length a loan's term and the gap between its installments are
/// counted in.
enum LoanPeriod {
  week(52),
  month(12),
  quarter(4),
  year(1);

  const LoanPeriod(this.perYear);

  final int perYear;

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

  /// One officer's loans on the phone's lists: being repaid, or waiting
  /// to be approved or paid out (desktop: elements/collections.dart
  /// 99-321, both of its reads in one).
  static Future<List<aw.Row>> loansOf(String officer) {
    final status = l('status');
    final by = l('officer');
    if (status == null) throw StateError('status not mapped');
    if (by == null) throw StateError('officer not mapped');
    return all(Fx.tableOrNull(Fx.loans), [
      Query.equal(by, officer),
      Query.equal(status, Fx.listed),
      Query.select(loanSelect()),
    ]);
  }

  /// Every officer's loans that are on a list on [day]. A loan being
  /// repaid on time is on none unless it falls due that day, and there
  /// can be thousands of those, so the rest are left on the server.
  static Future<List<aw.Row>> loansOn(DateTime day) {
    final status = l('status');
    final due = l('dueDate');
    if (status == null) throw StateError('status not mapped');
    const waiting = ['overdue', 'approved', 'pending'];
    final (from, to) = dayBounds(day);
    return all(Fx.tableOrNull(Fx.loans), [
      if (due == null)
        Query.equal(status, waiting)
      else
        Query.or([
          Query.equal(status, waiting),
          Query.and([
            Query.equal(status, 'ongoing'),
            Query.between(due, from, to),
          ]),
        ]),
      Query.select(loanSelect()),
    ]);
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
