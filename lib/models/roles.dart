import 'package:appwrite/models.dart';

enum Scope { global, own }

enum ResourceType { table, column, action, api }

enum Action { view, create, update, delete }

enum Effect { allow, deny }

/// Role [DBRole] top level of permission tree
class DBRole {
  String $id;
  String name;
  String? description;
  List<String> apps;
  bool isSystem;
  DateTime $createdAt;
  DateTime $updatedAt;

  DBRole({
    required this.$id,
    required this.name,
    this.description,
    this.isSystem = false,
    this.apps = const [],
    required this.$createdAt,
    required this.$updatedAt,
  });

  factory DBRole.fromJson(Row row) => DBRole(
    $id: row.$id,
    name: row.data['name'],
    description: row.data['description'],
    isSystem: row.data['isSystem'] ?? false,
    apps: List<String>.from(row.data['apps']),
    $createdAt: DateTime.parse(row.$createdAt),
    $updatedAt: DateTime.parse(row.$updatedAt),
  );

  Map<String, dynamic> toJson() => {
    'name': name,
    'description': description,
    'isSystem': isSystem,
    'apps': apps,
  };
}

/// Permission [DBPermission]
class DBPermission {
  String $id;
  Scope scope;
  String label;
  Action action;
  DateTime $createdAt;
  DateTime $updatedAt;
  String? description;
  String? resourceKey;
  String? tableId;
  ResourceType resourceType;

  DBPermission({
    this.tableId,
    this.resourceKey,
    this.description,
    required this.$id,
    required this.scope,
    required this.label,
    required this.action,
    required this.$createdAt,
    required this.$updatedAt,
    required this.resourceType,
  });

  factory DBPermission.fromJson(Row row) => DBPermission(
    $id: row.$id,
    label: row.data['label'],
    tableId: row.data['tableId'],
    description: row.data['description'],
    resourceKey: row.data['resourceKey'],
    scope: Scope.values.byName(row.data['scope']),
    action: Action.values.byName(row.data['action']),
    $createdAt: DateTime.parse(row.$createdAt),
    $updatedAt: DateTime.parse(row.$updatedAt),
    resourceType: ResourceType.values.byName(row.data['resourceType']),
  );

  Map<String, dynamic> toJson() => {
    'label': label,
    'scope': scope.name,
    'tableId': tableId,
    'action': action.name,
    'resourceKey': resourceKey,
    'description': description,
    'resourceType': resourceType.name,
  };
}

/// Role Permission [DBRolePermission]
class DBRolePermission {
  String $id;
  Effect effect;
  DBPermission? permission;
  DBRole? role;
  DateTime $createdAt;
  DateTime $updatedAt;

  DBRolePermission({
    this.role,
    this.permission,
    required this.$id,
    required this.effect,
    required this.$createdAt,
    required this.$updatedAt,
  });

  factory DBRolePermission.fromJson(Row row) => DBRolePermission(
    $id: row.$id,
    effect: Effect.values.byName(row.data['effect']),
    $createdAt: DateTime.parse(row.$createdAt),
    $updatedAt: DateTime.parse(row.$updatedAt),
    role: row.data['role'] != null
        ? DBRole.fromJson(Row.fromMap(row.data['role']))
        : null,
    permission: row.data['permission'] != null
        ? DBPermission.fromJson(Row.fromMap(row.data['permission']))
        : null,
  );

  Map<String, dynamic> toJson() => {
    'effect': effect.name,
    'role': role!.$id,
    'permission': permission!.$id,
  };
}

/// User Roles [DBUserRole]
class DBUserRole {
  String $id;
  String? app;
  String grantedBy;
  String? user;
  DBRole? role;
  DBPermission? permission;
  DateTime? expiresAt;
  DateTime $createdAt;
  DateTime $updatedAt;
  Effect? effect;

  DBUserRole({
    this.app,
    this.role,
    this.user,
    this.effect,
    this.expiresAt,
    this.permission,
    required this.$id,
    required this.grantedBy,
    required this.$createdAt,
    required this.$updatedAt,
  });

  factory DBUserRole.fromJson(Row row) => DBUserRole(
    $id: row.$id,
    app: row.data['app'],
    user: row.data['user'],
    grantedBy: row.data['grantedBy'],
    $createdAt: DateTime.parse(row.$createdAt),
    $updatedAt: DateTime.parse(row.$updatedAt),
    role: row.data['role'] != null
        ? DBRole.fromJson(Row.fromMap(row.data['role']))
        : null,
    permission: row.data['permission'] != null
        ? DBPermission.fromJson(Row.fromMap(row.data['permission']))
        : null,
    expiresAt: row.data['expiresAt'] != null
        ? DateTime.parse(row.data['expiresAt'])
        : null,
    effect: row.data['effect'] != null
        ? Effect.values.byName(row.data['effect'])
        : null,
  );

  Map<String, dynamic> toJson() => {
    'app': app,
    'user': user,
    'grantedBy': grantedBy,
    if (role != null) 'role': role!.$id,
    if (permission != null) 'permission': permission!.$id,
    if (effect != null) 'effect': effect!.name,
    if (expiresAt != null) 'expiresAt': expiresAt!.toIso8601String(),
  };
}
