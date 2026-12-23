// The signed-in person's workspace: the client, its installed apps and its
// tables. A phone-sized port of the desktop's GrandCentral: it reads, and
// leaves designing tables, storage and installs to the desktop.
import 'dart:convert';

import 'package:appwrite/appwrite.dart';
import 'package:appwrite/enums.dart';
import 'package:elvendb_mobile/apis/core.dart';
import 'package:elvendb_mobile/config/environment.dart';
import 'package:elvendb_mobile/models/api.dart';
import 'package:elvendb_mobile/models/app.dart';
import 'package:elvendb_mobile/models/clients.dart';
import 'package:elvendb_mobile/models/db.dart';
import 'package:flutter/foundation.dart';

class GrandCentral with ChangeNotifier {
  GrandCentral._();

  static final GrandCentral instance = GrandCentral._();

  EClient? _container;
  ClientDB? _clientDB;

  bool get loaded => _container != null && _clientDB != null;

  EClient get container => _container!;

  ClientDB get db => _clientDB!;

  static const _select = [
    '*',
    'apps.*',
    'admin.*',
    'apps.app.*',
    'subscription.*',
    'subscription.plan.*',
  ];

  /// Loads the client [uid], its installed apps and its tables.
  Future<ApiRes> load(String uid) async {
    var step = 'client';
    try {
      final res = await Core.instance.tablesDB.getRow(
        databaseId: Environment.core,
        tableId: Environment.clients,
        rowId: uid,
        queries: [Query.select(_select)],
      );
      _container = EClient.fromRow(res);

      step = 'schema';
      final x = await loadSchema();
      if (x.error) {
        _container = null;
        return x;
      }
      notifyListeners();
      return ApiRes();
    } catch (e, st) {
      debugPrint('[GrandCentral.load] Failed at $step: $e\n$st');
      _container = null;
      return ApiRes(
        error: true,
        message: '505',
        details: [step, Core.describeError(e)],
      );
    }
  }

  /// Reads the client again (an app was installed, a setting changed).
  Future<void> reloadContainer() async {
    try {
      final res = await Core.instance.tablesDB.getRow(
        databaseId: Environment.core,
        tableId: Environment.clients,
        rowId: container.$id,
        queries: [Query.select(_select)],
      );
      _container = EClient.fromRow(res);
      notifyListeners();
    } catch (_) {}
  }

  Future<ApiRes> loadSchema({bool notify = false}) async {
    final res = await _fetchTables(container.database, 'schema');
    if (res.error) return res;
    _clientDB = res.data;
    if (notify) notifyListeners();
    return ApiRes();
  }

  /// Runs the `fetchTables` function for [database].
  Future<ApiRes<ClientDB>> _fetchTables(String database, String step) async {
    ApiRes<ClientDB> fail(String why) {
      debugPrint('[GrandCentral.fetchTables] $step failed: $why');
      return ApiRes(error: true, message: '506', details: [step, why]);
    }

    try {
      final res = await Core.instance.functions.createExecution(
        functionId: 'fetchTables',
        body: json.encode({'db': database}),
        xasync: false,
      );
      String reply() {
        final text = res.responseBody.isNotEmpty
            ? res.responseBody
            : res.errors;
        return text.length > 300 ? '${text.substring(0, 300)}…' : text;
      }

      if (res.status == ExecutionStatus.failed ||
          res.responseStatusCode >= 400) {
        return fail(
          'fetchTables ${res.status.value} (${res.responseStatusCode}): '
          '${reply()}',
        );
      }
      final data = json.decode(res.responseBody);
      if (data is! Map<String, dynamic>) {
        return fail('fetchTables replied ${reply()}');
      }
      return ApiRes(data: ClientDB.fromJson(data));
    } catch (e) {
      return fail(Core.describeError(e));
    }
  }

  bool appInstalled(String appId) =>
      _container != null && container.apps.any((x) => x.app.$id == appId);

  AppInstall getApp(String appId) =>
      container.apps.firstWhere((x) => x.app.$id == appId);

  DBTable getTable(String id) => db.tables.firstWhere((x) => x.$id == id);

  DBColumn getTableColumn({required String table, required String columnKey}) =>
      getTable(table).getColumnByKey(columnKey);

  /// Puts a workspace in place without the server (the demo build).
  void adopt(EClient client, ClientDB tables) {
    _container = client;
    _clientDB = tables;
  }

  void clear() {
    _container = null;
    _clientDB = null;
  }
}
