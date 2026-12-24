// The demo's HR self-service: six months of payslips for everyone in
// the demo directory, and each person's profile. Made-up figures in CNY,
// worked out the way a payroll in China roughly would. Nothing here is
// reachable in a normal build.
import 'package:elvendb/apis/core.dart';
import 'package:elvendb/apps/hr/leave_repo.dart';
import 'package:elvendb/apps/hr/people_repo.dart';
import 'package:elvendb/apps/hr/self.dart';
import 'package:elvendb/apps/hr/self_repo.dart';
import 'package:elvendb/dev/demo_lists.dart';
import 'package:elvendb/dev/demo.dart';
import 'package:intl/intl.dart';

class _Staff {
  const _Staff({
    required this.number,
    required this.basic,
    required this.hired,
    this.type = 'full-time',
    this.contract = 'permanent',
    this.until,
    this.mode = 'onsite',
    this.mobile = '',
    this.bonus = const {},
    this.overtime = const {},
    this.annualUsed = 0,
  });

  final String number;

  /// Basic pay a month, in fen.
  final int basic;
  final DateTime hired;
  final String type;
  final String contract;
  final DateTime? until;
  final String mode;
  final String mobile;

  /// Month of 2026 to a bonus or overtime paid in it, in fen.
  final Map<int, int> bonus;
  final Map<int, int> overtime;
  final double annualUsed;

  bool get contractor => type == 'contractor';
}

class DemoHr {
  DemoHr._();

  /// The demo person seen as someone with the plain self-service role,
  /// who may not read payslips or contracts. Switched from Me.
  static bool limited = false;

  static void setLimited(bool on) {
    limited = on;
    Demo.flips.value++;
    // Home asks again whether there is a payslip to tell of.
    SelfRepo.changes.value++;
  }

  static SelfAccess get access => limited
      ? const SelfAccess(leave: true, attendance: true)
      : const SelfAccess(
          payslips: true,
          lines: true,
          contracts: true,
          leave: true,
          attendance: true,
          hr: true,
          payroll: true,
        );

  /// The signed-in person's row in the demo directory.
  static const me = 'e4';
  static const _boss = 'e1';
  static final _today = DateTime(2026, 12, 23);

  static final _staff = <String, _Staff>{
    'e1': _Staff(
      number: 'LT-0003',
      basic: 2200000,
      hired: DateTime(2019, 3, 4),
      bonus: {9: 300000, 12: 400000},
      annualUsed: 6,
    ),
    'e2': _Staff(
      number: 'LT-0021',
      basic: 1100000,
      hired: DateTime(2022, 7, 11),
      mobile: '136 0013 6000',
      bonus: {12: 100000},
      annualUsed: 3,
    ),
    'e3': _Staff(
      number: 'LT-0017',
      basic: 1250000,
      hired: DateTime(2021, 2, 22),
      mobile: '135 0013 5000',
      bonus: {12: 120000},
      annualUsed: 7,
    ),
    'e4': _Staff(
      number: 'LT-0012',
      basic: 1600000,
      hired: DateTime(2020, 9, 1),
      mobile: '137 0013 7000',
      bonus: {9: 150000, 12: 200000},
      overtime: {11: 147126},
      annualUsed: 4.5,
    ),
    'e5': _Staff(
      number: 'LT-0002',
      basic: 1050000,
      hired: DateTime(2018, 5, 14),
      overtime: {8: 72414, 10: 144828},
      bonus: {12: 100000},
      annualUsed: 9,
    ),
    'e6': _Staff(
      number: 'LT-0034',
      basic: 1800000,
      hired: DateTime(2024, 1, 15),
      type: 'contractor',
      contract: 'fixedTerm',
      until: DateTime(2027, 1, 14),
      mode: 'remote',
      mobile: '+39 347 555 0142',
    ),
    'e7': _Staff(
      number: 'LT-0029',
      basic: 950000,
      hired: DateTime(2023, 4, 3),
      contract: 'fixedTerm',
      until: DateTime(2029, 4, 2),
      mobile: '133 0013 3000',
      bonus: {12: 80000},
      annualUsed: 2,
    ),
  };

  /// What the payroll knows of [id]: written out above for the seven,
  /// and worked out from their number for the rest of the company
  /// (DemoLists.staff), so every person in the directory opens.
  static _Staff? _of(String id) {
    final known = _staff[id];
    if (known != null) return known;
    final n = int.tryParse(id.substring(1));
    if (n == null || n < 8 || n > DemoLists.headcount) return null;
    return _Staff(
      number: 'LT-${(100 + n).toString().padLeft(4, '0')}',
      basic: 650000 + (n * 37 % 14) * 50000,
      hired: DateTime(2019 + n % 7, 1 + n * 5 % 12, 1 + n * 3 % 27),
      annualUsed: (n % 9).toDouble(),
    );
  }

  // ── payslips ─────────────────────────────────────────────────────────

  static const _months = [7, 8, 9, 10, 11, 12];

  static bool get _zh => Core.instance.locale.languageCode == 'zh';

  /// A monthly run's name, as the desktop names a new run: the month
  /// in the language of whoever made it.
  static String _name(int month) =>
      DateFormat.yMMMM(_zh ? 'zh' : 'en').format(DateTime(2026, month));

  /// The last working day of each month, when the run is paid.
  static const _payDay = {7: 31, 8: 31, 9: 30, 10: 30, 11: 30, 12: 31};

  static int _part(int base, double rate) => (base * rate).round();

  /// One month's lines for a person: allowances, what is taken for
  /// social insurance, the housing fund and income tax, and what the
  /// employer pays on top.
  static List<PayLine> _lines(_Staff p, int month) {
    final earned = <PayLine>[
      if (!p.contractor) ...[
        const PayLine('Meal allowance', 'earning', 60000),
        const PayLine('Transport allowance', 'earning', 40000),
        if (p.basic >= 1500000)
          const PayLine('Phone allowance', 'earning', 20000),
        // Paid in the hot months.
        if (month >= 7 && month <= 9)
          const PayLine('High-temperature allowance', 'earning', 30000),
      ],
      if (p.overtime[month] case final sum?)
        PayLine('Weekend overtime', 'earning', sum),
      if (p.bonus[month] case final sum?)
        PayLine('Performance bonus', 'earning', sum),
    ];
    final gross = p.basic + earned.fold<int>(0, (sum, l) => sum + l.amount!);
    final social = p.contractor
        ? const <PayLine>[]
        : [
            PayLine('Pension insurance (8%)', 'deduction', _part(p.basic, .08)),
            PayLine('Medical insurance (2%)', 'deduction', _part(p.basic, .02)),
            PayLine(
              'Unemployment insurance (0.5%)',
              'deduction',
              _part(p.basic, .005),
            ),
            PayLine('Housing fund (7%)', 'deduction', _part(p.basic, .07)),
          ];
    final taken = social.fold<int>(0, (sum, l) => sum + l.amount!);
    // Tax as it stands in the second half of a year, on what is left
    // over the monthly ¥5,000; a contractor has a fifth set aside.
    final int tax;
    if (p.contractor) {
      tax = _part(gross, .8 * .2);
    } else {
      final steady = p.basic + 100000 - taken - 500000;
      final rate = steady * 12 <= 3600000
          ? .03
          : steady * 12 <= 14400000
          ? .1
          : .2;
      tax = _part((gross - taken - 500000).clamp(0, gross), rate);
    }
    return [
      ...earned,
      ...social,
      PayLine('Individual income tax', 'deduction', tax),
      if (!p.contractor) ...[
        PayLine('Pension insurance (16%)', 'employer', _part(p.basic, .16)),
        PayLine('Medical insurance (9%)', 'employer', _part(p.basic, .09)),
        PayLine(
          'Unemployment insurance (0.5%)',
          'employer',
          _part(p.basic, .005),
        ),
        PayLine(
          'Work injury insurance (0.2%)',
          'employer',
          _part(p.basic, .002),
        ),
        PayLine('Housing fund (7%)', 'employer', _part(p.basic, .07)),
      ],
    ];
  }

  /// The year-end bonus run, still being worked on: a draft, which a
  /// person never sees of their own pay.
  static List<PayLine> _bonusLines(_Staff p) => [
    PayLine('Year-end bonus', 'earning', p.basic),
    PayLine('Individual income tax', 'deduction', _part(p.basic, .03)),
  ];

  static Payslip _total(
    String id,
    String employee,
    int basic,
    List<PayLine> lines, {
    required String period,
    required String status,
    DateTime? to,
    DateTime? paidAt,
    DateTime? payDate,
    DateTime? created,
    String notes = '',
  }) {
    final sheet = PaySheet.of(lines);
    final gross =
        basic + sheet.earned.fold<int>(0, (sum, l) => sum + l.amount!);
    final taken = sheet.taken.fold<int>(0, (sum, l) => sum + l.amount!);
    return Payslip(
      id: id,
      employeeId: employee,
      period: period,
      to: to,
      paidAt: paidAt,
      payDate: payDate,
      created: created,
      status: status,
      runStatus: status,
      basic: basic,
      gross: gross,
      deductions: taken,
      net: gross - taken,
      notes: notes,
    );
  }

  /// Everything the payroll holds for one person, drafts included.
  static List<Payslip> _all(String employee) {
    final p = _of(employee);
    if (p == null) return const [];
    return [
      for (final m in _months)
        if (!DateTime(2026, m + 1, 0).isBefore(p.hired))
          _total(
            '$employee-$m',
            employee,
            p.basic,
            _lines(p, m),
            period: _name(m),
            // December is approved and waits for its pay day.
            status: m == 12 ? 'approved' : 'paid',
            to: DateTime(2026, m + 1, 0),
            paidAt: m == 12 ? null : DateTime(2026, m, _payDay[m]!),
            payDate: DateTime(2026, m, _payDay[m]!),
            created: DateTime(2026, m, m == 12 ? 22 : 26, 10, 30),
            notes: p.bonus[m] == null || p.contractor
                ? ''
                : m == 12
                ? 'Includes the performance bonus for the second half.'
                : 'Includes the performance bonus for the third quarter.',
          ),
      if (!p.contractor)
        _total(
          '$employee-bonus',
          employee,
          0,
          _bonusLines(p),
          period: _zh ? '2026 年终奖' : 'Year-end bonus 2026',
          status: 'draft',
          payDate: DateTime(2027, 1, 15),
          created: DateTime(2026, 12, 21, 16),
        ),
    ];
  }

  static PayBook book() => limited
      ? const PayBook(access: false)
      : PayBook(slips: HrSelf.mine(_all(me), me));

  static List<PayLine> lines(String slipId) {
    final cut = slipId.indexOf('-');
    final p = _of(slipId.substring(0, cut));
    if (p == null) return const [];
    final month = int.tryParse(slipId.substring(cut + 1));
    return month == null ? _bonusLines(p) : _lines(p, month);
  }

  static Payslip? fresh() {
    final latest = book().slips.firstOrNull;
    if (latest == null) return null;
    return HrSelf.fresh(latest, _today, seen: SelfRepo.seen) ? latest : null;
  }

  // ── people ───────────────────────────────────────────────────────────

  static Person _listed(String id) => [
    ...Demo.people().everyone,
    ...DemoLists.staff,
  ].firstWhere((p) => p.id == id);

  /// This month so far: the working days up to today, with a late
  /// morning or a day away here and there.
  static List<DayMark> _days(String id, Person listed) {
    final seed = int.parse(id.substring(1));
    final out = <DayMark>[];
    for (var d = 1; d <= _today.day; d++) {
      final day = DateTime(2026, 12, d);
      if (day.weekday > 5) continue;
      final leaveToday =
          listed.awayUntil != null && d >= _today.day - (seed == 3 ? 1 : 0);
      var status = 'present';
      if (leaveToday) {
        status = 'leave';
      } else if (d == _today.day) {
        // Today counts once the person has clocked in.
        if (!listed.cameIn) continue;
      } else if (id == me) {
        status = switch (d) {
          4 => 'leave',
          8 => 'late',
          9 || 10 => 'remote',
          _ => 'present',
        };
      } else if ((d * 7 + seed * 5) % 19 == 0) {
        status = 'late';
      } else if ((d + seed * 3) % 23 == 0) {
        status = 'leave';
      } else if (_of(id)?.mode == 'remote') {
        status = 'remote';
      }
      out.add(
        DayMark(
          day,
          status,
          hours: status == 'leave' || d == _today.day
              ? 0
              : status == 'late'
              ? 7.5
              : 8,
        ),
      );
    }
    return out;
  }

  static Profile? person([String? id]) {
    final who = id ?? me;
    final p = _of(who);
    if (p == null) return null;
    final listed = _listed(who);
    final own = who == me;
    final can = access;
    final personal = HrSelf.shows('idNumber', own: own, hr: can.hr);
    final slips = own
        ? HrSelf.mine(_all(who), who)
        : HrSelf.of(_all(who), who, drafts: can.payroll);
    return Profile(
      id: who,
      name: listed.name,
      own: own,
      number: p.number,
      position: listed.role,
      department: listed.department,
      type: p.type,
      status: 'active',
      workMode: p.mode,
      hired: p.hired,
      email: listed.email,
      mobile: listed.mobile.isNotEmpty ? listed.mobile : p.mobile,
      managerId: who == _boss ? null : _boss,
      manager: who == _boss ? '' : _listed(_boss).name,
      dob: personal && own ? DateTime(1991, 5, 17) : null,
      gender: personal && own ? 'female' : '',
      address: personal && own ? '宁波市鄞州区天童北路 88 号 12 幢 301' : '',
      idType: personal && own ? 'nationalID' : '',
      idNumber: personal && own ? '330203199105172428' : '',
      kinds: !can.leave
          ? null
          : own
          ? Demo.leaveKinds()
          : [
              LeaveKind(
                id: 'annual',
                name: 'Annual leave',
                allowance: p.contractor ? 0 : 12,
                used: p.annualUsed,
              ),
              LeaveKind(
                id: 'sick',
                name: 'Sick leave',
                allowance: 10,
                used: who == 'e2' ? 2 : 0,
              ),
            ],
      days: can.attendance ? _days(who, listed) : null,
      contract: can.contracts
          ? Contract(
              type: p.contract,
              from: p.hired,
              to: p.until,
              salary: p.basic,
              frequency: 'monthly',
              status: 'active',
            )
          : null,
      slips: can.payslips ? slips.take(3).toList() : null,
    );
  }
}
