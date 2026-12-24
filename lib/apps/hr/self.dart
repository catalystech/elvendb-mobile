// HR self-service: what a payslip and a person's profile hold on the
// phone, and the rules for what of them is shown to whom. Nothing here
// reads or draws, so the rules can be tested on their own.
import 'package:appwrite/models.dart' as aw;
import 'package:elvendb/apps/hr/leave_repo.dart';

/// One payslip, as the payroll run left it. Amounts are in minor units
/// and are shown as stored: the phone never works pay out again.
class Payslip {
  Payslip({
    required this.id,
    this.employeeId,
    this.period = '',
    this.to,
    this.paidAt,
    this.payDate,
    this.created,
    this.status,
    this.runStatus,
    this.statusLabel = '',
    this.basic,
    this.gross,
    this.deductions,
    this.net,
    this.notes = '',
    this.row,
  });

  final String id;
  final String? employeeId;

  /// The name of the pay run ("November 2026"); empty when the run
  /// could not be read.
  final String period;

  /// The last day the run pays for.
  final DateTime? to;
  final DateTime? paidAt;

  /// The run's pay day, which a slip not paid yet goes by.
  final DateTime? payDate;
  final DateTime? created;

  /// draft, approved or paid; the run's where the slip has none.
  final String? status;
  final String? runStatus;

  /// The workspace's own word for the state; empty in the demo.
  final String statusLabel;

  final int? basic;
  final int? gross;
  final int? deductions;
  final int? net;
  final String notes;

  /// The payslip as read; null in the demo.
  final aw.Row? row;

  String get state => HrSelf.stateOf(status, runStatus);

  /// When it was, or is to be, paid.
  DateTime? get paid => paidAt ?? payDate;

  /// What the list is ordered by: the end of the period, else the day
  /// it was paid, else when the slip was made.
  DateTime? get when => to ?? paid ?? created;
}

/// A line of a payslip: an allowance, a deduction, or something the
/// employer pays on top.
class PayLine {
  const PayLine(this.name, this.kind, this.amount);

  final String name;
  final String kind;
  final int? amount;
}

/// A payslip's lines sorted into the blocks the page shows.
class PaySheet {
  const PaySheet({
    this.earned = const [],
    this.taken = const [],
    this.employer = const [],
  });

  /// Earnings other than basic pay, which the slip itself carries.
  final List<PayLine> earned;
  final List<PayLine> taken;

  /// What the employer pays on top of the pay; not part of gross or net.
  final List<PayLine> employer;

  /// The line kinds that count as paid by the employer. The app's own
  /// kinds are earning and deduction; a workspace that adds one of
  /// these to its column gets the third block.
  static const employerKinds = {'employer', 'contribution', 'employerShare'};

  factory PaySheet.of(Iterable<PayLine> lines) {
    final earned = <PayLine>[], taken = <PayLine>[], employer = <PayLine>[];
    for (final l in lines) {
      if (l.kind == 'earning') {
        earned.add(l);
      } else if (l.kind == 'deduction') {
        taken.add(l);
      } else if (employerKinds.contains(l.kind)) {
        employer.add(l);
      }
    }
    return PaySheet(earned: earned, taken: taken, employer: employer);
  }

  /// The employer's lines added up. This one sum is the phone's own:
  /// a payslip stores no total for them.
  int get employerTotal => employer.fold(0, (sum, l) => sum + (l.amount ?? 0));

  /// How much of gross is taken home, 0 to 1; null when it cannot be
  /// said (no gross, or figures missing).
  static double? takeHome(Payslip slip) {
    final gross = slip.gross, net = slip.net;
    if (gross == null || net == null || gross <= 0) return null;
    return (net / gross).clamp(0, 1).toDouble();
  }
}

/// One day of a month's attendance.
class DayMark {
  const DayMark(this.day, this.status, {this.hours = 0});

  final DateTime day;

  /// present, late, absent, leave, remote or holiday.
  final String status;
  final double hours;
}

/// The contract a person is on: the one that started last.
class Contract {
  const Contract({
    this.type = '',
    this.typeLabel = '',
    this.from,
    this.to,
    this.salary,
    this.frequency = '',
    this.frequencyLabel = '',
    this.status = '',
    this.statusLabel = '',
  });

  final String type;
  final String typeLabel;
  final DateTime? from;
  final DateTime? to;

  /// Basic salary in minor units; null where the role may not read it.
  final int? salary;
  final String frequency;
  final String frequencyLabel;
  final String status;
  final String statusLabel;
}

/// A person at work, with only what the one looking may see. A part
/// the role may not read is null (or empty) and the page leaves it out.
class Profile {
  Profile({
    required this.id,
    required this.name,
    required this.own,
    this.number = '',
    this.position = '',
    this.department = '',
    this.type = '',
    this.typeLabel = '',
    this.status = '',
    this.statusLabel = '',
    this.workMode = '',
    this.workModeLabel = '',
    this.hired,
    this.email = '',
    this.mobile = '',
    this.managerId,
    this.manager = '',
    this.dob,
    this.gender = '',
    this.genderLabel = '',
    this.address = '',
    this.idType = '',
    this.idTypeLabel = '',
    this.idNumber = '',
    this.kinds,
    this.days,
    this.contract,
    this.slips,
  });

  final String id;
  final String name;

  /// This is the signed-in person's own page.
  final bool own;
  final String number;
  final String position;
  final String department;
  final String type;
  final String typeLabel;
  final String status;
  final String statusLabel;
  final String workMode;
  final String workModeLabel;
  final DateTime? hired;
  final String email;
  final String mobile;
  final String? managerId;
  final String manager;

  // Kept to the person and to HR.
  final DateTime? dob;
  final String gender;
  final String genderLabel;
  final String address;
  final String idType;
  final String idTypeLabel;
  final String idNumber;

  /// Leave this year by type; null where the role may not read leave.
  final List<LeaveKind>? kinds;

  /// This month's attendance; null where the role may not read it.
  final List<DayMark>? days;
  final Contract? contract;

  /// The latest payslips; null where the role may not read them.
  final List<Payslip>? slips;

  bool get personal =>
      dob != null ||
      gender.isNotEmpty ||
      address.isNotEmpty ||
      idNumber.isNotEmpty;
}

/// The rules of self-service.
class HrSelf {
  HrSelf._();

  /// A payslip in one of these states is settled and may be shown to
  /// the person it pays. A draft is still being worked on.
  static const finalStates = {'approved', 'paid'};

  /// A slip's state: its own, else its run's, else none.
  static String stateOf(String? slip, String? run) {
    final own = (slip ?? '').trim();
    return own.isNotEmpty ? own : (run ?? '').trim();
  }

  static bool isFinal(Payslip slip) => finalStates.contains(slip.state);

  /// The payslips of [employee] out of [slips], the latest period
  /// first. Drafts are left out unless [drafts] (someone who runs the
  /// payroll looking at another person). With no employee there are none:
  /// a person who is not linked is never shown somebody else's pay.
  static List<Payslip> of(
    Iterable<Payslip> slips,
    String? employee, {
    bool drafts = false,
  }) {
    if (employee == null || employee.isEmpty) return const [];
    final out = [
      for (final p in slips)
        if (p.employeeId == employee && (drafts || isFinal(p))) p,
    ];
    final never = DateTime(1900);
    out.sort((a, b) => (b.when ?? never).compareTo(a.when ?? never));
    return out;
  }

  /// A person's own payslips: never a draft, whatever their role.
  static List<Payslip> mine(Iterable<Payslip> slips, String? me) =>
      of(slips, me);

  /// What the phone keeps of the newest payslip a person has seen: its
  /// id, and the day the list orders it by.
  static String seenMark(Payslip slip) =>
      '${slip.id}|${slip.when?.millisecondsSinceEpoch ?? ''}';

  static (String, DateTime?) _seen(String? mark) {
    final text = mark ?? '';
    final cut = text.lastIndexOf('|');
    if (cut < 0) return (text, null);
    final at = int.tryParse(text.substring(cut + 1));
    return (
      text.substring(0, cut),
      at == null ? null : DateTime.fromMillisecondsSinceEpoch(at),
    );
  }

  /// Whether opening [slip] moves what was [seen] forward. Looking back
  /// at an older payslip does not: the newest stays the one seen.
  static bool advances(Payslip slip, String? seen) {
    final (id, at) = _seen(seen);
    if (id.isEmpty || at == null) return id != slip.id || slip.when != null;
    final when = slip.when;
    return when != null && when.isAfter(at);
  }

  /// Whether [slip] is news to its owner: settled, dated within the
  /// last [days], and later than anything they have opened. [seen] is
  /// the mark of the newest payslip seen.
  static bool fresh(Payslip slip, DateTime now, {String? seen, int days = 10}) {
    final at = slip.paidAt ?? slip.created ?? slip.payDate;
    if (!isFinal(slip) || at == null) return false;
    final (id, last) = _seen(seen);
    if (slip.id == id) return false;
    final when = slip.when;
    if (last != null && when != null && !when.isAfter(last)) return false;
    return now.difference(at).inDays <= days;
  }

  /// An employee number worth showing. The number column sometimes
  /// holds the row's own id or the linked user's id (older Finaxt kept
  /// it there); those are not numbers anyone was given.
  static String number(String? value, {required String rowId, String? user}) {
    final text = (value ?? '').trim();
    if (text.isEmpty || text == rowId) return '';
    if (user != null && user.isNotEmpty && text == user.trim()) return '';
    return text;
  }

  /// Facts about who a person is outside work.
  static const identity = {'dob', 'gender', 'address', 'idType', 'idNumber'};

  /// Facts HR keeps about a person.
  static const private = {'notes', 'terminationDate'};

  /// Whether a field of a person's record is shown. A column the role
  /// is barred from is never shown. Identity facts are for the person
  /// and for [hr] (someone who may change people's records); HR's own
  /// notes are for HR alone. Everything else is what the directory
  /// shows anyone who may open it.
  static bool shows(
    String field, {
    required bool own,
    required bool hr,
    bool denied = false,
  }) {
    if (denied) return false;
    if (private.contains(field)) return hr;
    if (identity.contains(field)) return own || hr;
    return true;
  }

  /// Whole years and months from [hired] to [today]; null when the day
  /// is still to come.
  static (int, int)? served(DateTime hired, DateTime today) {
    var months = (today.year - hired.year) * 12 + today.month - hired.month;
    if (today.day < hired.day) months--;
    if (months < 0) return null;
    return (months ~/ 12, months % 12);
  }

  /// An ID number with all but its last four characters covered.
  static String masked(String id) {
    final text = id.trim();
    if (text.length <= 4) return '••••';
    return '•••• ${text.substring(text.length - 4)}';
  }

  /// The signed-in person's employee row, found the way the desktop
  /// finds it. [byUser] looks for the row that names the user; where
  /// there is none, [byRowId] tries the row whose id is the user's own
  /// (Finaxt made employees that way). A lookup that fails means not
  /// linked.
  static Future<String?> employee({
    required Future<String?> Function() byUser,
    required Future<String?> Function() byRowId,
  }) async {
    try {
      final id = await byUser();
      if (id != null && id.isNotEmpty) return id;
      final own = await byRowId();
      return own == null || own.isEmpty ? null : own;
    } catch (_) {
      return null;
    }
  }
}
