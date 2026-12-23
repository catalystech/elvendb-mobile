// The tables a person may open and the records in them. Everything goes
// to the server the way the desktop's own pages do, and every list is
// cut down to what the person's role allows before it is shown.
import 'package:appwrite/appwrite.dart';
import 'package:appwrite/models.dart' as aw;
import 'package:elvendb/apis/core.dart';
import 'package:elvendb/apps/helpers/access.dart';
import 'package:elvendb/apps/helpers/permission_resolver.dart';
import 'package:elvendb/apps/hr/keys.dart';
import 'package:elvendb/apps/projects/keys.dart';
import 'package:elvendb/base/cells.dart';
import 'package:elvendb/base/files_repo.dart';
import 'package:elvendb/config/environment.dart';
import 'package:elvendb/dev/demo.dart';
import 'package:elvendb/dev/demo_base.dart';
import 'package:elvendb/models/db.dart';
import 'package:elvendb/models/roles.dart' as roles;

class TablesRepo {
  TablesRepo._();

  static const pageSize = 30;

  static AppAccessHelper get _access => AppAccessHelper.instance;

  /// Tables that Human Resources and Projects work on: those have pages
  /// of their own here, so they stay off the general list. The tables of
  /// an app the phone has no pages for are listed like any other.
  static Set<String> appTables() {
    final ids = <String>{};
    for (final install in Core.instance.container.apps) {
      if (install.app.$id != Hr.appId && install.app.$id != Pm.appId) continue;
      for (final binding in install.tableBindings.values) {
        final id = binding is Map ? binding['tableId'] : null;
        if (id is String) ids.add(id);
      }
    }
    return ids;
  }

  static bool canOpen(String tableId) =>
      !tableId.startsWith('schema_') && _access.showTable(tableId);

  /// The tables on the general list, by name.
  static List<DBTable> visible() {
    final apps = appTables();
    final out = [
      for (final t in Core.instance.central.db.tables)
        if (canOpen(t.$id) && !apps.contains(t.$id)) t,
    ];
    out.sort((a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()));
    return out;
  }

  /// Columns the person may read, in the table's own order.
  static List<DBColumn> readable(DBTable t) => [
    for (final c in t.columns)
      if (c.status == ColumnStatus.available &&
          !PermissionResolver.instance.columnDenied(
            t.$id,
            c.key,
            roles.Action.view,
          ))
        c,
  ];

  static bool canEditColumn(DBTable t, DBColumn c) => !PermissionResolver
      .instance
      .columnDenied(t.$id, c.key, roles.Action.update);

  static bool canCreate(DBTable t) => _access.canCreate(t.$id);

  static bool canUpdate(DBTable t, aw.Row row) =>
      _access.canUpdate(t.$id, row.data);

  static bool canDelete(DBTable t, aw.Row row) =>
      _access.canDelete(t.$id, rowData: row.data);

  /// Reads the schema and the person's permissions again.
  static Future<void> refresh() async {
    forget();
    if (kDemo) return;
    await Core.instance.central.loadSchema(notify: true);
    await Core.instance.reloadPermissions();
  }

  /// How many records each table holds, where the server keeps count.
  static Future<Map<String, int>> counts() async {
    if (kDemo) return DemoBase.counts();
    try {
      final res = await Core.instance.tablesDB.listRows(
        databaseId: Core.instance.db,
        tableId: Environment.customizations,
        queries: [
          Query.select(['table', 'xcount']),
          Query.limit(500),
        ],
      );
      return {
        for (final r in res.rows)
          if (r.data['xcount'] is num)
            '${r.data['table'] ?? r.$id}': (r.data['xcount'] as num).toInt(),
      };
    } catch (_) {
      return const {};
    }
  }

  /// The row with what it links to, one step out.
  static List<String> _select(DBTable t) => [
    '*',
    for (final c in t.columns)
      if (c is ColumnRelationship) '${c.key}.*',
  ];

  /// One page of a table's records.
  static Future<List<aw.Row>> rows(
    DBTable t, {
    int offset = 0,
    String orderBy = r'$createdAt',
    bool ascending = false,
  }) async {
    if (kDemo) {
      return DemoBase.rows(
        t.$id,
        offset: offset,
        orderBy: orderBy,
        ascending: ascending,
      );
    }
    final res = await Core.instance.tablesDB.listRows(
      databaseId: t.databaseId,
      tableId: t.$id,
      queries: [
        Query.select(_select(t)),
        Query.limit(pageSize),
        ascending ? Query.orderAsc(orderBy) : Query.orderDesc(orderBy),
        if (offset > 0) Query.offset(offset),
      ],
    );
    return res.rows;
  }

  /// The columns the server can search: those with a full-text index.
  static List<String> _indexed(DBTable t) => {
    for (final i in t.indexes)
      if (i.type == 'fulltext')
        for (final key in i.columns)
          if (!Cells.hidden(t, key)) key,
  }.toList();

  static bool searchable(DBTable t) =>
      _indexed(t).isNotEmpty || Cells.nameColumns(t).isNotEmpty;

  /// Records matching [text]: by the full-text index where the table has
  /// one, otherwise by what its naming columns contain.
  static Future<List<aw.Row>> search(DBTable t, String text) async {
    final q = text.trim();
    if (q.isEmpty) return const [];
    if (kDemo) return DemoBase.search(t.$id, q);
    final indexed = _indexed(t);
    final finds = indexed.isNotEmpty
        ? [for (final c in indexed) Query.search(c, q)]
        : [for (final c in Cells.nameColumns(t)) Query.contains(c.key, q)];
    final seen = <String>{};
    final out = <aw.Row>[];
    final pages = await Future.wait([
      for (final find in finds)
        Core.instance.tablesDB
            .listRows(
              databaseId: t.databaseId,
              tableId: t.$id,
              queries: [find, Query.limit(25), Query.select(_select(t))],
            )
            .then((r) => r.rows, onError: (_) => <aw.Row>[]),
    ]);
    for (final page in pages) {
      for (final row in page) {
        if (seen.add(row.$id)) out.add(row);
      }
    }
    return out;
  }

  static Future<aw.Row> get(DBTable t, String id) async {
    if (kDemo) return DemoBase.row(t.$id, id);
    return Core.instance.tablesDB.getRow(
      databaseId: t.databaseId,
      tableId: t.$id,
      rowId: id,
      queries: [Query.select(_select(t))],
    );
  }

  /// Adds a record holding [data]: column keys only, links as ids.
  static Future<aw.Row> create(DBTable t, Map<String, dynamic> data) async {
    if (kDemo) return DemoBase.create(t.$id, data);
    final res = await Core.instance.tablesDB.createRow(
      databaseId: Core.instance.db,
      tableId: t.$id,
      rowId: ID.unique(),
      data: data,
    );
    // The record is saved by now: failing to read it back must not look
    // like failing to save it, or a second try would add it twice.
    try {
      return await get(t, res.$id);
    } catch (_) {
      return res;
    }
  }

  /// Writes only the columns in [changed], so a record open on two
  /// screens does not lose what the other one saved.
  static Future<aw.Row> update(
    DBTable t,
    String id,
    Map<String, dynamic> changed,
  ) async {
    if (kDemo) return DemoBase.update(t.$id, id, changed);
    final res = await Core.instance.tablesDB.updateRow(
      databaseId: Core.instance.db,
      tableId: t.$id,
      rowId: id,
      data: changed,
    );
    _names.remove('${t.$id}/$id');
    try {
      return await get(t, id);
    } catch (_) {
      return res;
    }
  }

  /// Removes a record, then the details of the files it held, as the
  /// desktop does.
  static Future<void> delete(DBTable t, aw.Row row) async {
    if (kDemo) return DemoBase.delete(t.$id, row.$id);
    await Core.instance.tablesDB.deleteRow(
      databaseId: Core.instance.db,
      tableId: t.$id,
      rowId: row.$id,
    );
    _names.remove('${t.$id}/${row.$id}');
    for (final c in t.columns) {
      if (!Cells.isFile(c)) continue;
      final v = row.data[c.key];
      for (final id in v is List ? v : [?v]) {
        try {
          await Core.instance.tablesDB.deleteRow(
            databaseId: Core.instance.db,
            tableId: Environment.files,
            rowId: '$id',
          );
        } catch (_) {}
      }
    }
  }

  /// Records of [t] to choose from when linking, newest first, narrowed
  /// by [text].
  static Future<List<aw.Row>> pick(DBTable t, String text) async {
    final q = text.trim();
    if (kDemo) {
      return q.isEmpty ? DemoBase.rows(t.$id) : DemoBase.search(t.$id, q);
    }
    if (q.isNotEmpty) return search(t, q);
    final res = await Core.instance.tablesDB.listRows(
      databaseId: t.databaseId,
      tableId: t.$id,
      queries: [
        Query.select(_select(t)),
        Query.orderDesc(r'$updatedAt'),
        Query.limit(50),
      ],
    );
    return res.rows;
  }

  static final _names = <String, String>{};

  /// Drops what was remembered, for a refresh or another person.
  static void forget() {
    _names.clear();
    FilesRepo.forget();
  }

  /// True where the server says there is no such record.
  static bool gone(Object error) =>
      error is AppwriteException && error.code == 404;

  /// The name of the record [id] in [t], for a column that keeps a
  /// record's id as text.
  static Future<String> nameOf(DBTable t, String id) async {
    final key = '${t.$id}/$id';
    final known = _names[key];
    if (known != null) return known;
    try {
      final row = await get(t, id);
      return _names[key] = Cells.title(t, row.data, row.$id);
    } catch (_) {
      return id;
    }
  }
}
