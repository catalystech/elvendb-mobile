import 'package:elvendb_mobile/apis/core.dart';
import 'package:elvendb_mobile/apps/helpers/permission_resolver.dart';
import 'package:elvendb_mobile/models/app.dart';
import 'package:elvendb_mobile/models/db.dart';
import 'package:elvendb_mobile/models/roles.dart';

class AppAccessHelper {
  AppAccessHelper._();

  static final AppAccessHelper instance = AppAccessHelper._();

  PermissionResolver get _perms => PermissionResolver.instance;

  // ---- TABLE VISIBILITY -----
  bool showTable(String tableId) {
    return canView(tableId) && !isHiddenTable(tableId);
  }

  // ---- IS HIDDEN TABLE ----
  bool isHiddenTable(String tableId) {
    for (final install in Core.instance.central.container.apps) {
      final caps = install.app.capabilities;
      if (caps.isEmpty || caps['hiddenTables'] == null) continue;
      final appKey = _tableAppKey(tableId, install);
      if (appKey == null) continue;
      final hidden = List<String>.from(caps['hiddenTables']);
      if (hidden.contains(appKey)) return true;
    }
    return false;
  }

  // ---- TABLE LEVEL RBAC ----

  bool canView(String tableId) => _perms.checkTable(tableId, Action.view);

  bool canCreate(String tableId) => _perms.checkTable(tableId, Action.create);

  /// Checks RBAC first, then row-level lock from app capabilities.
  /// [rowData] must be the full row map so ownership + lock conditions work.
  bool canUpdate(String tableId, Map<String, dynamic> rowData) {
    final scope = _ownerScope(rowData);
    final hasPerm = _perms.checkTable(tableId, Action.update, scope: scope);
    if (!hasPerm) return false;
    return !isRowLocked(tableId, rowData);
  }

  bool canDelete(String tableId, {Map<String, dynamic>? rowData}) {
    final scope = rowData != null ? _ownerScope(rowData) : Scope.global;
    return _perms.checkTable(tableId, Action.delete, scope: scope);
  }

  // ---- COLUMN LEVEL RBAC -------
  bool canViewColumn(String tableId, String columnKey) =>
      _perms.checkColumn(tableId, columnKey, Action.view);

  bool canEditColumn(String tableId, String columnKey) =>
      _perms.checkColumn(tableId, columnKey, Action.update);

  // ----- Action / API ------
  bool canExecuteAction(String actionKey) => _perms.checkAction(actionKey);

  /// Whether this user may use ElvenAI: the workspace's plan includes it
  /// and their role may view the 'elvenai' API. The dock's ElvenAI tab and
  /// Settings' ElvenAI Memory page follow this.
  bool get canUseElvenAI =>
      Core.instance.central.container.subscription?.plan?.isAiEnabled == true &&
      canCallApi('elvenai', Action.view);

  bool canCallApi(String endpoint, Action action) =>
      _perms.checkApi(endpoint, action);

  // ─── App key resolution (public — used in UI and resolver) ─────

  /// Returns the app-scoped table key for a given DB tableId.
  String? tableAppId(String tableId, String appId) {
    final install = Core.instance.central.getApp(appId);
    final key = _tableAppKey(tableId, install);
    if (key != null) return key;
    return null;
  }

  /// Returns user table bound to App Table
  DBTable getTable(String appTableId, String appId) {
    final install = Core.instance.central.getApp(appId);
    final binding = install.tableBindings[appTableId];
    return Core.instance.central.getTable(binding['tableId']);
  }

  /// Resolves an app column key to its bound DB column key.
  String? resolveAppColumn(String tableId, String appColumnKey, String appId) {
    final install = Core.instance.central.getApp(appId);
    final appKey = _tableAppKey(tableId, install);
    final binding = Map<String, dynamic>.from(
      install.tableBindings[appKey] ?? {},
    );
    final dbColumnKey = binding[appColumnKey] as String?;
    if (dbColumnKey != null) return dbColumnKey;
    return null;
  }

  /// Row lock from app capabilities — runtime check, cannot be pre-computed.
  /// Returns true if the row IS locked (update should be blocked).
  bool isRowLocked(String tableId, Map<String, dynamic> rowData) {
    for (final install in Core.instance.central.container.apps) {
      final appKey = _tableAppKey(tableId, install);
      if (appKey == null) continue;

      final lockConditions = install.app.capabilities['lockConditions'];
      if (lockConditions == null || lockConditions[appKey] == null) continue;

      final condition = Map<String, dynamic>.from(lockConditions[appKey]);
      final appColumnKey = condition['column'] as String;
      final values = List<String>.from(condition['values']);
      final conditionType = condition['condition'] as String;

      final binding = Map<String, dynamic>.from(install.tableBindings[appKey]);
      final dbColumnKey = binding[appColumnKey] as String?;
      if (dbColumnKey == null) continue;

      final currentValue = rowData[dbColumnKey]?.toString();

      switch (conditionType) {
        case 'notContains':
          return currentValue == null || !values.contains(currentValue);
        case 'contains':
          return currentValue != null && values.contains(currentValue);
        case 'equal':
          return currentValue != null && currentValue == values.first;
        case 'notEqual':
          return currentValue == null || currentValue != values.first;
        default:
          return false;
      }
    }
    return false;
  }

  // ─── Internal ──────────────────────────────────────────────────

  String? _tableAppKey(String tableId, AppInstall install) {
    for (final key in install.tableBindings.keys) {
      final binding = install.tableBindings[key];
      if (binding is Map && binding['tableId'] == tableId) return key;
    }
    return null;
  }

  /// Derive scope from row ownership — used so own-scoped permissions
  /// match correctly when the current user owns the row.
  Scope _ownerScope(Map<String, dynamic> rowData) {
    final ownerId = rowData['\$createdBy'] as String?;
    final isOwn = ownerId != null && ownerId == Core.instance.current?.$id;
    return isOwn ? Scope.own : Scope.global;
  }
}
