// The database client the app reads and writes through, with a role's
// column rules applied on the way.
import 'package:appwrite/appwrite.dart';
import 'package:appwrite/models.dart' as models;
import 'package:elvendb/apis/core.dart';
import 'package:elvendb/apps/helpers/permission_resolver.dart';
import 'package:elvendb/dev/demo.dart';
import 'package:elvendb/models/roles.dart' as roles;
import 'package:flutter/foundation.dart' show visibleForTesting;
import 'package:elvendb/models/db.dart';

/// Rows of the workspace's own database come back without the columns a
/// role keeps from the person, and go out without them too.
///
/// The lists and the record form already left such columns out. Every
/// other page (search, Home, the Human Resources, Projects and Finaxt
/// pages) reads rows itself, so the rule is kept here, the one place
/// all of them pass through, as on the desktop.
///
/// * Read: a column the person may not view is taken out of each row,
///   and out of the related rows inside it.
/// * Write: such a column is never sent, so a page that could not show a
///   value cannot blank it. On a change to an existing row, a column the
///   person may not change is not sent either.
///
/// Administrators have no column rules, and the company's own tables
/// (roles, installs, accounts) are not touched.
class GuardedTablesDB extends TablesDB {
  GuardedTablesDB(super.client);

  /// How deep related rows are followed.
  static const depth = 3;

  /// The rule asked of the roles; tests put their own here.
  @visibleForTesting
  static bool Function(String tableId, String key, roles.Action action)? denies;

  /// Where a related table is found; tests put their own here.
  @visibleForTesting
  static DBTable? Function(String tableId)? tableOf;

  static bool _denied(String tableId, String key, roles.Action action) =>
      denies?.call(tableId, key, action) ??
      PermissionResolver.instance.columnDenied(tableId, key, action);

  /// Open unless a role denies it, as the desktop reads column rules.
  static bool canView(String tableId, String key) =>
      !_denied(tableId, key, roles.Action.view);

  /// A column that cannot be seen cannot be changed either.
  static bool canEdit(String tableId, String key) =>
      canView(tableId, key) && !_denied(tableId, key, roles.Action.update);

  /// A table of the workspace's own database, by id.
  static DBTable? _related(String tableId) {
    final test = tableOf;
    if (test != null) return test(tableId);
    try {
      return _table(Core.instance.db, tableId);
    } catch (_) {
      return null;
    }
  }

  static DBTable? _table(String databaseId, String tableId) {
    final test = tableOf;
    if (test != null) return test(tableId);
    try {
      if (kDemo) return null;
      if (Core.instance.current?.isAdmin == true) return null;
      if (databaseId != Core.instance.db) return null;
      for (final t in Core.instance.central.db.tables) {
        if (t.$id == tableId) return t;
      }
    } catch (_) {}
    return null;
  }

  /// Takes what the person may not see out of [data], a row of [table].
  static void hide(DBTable table, Map data, [int level = 0]) {
    for (final column in table.columns) {
      if (!data.containsKey(column.key)) continue;
      if (!canView(table.$id, column.key)) {
        data.remove(column.key);
        continue;
      }
      if (column is! ColumnRelationship || level >= depth) continue;
      final related = _related(column.relatedTable);
      if (related == null) continue;
      final value = data[column.key];
      if (value is Map) {
        hide(related, value, level + 1);
      } else if (value is List) {
        for (final v in value) {
          if (v is Map) hide(related, v, level + 1);
        }
      }
    }
  }

  /// [data] without the columns the person may not send.
  static Map? sendable(DBTable? table, Map? data, {required bool changing}) {
    if (table == null || data == null) return data;
    bool kept(Object? key) {
      if (key is! String) return true;
      if (!table.columns.any((c) => c.key == key)) return true;
      return changing ? canEdit(table.$id, key) : canView(table.$id, key);
    }

    if (data.keys.every(kept)) return data;
    return {
      for (final e in data.entries)
        if (kept(e.key)) e.key: e.value,
    };
  }

  models.Row _seen(DBTable? table, models.Row row) {
    if (table != null) hide(table, row.data);
    return row;
  }

  @override
  Future<models.RowList> listRows({
    required String databaseId,
    required String tableId,
    List<String>? queries,
    String? transactionId,
    bool? total,
    int? ttl,
  }) async {
    final res = await super.listRows(
      databaseId: databaseId,
      tableId: tableId,
      queries: queries,
      transactionId: transactionId,
      total: total,
      ttl: ttl,
    );
    final table = _table(databaseId, tableId);
    if (table != null) {
      for (final row in res.rows) {
        hide(table, row.data);
      }
    }
    return res;
  }

  @override
  Future<models.Row> getRow({
    required String databaseId,
    required String tableId,
    required String rowId,
    List<String>? queries,
    String? transactionId,
  }) async => _seen(
    _table(databaseId, tableId),
    await super.getRow(
      databaseId: databaseId,
      tableId: tableId,
      rowId: rowId,
      queries: queries,
      transactionId: transactionId,
    ),
  );

  @override
  Future<models.Row> createRow({
    required String databaseId,
    required String tableId,
    required String rowId,
    required Map data,
    List<String>? permissions,
    String? transactionId,
  }) async {
    final table = _table(databaseId, tableId);
    return _seen(
      table,
      await super.createRow(
        databaseId: databaseId,
        tableId: tableId,
        rowId: rowId,
        data: sendable(table, data, changing: false)!,
        permissions: permissions,
        transactionId: transactionId,
      ),
    );
  }

  @override
  Future<models.Row> upsertRow({
    required String databaseId,
    required String tableId,
    required String rowId,
    Map? data,
    List<String>? permissions,
    String? transactionId,
  }) async {
    final table = _table(databaseId, tableId);
    return _seen(
      table,
      await super.upsertRow(
        databaseId: databaseId,
        tableId: tableId,
        rowId: rowId,
        // It may be a new row, so only what cannot be seen is held back.
        data: sendable(table, data, changing: false),
        permissions: permissions,
        transactionId: transactionId,
      ),
    );
  }

  @override
  Future<models.Row> updateRow({
    required String databaseId,
    required String tableId,
    required String rowId,
    Map? data,
    List<String>? permissions,
    String? transactionId,
  }) async {
    final table = _table(databaseId, tableId);
    return _seen(
      table,
      await super.updateRow(
        databaseId: databaseId,
        tableId: tableId,
        rowId: rowId,
        data: sendable(table, data, changing: true),
        permissions: permissions,
        transactionId: transactionId,
      ),
    );
  }
}
