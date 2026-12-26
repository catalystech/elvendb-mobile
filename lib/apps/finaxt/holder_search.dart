// Asks the server who a loan can go to. People are looked for among
// the people, companies among the companies, accounts by their own
// name and number; then the accounts of whoever was found are read, so
// that every holder comes with all of theirs. Each request stands for
// itself: one the server refuses is left out while the others answer.
import 'dart:async';

import 'package:appwrite/appwrite.dart';
import 'package:appwrite/models.dart' as aw;
import 'package:elvendb/apis/core.dart';
import 'package:elvendb/apps/finaxt/data.dart';
import 'package:elvendb/apps/finaxt/faces.dart';
import 'package:elvendb/apps/finaxt/holders.dart';
import 'package:elvendb/apps/finaxt/keys.dart';
import 'package:elvendb/apps/finaxt/loan_form.dart';
import 'package:elvendb/base/cells.dart';
import 'package:elvendb/models/db.dart';

class HolderSearch {
  HolderSearch._();

  /// How many rows one request brings back.
  static const _some = 30;

  /// How many accounts are read for the holders found.
  static const _many = 100;

  /// How many loans are read to count them by account. More than this
  /// and nothing is said of how many an account has.
  static const _loans = 300;

  /// The columns the rows are read by in this workspace.
  static HolderKeys keys() {
    final people = Fx.tableOrNull(Fx.individuals);
    final firms = Fx.tableOrNull(Fx.entities);
    String? owner;
    if (people != null && firms != null) {
      final key = FxFaces.keyPerson(firms, people.$id);
      if (key != null && !Cells.hidden(firms, key)) owner = key;
    }
    return HolderKeys(
      individual: people == null ? null : Fx.seen(Fx.accounts, 'individual'),
      entity: firms == null ? null : Fx.seen(Fx.accounts, 'entity'),
      accountName: Fx.seen(Fx.accounts, 'name'),
      first: Fx.seen(Fx.individuals, 'firstname'),
      last: Fx.seen(Fx.individuals, 'lastname'),
      mobile: Fx.seen(Fx.individuals, 'mobile'),
      avatar: Fx.seen(Fx.individuals, 'avatar'),
      firmName: Fx.seen(Fx.entities, 'name'),
      owner: owner,
    );
  }

  /// An account with whoever holds it: the person, or the company and,
  /// with [deep], the person who stands for it.
  static List<String> _select(HolderKeys keys, {required bool deep}) => [
    '*',
    if (keys.individual case final c?) '$c.*',
    if (keys.entity case final c?) ...[
      '$c.*',
      if (keys.owner case final o? when deep) '$c.$o.*',
    ],
  ];

  static Map<String, dynamic> _row(aw.Row r) => {...r.data, r'$id': r.$id};

  static Future<List<Map<String, dynamic>>> _list(
    DBTable table,
    List<String> queries,
  ) async {
    final res = await Core.instance.tablesDB.listRows(
      databaseId: Core.instance.db,
      tableId: table.$id,
      queries: queries,
      total: false,
    );
    return [for (final r in res.rows) _row(r)];
  }

  /// Accounts that pass [where]. A server that will not reach as far
  /// as a company's person is asked again without them.
  static Future<List<Map<String, dynamic>>> _accounts(
    DBTable accounts,
    HolderKeys keys,
    List<String> where,
  ) async {
    try {
      return await _list(accounts, [
        ...where,
        Query.select(_select(keys, deep: true)),
      ]);
    } catch (_) {
      if (keys.owner == null || keys.entity == null) rethrow;
      return _list(accounts, [
        ...where,
        Query.select(_select(keys, deep: false)),
      ]);
    }
  }

  /// How [column] of [table] is asked for [text]: by its full-text
  /// index where it has one, as the desktop searches, else by what it
  /// contains.
  static String _probe(DBTable table, String column, String text) {
    final indexed = table.indexes.any(
      (i) => i.type == 'fulltext' && i.columns.contains(column),
    );
    return indexed ? Query.search(column, text) : Query.contains(column, text);
  }

  /// A request that may fail without the rest failing: null for one
  /// that did.
  static Future<List<Map<String, dynamic>>?> _try(
    Future<List<Map<String, dynamic>>> Function() ask,
  ) async {
    try {
      return await ask();
    } catch (_) {
      return null;
    }
  }

  static String? _linked(Map<String, dynamic> row, String? key) {
    var value = key == null ? null : row[key];
    if (value is List) value = value.firstOrNull;
    return FxData.id(value);
  }

  /// Who a loan can go to, narrowed by [text]: with nothing typed, the
  /// holders of the accounts changed last. Throws when nothing could be
  /// read at all.
  static Future<List<Holder>> find(String text) async {
    final accounts = Fx.tableOrNull(Fx.accounts);
    if (accounts == null) throw StateError('accounts not mapped');
    final k = keys();
    final q = text.trim();
    if (q.isEmpty) {
      final rows = await _accounts(accounts, k, [
        Query.orderDesc(r'$updatedAt'),
        Query.limit(50),
      ]);
      return Holders.gather(
        accounts: rows,
        keys: k,
      ).take(Holders.most).toList();
    }

    final people = k.individual == null ? null : Fx.tableOrNull(Fx.individuals);
    final firms = k.entity == null ? null : Fx.tableOrNull(Fx.entities);
    final digit = RegExp(r'\d').hasMatch(q);
    final part = LoanForms.digits(q);
    final asks = <Future<List<Map<String, dynamic>>?>>[];
    final personAsks = <int>[], firmAsks = <int>[], accountAsks = <int>[];
    if (people != null) {
      for (final column in [k.first, k.last, if (digit) k.mobile]) {
        if (column == null) continue;
        personAsks.add(asks.length);
        asks.add(
          _try(
            () =>
                _list(people, [_probe(people, column, q), Query.limit(_some)]),
          ),
        );
      }
    }
    if (firms != null) {
      if (k.firmName case final column?) {
        firmAsks.add(asks.length);
        asks.add(
          _try(
            () => _list(firms, [
              _probe(firms, column, q),
              Query.select(['*', if (k.owner case final o?) '$o.*']),
              Query.limit(_some),
            ]),
          ),
        );
      }
    }
    if (part != null) {
      accountAsks.add(asks.length);
      asks.add(
        _try(
          () => _accounts(accounts, k, [
            Query.contains(r'$id', [part]),
            Query.limit(_some),
          ]),
        ),
      );
    }
    if (k.accountName case final column?) {
      accountAsks.add(asks.length);
      asks.add(
        _try(
          () => _accounts(accounts, k, [
            _probe(accounts, column, q),
            Query.limit(_some),
          ]),
        ),
      );
    }
    final answers = await Future.wait(asks);
    if (answers.isEmpty || answers.every((a) => a == null)) {
      throw StateError('search failed');
    }
    List<Map<String, dynamic>> of(List<int> which) => [
      for (final i in which) ...?answers[i],
    ];
    final foundPeople = of(personAsks);
    final foundFirms = of(firmAsks);
    final foundAccounts = of(accountAsks);

    // Everyone found, by their own row or through one of their
    // accounts, has all their accounts read.
    Set<String> ids(List<Map<String, dynamic>> own, String? link) => {
      for (final row in own) '${row[r'$id']}',
      for (final row in foundAccounts) ?_linked(row, link),
    }.take(_some).toSet();
    final personIds = ids(foundPeople, k.individual);
    final firmIds = ids(foundFirms, k.entity);
    Future<List<Map<String, dynamic>>?> held(String? link, Set<String> of) =>
        link == null || of.isEmpty
        ? Future.value(const [])
        : _try(
            () => _accounts(accounts, k, [
              Query.equal(link, of.toList()),
              Query.limit(_many),
            ]),
          );
    final (ofPeople, ofFirms) = await (
      held(k.individual, personIds),
      held(k.entity, firmIds),
    ).wait;

    // Someone whose accounts could not all be read is not said to have
    // none.
    bool whole(List<Map<String, dynamic>>? rows) =>
        rows != null && rows.length < _many;
    final found = Holders.gather(
      accounts: [...foundAccounts, ...?ofPeople, ...?ofFirms],
      people: [
        if (whole(ofPeople))
          for (final row in foundPeople)
            if (personIds.contains('${row[r'$id']}')) row,
      ],
      firms: [
        if (whole(ofFirms))
          for (final row in foundFirms)
            if (firmIds.contains('${row[r'$id']}')) row,
      ],
      keys: k,
    );
    return Holders.arrange(found, q).take(Holders.most).toList();
  }

  /// How many loans each of [accounts] has, in one request. Null when
  /// that cannot be told: the loans' account is kept from this person,
  /// the server refused, or there are more loans than one request
  /// brings.
  static Future<Map<String, int>?> loans(List<String> accounts) async {
    final table = Fx.tableOrNull(Fx.loans);
    final column = Fx.seen(Fx.loans, 'account');
    if (table == null || column == null || accounts.isEmpty) return null;
    try {
      final res = await Core.instance.tablesDB.listRows(
        databaseId: Core.instance.db,
        tableId: table.$id,
        queries: [
          Query.equal(column, accounts.take(100).toList()),
          Query.select([r'$id', column]),
          Query.limit(_loans),
        ],
        total: false,
      );
      if (res.rows.length >= _loans) return null;
      final out = <String, int>{};
      for (final row in res.rows) {
        final id = _linked(row.data, column);
        if (id != null) out[id] = (out[id] ?? 0) + 1;
      }
      return out;
    } catch (_) {
      return null;
    }
  }
}
