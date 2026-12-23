// Made-up tables, records and files for the demo build. Changes made in
// the demo stay in memory, so the screens behave as they would for real.
import 'dart:convert';
import 'dart:typed_data';

import 'package:appwrite/appwrite.dart' show AppwriteException;
import 'package:appwrite/models.dart' as aw;
import 'package:elvendb/base/cells.dart';
import 'package:elvendb/base/files_repo.dart';
import 'package:elvendb/models/db.dart';
import 'package:elvendb/models/storage.dart';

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
      _table('products', 'Products', [
        _col('name', 'string', required: true),
        _col('sku', 'string'),
        _col('price', 'integer'),
        _col('stock', 'integer'),
        _col('category', 'string'),
        _col('discontinued', 'boolean'),
      ]),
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

  static final Map<String, List<Map<String, dynamic>>> _data = {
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

  static Future<List<aw.Row>> rows(
    String table, {
    int offset = 0,
    String orderBy = r'$createdAt',
    bool ascending = false,
  }) async {
    final all = [...?_data[table]];
    int cmp(Map<String, dynamic> a, Map<String, dynamic> b) {
      final x = a[orderBy], y = b[orderBy];
      if (x == null || y == null) return x == y ? 0 : (x == null ? 1 : -1);
      if (x is num && y is num) return x.compareTo(y);
      if (x is bool && y is bool) return (x ? 1 : 0) - (y ? 1 : 0);
      return '$x'.toLowerCase().compareTo('$y'.toLowerCase());
    }

    all.sort((a, b) => ascending ? cmp(a, b) : cmp(b, a));
    await Future<void>.delayed(const Duration(milliseconds: 250));
    return [for (final r in all.skip(offset).take(30)) _out(table, r)];
  }

  static Future<List<aw.Row>> search(String table, String q) async {
    final needle = q.toLowerCase();
    await Future<void>.delayed(const Duration(milliseconds: 200));
    return [
      for (final r in _data[table] ?? const <Map<String, dynamic>>[])
        if (r.values.any(
          (v) => v is String && v.toLowerCase().contains(needle),
        ))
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
