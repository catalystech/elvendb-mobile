// A loan as it is being written on the phone, and the rules for it:
// what its sums come to, what is still missing, and exactly which
// columns are written when it is saved. Free of the server and of the
// screen, so every rule here can be tested.
import 'package:elvendb/apps/finaxt/data.dart';

/// The app's names for the columns of a loan that the form fills in or
/// works out.
class LoanKey {
  LoanKey._();

  static const account = 'account';
  static const guarantor = 'guarantor';
  static const officer = 'officer';
  static const principal = 'principal';
  static const rate = 'rate';
  static const term = 'repaymentTerm';
  static const unit = 'unit';
  static const installments = 'installments';
  static const measure = 'measure';
  static const compounded = 'compounded';
  static const amount = 'amount';
  static const interest = 'interest';
  static const installment = 'installment';
  static const due = 'due';
  static const processingFee = 'processingFee';
  static const insurance = 'insurance';
  static const status = 'status';

  /// The three people Finaxt asks for on every save, in its order
  /// (desktop: module.dart 181-196).
  static const people = [account, guarantor, officer];

  /// What a person fills in.
  static const typed = [
    account,
    guarantor,
    officer,
    principal,
    rate,
    term,
    unit,
    installments,
    measure,
    compounded,
    processingFee,
    insurance,
  ];

  /// What the form works out from the rest.
  static const worked = [amount, interest, installment];

  /// Every column the form may write.
  static const all = [...typed, ...worked, due, status];
}

/// Why a loan may not be saved as it stands.
enum DraftFault {
  /// Nothing chosen or typed.
  needed,

  /// Nought, where the loan needs more.
  notPositive,
}

class LoanDraft {
  LoanDraft({
    this.account,
    this.guarantor,
    this.officer,
    this.principal,
    this.rate,
    this.term,
    this.unit = 'month',
    this.installments,
    this.measure = 'month',
    this.compounded = false,
    this.processingFee,
    this.insurance,
    this.manual,
    this.status,
    this.due,
    this.amount,
    this.interest,
    this.installment,
    Map<String, Object?>? extras,
  }) : extras = extras ?? {};

  /// The ids of the borrower's account, the guarantor and the officer.
  String? account, guarantor, officer;

  /// Minor units.
  int? principal;

  /// A year's rate as a fraction: 0.18 is 18%.
  double? rate;
  int? term;
  String? unit;
  int? installments;

  /// The gap between installments.
  String? measure;
  bool compounded;
  int? processingFee, insurance;

  /// The installment set by hand; null while it is the calculated one.
  int? manual;

  /// As stored: null for a loan not saved yet.
  String? status;
  int? due;

  /// The sums as the loan had them when it was read.
  int? amount, interest, installment;

  /// The workspace's own required columns, by column key, in the shape
  /// they are stored in.
  final Map<String, Object?> extras;

  LoanDraft copy() => LoanDraft(
    account: account,
    guarantor: guarantor,
    officer: officer,
    principal: principal,
    rate: rate,
    term: term,
    unit: unit,
    installments: installments,
    measure: measure,
    compounded: compounded,
    processingFee: processingFee,
    insurance: insurance,
    manual: manual,
    status: status,
    due: due,
    amount: amount,
    interest: interest,
    installment: installment,
    extras: {...extras},
  );

  /// Whether what the sums are worked out from is as in [other].
  bool sameTerms(LoanDraft other) =>
      principal == other.principal &&
      rate == other.rate &&
      term == other.term &&
      unit == other.unit &&
      installments == other.installments &&
      compounded == other.compounded &&
      manual == other.manual;
}

/// What a loan comes to.
typedef LoanSums = ({int amount, int interest, int installment});

class LoanRules {
  LoanRules._();

  /// The statuses a loan can still be changed in.
  static const open = ['incomplete', 'pending'];

  /// A loan's status as it is read: none at all is incomplete.
  static String status(String? stored) =>
      stored == null || stored.isEmpty ? 'incomplete' : stored;

  static final _number = RegExp(r'^\d*(?:[.,]\d*)?$');

  /// A rate typed as a percentage, as the fraction that is stored: "18"
  /// is 0.18 and "12.5" is 0.125. The point is moved in the text, not
  /// by dividing, so the fraction is exactly what was typed. Null when
  /// nothing is typed, or it is not a number.
  static double? fraction(String percent) {
    final text = percent.trim().replaceAll(',', '.');
    if (text.isEmpty || text == '.' || !_number.hasMatch(text)) return null;
    final dot = text.indexOf('.');
    final whole = (dot < 0 ? text : text.substring(0, dot)).padLeft(3, '0');
    final part = dot < 0 ? '' : text.substring(dot + 1);
    final cut = whole.length - 2;
    return double.parse(
      '${whole.substring(0, cut)}.${whole.substring(cut)}$part',
    );
  }

  /// A stored rate as the percentage a person types: 0.18 is "18" and
  /// 0.125 is "12.5".
  static String percent(double? fraction) {
    if (fraction == null) return '';
    final text = (fraction * 100).toStringAsFixed(4);
    return text.replaceAll(RegExp(r'0+$'), '').replaceAll(RegExp(r'\.$'), '');
  }

  /// What the loan comes to as it is written now: from the installment
  /// set by hand when there is one, else by the formula; null while
  /// there is not enough to work it out from.
  static LoanSums? sums(LoanDraft d) {
    final manual = d.manual;
    if (manual != null) {
      return LoanCalc.manual(
        installment: manual,
        installments: d.installments ?? 0,
        principal: d.principal ?? 0,
      );
    }
    return calculated(d);
  }

  /// What the formula alone makes of the loan, whatever was set by
  /// hand.
  static LoanSums? calculated(LoanDraft d) {
    if (!LoanCalc.runs(
      status: d.status,
      principal: d.principal,
      rate: d.rate,
      term: d.term,
      unit: d.unit,
    )) {
      return null;
    }
    return LoanCalc.calculate(
      principal: d.principal!,
      rateDecimal: d.rate!,
      repaymentTerm: d.term!,
      unit: LoanPeriod.byName(d.unit),
      compounded: d.compounded,
      installments: d.installments ?? 0,
    );
  }

  /// Whether the installment may be set by hand: there has to be a
  /// number of them to multiply by.
  static bool adjustable(LoanDraft d) =>
      open.contains(status(d.status)) &&
      (d.installments ?? 0) > 0 &&
      (d.principal ?? 0) > 0;

  /// What to remark on in the number of installments, or null. Nothing
  /// is said until there is a number and a term to hold it against.
  static CountFault? countFault(LoanDraft d) {
    final count = d.installments;
    if (count == null) return null;
    if (count <= 0) return CountFault.notPositive;
    final term = d.term;
    if (term == null || term <= 0) return null;
    return LoanCalc.countFault(
      installments: count,
      measure: LoanPeriod.byName(d.measure),
      term: term,
      unit: LoanPeriod.byName(d.unit),
    );
  }

  /// The most installments the term has room for; null without a term.
  static int? mostInstallments(LoanDraft d) {
    final term = d.term;
    if (term == null || term <= 0) return null;
    return LoanCalc.mostInstallments(
      term: term,
      unit: LoanPeriod.byName(d.unit),
      measure: LoanPeriod.byName(d.measure),
    );
  }

  /// A loan read from the server, as the form opens on it. One whose
  /// installment is not what the formula gives had it set by hand, and
  /// keeps it until its terms are changed.
  static LoanDraft opened(LoanDraft read) {
    final d = read.copy()..manual = null;
    final made = calculated(d);
    final kept = read.installment;
    if (kept != null && kept > 0 && made != null && kept != made.installment) {
      d.manual = kept;
    }
    return d;
  }

  /// Everything wrong with the loan, in the order it is asked for: the
  /// field, and what is wrong with it. A draft needs the three people,
  /// as on the desktop, and whatever the workspace's table demands
  /// ([required] names those of the form's own columns, by the app's
  /// key; [extras] the rest, by column key and in the table's order).
  /// One sent for approval needs its terms as well.
  static List<(String, DraftFault)> faults(
    LoanDraft d, {
    required bool submit,
    Set<String> required = const {},
    List<String> extras = const [],
  }) {
    final out = <(String, DraftFault)>[];
    final seen = <String>{};
    void need(String field, bool missing, [bool nought = false]) {
      if (!missing && !nought) return;
      if (!seen.add(field)) return;
      out.add((field, missing ? DraftFault.needed : DraftFault.notPositive));
    }

    bool wants(String key) => submit || required.contains(key);
    // A sum the table demands can only be given by giving its terms.
    final worked = LoanKey.worked.any(required.contains);
    bool term(String key) => wants(key) || worked;

    need(LoanKey.account, d.account == null);
    need(LoanKey.guarantor, d.guarantor == null);
    need(LoanKey.officer, d.officer == null);
    if (term(LoanKey.principal)) {
      need(LoanKey.principal, d.principal == null, (d.principal ?? 0) <= 0);
    }
    if (term(LoanKey.rate)) {
      need(LoanKey.rate, d.rate == null, (d.rate ?? 0) <= 0);
    }
    if (term(LoanKey.term)) {
      need(LoanKey.term, d.term == null, (d.term ?? 0) <= 0);
    }
    if (wants(LoanKey.installments) ||
        required.contains(LoanKey.due) ||
        required.contains(LoanKey.installment)) {
      need(
        LoanKey.installments,
        d.installments == null,
        (d.installments ?? 0) <= 0,
      );
    }
    if (required.contains(LoanKey.processingFee)) {
      need(LoanKey.processingFee, d.processingFee == null);
    }
    if (required.contains(LoanKey.insurance)) {
      need(LoanKey.insurance, d.insurance == null);
    }
    for (final key in extras) {
      final v = d.extras[key];
      need(
        key,
        v == null ||
            (v is String && v.trim().isEmpty) ||
            (v is List && v.isEmpty),
      );
    }
    return out;
  }

  /// The loan as it is stored, by the app's keys: links as ids, money
  /// as whole minor units, the rate as a fraction. The sums are there
  /// only when they can be worked out. [status] is the one to write,
  /// when one is.
  static Map<String, Object?> values(LoanDraft d, {String? status}) {
    final made = sums(d);
    return {
      LoanKey.account: d.account,
      LoanKey.guarantor: d.guarantor,
      LoanKey.officer: d.officer,
      LoanKey.principal: d.principal,
      LoanKey.rate: d.rate,
      LoanKey.term: d.term,
      LoanKey.unit: d.unit,
      LoanKey.installments: d.installments,
      LoanKey.measure: d.measure,
      LoanKey.compounded: d.compounded,
      LoanKey.processingFee: d.processingFee,
      LoanKey.insurance: d.insurance,
      if (made != null) ...{
        LoanKey.amount: made.amount,
        LoanKey.interest: made.interest,
        LoanKey.installment: made.installment,
      },
      // How many installments are still to come: all of them, on a
      // loan not paid out yet (desktop: module.dart 177-179).
      LoanKey.due: d.due ?? d.installments,
      LoanKey.status: ?status,
    };
  }

  /// What a new loan is created with: only what has a value, only the
  /// columns this workspace has ([columns], the app's key to the
  /// client's column) and only those this person may write ([fields]).
  /// The workspace's own columns go as they are.
  static Map<String, dynamic> created(
    LoanDraft d, {
    required Map<String, String> columns,
    required Set<String> fields,
    String? status,
    Set<String> many = const {},
  }) {
    final out = <String, dynamic>{};
    values(d, status: status).forEach((key, value) {
      final column = columns[key];
      if (column == null || value == null || !fields.contains(key)) return;
      out[column] = many.contains(key) ? [value] : value;
    });
    d.extras.forEach((column, value) {
      if (value == null || (value is List && value.isEmpty)) return;
      out[column] = _wire(value);
    });
    return out;
  }

  /// What a change to a loan writes: only the columns whose value is
  /// not what it [was]. The sums are left alone unless something they
  /// are worked out from has changed; the count still to come is only
  /// filled in where it was empty, as on the desktop.
  static Map<String, dynamic> changed(
    LoanDraft was,
    LoanDraft now, {
    required Map<String, String> columns,
    required Set<String> fields,
    String? status,
    Set<String> many = const {},
  }) {
    final before = values(was);
    final after = values(now, status: status);
    final same = now.sameTerms(was);
    final out = <String, dynamic>{};
    for (final key in LoanKey.all) {
      final column = columns[key];
      if (column == null || !fields.contains(key)) continue;
      if (!after.containsKey(key)) continue;
      final value = after[key];
      if (key == LoanKey.status) {
        if (value != null && value != was.status) out[column] = value;
        continue;
      }
      if (LoanKey.worked.contains(key)) {
        final had = switch (key) {
          LoanKey.amount => was.amount,
          LoanKey.interest => was.interest,
          _ => was.installment,
        };
        if (!same && value != had) out[column] = value;
        continue;
      }
      if (key == LoanKey.due) {
        if (was.due == null && value != null) out[column] = value;
        continue;
      }
      if (value == before[key]) continue;
      out[column] = many.contains(key) && value != null ? [value] : value;
    }
    for (final column in {...was.extras.keys, ...now.extras.keys}) {
      final value = now.extras[column];
      if (!_same(value, was.extras[column])) out[column] = _wire(value);
    }
    return out;
  }

  static Object? _wire(Object? v) => v is DateTime ? v.toIso8601String() : v;

  static bool _same(Object? a, Object? b) {
    if (a is List && b is List) {
      if (a.length != b.length) return false;
      for (var i = 0; i < a.length; i++) {
        if (a[i] != b[i]) return false;
      }
      return true;
    }
    if (a is DateTime && b is DateTime) return a.isAtSameMomentAs(b);
    return a == b;
  }
}
