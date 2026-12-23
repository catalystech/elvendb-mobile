// The demo's lending book: a small lender with two vaults in CNY and a
// handful of loans at every stage, written around 23 December 2026.
// Nothing here is reachable in a normal build.
import 'package:elvendb/apps/finaxt/data.dart';
import 'package:elvendb/apps/finaxt/money_repo.dart';
import 'package:elvendb/models/db.dart';

class DemoFinaxt {
  DemoFinaxt._();

  static final _today = DateTime(2026, 12, 23);

  /// The demo person, as loans name their officer.
  static const me = '王丽';

  static final coin = ColumnCurrency(
    key: 'balance',
    array: false,
    required: false,
    status: ColumnStatus.available,
    createdAt: _today,
    updatedAt: _today,
    currencyCode: 'CNY',
    symbol: '¥',
  );

  static const _vaults = [
    (id: 'v1', name: '浦东营业部', bank: '招商银行', number: '6214 8300 2291 0457'),
    (id: 'v2', name: '宁波营业部', bank: '宁波银行', number: '6231 5500 7613 9082'),
  ];

  /// Cash in each vault, in minor units.
  static const _cash = {'v1': 128640000, 'v2': 41275050};

  static final _all = <_Seed>[
    // Due today.
    _Seed(
      id: 'l1',
      last: '张',
      first: '伟',
      account: '个人经营贷 8841',
      mobile: '138 1620 4471',
      principal: 60000,
      rate: .18,
      term: 12,
      count: 12,
      status: 'ongoing',
      officer: me,
      vault: 'v1',
      issued: DateTime(2026, 6, 23),
      paidCount: 5,
      partial: 450000,
      partialOn: DateTime(2026, 12, 23, 10, 12),
    ),
    _Seed(
      id: 'l2',
      last: '刘',
      first: '芳',
      account: '消费贷 3027',
      mobile: '139 5718 0926',
      principal: 24000,
      rate: .15,
      term: 6,
      count: 6,
      status: 'ongoing',
      officer: me,
      vault: 'v1',
      issued: DateTime(2026, 9, 23),
      paidCount: 2,
      partial: 200000,
      partialOn: DateTime(2026, 12, 23, 9, 40),
    ),
    _Seed(
      id: 'l3',
      last: '周',
      first: '杰',
      account: '周转贷 5510',
      mobile: '186 0574 3312',
      principal: 8000,
      rate: .26,
      term: 8,
      unit: 'week',
      count: 8,
      measure: 'week',
      status: 'ongoing',
      officer: '陈伟',
      vault: 'v2',
      issued: DateTime(2026, 11, 4),
      paidCount: 6,
    ),
    // Overdue, a few days.
    _Seed(
      id: 'l4',
      last: '黄',
      first: '丽华',
      account: '个人经营贷 2296',
      mobile: '137 6402 1180',
      principal: 45000,
      rate: .16,
      term: 10,
      count: 10,
      status: 'overdue',
      officer: me,
      vault: 'v1',
      issued: DateTime(2026, 8, 17),
      paidCount: 3,
    ),
    _Seed(
      id: 'l5',
      last: '吴',
      first: '强',
      account: '车辆抵押贷 7163',
      mobile: '135 8811 6204',
      principal: 90000,
      rate: .14,
      term: 12,
      count: 12,
      status: 'overdue',
      officer: '陈伟',
      vault: 'v2',
      issued: DateTime(2026, 7, 4),
      paidCount: 4,
      partial: 150000,
      partialOn: DateTime(2026, 12, 23, 11, 5),
    ),
    // High risk.
    _Seed(
      id: 'l6',
      last: '欧阳',
      first: '文',
      account: '个人经营贷 4408',
      mobile: '133 0571 9925',
      principal: 36000,
      rate: .18,
      term: 12,
      count: 12,
      status: 'overdue',
      officer: me,
      vault: 'v1',
      issued: DateTime(2026, 5, 9),
      paidCount: 5,
    ),
    _Seed(
      id: 'l7',
      last: '孙',
      first: '丽',
      account: '消费贷 9034',
      mobile: '150 2166 4078',
      principal: 18000,
      rate: .2,
      term: 9,
      count: 9,
      status: 'overdue',
      officer: '赵敏',
      vault: 'v2',
      issued: DateTime(2026, 6, 9),
      paidCount: 3,
    ),
    // Defaulted: a company, repaying by the quarter.
    _Seed(
      id: 'l8',
      firm: '宁波海通物流有限公司',
      account: '流动资金贷 0052',
      principal: 300000,
      rate: .12,
      term: 4,
      unit: 'quarter',
      count: 4,
      measure: 'quarter',
      status: 'overdue',
      officer: me,
      vault: 'v1',
      issued: DateTime(2026, 2, 25),
      paidCount: 1,
    ),
    // Delinquent.
    _Seed(
      id: 'l9',
      last: '赵',
      first: '磊',
      account: '周转贷 6675',
      mobile: '158 5740 3391',
      principal: 20000,
      rate: .22,
      term: 12,
      count: 12,
      status: 'overdue',
      officer: '陈伟',
      vault: 'v2',
      issued: DateTime(2026, 1, 28),
      paidCount: 3,
    ),
    // Approved, waiting to be paid out.
    _Seed(
      id: 'l10',
      last: '林',
      first: '晓梅',
      account: '个人经营贷 1187',
      mobile: '136 2188 5540',
      principal: 80000,
      rate: .15,
      term: 18,
      count: 18,
      status: 'approved',
      officer: me,
      vault: 'v1',
      processingPaid: true,
      updated: DateTime(2026, 12, 21, 16, 20),
    ),
    _Seed(
      id: 'l11',
      firm: '杭州锦程纺织有限公司',
      account: '流动资金贷 0068',
      principal: 500000,
      rate: .11,
      term: 2,
      unit: 'year',
      count: 8,
      measure: 'quarter',
      compounded: true,
      status: 'approved',
      officer: '赵敏',
      vault: 'v2',
      processingPaid: true,
      insurancePaid: true,
      updated: DateTime(2026, 12, 22, 11, 2),
    ),
    // Waiting for approval.
    _Seed(
      id: 'l12',
      last: '马',
      first: '超',
      account: '消费贷 7720',
      mobile: '177 5712 0463',
      principal: 15000,
      rate: .18,
      term: 6,
      count: 6,
      status: 'pending',
      officer: me,
      vault: 'v1',
      updated: DateTime(2026, 12, 22, 14, 45),
    ),
    _Seed(
      id: 'l13',
      last: '徐',
      first: '敏',
      account: '车辆抵押贷 3359',
      mobile: '189 6741 2205',
      principal: 120000,
      rate: .13,
      term: 24,
      count: 24,
      status: 'pending',
      officer: '陈伟',
      vault: 'v2',
      updated: DateTime(2026, 12, 19, 9, 30),
    ),
    // Being repaid on time; counts in its vault, on no list.
    _Seed(
      id: 'l14',
      last: '郑',
      first: '浩',
      account: '个人经营贷 5093',
      mobile: '131 6208 7714',
      principal: 50000,
      rate: .16,
      term: 12,
      count: 12,
      status: 'ongoing',
      officer: me,
      vault: 'v1',
      issued: DateTime(2026, 10, 8),
      paidCount: 2,
    ),
  ];

  static Money money(bool everyone) {
    final seeds = [
      for (final s in _all)
        if (everyone || s.officer == me) s,
    ];
    return Money(
      everyone: everyone,
      book: LoanBook.build(
        [for (final s in seeds) s.loan],
        fxNow(),
        paidToday: {
          for (final s in seeds)
            if (s.partialOn != null) s.id: s.partial,
        },
      ),
      vaults: [for (final v in _vaults) _vault(v.id)],
    );
  }

  static Vault _vault(String id) {
    final v = _vaults.firstWhere((v) => v.id == id);
    final active = [
      for (final s in _all)
        if (s.vault == id && (s.status == 'ongoing' || s.status == 'overdue'))
          s.loan,
    ];
    return Vault(
      id: id,
      name: v.name,
      code: 'CNY',
      balance: _cash[id],
      outstanding: active.fold<int>(0, (n, l) => n + (l.balance ?? 0)),
      activeLoans: active.length,
      bank: v.bank,
      accountNumber: v.number,
    );
  }

  static LoanDetail loan(String id) {
    final seed = _all.firstWhere((s) => s.id == id);
    return LoanDetail(loan: seed.loan, schedule: seed.schedule);
  }

  // Money in and out of each vault through 2026, in yuan.
  static const _in = {
    'v1': [
      86200,
      92500,
      78900,
      104400,
      97800,
      121300,
      118900,
      109600,
      136200,
      141400,
      127800,
      74100,
    ],
    'v2': [
      31400,
      28700,
      35200,
      33900,
      41800,
      38600,
      52300,
      47100,
      44900,
      58200,
      61700,
      36500,
    ],
  };
  static const _out = {
    'v1': [
      120000,
      60000,
      85000,
      40000,
      150000,
      72000,
      60000,
      95000,
      30000,
      110000,
      48000,
      24000,
    ],
    'v2': [
      20000,
      45000,
      18000,
      36000,
      27000,
      90000,
      8000,
      30000,
      54000,
      22000,
      40000,
      15000,
    ],
  };

  static VaultDetail vault(String id) => VaultDetail(
    vault: _vault(id),
    flow: [
      for (var m = 0; m < 12; m++)
        FlowMonth(DateTime(2026, m + 1), _in[id]![m] * 100, _out[id]![m] * 100),
    ],
  );
}

/// One loan as the demo writes it down; the sums and the schedule are
/// worked out from it the way the app works them out.
class _Seed {
  _Seed({
    required this.id,
    this.first = '',
    this.last = '',
    this.firm = '',
    required this.account,
    this.mobile,
    required int principal,
    required this.rate,
    required this.term,
    this.unit = 'month',
    required this.count,
    this.measure = 'month',
    this.compounded = false,
    required this.status,
    required this.officer,
    required this.vault,
    this.issued,
    this.paidCount = 0,
    this.partial = 0,
    this.partialOn,
    this.processingPaid = false,
    this.insurancePaid = false,
    this.updated,
  }) : principal = principal * 100;

  final String id, first, last, firm, account, status, officer, vault;
  final String unit, measure;
  final String? mobile;

  /// Minor units.
  final int principal;
  final double rate;
  final int term, count, paidCount;
  final bool compounded;
  final DateTime? issued;

  /// Paid towards the next installment, in minor units, and when.
  final int partial;
  final DateTime? partialOn;
  final bool processingPaid, insurancePaid;
  final DateTime? updated;

  late final sums = LoanCalc.calculate(
    principal: principal,
    rateDecimal: rate,
    repaymentTerm: term,
    unit: LoanPeriod.byName(unit),
    compounded: compounded,
    installments: count,
  );

  DateTime _dueOf(int k) {
    final from = issued!;
    return switch (measure) {
      'week' => from.add(Duration(days: 7 * k)),
      'quarter' => DateTime(from.year, from.month + 3 * k, from.day),
      'year' => DateTime(from.year + k, from.month, from.day),
      _ => DateTime(from.year, from.month + k, from.day),
    };
  }

  late final List<Installment> schedule = [
    if (issued != null)
      for (var k = 1; k <= count; k++)
        if (k <= paidCount)
          Installment(
            index: k,
            due: _dueOf(k),
            balance: 0,
            amountPaid: sums.installment,
            paid: true,
            datePaid: _dueOf(k).subtract(Duration(days: k.isEven ? 1 : 0)),
          )
        else if (k == paidCount + 1 && partial > 0)
          Installment(
            index: k,
            due: _dueOf(k),
            balance: sums.installment - partial,
            amountPaid: partial,
            partial: true,
            overdue: _dueOf(k).isBefore(DemoFinaxt._today),
            datePaid: partialOn,
          )
        else
          Installment(
            index: k,
            due: _dueOf(k),
            balance: sums.installment,
            amountPaid: 0,
            overdue: _dueOf(k).isBefore(DemoFinaxt._today),
          ),
  ];

  late final loan = Loan(
    id: id,
    borrower: FxCalc.borrower(
      first: first,
      last: last,
      entity: firm,
      account: account,
    ),
    status: status,
    account: account,
    accountId: 'a$id',
    company: firm.isNotEmpty,
    mobile: mobile,
    principal: principal,
    rate: rate,
    term: term,
    unit: unit,
    installments: count,
    measure: measure,
    compounded: compounded,
    installment: sums.installment,
    interest: sums.interest,
    amount: sums.amount,
    paid: sums.installment * paidCount + partial,
    processingFee: principal ~/ 100,
    processingPaid: issued != null || processingPaid,
    insurance: principal ~/ 200,
    insurancePaid: issued != null || insurancePaid,
    officer: officer,
    officerId: officer,
    vault: DemoFinaxt._vaults.firstWhere((v) => v.id == vault).name,
    vaultId: vault,
    issued: issued,
    due: issued == null ? null : _dueOf(paidCount + 1),
    updated: updated ?? partialOn ?? issued,
  );
}
