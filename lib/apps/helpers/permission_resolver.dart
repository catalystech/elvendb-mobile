import 'package:appwrite/appwrite.dart';
import 'package:appwrite/models.dart' show Row;
import 'package:elvendb/apis/core.dart';
import 'package:elvendb/models/api.dart';
import 'package:elvendb/models/roles.dart';

class PermissionResolver {
  PermissionResolver._();

  static final PermissionResolver instance = PermissionResolver._();

  /// What the signed-in user is allowed and denied.
  var _ledger = AccessLedger();

  /// The ledger being filled by a load under way. What the app checks
  /// against is only replaced once the whole of it has been read, so a
  /// load that fails leaves the person with what they had.
  AccessLedger? _filling;

  bool _loaded = false;
  bool get isLoaded => _loaded;

  /// The roles the signed-in person holds now.
  final Set<String> heldRoles = {};

  void clear() {
    _ledger = AccessLedger();
    heldRoles.clear();
    _loaded = false;
  }

  /// Every row [queries] match in [tableId]. The server hands back 25 at
  /// a time unless asked, and one role alone can hold more links than that.
  Future<List<Row>> _all(String tableId, List<String> queries) async {
    const page = 500;
    final out = <Row>[];
    String? after;
    while (true) {
      final res = await Core.instance.tablesDB.listRows(
        databaseId: Core.instance.db,
        tableId: tableId,
        queries: [
          ...queries,
          Query.limit(page),
          if (after != null) Query.cursorAfter(after),
        ],
      );
      out.addAll(res.rows);
      if (res.rows.length < page) return out;
      after = res.rows.last.$id;
    }
  }

  // -------- LOAD --------
  Future<ApiRes> load(String userId) async {
    final fresh = AccessLedger();
    _filling = fresh;
    try {
      // 1. Fetch all user role assignments, expanding role and direct permission
      final userRoles = await _all('schema_userRoles', [
        Query.equal('user', userId),
        Query.select(['*', 'role.*', 'permission.*']),
      ]);

      if (userRoles.isEmpty) {
        _ledger = fresh;
        _loaded = true;
        return ApiRes();
      }

      // 2. Parse into typed models and drop expired assignments
      final now = DateTime.now();
      final List<DBUserRole> activeRoles = userRoles
          .map((r) => DBUserRole.fromJson(r))
          .where((ur) => ur.expiresAt == null || ur.expiresAt!.isAfter(now))
          .toList();

      // 3. Build app-key → DB-id resolver from installed app bindings
      final resolver = buildAppKeyResolver();

      // 4. Collect unique role ids that need their permissions fetched
      final roleIds = activeRoles
          .where((ur) => ur.role != null)
          .map((ur) => ur.role!.$id)
          .toSet()
          .toList();
      heldRoles
        ..clear()
        ..addAll(roleIds);

      // 5. Fetch role permission links for all active roles in one query
      final Map<String, List<DBRolePermission>> permsByRole = {};

      if (roleIds.isNotEmpty) {
        final rolePerms = await _all('schema_rolePermissions', [
          Query.equal('role', roleIds),
          Query.select(['*', 'permission.*', 'role.*']),
        ]);

        for (final row in rolePerms) {
          final rp = DBRolePermission.fromJson(row);
          if (rp.role == null) continue;
          permsByRole.putIfAbsent(rp.role!.$id, () => []).add(rp);
        }
      }

      // 6. Commit permissions — direct grants first, then role-based.
      //    Direct grants are processed first so role-level denies can
      //    still override them if needed (deny always wins).
      for (final userRole in activeRoles) {
        if (userRole.permission != null) {
          // Path A: direct permission grant on this user assignment
          _commitPermission(
            permission: userRole.permission!,
            effect: userRole.effect ?? Effect.allow,
            appIds: [], // direct grants are not gated by role.apps
            resolver: resolver,
          );
        } else if (userRole.role != null) {
          // Path B: role-based permissions
          final perms = permsByRole[userRole.role!.$id] ?? [];
          for (final rp in perms) {
            if (rp.permission == null) continue;
            _commitPermission(
              permission: rp.permission!,
              effect: rp.effect,
              appIds: userRole.role!.apps,
              resolver: resolver,
            );
          }
        }
      }

      _ledger = fresh;
      _loaded = true;
      return ApiRes();
    } catch (e) {
      return ApiRes(error: true, message: 'Permission load failed: $e');
    } finally {
      if (identical(_filling, fresh)) _filling = null;
    }
  }

  // ---- PUBLIC CHECK API -----

  /// True where a rule names this column and blocks [action] on it. With
  /// no rule a column follows its table, which is how the desktop's own
  /// pages behave.
  bool columnDenied(String tableId, String columnKey, Action action) =>
      Core.instance.current?.isAdmin != true &&
      _ledger.denied(ResourceType.column, '$tableId:$columnKey', action);
  bool checkTable(String tableId, Action action, {Scope scope = Scope.global}) {
    return _check(ResourceType.table, tableId, action, scope);
  }

  /// [tableId] is the DB table id, [columnKey] is the DB column key
  bool checkColumn(
    String tableId,
    String columnKey,
    Action action, {
    Scope scope = Scope.global,
  }) {
    return _check(ResourceType.column, '$tableId:$columnKey', action, scope);
  }

  bool checkAction(String actionKey) {
    return _check(ResourceType.action, actionKey, Action.view, Scope.global);
  }

  bool checkApi(String endpoint, Action action) {
    return _check(ResourceType.api, endpoint, action, Scope.global);
  }

  // ─── Internal ─────────────────────────────────────────────────────

  void _commitPermission({
    required DBPermission permission,
    required Effect effect,
    required List<String> appIds,
    required AppKeyResolver resolver,
  }) => (_filling ?? _ledger).commit(
    permission: permission,
    effect: effect,
    keys: resolveKeys(
      permission: permission,
      appIds: appIds,
      resolver: resolver,
    ),
  );

  bool _check(ResourceType type, String key, Action action, Scope scope) {
    if (Core.instance.current?.isAdmin == true) return true;
    return _ledger.check(type, key, action, scope);
  }

  /// Translates a [DBPermission.resourceKey] into actual DB ids.
  ///
  /// Plain key (no prefix):       'tbl_invoices'        → ['tbl_invoices']
  /// App table key:                'app:finaxt:loans'    → ['tbl_xyz']
  /// App column key:               'app:finaxt:loans:status' → ['tbl_xyz:col_abc']
  List<String> resolveKeys({
    required DBPermission permission,
    required List<String> appIds,
    required AppKeyResolver resolver,
  }) {
    final resourceKey = permission.resourceKey;
    if (resourceKey == null || resourceKey.isEmpty) return [];

    // ── Column resource ────────────────────────────────────────────
    // tableId is stored separately on the permission, resourceKey is the column key.
    // Both can be plain DB ids or app-scoped ('app:{appId}:{key}').
    if (permission.resourceType == ResourceType.column) {
      final tableId = permission.tableId;
      if (tableId == null || tableId.isEmpty) return [];

      final dbTableId = _resolveSegment(
        tableId,
        appIds,
        resolver,
        isTable: true,
      );
      if (dbTableId == null) return [];

      final dbColumnKey = _resolveSegment(
        resourceKey,
        appIds,
        resolver,
        isTable: false,
        appTableKey: _appTableKey(tableId),
      );
      if (dbColumnKey == null) return [];

      return ['$dbTableId:$dbColumnKey'];
    }

    // ── All other resource types ───────────────────────────────────
    // resourceKey is either a plain DB id or 'app:{appId}:{tableKey}'
    if (!resourceKey.startsWith('app:')) return [resourceKey];

    final parts = resourceKey.split(':');
    if (parts.length < 3) return [];

    final appId = parts[1];
    final appTableKey = parts[2];
    if (appIds.isNotEmpty && !appIds.contains(appId)) return [];

    final dbTableId = resolver.resolveTable(appId, appTableKey);
    if (dbTableId == null) return [];

    return [dbTableId];
  }

  /// Resolves a single segment — either a plain DB id or app-scoped key.
  /// [isTable] true → resolves as table id, false → resolves as column key.
  /// [appTableKey] required when resolving a column (to look up in the right table binding).
  String? _resolveSegment(
    String value,
    List<String> appIds,
    AppKeyResolver resolver, {
    required bool isTable,
    String? appTableKey,
  }) {
    if (!value.startsWith('app:')) return value; // plain DB id, pass through

    final parts = value.split(':');
    if (parts.length < 3) return null;

    final appId = parts[1];
    final key = parts[2];

    if (appIds.isNotEmpty && !appIds.contains(appId)) return null;

    if (isTable) return resolver.resolveTable(appId, key);

    // Column — need the table key to find the right binding
    final tKey = appTableKey ?? key;
    return resolver.resolveColumn(appId, tKey, key);
  }

  /// Extracts the appTableKey from an app-scoped table value like 'app:finaxt:loans'
  String? _appTableKey(String tableId) {
    if (!tableId.startsWith('app:')) return null;
    final parts = tableId.split(':');
    return parts.length >= 3 ? parts[2] : null;
  }

  /// Builds the [AppKeyResolver] from the currently loaded app installs.
  /// Called once per [load] so it reflects the live binding state.
  AppKeyResolver buildAppKeyResolver() {
    final resolver = AppKeyResolver();
    for (final appInstall in Core.instance.central.container.apps) {
      final appId = appInstall.app.$id;
      for (final tableKey in appInstall.tableBindings.keys) {
        final binding = appInstall.tableBindings[tableKey];
        if (binding is! Map) continue;
        final dbTableId = binding['tableId'] as String?;
        if (dbTableId == null) continue;

        resolver.registerTable(appId, tableKey, dbTableId);

        // Every key in the binding except 'tableId' is a
        // appColumnKey → dbColumnKey mapping
        for (final bindingKey in binding.keys) {
          if (bindingKey == 'tableId') continue;
          final dbColumnKey = binding[bindingKey];
          if (dbColumnKey is String) {
            resolver.registerColumn(appId, tableKey, bindingKey, dbColumnKey);
          }
        }
      }
    }
    return resolver;
  }
}

/// What a set of permissions adds up to. Deny always wins; a permission
/// for everything in a table also covers a person's own records.
class AccessLedger {
  final Set<String> _allowed = {};
  final Set<String> _denied = {};

  /// Who gave or blocked each thing: the key, then (source, effect).
  final Map<String, List<(String, Effect)>> sources = {};

  static String keyOf(
    ResourceType type,
    String key,
    Action action,
    Scope scope,
  ) => '${type.name}:$key:${action.name}:${scope.name}';

  /// Adds [permission] for each of the ids its key stands for.
  void commit({
    required DBPermission permission,
    required Effect effect,
    required List<String> keys,
    String? source,
  }) {
    for (final key in keys) {
      final permKey = keyOf(
        permission.resourceType,
        key,
        permission.action,
        permission.scope,
      );
      if (source != null) {
        sources.putIfAbsent(permKey, () => []).add((source, effect));
      }
      if (effect == Effect.deny) {
        _denied.add(permKey);
        _allowed.remove(permKey);
      } else if (!_denied.contains(permKey)) {
        _allowed.add(permKey);
      }
    }
  }

  bool denied(ResourceType type, String key, Action action) =>
      _denied.contains(keyOf(type, key, action, Scope.global)) ||
      _denied.contains(keyOf(type, key, action, Scope.own));

  bool check(ResourceType type, String key, Action action, Scope scope) {
    // Deny wins absolutely — check both scopes
    if (denied(type, key, action)) return false;
    // Global permission satisfies both global and own checks
    if (_allowed.contains(keyOf(type, key, action, Scope.global))) return true;
    // Own-scoped permission only satisfies own checks
    return scope == Scope.own &&
        _allowed.contains(keyOf(type, key, action, Scope.own));
  }
}

// AppKeyResolver
class AppKeyResolver {
  // appId → tableKey → dbTableId
  final Map<String, Map<String, String>> _tables = {};

  // appId → tableKey → appColumnKey → dbColumnKey
  final Map<String, Map<String, Map<String, String>>> _columns = {};

  void registerTable(String appId, String tableKey, String dbTableId) {
    _tables.putIfAbsent(appId, () => {})[tableKey] = dbTableId;
  }

  void registerColumn(
    String appId,
    String tableKey,
    String appColumnKey,
    String dbColumnKey,
  ) {
    _columns
            .putIfAbsent(appId, () => {})
            .putIfAbsent(tableKey, () => {})[appColumnKey] =
        dbColumnKey;
  }

  String? resolveTable(String appId, String tableKey) =>
      _tables[appId]?[tableKey];

  String? resolveColumn(String appId, String tableKey, String appColumnKey) =>
      _columns[appId]?[tableKey]?[appColumnKey];

  /// Reverse lookup — given a DB tableId, returns the (appId, tableKey) pair.
  /// Useful in AppAccessHelper when you only have a dbTableId.
  (String, String)? reverseTable(String dbTableId) {
    for (final appId in _tables.keys) {
      for (final entry in _tables[appId]!.entries) {
        if (entry.value == dbTableId) return (appId, entry.key);
      }
    }
    return null;
  }
}
