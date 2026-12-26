// Made-up tables, records and files for the demo build. Changes made in
// the demo stay in memory, so the screens behave as they would for real.
// A few records of each table are written out; the orders, customers
// and products are then filled up by rule, so the lists run to pages.
import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:appwrite/appwrite.dart' show AppwriteException;
import 'package:appwrite/models.dart' as aw;
import 'package:elvendb/base/cells.dart';
import 'package:elvendb/base/files_repo.dart';
import 'package:elvendb/base/filter_rules.dart';
import 'package:elvendb/base/paged_rows.dart';
import 'package:elvendb/base/search_plan.dart';
import 'package:elvendb/dev/demo_lists.dart';
import 'package:elvendb/models/db.dart';
import 'package:elvendb/models/storage.dart';
import 'package:elvendb/ui/paged.dart';

class DemoBase {
  DemoBase._();

  static const _at = '2026-11-02T09:00:00.000+00:00';

  static Map<String, dynamic> _col(
    String key,
    String type, {
    bool required = false,
    bool array = false,
    Map<String, dynamic> more = const {},
  }) => {
    'key': key,
    'type': type,
    'array': array,
    'required': required,
    'status': 'available',
    r'$createdAt': _at,
    r'$updatedAt': _at,
    ...more,
  };

  static Map<String, dynamic> _table(
    String id,
    String name,
    List<Map<String, dynamic>> columns, {
    List<String> fulltext = const [],
  }) => {
    r'$id': id,
    'name': name,
    'enabled': true,
    'rowSecurity': false,
    'databaseId': 'demo',
    r'$createdAt': _at,
    r'$updatedAt': _at,
    'columns': columns,
    'indexes': [
      if (fulltext.isNotEmpty)
        {
          r'$id': '${id}_search',
          'key': 'search',
          'type': 'fulltext',
          'status': 'available',
          'columns': fulltext,
          r'$createdAt': _at,
          r'$updatedAt': _at,
        },
    ],
  };

  static Map<String, dynamic> _custom(
    String table,
    List<String> names,
    List<Map<String, dynamic>> columns,
  ) => {
    'table': table,
    'displayNames': names,
    'separator': ' ',
    'columns': [for (final c in columns) jsonEncode(c)],
  };

  static const _rmb = {
    'isCurrency': true,
    'currencyCode': 'CNY',
    'currencySymbol': '¥',
    'minorUnitsPerMajor': 100,
  };

  /// The workspace's tables, read by the same parser as the real thing.
  static ClientDB schema() => ClientDB.fromJson({
    'total': 4,
    'tables': [
      _table(
        'customers',
        'Customers',
        [
          _col('name', 'string', required: true),
          _col('contact', 'string'),
          _col('phone', 'string'),
          _col('email', 'string', more: {'format': 'email'}),
          _col('city', 'string'),
          _col('address', 'string'),
          _col(
            'tier',
            'string',
            more: {
              'format': 'enum',
              'elements': ['key', 'regular', 'new'],
            },
          ),
          _col('creditLimit', 'integer'),
          _col('since', 'datetime'),
          _col('active', 'boolean'),
          _col('notes', 'text'),
        ],
        fulltext: ['name', 'contact'],
      ),
      _table(
        'orders',
        'Orders',
        [
          _col('number', 'string', required: true),
          _col(
            'customer',
            'relationship',
            more: {
              'relatedTable': 'customers',
              'relationType': 'manyToOne',
              'side': 'parent',
            },
          ),
          _col('amount', 'integer', required: true),
          _col(
            'status',
            'string',
            more: {
              'format': 'enum',
              'elements': ['draft', 'confirmed', 'shipped', 'paid'],
            },
          ),
          _col('due', 'datetime'),
          _col('paid', 'boolean'),
          _col('contract', 'string', array: true),
          _col('remarks', 'text'),
        ],
        fulltext: ['number'],
      ),
      _table(
        'products',
        'Products',
        [
          _col('name', 'string', required: true),
          _col('sku', 'string'),
          _col('price', 'integer'),
          _col('stock', 'integer'),
          _col('category', 'string'),
          _col('discontinued', 'boolean'),
        ],
        fulltext: ['name'],
      ),
      _table('suppliers', 'Suppliers', [
        _col('name', 'string', required: true),
        _col('city', 'string'),
        _col('leadDays', 'integer'),
        _col('rating', 'double'),
      ]),
    ],
    'customizations': [
      _custom(
        'customers',
        ['name'],
        [
          {'key': 'name', 'label': 'Company'},
          {'key': 'contact', 'label': 'Contact'},
          {'key': 'phone', 'label': 'Phone'},
          {'key': 'email', 'label': 'Email'},
          {'key': 'city', 'label': 'City'},
          {
            'key': 'tier',
            'label': 'Tier',
            'options': [
              {'element': 'key', 'label': 'Key account'},
              {'element': 'regular', 'label': 'Regular'},
              {'element': 'new', 'label': 'New'},
            ],
          },
          {'key': 'creditLimit', 'label': 'Credit limit', ..._rmb},
          {'key': 'since', 'label': 'Customer since', 'mode': 'date'},
          {'key': 'active', 'label': 'Active'},
          {'key': 'notes', 'label': 'Notes'},
        ],
      ),
      _custom(
        'orders',
        ['number'],
        [
          {'key': 'number', 'label': 'Order no.'},
          {'key': 'customer', 'label': 'Customer'},
          {'key': 'amount', 'label': 'Amount', ..._rmb},
          {'key': 'status', 'label': 'Status'},
          {'key': 'due', 'label': 'Due', 'mode': 'date'},
          {'key': 'paid', 'label': 'Paid'},
          {
            'key': 'contract',
            'label': 'Contract',
            'isFile': true,
            'bucket': 'f-contracts',
          },
          {'key': 'remarks', 'label': 'Remarks'},
        ],
      ),
      _custom(
        'products',
        ['name'],
        [
          {'key': 'name', 'label': 'Product'},
          {'key': 'sku', 'label': 'SKU'},
          {'key': 'price', 'label': 'Price', ..._rmb},
          {'key': 'stock', 'label': 'In stock'},
          {'key': 'category', 'label': 'Category'},
          {'key': 'discontinued', 'label': 'Discontinued'},
        ],
      ),
      _custom(
        'suppliers',
        ['name'],
        [
          {'key': 'name', 'label': 'Supplier'},
          {'key': 'city', 'label': 'City'},
          {'key': 'leadDays', 'label': 'Lead time (days)'},
          {'key': 'rating', 'label': 'Rating'},
        ],
      ),
    ],
  });

  static String _day(int y, int m, int d) =>
      '${DateTime.utc(y, m, d).toIso8601String().substring(0, 23)}+00:00';

  static Map<String, dynamic> _row(String id, int n, Map<String, dynamic> d) =>
      {
        r'$id': id,
        r'$createdAt': _day(2026, 12, 23 - n),
        r'$updatedAt': _day(2026, 12, 23 - (n ~/ 2)),
        ...d,
      };

  /// How many orders, customers and products the demo holds.
  static const orderCount = 640;
  static const customerCount = 40;

  static final Map<String, List<Map<String, dynamic>>> _data = _filled();

  /// A small generator of its own, so the records are the same on
  /// every run.
  static int Function(int) _dice(int seed) {
    var x = seed;
    return (of) {
      x = (x * 1103515245 + 12345) & 0x7fffffff;
      return (x >> 8) % of;
    };
  }

  static Map<String, List<Map<String, dynamic>>> _filled() {
    final data = _written();
    final pick = _dice(8841);
    T any<T>(List<T> of) => of[pick(of.length)];

    const cities = [
      ('Shanghai', '上海', '21'),
      ('Suzhou', '苏州', '512'),
      ('Hangzhou', '杭州', '571'),
      ('Ningbo', '宁波', '574'),
      ('Nanjing', '南京', '25'),
      ('Wuxi', '无锡', '510'),
    ];
    const houses = ['恒通', '锦程', '瑞丰', '华盛', '天成', '鑫源', '宏达', '永利', '博远'];
    const trades = ['电器', '照明', '机电', '建材', '贸易', '科技', '工程', '物流'];
    const family = '王李张刘陈杨黄赵吴周徐孙马朱胡郭何高林罗郑梁谢宋唐许';
    const given = [
      '伟',
      '芳',
      '敏',
      '静',
      '强',
      '磊',
      '洋',
      '杰',
      '涛',
      '明',
      '晓东',
      '建华',
    ];
    const foreign = [
      ('Northgate Electrical Ltd', 'Emma Clarke'),
      ('Baltic Lighting OÜ', 'Marek Tamm'),
      ('Sakura Denki K.K.', 'Yuki Sato'),
      ('Rhein Elektro GmbH', 'Jonas Weber'),
    ];
    final customers = data['customers']!;
    for (var i = customers.length; i < customerCount; i++) {
      final abroad = i % 9 == 8;
      final (city, zh, code) = any(cities);
      final (firm, person) = foreign[(i ~/ 9) % foreign.length];
      customers.add(
        _row('c${i + 1}', 14 + i * 9, {
          'name': abroad ? firm : '$zh${any(houses)}${any(trades)}有限公司',
          'contact': abroad
              ? person
              : '${family[pick(family.length)]}${any(given)}',
          'phone':
              '+86 $code 5555 ${(100 + pick(900)).toString().padLeft(4, '0')}',
          'city': city,
          'tier': any(const ['key', 'regular', 'regular', 'new']),
          'creditLimit': (2 + pick(40)) * 2500000,
          'since': _day(2019 + pick(7), 1 + pick(12), 1 + pick(27)),
          'active': pick(8) != 0,
        }),
      );
    }

    final orders = data['orders']!;
    // The written orders are the newest; these run back from the one
    // before them, three or so a day.
    for (var i = 0; orders.length < orderCount; i++) {
      final age = 12 + i ~/ 3;
      final status = age > 45
          ? 'paid'
          : any(const ['draft', 'confirmed', 'confirmed', 'shipped', 'paid']);
      orders.add(
        _row('o${i + 6}', age, {
          'number': 'SO-2026-${(1149 - i).toString().padLeft(4, '0')}',
          'customer': 'c${1 + pick(customerCount)}',
          'amount': (4 + pick(400)) * 85000 + pick(4) * 2550,
          'status': status,
          'due': _day(2026, 12, 23 - age + 30),
          'paid': status == 'paid',
        }),
      );
    }

    const lines = [
      (
        'LED panel',
        'LP',
        'Lighting',
        ['300×300', '300×600', '600×600', '600×1200'],
        9800,
      ),
      ('LED tube T8', 'LT', 'Lighting', ['0.6m', '0.9m', '1.2m', '1.5m'], 1650),
      (
        'LED downlight',
        'DL',
        'Lighting',
        ['3 inch', '4 inch', '6 inch', '8 inch'],
        2400,
      ),
      ('LED 防爆灯', 'EX', 'Lighting', ['50W', '100W', '150W', '200W'], 38500),
      ('应急照明灯', 'EM', 'Lighting', ['单头', '双头', '吸顶式', '嵌入式'], 8600),
      ('工业吊扇', 'IF', 'Ventilation', ['1.2m', '1.6m', '1.8m', '2.0m'], 39800),
      ('排气扇', 'EF', 'Ventilation', ['200mm', '250mm', '300mm', '400mm'], 12600),
      (
        'Cable tray',
        'CT',
        'Fittings',
        ['50mm', '150mm', '200mm', '300mm'],
        5200,
      ),
      (
        'Steel conduit',
        'SC',
        'Fittings',
        ['20mm', '25mm', '32mm', '40mm'],
        1850,
      ),
      ('配电箱', 'DB', 'Switchgear', ['8 回路', '12 回路', '18 回路', '24 回路'], 26800),
      (
        'Circuit breaker',
        'CB',
        'Switchgear',
        ['16A', '32A', '63A', '100A'],
        3400,
      ),
    ];
    const tones = ['3000K', '4000K', '6500K'];
    final products = data['products']!;
    var n = products.length;
    for (final (name, code, category, sizes, price) in lines) {
      for (final (k, size) in sizes.indexed) {
        // The lamps come in warm and cool as well.
        final variants = category == 'Lighting' && code != 'EM' ? tones : [''];
        for (final tone in variants) {
          n++;
          products.add(
            _row('p$n', 10 + n * 2, {
              'name': [name, size, tone].where((x) => x.isNotEmpty).join(' '),
              'sku':
                  '$code-${size.replaceAll(RegExp(r'[^0-9A-Za-z]'), '')}'
                  '${tone.isEmpty ? '' : '-${tone.substring(0, 2)}'}',
              'price': price + k * (price ~/ 4) + pick(9) * 50,
              'stock': pick(6) == 0 ? 0 : 20 + pick(1500),
              'category': category,
              'discontinued': pick(14) == 0,
            }),
          );
        }
      }
    }
    return data;
  }

  static Map<String, List<Map<String, dynamic>>> _written() => {
    'customers': [
      _row('c1', 1, {
        'name': '上海明远电器有限公司',
        'contact': '周明',
        'phone': '+86 21 5555 0142',
        'email': 'zhou.ming@mingyuan.cn',
        'city': 'Shanghai',
        'tier': 'key',
        'creditLimit': 50000000,
        'since': _day(2021, 3, 15),
        'active': true,
        'notes': 'Pays on 30 days. Prefers delivery before 10:00.',
      }),
      _row('c2', 3, {
        'name': '苏州恒瑞贸易',
        'contact': '林芳',
        'phone': '+86 512 5555 0190',
        'email': 'lin.fang@hengrui.cn',
        'city': 'Suzhou',
        'address': '苏州市工业园区星湖街 218 号',
        'tier': 'regular',
        'creditLimit': 20000000,
        'since': _day(2023, 8, 1),
        'active': true,
      }),
      _row('c3', 6, {
        'name': 'Harbour Lighting Co.',
        'contact': 'Daniel Brooks',
        'phone': '+86 21 5555 0117',
        'email': 'daniel@harbourlighting.com',
        'city': 'Shanghai',
        'tier': 'new',
        'creditLimit': 5000000,
        'since': _day(2026, 10, 20),
        'active': true,
      }),
      _row('c4', 9, {
        'name': '杭州青禾科技',
        'contact': '吴磊',
        'phone': '+86 571 5555 0166',
        'city': 'Hangzhou',
        'tier': 'regular',
        'creditLimit': 12000000,
        'since': _day(2024, 1, 9),
        'active': false,
        'notes': 'On hold until the March invoice is settled.',
      }),
      _row('c5', 12, {
        'name': '宁波海通物流',
        'contact': '郑洁',
        'email': 'zheng.jie@haitong.cn',
        'city': 'Ningbo',
        'address': '88 Zhongshan East Rd, Yinzhou',
        'tier': 'key',
        'creditLimit': 80000000,
        'since': _day(2020, 6, 30),
        'active': true,
      }),
    ],
    'orders': [
      _row('o1', 0, {
        'number': 'SO-2026-1184',
        'customer': 'c1',
        'amount': 12860000,
        'status': 'confirmed',
        'due': _day(2027, 1, 8),
        'paid': false,
        'contract': ['file-1'],
        'remarks': 'Deliver to the Pudong warehouse, dock 3.',
      }),
      _row('o2', 2, {
        'number': 'SO-2026-1179',
        'customer': 'c5',
        'amount': 34500000,
        'status': 'shipped',
        'due': _day(2026, 12, 30),
        'paid': false,
      }),
      _row('o3', 4, {
        'number': 'SO-2026-1171',
        'customer': 'c2',
        'amount': 4280050,
        'status': 'paid',
        'due': _day(2026, 12, 12),
        'paid': true,
        'contract': ['file-2'],
      }),
      _row('o4', 7, {
        'number': 'SO-2026-1163',
        'customer': 'c3',
        'amount': 980000,
        'status': 'draft',
        'paid': false,
      }),
      _row('o5', 11, {
        'number': 'SO-2026-1150',
        'customer': 'c1',
        'amount': 21400000,
        'status': 'paid',
        'due': _day(2026, 11, 28),
        'paid': true,
      }),
    ],
    'products': [
      _row('p1', 5, {
        'name': 'LED panel 600×600',
        'sku': 'LP-6060-40W',
        'price': 18900,
        'stock': 1240,
        'category': 'Lighting',
        'discontinued': false,
      }),
      _row('p2', 8, {
        'name': '工业吊扇 1.4m',
        'sku': 'IF-140',
        'price': 46800,
        'stock': 86,
        'category': 'Ventilation',
        'discontinued': false,
      }),
      _row('p3', 10, {
        'name': 'Cable tray 100mm',
        'sku': 'CT-100-3M',
        'price': 7250,
        'stock': 0,
        'category': 'Fittings',
        'discontinued': true,
      }),
    ],
    'suppliers': [
      _row('s1', 14, {
        'name': '佛山光源照明',
        'city': 'Foshan',
        'leadDays': 12,
        'rating': 4.6,
      }),
      _row('s2', 20, {
        'name': 'Delta Fittings Ltd',
        'city': 'Shenzhen',
        'leadDays': 21,
        'rating': 3.9,
      }),
    ],
  };

  static Map<String, dynamic>? _find(String table, String id) {
    for (final r in _data[table] ?? const <Map<String, dynamic>>[]) {
      if (r[r'$id'] == id) return r;
    }
    return null;
  }

  /// A stored record as the server would send it: links opened out.
  static aw.Row _out(String table, Map<String, dynamic> stored) {
    final data = Map<String, dynamic>.from(stored);
    final t = Cells.table(table);
    for (final c in t?.columns ?? const <DBColumn>[]) {
      if (c is! ColumnRelationship) continue;
      final v = data[c.key];
      if (v is String) data[c.key] = _find(c.relatedTable, v) ?? v;
      if (v is List) {
        data[c.key] = [for (final id in v) _find(c.relatedTable, '$id') ?? id];
      }
    }
    return aw.Row.fromMap({
      r'$sequence': 0,
      r'$tableId': table,
      r'$databaseId': 'demo',
      r'$permissions': const <String>[],
      ...data,
    });
  }

  static Map<String, int> counts() => {
    for (final e in _data.entries) e.key: e.value.length,
  };

  static int _cmp(Object? x, Object? y) {
    if (x == null || y == null) return x == y ? 0 : (x == null ? 1 : -1);
    if (x is num && y is num) return x.compareTo(y);
    if (x is bool && y is bool) return (x ? 1 : 0) - (y ? 1 : 0);
    return '$x'.toLowerCase().compareTo('$y'.toLowerCase());
  }

  static List<Map<String, dynamic>> _sorted(
    Iterable<Map<String, dynamic>> rows,
    PageSort sort,
  ) => [...rows]
    ..sort((a, b) {
      final order = sort.ascending
          ? _cmp(a[sort.column], b[sort.column])
          : _cmp(b[sort.column], a[sort.column]);
      return order != 0 ? order : _cmp(a[r'$id'], b[r'$id']);
    });

  /// What [path] leads to from [row] of [table]: a column of its own,
  /// or one of a record it links to.
  static Object? _reach(String table, Map<String, dynamic> row, String path) {
    Object? value = row;
    var t = Cells.table(table);
    for (final part in path.split('.')) {
      if (value is! Map || t == null) return null;
      final c = Cells.column(t, part);
      value = value[part];
      if (c is ColumnRelationship) {
        if (value is String) value = _find(c.relatedTable, value);
        t = Cells.table(c.relatedTable);
      }
    }
    return value;
  }

  /// Whether a stored record passes [rule], the way the server would
  /// judge it: text without regard to case, a day as the whole of it,
  /// a link by the linked record's id. A record with nothing in the
  /// column passes only the rules that say what the column is not.
  static bool passes(FilterRule rule, Map<String, dynamic> row) {
    if (!rule.isComplete) return true;
    final raw = row[rule.key];
    final op = rule.op;
    if (op == FilterOp.isNull) return raw == null;
    if (op == FilterOp.isNotNull) return raw != null;
    if (raw == null) return op.negative;
    final type = rule.column.type;
    int against(Object v) {
      if (type == FilterType.date) {
        final at = Cells.moment(raw);
        final to = FilterRule.dayBound(op, v as DateTime);
        return at == null ? -1 : at.compareTo(to);
      }
      return _cmp(raw, v);
    }

    final text = '$raw'.toLowerCase();
    bool holds(Object v) => switch (op) {
      FilterOp.equal || FilterOp.notEqual => against(v) == 0,
      FilterOp.contains ||
      FilterOp.notContains => text.contains('$v'.toLowerCase()),
      FilterOp.startsWith => text.startsWith('$v'.toLowerCase()),
      FilterOp.endsWith => text.endsWith('$v'.toLowerCase()),
      FilterOp.greaterThan => against(v) > 0,
      FilterOp.greaterThanEqual => against(v) >= 0,
      FilterOp.lessThan => against(v) < 0,
      FilterOp.lessThanEqual => against(v) <= 0,
      FilterOp.isNull || FilterOp.isNotNull => false,
    };
    return op.negative ? !rule.values.any(holds) : rule.values.any(holds);
  }

  /// One page of a table as the server would give it: narrowed by
  /// [rules], in [sort] order, with its total; or what a search by
  /// [plan] finds, which is a short list unless one column of the
  /// table's own is all there is to search.
  static Future<PageOf<aw.Row>> page(
    String table,
    PageAsk ask, {
    required PageSort sort,
    required List<FilterRule> rules,
    required SearchPlan plan,
  }) async {
    await DemoLists.reach();
    final all = _data[table] ?? const <Map<String, dynamic>>[];
    Iterable<Map<String, dynamic>> hits(SearchProbe probe) {
      final q = ask.search.toLowerCase();
      return all.where(
        (r) =>
            '${_reach(table, r, probe.path) ?? ''}'.toLowerCase().contains(q),
      );
    }

    if (ask.searching && !plan.paged) {
      return PagedRows.merge<aw.Row>(
        [
          for (final probe in plan.probes)
            [for (final r in hits(probe).take(ask.size)) _out(table, r)],
        ],
        ask.size,
        id: (row) => row.$id,
      );
    }
    final on = ask.searching
        ? hits(plan.probes.single)
        : all.where((r) => rules.every((rule) => passes(rule, r)));
    final sorted = _sorted(on, sort);
    return PageOf([
      for (final r in sorted.skip(ask.offset).take(ask.size)) _out(table, r),
    ], total: sorted.length);
  }

  /// How many records of [table] hold each value of [column].
  static Map<Object, int> tally(String table, String column) {
    final out = <Object, int>{};
    for (final r in _data[table] ?? const <Map<String, dynamic>>[]) {
      if (r[column] case final Object value) {
        out[value] = (out[value] ?? 0) + 1;
      }
    }
    return out;
  }

  /// The count kept for [table], and word of it changing: a little
  /// while after the orders are opened a new order comes in, so the
  /// list's notice of new records can be seen.
  static LiveCount live(String table) => LiveCount(
    read: () async => _data[table]?.length,
    watch: () {
      Timer? soon;
      late final StreamController<int?> out;
      out = StreamController<int?>(
        onListen: () {
          if (table != 'orders') return;
          soon = Timer(const Duration(seconds: 14), () {
            _data[table]!.insert(
              0,
              _row('n${_next++}', 0, {
                'number': 'SO-2026-${1100 + _next}',
                'customer': 'c2',
                'amount': 7480000,
                'status': 'draft',
                'due': _day(2027, 1, 22),
                'paid': false,
              }),
            );
            out.add(_data[table]!.length);
          });
        },
        onCancel: () => soon?.cancel(),
      );
      return out.stream;
    },
  );

  /// The latest records of [table] to choose from when linking.
  static Future<List<aw.Row>> newest(String table) async {
    await Future<void>.delayed(const Duration(milliseconds: 250));
    final sorted = _sorted(_data[table] ?? const [], (
      column: r'$updatedAt',
      ascending: false,
    ));
    return [for (final r in sorted.take(50)) _out(table, r)];
  }

  static Future<List<aw.Row>> search(String table, String q) async {
    final needle = q.toLowerCase();
    await Future<void>.delayed(const Duration(milliseconds: 200));
    return [
      for (final r
          in (_data[table] ?? const <Map<String, dynamic>>[])
              .where(
                (r) => r.values.any(
                  (v) => v is String && v.toLowerCase().contains(needle),
                ),
              )
              .take(25))
        _out(table, r),
    ];
  }

  static Future<aw.Row> row(String table, String id) async {
    final stored = _find(table, id);
    if (stored == null) throw AppwriteException('Not found', 404);
    return _out(table, stored);
  }

  static var _next = 100;

  static Future<aw.Row> create(String table, Map<String, dynamic> data) async {
    final stored = _row('n${_next++}', 0, data);
    (_data[table] ??= []).insert(0, stored);
    return _out(table, stored);
  }

  static Future<aw.Row> update(
    String table,
    String id,
    Map<String, dynamic> changed,
  ) async {
    final stored = _find(table, id)!..addAll(changed);
    return _out(table, stored);
  }

  static Future<void> delete(String table, String id) async =>
      _data[table]?.removeWhere((r) => r[r'$id'] == id);

  // Files.

  static DateTime _on(int d, [int h = 9]) => DateTime(2026, 12, d, h, 12);

  static final List<Bucket> _folders = [
    Bucket(
      $id: 'f-contracts',
      name: 'Contracts',
      size: 6815744,
      $createdAt: _on(1),
      $updatedAt: _on(20),
    ),
    Bucket(
      $id: 'f-invoices',
      name: '发票',
      size: 2306867,
      $createdAt: _on(2),
      $updatedAt: _on(22),
    ),
    Bucket(
      $id: 'f-photos',
      name: 'Site photos',
      size: 18874368,
      $createdAt: _on(3),
      $updatedAt: _on(23),
    ),
    Bucket(
      $id: 'f-2026',
      name: '2026',
      parent: 'f-contracts',
      size: 4194304,
      $createdAt: _on(4),
      $updatedAt: _on(20),
    ),
  ];

  static ElvenFile _file(
    String id,
    String name,
    String mime,
    int size,
    String? parent,
    int day,
  ) => ElvenFile(
    $id: id,
    fuid: id,
    name: name,
    ext: name.split('.').last,
    mime: mime,
    size: size,
    parent: parent,
    createdBy: 'demo',
    $createdAt: _on(day),
    $updatedAt: _on(day),
  );

  static final List<ElvenFile> _files = [
    _file(
      'file-1',
      'SO-2026-1184 明远电器合同.pdf',
      'application/pdf',
      1843200,
      'f-2026',
      22,
    ),
    _file(
      'file-2',
      'SO-2026-1171 contract.pdf',
      'application/pdf',
      1258291,
      'f-2026',
      12,
    ),
    _file(
      'file-3',
      'Framework agreement.docx',
      'application/vnd.openxmlformats-officedocument.wordprocessingml.document',
      412876,
      'f-contracts',
      8,
    ),
    _file(
      'file-4',
      '12月发票汇总.xlsx',
      'application/vnd.ms-excel',
      96512,
      'f-invoices',
      21,
    ),
    _file(
      'file-5',
      'INV-20261215.pdf',
      'application/pdf',
      311296,
      'f-invoices',
      15,
    ),
    _file(
      'file-6',
      'Dock 3 loading.jpg',
      'image/jpeg',
      3145728,
      'f-photos',
      23,
    ),
    _file(
      'file-7',
      'Warehouse racking.jpg',
      'image/jpeg',
      2726297,
      'f-photos',
      19,
    ),
    _file('file-8', 'Walkthrough.mp4', 'video/mp4', 12582912, 'f-photos', 18),
    _file(
      'file-9',
      'Price list 2027.xlsx',
      'application/vnd.ms-excel',
      148480,
      null,
      20,
    ),
    _file('file-10', 'Delivery notes.txt', 'text/plain', 1840, null, 17),
    _file(
      'file-11',
      '张伟 loan contract.pdf',
      'application/pdf',
      1258291,
      'f-contracts',
      12,
    ),
  ];

  static Future<Listing> list(String? folder) async {
    await Future<void>.delayed(const Duration(milliseconds: 220));
    return Listing(
      folders: [
        for (final f in _folders)
          if (f.parent == folder) f,
      ],
      files: [
        for (final f in _files)
          if (f.parent == folder) f,
      ],
    );
  }

  static Future<List<ElvenFile>> recent(int count) async {
    final all = [..._files]
      ..sort((a, b) => b.$createdAt.compareTo(a.$createdAt));
    return all.take(count).toList();
  }

  /// The files whose name holds [text], the newest first.
  static Future<List<ElvenFile>> findFiles(String text, int limit) async {
    await Future<void>.delayed(const Duration(milliseconds: 240));
    final q = text.toLowerCase();
    final found = [
      for (final f in _files)
        if (f.name.toLowerCase().contains(q)) f,
    ]..sort((a, b) => b.$createdAt.compareTo(a.$createdAt));
    return found.take(limit).toList();
  }

  static Future<ElvenFile?> file(String id) async {
    for (final f in _files) {
      if (f.$id == id) return f;
    }
    return null;
  }

  static Future<ElvenFile> upload(String name, String? folder, int size) async {
    await Future<void>.delayed(const Duration(milliseconds: 700));
    final f = _file(
      'file-${_next++}',
      name,
      name.toLowerCase().endsWith('.jpg')
          ? 'image/jpeg'
          : 'application/octet-stream',
      size == 0 ? 248000 : size,
      folder,
      23,
    );
    _files.insert(0, f);
    return f;
  }

  static Future<void> deleteFile(String id) async =>
      _files.removeWhere((f) => f.$id == id);

  static Uint8List bytes(ElvenFile file) => Uint8List.fromList(
    utf8.encode(
      'Dock 3, Pudong warehouse\n\n'
      '08:40  Truck 沪A·7F218 arrived\n'
      '09:15  42 cartons LED panel 600×600 unloaded\n'
      '09:50  Signed by 周明\n',
    ),
  );
}
