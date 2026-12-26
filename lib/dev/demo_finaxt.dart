// The demo's lending book: a small lender with two vaults in CNY, a
// handful of loans written out at every stage, and a few hundred more
// made up by rule so the lists are as long as a real lender's. All of
// it is set around 23 December 2026. Nothing here is reachable in a
// normal build.
import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:appwrite/appwrite.dart' show AppwriteException;
import 'package:elvendb/apis/core.dart';
import 'package:elvendb/apps/finaxt/borrower.dart';
import 'package:elvendb/apps/finaxt/data.dart';
import 'package:elvendb/apps/finaxt/holders.dart';
import 'package:elvendb/apps/finaxt/loan_draft.dart';
import 'package:elvendb/apps/finaxt/loan_form.dart';
import 'package:elvendb/apps/finaxt/money_repo.dart';
import 'package:elvendb/apps/helpers/fuid_generator.dart';
import 'package:elvendb/dev/demo_hr.dart';
import 'package:elvendb/dev/demo_lists.dart';
import 'package:elvendb/models/db.dart';
import 'package:elvendb/ui/paged.dart';

/// How many vaults the demo's lender has.
enum DemoShelf { one, two, five, many, lots }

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

  /// How many vaults the lender is shown with: the two of the book,
  /// the first alone, or those and more that try the cards (a long
  /// name, a very large sum, an empty one, one whose lending this role
  /// is not shown): five, nine or fourteen in all. Switched from Me.
  static DemoShelf shelf = DemoShelf.two;

  static void setShelf(DemoShelf to) {
    shelf = to;
    // The Money page reads again.
    MoneyRepo.changes.value++;
  }

  static final _more = [
    Vault(
      id: 'v3',
      name: '上海自贸区临港新片区小微企业普惠金融服务中心',
      code: 'CNY',
      balance: 8888888888888,
      outstanding: 1250000000000,
      activeLoans: 1284,
      bank: '中国工商银行',
      accountNumber: '6222 0210 0112 3364',
    ),
    Vault(
      id: 'v4',
      name: '杭州营业部',
      code: 'CNY',
      balance: 23618000,
      outstanding: 61240000,
      activeLoans: 9,
      bank: '杭州银行',
      accountNumber: '6230 9100 4471 2206',
    ),
    // As a role sees it that may not read what is lent from it.
    Vault(id: 'v5', name: '备用金', code: 'CNY', balance: 5000000),
    Vault(
      id: 'v6',
      name: 'Shenzhen Qianhai Cross-border Settlement Reserve',
      code: 'CNY',
      balance: 304512075,
      outstanding: 48090000,
      activeLoans: 3,
      bank: 'Ping An Bank',
      accountNumber: '6230 5800 0093 7741',
    ),
    Vault(
      id: 'v7',
      name: '苏州营业部',
      code: 'CNY',
      balance: 0,
      outstanding: 0,
      activeLoans: 0,
      bank: '苏州银行',
      accountNumber: '6231 3300 5820 1179',
    ),
    Vault(
      id: 'v8',
      name: '南京营业部',
      code: 'CNY',
      balance: 76420900,
      outstanding: 19875000,
      activeLoans: 4,
      bank: '南京银行',
      accountNumber: '6217 5600 8842 3015',
    ),
    Vault(
      id: 'v9',
      name: '员工周转金',
      code: 'CNY',
      balance: 1860000,
      outstanding: 940000,
      activeLoans: 1,
    ),
    Vault(
      id: 'v10',
      name: '无锡营业部',
      code: 'CNY',
      balance: 52306000,
      outstanding: 27400000,
      activeLoans: 6,
      bank: '江苏银行',
      accountNumber: '6228 7600 1204 5538',
    ),
    Vault(
      id: 'v11',
      name: '合肥营业部',
      code: 'CNY',
      balance: 18754050,
      outstanding: 9320000,
      activeLoans: 2,
      bank: '徽商银行',
      accountNumber: '6217 7500 6639 4410',
    ),
    Vault(
      id: 'v12',
      name: 'Hong Kong Office',
      code: 'CNY',
      balance: 215000000,
      outstanding: 86500000,
      activeLoans: 5,
      bank: 'Bank of East Asia',
      accountNumber: '6225 1200 3378 9064',
    ),
    Vault(
      id: 'v13',
      name: '风险准备金',
      code: 'CNY',
      balance: 300000000,
      outstanding: 0,
      activeLoans: 0,
      bank: '中国银行',
      accountNumber: '6216 6100 9045 7723',
    ),
    Vault(
      id: 'v14',
      name: '嘉兴营业部',
      code: 'CNY',
      balance: 9412800,
      outstanding: 15860000,
      activeLoans: 3,
      bank: '嘉兴银行',
      accountNumber: '6231 8800 2756 1391',
    ),
  ];

  /// Cash in each vault, in minor units.
  static var _cash = {..._opening};
  static const _opening = {'v1': 128640000, 'v2': 41275050};

  static var _all = _seeds();

  /// Puts the book back as it was written; the tests start from it.
  static void reset() {
    _cash = {..._opening};
    _all = _seeds();
    _added.clear();
    _faces.clear();
    _mobiles.clear();
    for (final e in _known().entries) {
      _records[e.key]!
        ..clear()
        ..addAll(e.value);
    }
  }

  static List<_Seed> _seeds() => [..._written(), ..._grown()];

  /// How many loans the book holds when the demo starts.
  static const bookSize = 312;

  static const _family =
      '王李张刘陈杨黄赵吴周徐孙马朱胡郭何高林罗郑梁谢宋唐许韩冯邓曹彭曾肖田董袁潘于蒋蔡余杜叶程苏魏吕丁任沈'
      '姚卢姜崔钟谭陆汪范金石廖贾夏韦付方白邹孟熊秦邱江尹薛闫段雷侯龙史陶黎贺顾毛郝龚邵万钱严武戴莫孔向汤';
  static const _given = [
    '伟',
    '芳',
    '娜',
    '敏',
    '静',
    '丽',
    '强',
    '磊',
    '军',
    '洋',
    '勇',
    '艳',
    '杰',
    '娟',
    '涛',
    '明',
    '超',
    '霞',
    '平',
    '刚',
    '秀英',
    '建华',
    '志强',
    '海燕',
    '雪梅',
    '建国',
    '玉兰',
    '晓东',
    '丽娟',
    '国强',
    '秀兰',
    '志明',
    '红梅',
    '俊杰',
    '子涵',
    '欣怡',
    '浩然',
    '雨桐',
    '一鸣',
    '思远',
    '梓萱',
    '宇航',
    '嘉怡',
    '天佑',
    '佳琪',
    '明轩',
    '诗涵',
    '子豪',
  ];
  static const _latin = [
    ('Daniel', 'Brooks'),
    ('Sofia', 'Rossi'),
    ('Marco', 'Bianchi'),
    ('Aisha', 'Okafor'),
    ('James', 'Schmidt'),
    ('Elena', 'Kowalski'),
    ('Lucas', 'Silva'),
    ('Priya', 'Mehta'),
    ('Hannah', 'Larsen'),
    ('Omar', 'Haddad'),
    ('Grace', 'Nguyen'),
    ('Kenji', 'Tanaka'),
  ];
  static const _cities = ['上海', '宁波', '杭州', '苏州', '南京', '无锡', '绍兴', '嘉兴'];
  static const _houses = ['恒通', '锦程', '明远', '瑞丰', '华盛', '天成', '鑫源', '宏达', '永利'];
  static const _trades = ['贸易', '物流', '纺织', '电器', '建材', '食品', '机械', '包装'];
  static const _products = ['个人经营贷', '消费贷', '周转贷', '车辆抵押贷'];
  static const _officers = [me, '陈伟', '赵敏', '刘洋', '孙悦'];
  static const _sums = [
    5000, 8000, 10000, 12000, 15000, 20000, 24000, 30000, 36000, 45000, //
    50000, 60000, 80000, 100000, 150000,
  ];
  static const _rates = [.12, .14, .15, .16, .18, .2, .22];
  static const _terms = [6, 9, 12, 12, 18, 24];
  static const _dials = [138, 139, 136, 137, 158, 186, 177, 150, 133, 189];

  /// One more loan, the [n]th made up: the same one every time for the
  /// same [n]. [late] is how many days its next installment is behind
  /// (before today when above nought, still to come when below), and
  /// null for a loan approved but not yet paid out.
  static _Seed _made(int n, int? late, {bool mine = true}) {
    // A small generator of its own, so the book is the same on every
    // run and on every machine.
    var x = 20261223 + n * 7919;
    int pick(int of) {
      x = (x * 1103515245 + 12345) & 0x7fffffff;
      return (x >> 8) % of;
    }

    final kind = pick(100);
    final firm = kind < 6;
    final western = !firm && kind < 16;
    final name = western ? _latin[pick(_latin.length)] : null;
    final count = _terms[pick(_terms.length)];
    final paid = late == null ? 0 : pick(count - 1);
    var officer = _officers[pick(_officers.length)];
    // The demo person's own stay off Home: nothing of theirs made up
    // here falls due today or went overdue this week.
    if (officer == me && (!mine || (late != null && late >= 0 && late <= 8))) {
      officer = _officers[1 + pick(_officers.length - 1)];
    }
    DateTime? issued;
    if (late != null) {
      var due = _today.subtract(Duration(days: late));
      // Kept clear of the month's end, so counting months back and on
      // again lands on the same day.
      while (due.day > 28) {
        due = due.add(Duration(days: late > 0 ? -1 : 1));
      }
      issued = DateTime(due.year, due.month - paid - 1, due.day);
    }
    final half = late == 0 && pick(3) == 0;
    final sum = firm
        ? _sums[pick(_sums.length)] * 5
        : _sums[pick(_sums.length)];
    final seed = _Seed(
      id: 'g${n.toString().padLeft(3, '0')}',
      last: firm ? '' : name?.$2 ?? _family[pick(_family.length)],
      first: firm ? '' : name?.$1 ?? _given[pick(_given.length)],
      firm: firm
          ? '${_cities[pick(_cities.length)]}${_houses[pick(_houses.length)]}'
                '${_trades[pick(_trades.length)]}有限公司'
          : '',
      account: firm
          ? '流动资金贷 ${(100 + pick(900)).toString().padLeft(4, '0')}'
          : '${_products[pick(_products.length)]} ${1000 + pick(9000)}',
      mobile: firm
          ? null
          : '${_dials[pick(_dials.length)]} ${1000 + pick(9000)} '
                '${1000 + pick(9000)}',
      principal: sum,
      rate: _rates[pick(_rates.length)],
      term: count,
      count: count,
      status: late == null
          ? 'approved'
          : late > 0
          ? 'overdue'
          : 'ongoing',
      officer: officer,
      vault: pick(3) == 0 ? 'v2' : 'v1',
      issued: issued,
      paidCount: paid,
      processingPaid: late == null,
      updated: late == null
          ? _today.subtract(Duration(days: pick(9), hours: -9 - pick(8)))
          : null,
    );
    if (half) {
      // Part of today's installment has already come in.
      final leg = seed.next!;
      leg.paid = leg.amount ~/ 2;
      leg.on = _today.add(Duration(hours: 9 + pick(3), minutes: pick(60)));
      seed.today = leg.paid;
      seed.updated = leg.on;
    }
    return seed;
  }

  /// The loans made up by rule: how many of each kind, and how far
  /// behind each kind runs. With the fifteen written out they come to
  /// [bookSize].
  static List<_Seed> _grown() {
    // How many, then the fewest and the most days late (below nought:
    // days until the next installment); no days at all for approved.
    const kinds = [
      (9, 0, 0),
      (146, -27, -1),
      (61, 1, 29),
      (40, 30, 90),
      (22, 91, 180),
      (11, 181, 320),
    ];
    final out = <_Seed>[];
    var n = 0;
    for (final (many, from, to) in kinds) {
      for (var k = 0; k < many; k++, n++) {
        // Spread evenly over the kind's span of days.
        final late = from + (to - from) * k ~/ (many > 1 ? many - 1 : 1);
        out.add(_made(n, late, mine: late != 0));
      }
    }
    // One fewer than the nine there were: the fifteenth written out
    // below takes its place in the count.
    for (var k = 0; k < 8; k++, n++) {
      out.add(_made(n, null));
    }
    return out;
  }

  /// One page of a list as the server would give it, or what a search
  /// of every list finds: by borrower, account or phone.
  static Future<PageOf<Loan>> loans(
    PageAsk ask, {
    required LoanList? list,
    required bool everyone,
  }) async {
    await DemoLists.reach();
    final now = fxNow();
    final all = [
      for (final s in _all)
        if (everyone || s.officer == me) s.loan,
    ];
    if (ask.searching) {
      String bare(String text) => text.toLowerCase().replaceAll(' ', '');
      final q = bare(ask.search);
      final open = LoanWindow.of(null, now);
      final found = [
        for (final l in all)
          if (open.admits(l.status, l.due) &&
              [
                l.borrower,
                l.account,
                l.mobile ?? '',
              ].any((v) => bare(v).contains(q)))
            l,
      ];
      return PageOf(
        found.take(ask.size).toList(),
        unpaged: true,
        capped: found.length >= ask.size,
      );
    }
    final window = LoanWindow.of(list, now);
    final on = [
      for (final l in all)
        if (window.admits(l.status, l.due)) l,
    ];
    final far = DateTime(9999);
    on.sort((a, b) {
      final order = window.byDue
          ? (a.due ?? far).compareTo(b.due ?? far)
          : (b.updated ?? DateTime(0)).compareTo(a.updated ?? DateTime(0));
      return order != 0 ? order : a.id.compareTo(b.id);
    });
    return PageOf(
      on.skip(ask.offset).take(ask.size).toList(),
      total: on.length,
    );
  }

  /// The loans inside [window], as a search that names a status or a
  /// due date asks for them.
  static Future<PageOf<Loan>> loansIn(
    LoanWindow window,
    PageAsk ask, {
    required bool everyone,
    int? sum,
  }) async {
    await DemoLists.reach();
    String bare(String text) => text.toLowerCase().replaceAll(' ', '');
    final q = bare(ask.search);
    final found = [
      for (final s in _all)
        if (everyone || s.officer == me)
          if (s.loan case final l)
            if (window.admits(l.status, l.due) &&
                (sum == null || l.principal == sum || l.amount == sum) &&
                (q.isEmpty ||
                    [
                      l.borrower,
                      l.account,
                      l.mobile ?? '',
                    ].any((v) => bare(v).contains(q))))
              l,
    ];
    final far = DateTime(9999);
    found.sort((a, b) {
      final order = window.byDue
          ? (a.due ?? far).compareTo(b.due ?? far)
          : (b.updated ?? DateTime(0)).compareTo(a.updated ?? DateTime(0));
      return order != 0 ? order : a.id.compareTo(b.id);
    });
    return PageOf(
      found.skip(ask.offset).take(ask.size).toList(),
      total: found.length,
    );
  }

  /// The loans of [accounts] that are not over.
  static Future<List<Loan>> loansOf(
    List<String> accounts, {
    required bool everyone,
  }) async {
    await DemoLists.reach(120);
    final open = LoanWindow.of(null, fxNow());
    return [
      for (final s in _all)
        if (everyone || s.officer == me)
          if (accounts.contains(s.accountId ?? 'a${s.id}'))
            if (s.loan case final l)
              if (open.admits(l.status, l.due)) l,
    ];
  }

  static Future<int?> count(LoanList? list, {required bool everyone}) async {
    await DemoLists.reach(120);
    final window = LoanWindow.of(list, fxNow());
    return _all
        .where((s) => everyone || s.officer == me)
        .map((s) => s.loan)
        .where((l) => window.admits(l.status, l.due))
        .length;
  }

  static var _arrivals = 0;

  /// The loans table's count, and word of it changing: a little while
  /// after a list is opened a new loan arrives, due today, so the
  /// list's notice of new records can be seen.
  static LiveCount get live => LiveCount(
    read: () async => _all.length,
    watch: () {
      Timer? soon;
      late final StreamController<int?> out;
      out = StreamController<int?>(
        onListen: () => soon = Timer(const Duration(seconds: 14), () {
          _all.add(_made(900 + _arrivals++, 0, mine: true)..officer = me);
          out.add(_all.length);
        }),
        onCancel: () => soon?.cancel(),
      );
      return out.stream;
    },
  );

  static List<_Seed> _written() => [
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
    // Approved, waiting to be paid out: no vault yet, neither fee in.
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
      updated: DateTime(2026, 12, 21, 16, 20),
    ),
    // The same, with a processing fee of nothing: it can only be
    // waived.
    _Seed(
      id: 'l15',
      last: '何',
      first: '建华',
      account: '周转贷 2204',
      mobile: '158 0571 6638',
      principal: 30000,
      rate: .16,
      term: 12,
      count: 12,
      status: 'approved',
      officer: me,
      processing: 0,
      updated: DateTime(2026, 12, 22, 9, 15),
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
            if (s.today > 0) s.id: s.today,
        },
      ),
      vaults: switch (shelf) {
        DemoShelf.one => [_vault('v1')],
        DemoShelf.two => [for (final v in _vaults) _vault(v.id)],
        DemoShelf.five => [
          for (final v in _vaults) _vault(v.id),
          for (final v in _more.take(3)) _vault(v.id),
        ],
        DemoShelf.many => [
          for (final v in _vaults) _vault(v.id),
          for (final v in _more.take(7)) _vault(v.id),
        ],
        DemoShelf.lots => [
          for (final v in _vaults) _vault(v.id),
          for (final v in _more) _vault(v.id),
        ],
      },
    );
  }

  /// What a vault is called.
  static String _name(String id) {
    for (final v in _more) {
      if (v.id == id) return v.name;
    }
    return _vaults.firstWhere((v) => v.id == id).name;
  }

  /// What a vault holds now.
  static int? _held(String id) {
    if (_cash.containsKey(id)) return _cash[id];
    for (final v in _more) {
      if (v.id == id) return v.balance;
    }
    return null;
  }

  static Vault _vault(String id) {
    for (final v in _more) {
      if (v.id == id) {
        // One of the spare vaults that money has since moved through.
        return !_cash.containsKey(id)
            ? v
            : Vault(
                id: v.id,
                name: v.name,
                code: v.code,
                balance: _cash[id],
                outstanding: v.outstanding,
                activeLoans: v.activeLoans,
                bank: v.bank,
                accountNumber: v.accountNumber,
              );
      }
    }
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
    final loan = seed.loan;
    final schedule = seed.schedule;
    final at = FxPay.current([
      for (final s in schedule) (id: s.id, open: s.open, index: s.index),
    ], loan.nextId);
    Installment? current;
    for (final s in schedule) {
      if (s.id == at) current = s;
    }
    return LoanDetail(
      loan: loan,
      schedule: schedule,
      current: current,
      basis: PayBasis(
        installment: current?.id,
        fund: seed.vault,
        opening: FxPay.opening(
          installment: loan.installment,
          balance: current?.balance,
        ),
        owed: loan.balance,
        left: current?.balance,
        taken: current?.amountPaid,
      ),
      // The demo person is the workspace's admin.
      canPay: FxPay.mayPay(
        status: loan.status,
        seesLoans: true,
        addsTransactions: true,
      ),
      canApprove: FxPay.mayApprove(status: loan.status, approver: true),
      // The plain role looks at loans and takes payments; it does not
      // write them.
      canEdit: LoanRules.open.contains(loan.status) && !DemoHr.limited,
      canSubmit: loan.status == 'incomplete' && !DemoHr.limited,
      canTerminate: FxPay.mayTerminate(
        status: loan.status,
        terminator: !DemoHr.limited,
      ),
      payout: loan.status != 'approved'
          ? null
          : Payout(
              basis: PayoutBasis(
                status: loan.status,
                fund: seed.vault,
                balance: seed.vault == null ? null : _held(seed.vault!),
                principal: seed.principal,
                processingFee: seed.processingFee,
                insurance: seed.insuranceFee,
                processingPaid: seed.processingPaid,
                insurancePaid: seed.insurancePaid,
              ),
              vault: loan.vault,
              mayVault: true,
              mayFee: true,
              // The plain role takes the steps before the payout, and
              // leaves waiving and paying out to those who may.
              mayWaive: !DemoHr.limited,
              mayDisburse: !DemoHr.limited,
            ),
    );
  }

  /// Chooses the vault an approved loan is paid out from; false when
  /// the loan has moved on, or a fee has already gone into one.
  static bool chooseVault(String id, String vault) {
    final seed = _all.firstWhere((s) => s.id == id);
    if (seed.status != 'approved' ||
        seed.processingPaid ||
        seed.insurancePaid) {
      return false;
    }
    seed.vault = vault;
    seed.updated = fxNow();
    return true;
  }

  /// Takes one of an approved loan's fees into its vault, or lets it
  /// go: a fee waived comes to nothing and moves no money.
  static void payFee(String id, LoanFee fee, {bool waived = false}) {
    final seed = _all.firstWhere((s) => s.id == id);
    if (fee == LoanFee.processing) {
      if (waived) seed.processingFee = 0;
      seed.processingPaid = true;
    } else {
      if (waived) seed.insuranceFee = 0;
      seed.insurancePaid = true;
    }
    final sum = fee == LoanFee.processing
        ? seed.processingFee
        : seed.insuranceFee;
    final vault = seed.vault;
    if (vault != null) _cash[vault] = (_held(vault) ?? 0) + sum;
    seed.updated = fxNow();
  }

  /// Pays an approved loan out on [date]: the principal leaves its
  /// vault, the schedule is written, and the loan is being repaid.
  /// Gives how many installments there are.
  static int disburse(String id, DateTime date) {
    final seed = _all.firstWhere((s) => s.id == id);
    final vault = seed.vault;
    if (vault != null) _cash[vault] = (_held(vault) ?? 0) - seed.principal;
    seed.lay(DateTime(date.year, date.month, date.day));
    seed.status = 'ongoing';
    seed.updated = fxNow();
    return seed.legs.length;
  }

  /// Every loan waiting to be approved, the latest first.
  static List<Loan> pending() {
    final out = [
      for (final s in _all)
        if (s.status == 'pending') s.loan,
    ];
    out.sort(
      (a, b) => (b.updated ?? DateTime(0)).compareTo(a.updated ?? DateTime(0)),
    );
    return out;
  }

  /// A repayment, as the server is taken to book it: the money goes to
  /// the installments in order, into the loan's vault, and counts as
  /// today's when it was paid today. A loan with nothing left is
  /// cleared; one whose next installment is not yet late is no longer
  /// overdue.
  static void pay(String id, int amount, DateTime at) {
    final seed = _all.firstWhere((s) => s.id == id);
    var left = amount;
    for (final leg in seed.legs) {
      if (left <= 0) break;
      if (leg.done) continue;
      final take = left < leg.amount - leg.paid ? left : leg.amount - leg.paid;
      leg.paid += take;
      leg.on = at;
      left -= take;
    }
    final taken = amount - left;
    final vault = seed.vault;
    if (vault != null) _cash[vault] = (_held(vault) ?? 0) + taken;
    // The demo's own day, not the clock: outside a demo build fxNow is
    // the real time.
    if (FxCalc.sameDay(at, _today)) seed.today += taken;
    seed.updated = fxNow();
    final next = seed.next;
    seed.status = next == null
        ? 'cleared'
        : next.due.isBefore(_today)
        ? 'overdue'
        : 'ongoing';
  }

  /// Approves a pending loan; false when it is not pending any more.
  static bool approve(String id) {
    final seed = _all.firstWhere((s) => s.id == id);
    if (seed.status != 'pending') return false;
    seed.status = 'approved';
    seed.updated = fxNow();
    return true;
  }

  /// Terminates a loan; false when it has been ended already.
  static bool terminate(String id) {
    final seed = _all.firstWhere((s) => s.id == id);
    if (FxPay.ended.contains(seed.status)) return false;
    seed.status = 'terminated';
    seed.updated = fxNow();
    return true;
  }

  // ── writing a loan ──────────────────────────────────────────────

  /// The people the lender knows. Two of them share a name, and two
  /// have no account yet.
  static const _folk = [
    (id: 'i1', last: '顾', first: '晓东', mobile: '138 5712 6120'),
    (id: 'i2', last: '沈', first: '雨桐', mobile: '139 0574 4471'),
    (id: 'i3', last: 'Rossi', first: 'Sofia', mobile: '186 6741 2806'),
    (id: 'i4', last: '张', first: '伟', mobile: '138 1620 4471'),
    (id: 'i5', last: '李', first: '伟', mobile: '136 1620 3357'),
    (id: 'i6', last: '李', first: '伟', mobile: '158 2166 7402'),
    (id: 'i7', last: '李', first: '娜', mobile: '150 5740 6639'),
    (id: 'i8', last: '陈', first: '思雨', mobile: '133 0571 9024'),
    (id: 'i9', last: '司马', first: '思远', mobile: '177 0571 7318'),
  ];

  /// The companies, each with the person who stands for it.
  static const _firms = [
    (id: 'f1', name: '绍兴明远包装有限公司', owner: 'i1'),
    (id: 'f2', name: '宁波海通物流有限公司', owner: 'i9'),
    (id: 'f3', name: '宁波李氏贸易有限公司', owner: 'i5'),
  ];

  /// Their accounts, by number: some hold one, some several, and an
  /// account that was never named is called what its holder is.
  static const _ledger = [
    (id: '4023006120004418', name: '个人经营贷', holder: 'i1'),
    (id: '4023006120007326', name: '车辆抵押贷', holder: 'i1'),
    (id: '4023004471002093', name: '沈雨桐', holder: 'i2'),
    (id: '4023000091002254', name: '流动资金贷', holder: 'f1'),
    (id: '4023002806005541', name: 'Sofia Rossi', holder: 'i3'),
    (id: '4023008841003367', name: '消费贷', holder: 'i4'),
    (id: '4023008841009902', name: '车辆抵押贷', holder: 'i4'),
    (id: '4023003357001185', name: '李伟', holder: 'i5'),
    (id: '4023007402006630', name: '周转贷', holder: 'i6'),
    (id: '4023007318004479', name: '车辆抵押贷', holder: 'i9'),
    (id: '4023000527008813', name: '设备贷', holder: 'f2'),
    (id: '4023000388001746', name: '流动资金贷', holder: 'f3'),
  ];

  /// Loans written out whose borrower is one of the people or the
  /// companies above: the loan's own account is one more of theirs.
  static const _kin = {'l1': 'i4', 'l8': 'f2'};

  /// The records the book starts with, as a workspace keeps them.
  static Map<String, Map<String, Map<String, dynamic>>> _known() => {
    'individuals': {
      for (final p in _folk)
        p.id: {'firstname': p.first, 'lastname': p.last, 'mobile': p.mobile},
    },
    'entities': {
      for (final f in _firms) f.id: {'name': f.name, 'owner': f.owner},
    },
    'accounts': {
      for (final a in _ledger)
        a.id: {
          'name': a.name,
          a.holder.startsWith('f') ? 'entity' : 'individual': a.holder,
        },
    },
  };

  /// The accounts above as a loan is made to them.
  static List<
    ({String id, String last, String first, String firm, String account})
  >
  get _fresh => [
    for (final a in _ledger)
      (
        id: a.id,
        last: '${_records['individuals']![a.holder]?['lastname'] ?? ''}',
        first: '${_records['individuals']![a.holder]?['firstname'] ?? ''}',
        firm: '${_records['entities']![a.holder]?['name'] ?? ''}',
        account: a.name,
      ),
  ];

  /// Who stands behind a loan.
  static const _backers = [
    (id: 'p1', name: '顾建国', mobile: '138 5712 0046'),
    (id: 'p2', name: '沈秀兰', mobile: '139 0574 8821'),
    (id: 'p3', name: '张志强', mobile: '136 1620 3357'),
    (id: 'p4', name: '刘海燕', mobile: '158 2166 7402'),
    (id: 'p5', name: 'Marco Bianchi', mobile: '186 6741 0915'),
    (id: 'p6', name: '欧阳明轩', mobile: '177 0571 2268'),
    (id: 'p7', name: '周红梅', mobile: '150 5740 6639'),
  ];

  static const _posts = ['信贷主管', '信贷员', '信贷员', '风控专员', '客户经理'];

  /// Every account a loan can be made to: those new to the lender, then
  /// those of the loans written out.
  static List<
    ({String id, String last, String first, String firm, String account})
  >
  get _clients => [
    ..._added,
    ..._fresh,
    for (final s in _written())
      (
        id: 'a${s.id}',
        last: s.last,
        first: s.first,
        firm: s.firm,
        account: s.account,
      ),
  ];

  /// A number for the account of a loan written out here, which has
  /// none of its own: the same one every time, ending as the account's
  /// name does.
  static String _number(String id, String name) {
    var x = 0;
    for (final c in id.codeUnits) {
      x = (x * 131 + c) % 100000000;
    }
    final tail = RegExp(r'(\d{4})$').firstMatch(name)?.group(1) ?? '0000';
    return '4023${x.toString().padLeft(8, '0')}$tail';
  }

  /// Everyone the book knows, with their accounts: those added from
  /// the phone first, the newest leading, then the rest.
  static List<Holder> _holders() {
    Map<String, dynamic>? person(Object? id) =>
        switch (_records['individuals']![id]) {
          final p? => {...p, r'$id': id},
          null => null,
        };
    Map<String, dynamic>? firm(Object? id) =>
        switch (_records['entities']![id]) {
          final f? => {...f, r'$id': id, 'owner': person(f['owner'])},
          null => null,
        };
    final rows = <Map<String, dynamic>>[
      for (final id in [
        for (final c in _added) c.id,
        for (final a in _ledger) a.id,
      ])
        if (_records['accounts']![id] case final a?)
          {
            r'$id': id,
            'name': a['name'],
            'individual': person(a['individual']),
            'entity': firm(a['entity']),
          },
      for (final s in _written())
        {
          r'$id': 'a${s.id}',
          'name': s.account,
          if (_kin[s.id] case final String kin)
            kin.startsWith('f') ? 'entity' : 'individual': kin.startsWith('f')
                ? firm(kin)
                : person(kin)
          else if (s.firm.isNotEmpty)
            'entity': {r'$id': 'h${s.id}', 'name': s.firm}
          else
            'individual': {
              r'$id': 'h${s.id}',
              'firstname': s.first,
              'lastname': s.last,
              'mobile': s.mobile ?? '',
            },
        },
    ];
    final found = Holders.gather(
      accounts: rows,
      people: [for (final id in _records['individuals']!.keys) person(id)!],
      firms: [for (final id in _records['entities']!.keys) firm(id)!],
    );
    return [
      for (final h in found)
        h.copyWith(
          accounts: [
            for (final a in h.accounts)
              a.number.isNotEmpty
                  ? a
                  : HolderAccount(
                      id: a.id,
                      name: a.name,
                      number: _number(a.id, a.name),
                    ),
          ],
        ),
    ];
  }

  /// Who a loan can go to, narrowed by [text]: holders, each with
  /// their accounts. With nothing typed, those with an account.
  static List<Holder> holders(String text) {
    final all = _holders();
    if (text.trim().isEmpty) {
      return [
        for (final h in all)
          if (h.accounts.isNotEmpty) h,
      ].take(Holders.most).toList();
    }
    return Holders.arrange([
      for (final h in all)
        if (Holders.matches(h, text)) h,
    ], text).take(Holders.most).toList();
  }

  /// How many loans each of [accounts] has in the book.
  static Map<String, int> loanCounts(List<String> accounts) {
    final out = <String, int>{};
    for (final s in _all) {
      final id = s.accountId ?? 'a${s.id}';
      if (accounts.contains(id)) out[id] = (out[id] ?? 0) + 1;
    }
    return out;
  }

  /// Who can be chosen for a loan's [field], narrowed by [text].
  static List<LoanParty> parties(String field, String text) {
    final all = switch (field) {
      LoanKey.account => [
        for (final h in _holders())
          for (final a in h.accounts) Holders.party(h, a),
      ],
      LoanKey.guarantor => [
        for (final p in _backers)
          LoanParty(id: p.id, name: p.name, line: p.mobile),
      ],
      _ => [
        for (final (i, name) in _officers.indexed)
          LoanParty(id: name, name: name, line: _posts[i]),
      ],
    };
    String bare(String v) => v.toLowerCase().replaceAll(' ', '');
    final q = bare(text);
    return [
      for (final p in all)
        if (q.isEmpty || bare(p.name).contains(q) || bare(p.line).contains(q))
          p,
    ];
  }

  /// The demo person as a loan's officer.
  static LoanParty officer() =>
      parties(LoanKey.officer, '').firstWhere((p) => p.id == me);

  /// Adds a loan as the form wrote it, under the name [id].
  static void create(String id, LoanDraft d, {required bool submit}) {
    if (_all.any((s) => s.id == id)) return;
    final seed = _Seed(
      id: id,
      account: '',
      principal: 0,
      rate: 0,
      term: 0,
      count: 0,
      status: submit ? 'pending' : 'incomplete',
      officer: me,
    );
    seed.take(d);
    _all.add(seed);
  }

  /// The loan [id] as the form opens on it.
  static LoanOpened opened(String id) {
    final seed = _all.firstWhere((s) => s.id == id);
    final made = seed.sums;
    // What the loan came to goes with it, so that an installment set by
    // hand is known for one.
    final d = seed.draft == null
        ? seed.asDraft()
        : (seed.draft!.copy()
            ..amount = made.amount
            ..interest = made.interest
            ..installment = made.installment);
    LoanParty? find(String field, String? id) {
      for (final p in parties(field, '')) {
        if (p.id == id) return p;
      }
      return null;
    }

    final account = find(LoanKey.account, d.account);
    final loan = seed.loan;
    return LoanOpened(
      draft: LoanRules.opened(d..status = seed.status),
      parties: {
        LoanKey.account:
            account ??
            LoanParty(
              id: d.account ?? 'a$id',
              name: loan.borrower,
              line: loan.account,
              company: loan.company,
            ),
        LoanKey.guarantor: ?find(LoanKey.guarantor, d.guarantor),
        LoanKey.officer: ?find(LoanKey.officer, d.officer),
      },
    );
  }

  /// Changes a loan to what the form holds; false when it has been
  /// approved in the meantime.
  static bool update(String id, LoanDraft now, {required bool submit}) {
    final seed = _all.firstWhere((s) => s.id == id);
    if (!LoanRules.open.contains(seed.status)) return false;
    seed.take(now);
    if (submit && seed.status == 'incomplete') seed.status = 'pending';
    seed.updated = fxNow();
    return true;
  }

  /// Sends an incomplete loan for approval.
  static SaveState submit(String id) {
    final seed = _all.firstWhere((s) => s.id == id);
    if (seed.status != 'incomplete') return SaveState.moved;
    final d = seed.draft ?? seed.asDraft();
    if (LoanRules.faults(d, submit: false).isNotEmpty) return SaveState.missing;
    seed.status = 'pending';
    seed.updated = fxNow();
    return SaveState.done;
  }

  // ── adding a borrower ───────────────────────────────────────────

  /// The borrowers added from the phone, the newest first, and what
  /// was written for each record, by its id.
  static final _added =
      <({String id, String last, String first, String firm, String account})>[];
  static final _records = _known();
  static final _faces = <String, String>{};
  static final _mobiles = <String, String>{};

  static const _at = '2026-11-02T09:00:00.000+00:00';

  static Map<String, dynamic> _col(
    String key,
    String type, {
    bool required = false,
    bool array = false,
    Object? fallback,
    Map<String, dynamic> more = const {},
  }) => {
    'key': key,
    'type': type,
    'array': array,
    'required': required,
    'status': 'available',
    'default': ?fallback,
    r'$createdAt': _at,
    r'$updatedAt': _at,
    ...more,
  };

  static DBTable _table(
    String id,
    List<Map<String, dynamic>> columns,
    List<Map<String, dynamic>> custom,
  ) => DBTable.fromJson(
    {
      r'$id': id,
      'name': id,
      'enabled': true,
      'rowSecurity': false,
      'databaseId': 'demo',
      r'$createdAt': _at,
      r'$updatedAt': _at,
      'columns': columns,
      'indexes': const <Map<String, dynamic>>[],
    },
    customization: {
      'table': id,
      'displayNames': const <String>[],
      'separator': ' ',
      'columns': [for (final c in custom) jsonEncode(c)],
    },
  );

  static const _enum = {'format': 'enum'};

  /// What adding a borrower asks for in the demo's workspace. The
  /// workspace's own words (a column's label, its choices) follow the
  /// app's language, as a workspace set up in Chinese would have them.
  static BorrowerSpec borrowerSpec() {
    final zh = Core.instance.locale.languageCode == 'zh';
    List<Map<String, String>> options(List<(String, String, String)> all) => [
      for (final (value, en, cn) in all)
        {'element': value, 'label': zh ? cn : en},
    ];
    final individuals = _table(
      'individuals',
      [
        _col('firstname', 'string'),
        _col('lastname', 'string'),
        _col('mobile', 'string'),
        _col(
          'gender',
          'string',
          more: {
            ..._enum,
            'elements': ['female', 'male'],
          },
        ),
        _col('dob', 'datetime'),
        _col(
          'idType',
          'string',
          more: {
            ..._enum,
            'elements': ['nationalId', 'passport', 'drivingLicence'],
          },
        ),
        _col('nin', 'string'),
        _col('email', 'string', more: {'format': 'email'}),
        _col('address', 'string'),
        _col('country', 'string'),
        _col('avatar', 'string'),
        _col('idImages', 'string', array: true),
        _col('signature', 'string'),
        _col('verified', 'boolean'),
      ],
      [
        {'key': 'mobile', 'isPhone': true},
        {
          'key': 'gender',
          'options': options([
            ('female', 'Female', '女'),
            ('male', 'Male', '男'),
          ]),
        },
        {'key': 'dob', 'mode': 'date'},
        {
          'key': 'idType',
          'options': options([
            ('nationalId', 'National ID', '居民身份证'),
            ('passport', 'Passport', '护照'),
            ('drivingLicence', 'Driving licence', '驾驶证'),
          ]),
        },
        {'key': 'country', 'isCountry': true},
        {'key': 'avatar', 'isFile': true},
        {'key': 'idImages', 'isFile': true},
        {'key': 'signature', 'isFile': true},
      ],
    );
    final entities = _table(
      'entities',
      [
        _col('name', 'string', required: true),
        _col('regNumber', 'string'),
        _col('mobile', 'string'),
        _col('email', 'string', more: {'format': 'email'}),
        _col('address', 'string'),
        _col(
          'owner',
          'relationship',
          more: {
            'relatedTable': 'individuals',
            'relationType': 'manyToOne',
            'side': 'parent',
          },
        ),
      ],
      [
        {'key': 'regNumber', 'label': zh ? '统一社会信用代码' : 'Registration number'},
        {'key': 'mobile', 'label': zh ? '联系电话' : 'Phone', 'isPhone': true},
        {'key': 'email', 'label': zh ? '邮箱' : 'Email'},
        {'key': 'address', 'label': zh ? '注册地址' : 'Registered address'},
      ],
    );
    final accounts = _table(
      'accounts',
      [
        _col('name', 'string'),
        _col(
          'type',
          'string',
          required: true,
          more: {
            ..._enum,
            'elements': ['individual', 'entity'],
          },
        ),
        _col(
          'status',
          'string',
          fallback: 'active',
          more: {
            ..._enum,
            'elements': ['active', 'closed'],
          },
        ),
        _col(
          'currency',
          'string',
          fallback: 'CNY',
          more: {
            ..._enum,
            'elements': ['CNY', 'USD'],
          },
        ),
        _col('balance', 'integer'),
        _col('comments', 'string'),
        _col(
          'individual',
          'relationship',
          more: {
            'relatedTable': 'individuals',
            'relationType': 'manyToOne',
            'side': 'parent',
          },
        ),
        _col(
          'entity',
          'relationship',
          more: {
            'relatedTable': 'entities',
            'relationType': 'manyToOne',
            'side': 'parent',
          },
        ),
      ],
      [
        {'key': 'currency', 'label': zh ? '币种' : 'Currency'},
      ],
    );
    Map<String, String> same(DBTable t) => {
      for (final c in t.columns) c.key: c.key,
    };
    // The plain role looks and takes payments; it adds nobody.
    return BorrowerSpec.build(
      BorrowerBook(
        individuals: individuals,
        entities: entities,
        accounts: accounts,
        bound: {
          'individuals': same(individuals),
          'entities': same(entities),
          'accounts': same(accounts),
        },
        adds: DemoHr.limited
            ? const {}
            : const {'individuals', 'entities', 'accounts'},
        prefix: '402',
      ),
    );
  }

  /// A picture to stand in for the one a camera would take: the demo
  /// has no camera to ask.
  static Future<Uint8List> portrait() async {
    const side = 320.0;
    final recorder = ui.PictureRecorder();
    final canvas = ui.Canvas(recorder);
    const frame = ui.Rect.fromLTWH(0, 0, side, side);
    canvas.drawRect(
      frame,
      ui.Paint()
        ..shader = ui.Gradient.linear(frame.topLeft, frame.bottomRight, const [
          ui.Color(0xFFCBD5F5),
          ui.Color(0xFF8E9BD8),
        ]),
    );
    final figure = ui.Paint()..color = const ui.Color(0xFF3B4A8C);
    canvas.drawOval(
      ui.Rect.fromCenter(
        center: const ui.Offset(side / 2, side * 1.02),
        width: side * .82,
        height: side * .72,
      ),
      figure,
    );
    canvas.drawCircle(const ui.Offset(side / 2, side * .4), side * .19, figure);
    final image = await recorder.endRecording().toImage(320, 320);
    final data = await image.toByteData(format: ui.ImageByteFormat.png);
    return data!.buffer.asUint8List();
  }

  /// Stands in for the server when a borrower is added.
  static const BorrowerWire wire = _DemoWire();

  static void _keep(DBTable table, String id, Map<String, dynamic> data) {
    final rows = _records[table.$id]!;
    if (rows.containsKey(id)) return;
    rows[id] = data;
    if (table.$id != 'accounts') return;
    final person = _records['individuals']![data['individual']];
    final firm = _records['entities']![data['entity']];
    _added.insert(0, (
      id: id,
      last: '${person?['lastname'] ?? ''}',
      first: '${person?['firstname'] ?? ''}',
      firm: '${firm?['name'] ?? ''}',
      account: '${data['name'] ?? ''}',
    ));
    if (person?['avatar'] case final String face) _faces[id] = face;
    if (person?['mobile'] case final String mobile) _mobiles[id] = mobile;
  }

  /// The people a company's person can be chosen from: those added
  /// from the phone, then those who stand behind loans.
  static List<LoanParty> people(String text) {
    String bare(String v) => v.toLowerCase().replaceAll(' ', '');
    final q = bare(text);
    final all = [
      for (final e in _records['individuals']!.entries.toList().reversed)
        LoanParty(
          id: e.key,
          name: FxCalc.borrower(
            first: '${e.value['firstname'] ?? ''}',
            last: '${e.value['lastname'] ?? ''}',
          ),
          line: '${e.value['mobile'] ?? ''}',
          face: e.value['avatar'] is String
              ? e.value['avatar'] as String
              : null,
        ),
      for (final p in _backers)
        LoanParty(id: p.id, name: p.name, line: p.mobile),
    ];
    return [
      for (final p in all)
        if (q.isEmpty || bare(p.name).contains(q) || bare(p.line).contains(q))
          p,
    ];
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
    flow: _in.containsKey(id)
        ? [
            for (var m = 0; m < 12; m++)
              FlowMonth(
                DateTime(2026, m + 1),
                _in[id]![m] * 100,
                _out[id]![m] * 100,
              ),
          ]
        // The spare cash keeps no months, as for a role that may not
        // see them: its page ends with what it holds.
        : id == 'v5'
        ? null
        : _months(_more.indexWhere((v) => v.id == id)),
  );

  // How a year's repayments and lending rise and fall, month by month,
  // against a vault's usual month.
  static const _tide = [82, 95, 74, 108, 97, 116, 102, 88, 121, 105, 93, 112];
  static const _lumps = [130, 50, 90, 30, 160, 70, 110, 40, 80, 140, 60, 35];

  /// A year for one of the vaults added to try the cards, sized to what
  /// it holds and has lent, each beginning at its own point in the tide.
  static List<FlowMonth> _months(int at) {
    final v = _more[at];
    final sum = (v.balance ?? 0) + (v.outstanding ?? 0);
    // The emptied vault was busy in spring and wound down by autumn.
    final spent = sum == 0;
    final usual = spent ? 3600000 : sum ~/ 24;
    // Whole hundreds of yuan, as such sums tend to be.
    int part(int share) => usual * share ~/ 100 ~/ 10000 * 10000;
    return [
      for (var m = 0; m < 12; m++)
        FlowMonth(
          DateTime(2026, m + 1),
          spent && m > 5 ? 0 : part(_tide[(m + at * 5) % 12]),
          spent && m > 7 ? 0 : part(_lumps[(m + at * 7) % 12]),
        ),
    ];
  }
}

/// The demo's book as the server a borrower is saved to.
class _DemoWire extends BorrowerWire {
  const _DemoWire();

  @override
  Future<void> create(
    DBTable table,
    String id,
    Map<String, dynamic> data,
  ) async {
    await Future<void>.delayed(const Duration(milliseconds: 500));
    if (DemoHr.limited) throw AppwriteException('Not allowed', 401);
    DemoFinaxt._keep(table, id, data);
  }

  @override
  Future<bool?> there(DBTable table, String id) async =>
      DemoFinaxt._records[table.$id]!.containsKey(id);

  @override
  Future<String> accountNumber(DBTable accounts, String? prefix) =>
      FinaxtAccountNumberGenerator(
        institutionPrefix: prefix ?? '402',
      ).generateUnique(
        exists: (candidate) async =>
            DemoFinaxt._records['accounts']!.containsKey(candidate),
      );
}

/// One installment as the demo keeps it: what it comes to, and what
/// has been paid towards it.
class _Leg {
  _Leg(this.index, this.due, this.amount);

  final int index;
  final DateTime due;
  final int amount;
  int paid = 0;
  DateTime? on;

  bool get done => paid >= amount;
}

/// One loan as the demo writes it down; the sums and the schedule are
/// worked out from it the way the app works them out. Its state and its
/// installments change as the demo pays on it or approves it.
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
    this.vault,
    DateTime? issued,
    int paidCount = 0,
    int partial = 0,
    DateTime? partialOn,
    int? processing,
    this.processingPaid = false,
    this.insurancePaid = false,
    DateTime? updated,
  }) : principal = principal * 100,
       processingFee = processing == null ? principal : processing * 100,
       insuranceFee = principal ~/ 2,
       updated = updated ?? partialOn ?? issued {
    if (issued == null) return;
    lay(issued);
    for (final leg in legs) {
      if (leg.index <= paidCount) {
        leg.paid = leg.amount;
        leg.on = leg.due.subtract(Duration(days: leg.index.isEven ? 1 : 0));
      } else if (leg.index == paidCount + 1 && partial > 0) {
        leg.paid = partial;
        leg.on = partialOn;
      }
    }
    if (partialOn != null && FxCalc.sameDay(partialOn, DemoFinaxt._today)) {
      today = partial;
    }
  }

  /// Pays the loan out on [day] and writes its schedule from there.
  void lay(DateTime day) {
    issued = day;
    processingPaid = true;
    insurancePaid = true;
    legs.clear();
    for (var k = 1; k <= count; k++) {
      // The last one takes up what rounding left over, so the
      // installments come to exactly what is owed.
      legs.add(
        _Leg(
          k,
          _dueOf(k),
          k < count
              ? sums.installment
              : sums.amount - sums.installment * (count - 1),
        ),
      );
    }
  }

  final String id;
  String first, last, firm, account;

  /// The vault the loan is paid out from; null until one is chosen.
  String? vault;
  String officer;
  String unit, measure;
  String? mobile;
  String status;

  /// Minor units.
  int principal;

  /// The two fees, a hundredth and a two-hundredth of the principal
  /// unless written otherwise; nothing once waived.
  int processingFee, insuranceFee;
  double rate;
  int term, count;
  bool compounded;

  /// The loan as the phone's form wrote it, for one made or changed
  /// there: it knows what was left empty, and an installment set by
  /// hand.
  LoanDraft? draft;

  /// Who the loan is to and who stands behind it, where the form chose
  /// them.
  String? accountId, guarantor;

  /// Takes on what the form holds.
  void take(LoanDraft d) {
    draft = d.copy()
      ..amount = null
      ..interest = null
      ..installment = null;
    for (final c in DemoFinaxt._clients) {
      if (c.id != d.account) continue;
      first = c.first;
      last = c.last;
      firm = c.firm;
      account = c.account;
    }
    accountId = d.account ?? accountId;
    guarantor = d.guarantor;
    officer = d.officer ?? officer;
    principal = d.principal ?? 0;
    rate = d.rate ?? 0;
    term = d.term ?? 0;
    unit = d.unit ?? 'month';
    count = d.installments ?? 0;
    measure = d.measure ?? 'month';
    compounded = d.compounded;
    processingFee = d.processingFee ?? 0;
    insuranceFee = d.insurance ?? 0;
    updated = fxNow();
  }

  /// The loan as the form would hold it, for one written out here.
  LoanDraft asDraft() => LoanDraft(
    account: accountId ?? 'a$id',
    // The loans written out all have someone behind them.
    guarantor: guarantor ?? 'p${id.codeUnits.last % 7 + 1}',
    officer: officer,
    principal: principal,
    rate: rate,
    term: term,
    unit: unit,
    installments: count,
    measure: measure,
    compounded: compounded,
    processingFee: processingFee,
    insurance: insuranceFee,
    status: status,
    due: count,
    amount: sums.amount,
    interest: sums.interest,
    installment: sums.installment,
  );
  DateTime? issued;
  bool processingPaid, insurancePaid;
  DateTime? updated;

  /// Empty until the loan has been paid out.
  final legs = <_Leg>[];

  /// Paid in on this loan today, in minor units.
  int today = 0;

  /// What the loan comes to: as the form left it where it wrote the
  /// loan, else by the formula.
  ({int amount, int interest, int installment}) get sums =>
      _written ??
      LoanCalc.calculate(
        principal: principal,
        rateDecimal: rate,
        repaymentTerm: term,
        unit: LoanPeriod.byName(unit),
        compounded: compounded,
        installments: count,
      );

  LoanSums? get _written => switch (draft) {
    final d? => LoanRules.sums(d.copy()..status = null),
    null => null,
  };

  DateTime _dueOf(int k) {
    final from = issued!;
    return switch (measure) {
      'week' => from.add(Duration(days: 7 * k)),
      'quarter' => DateTime(from.year, from.month + 3 * k, from.day),
      'year' => DateTime(from.year + k, from.month, from.day),
      _ => DateTime(from.year, from.month + k, from.day),
    };
  }

  /// The first installment with something left to pay.
  _Leg? get next {
    for (final leg in legs) {
      if (!leg.done) return leg;
    }
    return null;
  }

  List<Installment> get schedule => [
    for (final leg in legs)
      Installment(
        id: '$id-${leg.index}',
        index: leg.index,
        due: leg.due,
        balance: leg.amount - leg.paid,
        amountPaid: leg.paid,
        paid: leg.done,
        partial: !leg.done && leg.paid > 0,
        overdue: !leg.done && leg.due.isBefore(DemoFinaxt._today),
        datePaid: leg.on,
        open: !leg.done,
      ),
  ];

  Loan get loan => Loan(
    id: id,
    borrower: FxCalc.borrower(
      first: first,
      last: last,
      entity: firm,
      account: account,
    ),
    status: status,
    account: account,
    accountId: accountId ?? 'a$id',
    company: firm.isNotEmpty,
    face: DemoFinaxt._faces[accountId],
    mobile: mobile ?? DemoFinaxt._mobiles[accountId],
    // What the form left empty is empty here too.
    principal: draft == null ? principal : draft!.principal,
    rate: draft == null ? rate : draft!.rate,
    term: draft == null ? term : draft!.term,
    unit: unit,
    installments: draft == null ? count : draft!.installments,
    measure: measure,
    compounded: compounded,
    installment: draft == null ? sums.installment : _written?.installment,
    interest: draft == null ? sums.interest : _written?.interest,
    amount: draft == null ? sums.amount : _written?.amount,
    paid: legs.fold<int>(0, (n, leg) => n + leg.paid),
    processingFee: draft == null ? processingFee : draft!.processingFee,
    processingPaid: issued != null || processingPaid,
    insurance: draft == null ? insuranceFee : draft!.insurance,
    insurancePaid: issued != null || insurancePaid,
    officer: officer,
    officerId: officer,
    vault: vault == null ? '' : DemoFinaxt._name(vault!),
    vaultId: vault,
    issued: issued,
    due: next?.due,
    updated: updated,
    nextId: next == null ? null : '$id-${next!.index}',
  );
}
