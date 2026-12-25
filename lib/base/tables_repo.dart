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
import 'package:elvendb/base/filter_rules.dart';
import 'package:elvendb/base/paged_rows.dart';
import 'package:elvendb/base/search_plan.dart';
import 'package:elvendb/config/environment.dart';
import 'package:elvendb/dev/demo.dart';
import 'package:elvendb/dev/demo_base.dart';
import 'package:elvendb/models/db.dart';
import 'package:elvendb/models/roles.dart' as roles;
import 'package:elvendb/ui/paged.dart';

class TablesRepo {
  TablesRepo._();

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
    if (kDemo) return Demo.read(() => DemoBase.counts());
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

  /// What a search of [t] looks in: the columns the table's own
  /// indexes cover, and those of the tables it links to, as the
  /// desktop's search works them out.
  static SearchPlan plan(DBTable t) =>
      SearchPlan.of(t, Cells.table, hidden: Cells.hidden);

  /// The column of choices that stands as a record's state, which the
  /// list can be narrowed by: the first one this person may read.
  static DBColumn? stateColumn(DBTable t) {
    for (final c in readable(t)) {
      if (!c.array && Cells.choices(c).isNotEmpty) return c;
    }
    return null;
  }

  /// The filter that holds the rules a list is narrowed by.
  static const rulesKey = 'rules';

  /// The rules [ask] carries, in the order they were made.
  static List<FilterRule> rules(PageAsk ask) => switch (ask.filters[rulesKey]) {
    FilterSet(:final rules) => rules,
    _ => const [],
  };

  /// What a list of [t] can be filtered by: only columns this person's
  /// role may view, as for everything else the list shows.
  static List<FilterColumn> filterable(DBTable t) => [
    for (final c in FilterRules.columns(
      t,
      hidden: (key) => Cells.hidden(t, key),
    ))
      // A link is offered only where its table is there to choose from.
      if (c.related == null || Cells.table(c.related!) != null) c,
  ];

  /// Whether [key] leads an index of [t], so that asking for one value
  /// of it, or counting one, does not read the whole table.
  static bool indexed(DBTable t, String key) =>
      t.indexes.any((i) => i.columns.isNotEmpty && i.columns.first == key);

  /// Whether the chips may show how many records each state holds:
  /// only where that is one cheap count each.
  static bool countable(DBTable t, String key) =>
      kDemo || (indexed(t, key) && Cells.choices(stateColumn(t)!).length <= 8);

  /// The table's kept count, and word of it changing.
  static LiveCount live(DBTable t) =>
      kDemo ? DemoBase.live(t.$id) : PagedRows.live(t.$id);

  static List<String> _where(PageAsk ask) => FilterRules.queries(rules(ask));

  /// Whether counting what [ask]'s rules match is cheap: each rule on
  /// a column an index leads, compared in a way an index can answer.
  static bool _cheap(DBTable t, PageAsk ask) => rules(ask).every(
    (r) =>
        indexed(t, r.key) &&
        r.op != FilterOp.contains &&
        r.op != FilterOp.notContains &&
        r.op != FilterOp.endsWith,
  );

  /// One page of a table's records, or what a search of it finds. A
  /// search looks through the whole table, whatever rules are set, as
  /// on the desktop.
  static Future<PageOf<aw.Row>> page(
    DBTable t,
    PageAsk ask, {
    required bool total,
  }) async {
    final sort = ask.sort ?? (column: r'$createdAt', ascending: false);
    if (kDemo) {
      return DemoBase.page(
        t.$id,
        ask,
        sort: sort,
        rules: rules(ask),
        plan: plan(t),
      );
    }
    final order = [
      sort.ascending
          ? Query.orderAsc(sort.column)
          : Query.orderDesc(sort.column),
    ];
    if (!ask.searching) {
      return PagedRows.page(
        t.$id,
        ask,
        where: _where(ask),
        select: _select(t),
        order: order,
        total: total,
      );
    }
    final search = plan(t);
    if (search.paged) {
      return PagedRows.page(
        t.$id,
        ask,
        where: [search.probes.single.query(ask.search)],
        select: _select(t),
        order: order,
        total: total,
      );
    }
    return PagedRows.search(t.$id, search, ask.search, select: _select(t));
  }

  /// How many records [ask] matches, without reading them; null when
  /// that cannot be asked (a search over several columns), or would
  /// read the whole table (a rule on a column with no index).
  static Future<int?> count(DBTable t, PageAsk ask) async {
    if (kDemo) {
      final page = await DemoBase.page(
        t.$id,
        ask.at(0),
        sort: (column: r'$createdAt', ascending: false),
        rules: rules(ask),
        plan: plan(t),
      );
      return page.total;
    }
    if (!ask.searching) {
      if (!_cheap(t, ask)) return null;
      return PagedRows.count(t.$id, _where(ask));
    }
    final search = plan(t);
    if (!search.paged) return null;
    return PagedRows.count(t.$id, [search.probes.single.query(ask.search)]);
  }

  /// How many records hold each value of the state column, for the
  /// chips; a value that could not be counted is left out.
  static Future<Map<Object, int>> stateCounts(DBTable t) async {
    final c = stateColumn(t);
    if (c == null) return const {};
    if (kDemo) return DemoBase.tally(t.$id, c.key);
    final out = <Object, int>{};
    await Future.wait([
      for (final (value, _) in Cells.choices(c))
        PagedRows.count(t.$id, [
          Query.equal(c.key, value),
        ]).then<void>((n) => out[value] = n, onError: (_) {}),
    ]);
    return out;
  }

  /// The columns the server can search: those with a full-text index.
  static List<String> _indexed(DBTable t) => {
    for (final i in t.indexes)
      if (i.type == 'fulltext')
        for (final key in i.columns)
          if (!Cells.hidden(t, key)) key,
  }.toList();

  /// Records matching [text], for choosing one to link: by the
  /// full-text index where the table has one, otherwise by what its
  /// naming columns contain, as the desktop's own picker looks.
  static Future<List<aw.Row>> search(DBTable t, String text) async {
    final q = text.trim();
    if (q.isEmpty) return const [];
    if (kDemo) return Demo.read(() => DemoBase.search(t.$id, q));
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

  /// Whether Home's search can look in [t]: the table has a full-text
  /// index on a column this person may read.
  static bool finds(DBTable t) => _indexed(t).isNotEmpty;

  /// The first few records of [t] matching [text], for Home's search:
  /// one request for each indexed column, since the server cannot ask
  /// "this column or that" of full-text indexes, put together so each
  /// record is there once. Throws when every request failed.
  static Future<PageOf<aw.Row>> find(
    DBTable t,
    String text, {
    int limit = 10,
  }) async {
    if (kDemo) {
      final rows = await DemoBase.search(t.$id, text);
      return PagedRows.merge([rows.take(limit).toList()], limit);
    }
    Object? fault;
    final answers = await Future.wait([
      for (final c in _indexed(t))
        Core.instance.tablesDB
            .listRows(
              databaseId: t.databaseId,
              tableId: t.$id,
              queries: [
                Query.search(c, text),
                Query.limit(limit),
                Query.select(_select(t)),
              ],
              total: false,
            )
            .then<List<aw.Row>?>(
              (r) => r.rows,
              onError: (Object e) {
                fault = e;
                return null;
              },
            ),
    ]);
    return PagedRows.merge(answers, limit, fault: fault);
  }

  static Future<aw.Row> get(DBTable t, String id) async {
    if (kDemo) return Demo.read(() => DemoBase.row(t.$id, id));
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
      return q.isEmpty ? DemoBase.newest(t.$id) : DemoBase.search(t.$id, q);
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
