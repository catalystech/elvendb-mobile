import 'dart:convert';

import 'package:appwrite/models.dart';
import 'package:elvendb_mobile/apis/core.dart';
import 'package:elvendb_mobile/config/environment.dart';
import 'package:elvendb_mobile/models/db.dart';

enum AppStatus { draft, published, deprecated }

enum AppPricing { free, paid, enterprise }

class I18nOption {
  String lang;
  String value;

  I18nOption({required this.lang, required this.value});

  Map<String, dynamic> toJson() => {'lang': lang, 'value': value};

  @override
  String toString() => jsonEncode(toJson());

  factory I18nOption.fromJson(Map<String, dynamic> map) =>
      I18nOption(lang: map['lang'], value: map['value']);

  factory I18nOption.fromString(String string) =>
      I18nOption.fromJson(jsonDecode(string));
}

class AppTable {
  String key;
  bool required;

  /// One table for every app that names it: on install, if another
  /// installed app already has a table with this key, this app binds to
  /// that table and only adds the columns it is missing (employees, shared
  /// by Finaxt, HR and Projects).
  bool shared;
  List<I18nOption> label;
  List<I18nOption> description;
  List<AppTableColumn> columns;

  // Customizations
  List<String> displayNames;
  Map<String, dynamic> layout;

  AppTableColumn getColumn(String key) =>
      columns.firstWhere((x) => x.key == key);

  AppTable({
    required this.key,
    this.required = true,
    this.shared = false,
    this.label = const [],
    this.description = const [],
    required this.columns,
    this.layout = const {},
    this.displayNames = const [],
  });

  factory AppTable.fromJson(Map<String, dynamic> map) {
    return AppTable(
      key: map['key'],
      required: map['required'] ?? true,
      shared: map['shared'] ?? false,
      label: (map['label'] as List).map((x) {
        final data = Map<String, dynamic>.from(x);
        return I18nOption(lang: data['lang'], value: data['value']);
      }).toList(),
      layout: map['layout'] ?? {},
      displayNames: List<String>.from((map['displayNames'] ?? [])),
      description: (map['description'] as List).map((x) {
        final data = Map<String, dynamic>.from(x);
        return I18nOption(lang: data['lang'], value: data['value']);
      }).toList(),
      columns: (map['columns'] as List).map((x) {
        final data = Map<String, dynamic>.from(x);
        return AppTableColumn.fromJson(data);
      }).toList(),
    );
  }

  Map<String, dynamic> toJson() => {
    'key': key,
    'required': required,
    if (shared) 'shared': true,
    'label': label.map((x) => x.toJson()).toList(),
    'description': description.map((x) => x.toJson()).toList(),
    'columns': columns.map((x) => x.toJson()).toList(),
    'layout': layout,
    'displayNames': displayNames,
  };

  @override
  String toString() => jsonEncode(toJson());
}

class AppBucket {
  String uid;
  String? parent;
  List<I18nOption> label;
  AppBucket? parentBucket;
  List<AppBucket>? folders;

  AppBucket({required this.uid, required this.label, this.parent});

  factory AppBucket.fromJson(Map<String, dynamic> map) {
    return AppBucket(
      uid: map['uid'],
      parent: map['parent'],
      label: (map['label'] as List).map((x) {
        final data = Map<String, dynamic>.from(x);
        return I18nOption(lang: data['lang'], value: data['value']);
      }).toList(),
    );
  }

  Map<String, dynamic> toJson() => {
    'uid': uid,
    'parent': parent,
    'label': label.map((x) => x.toJson()).toList(),
  };

  String get i18nLabel =>
      Core.instance.deploy.localize(label, Core.instance.locale.languageCode);

  @override
  String toString() => jsonEncode(toJson());
}

class AppTableColumn {
  String key;
  ColumnType type;
  List<I18nOption> label;
  List<I18nOption> description;

  bool required;
  bool array;
  dynamic defaultValue;
  AppTableColumnMeta? meta;

  AppTableColumn({
    required this.key,
    this.type = ColumnType.string,
    this.label = const [],
    this.description = const [],
    this.required = false,
    this.array = false,
    this.defaultValue,
    this.meta,
  });

  factory AppTableColumn.fromJson(Map<String, dynamic> map) {
    AppTableColumn col = AppTableColumn(
      key: map['key'],
      type: ColumnType.values.firstWhere((x) => x.name == map['type']),
      required: map['required'] ?? false,
      array: map['array'] ?? false,
      defaultValue: map['defaultValue'],
      meta: map['meta'] != null
          ? AppTableColumnMeta.fromJson(map['type'], map['meta'])
          : null,
      description:
          (map['description'] as List?)?.map((x) {
            final data = Map<String, dynamic>.from(x);
            return I18nOption(lang: data['lang'], value: data['value']);
          }).toList() ??
          [I18nOption(lang: 'en', value: '')],
      label: (map['label'] as List).map((x) {
        final data = Map<String, dynamic>.from(x);
        return I18nOption(lang: data['lang'], value: data['value']);
      }).toList(),
    );
    if (col.meta?.isPhone == true) {
      col.type = ColumnType.phone;
    }
    return col;
  }

  Map<String, dynamic> toJson() => {
    'key': key,
    'type': type == ColumnType.phone ? 'string' : type.name,
    'label': label.map((x) => x.toJson()).toList(),
    'required': required,
    'array': array,
    'description': description.map((x) => x.toJson()).toList(),
    if (defaultValue != null) 'defaultValue': defaultValue,
    if (meta != null) 'meta': meta!.toJson(),
  };
}

/// Holds type-specific column details so AppTableColumn stays clean
/// but carues everything needed to construct a real DBColumn.
class AppTableColumnMeta {
  // string
  int? size;
  bool? isFile;
  bool? isPhone;
  bool? encrypt;
  bool? isTextField;
  String? bucket;

  // enum
  List<String>? elements;

  // int and double
  double? min;
  double? max;

  // Currency
  int? minorUnitsPerMajor;
  String? currencyCode;

  // String & enum
  List<AppColumnOption>? options;

  // text holding the id of a row of this app table (its key): shown as
  // a picker. For a table pointing at itself, which cannot be a relation.
  String? rowOf;

  // relation
  String? relatedTable;
  RelationType? relationType;
  OnDelete? onDelete;
  bool? twoWay;
  String? twoWayKey;

  // datetime
  DateTimeMode? dateTimeMode;

  AppTableColumnMeta({
    this.min,
    this.max,
    this.size,
    this.isFile,
    this.bucket,
    this.isPhone,
    this.encrypt,
    this.isTextField,
    this.elements,
    this.options,
    this.rowOf,
    this.relatedTable,
    this.relationType,
    this.onDelete,
    this.twoWay,
    this.twoWayKey,
    this.dateTimeMode,
    this.currencyCode,
    this.minorUnitsPerMajor,
  });

  factory AppTableColumnMeta.fromJson(String type, Map<String, dynamic> map) {
    return AppTableColumnMeta(
      size: map['size'],
      bucket: map['bucket'],
      isFile: map['isFile'] ?? false,
      isPhone: map['isPhone'] ?? false,
      encrypt: map['encrypt'] ?? false,
      isTextField: map['isTextField'] ?? false,
      elements: map['elements'] != null
          ? List<String>.from(map['elements'])
          : null,
      rowOf: map['rowOf'],
      relatedTable: map['relatedTable'],
      relationType: map['relationType'] != null
          ? RelationType.values.byName(map['relationType'])
          : null,
      onDelete: map['onDelete'] != null
          ? OnDelete.values.byName(map['onDelete'])
          : null,
      currencyCode: map['currencyCode'],
      minorUnitsPerMajor: map['minorUnitsPerMajor'],
      options: map['options'] != null
          ? (map['options'] as List)
                .map(
                  (x) => AppColumnOption.fromJson(Map<String, dynamic>.from(x)),
                )
                .toList()
          : null,
      twoWay: map['twoWay'],
      twoWayKey: map['twoWayKey'],
      dateTimeMode: map['dateTimeMode'] != null
          ? DateTimeMode.values.byName(map['dateTimeMode'])
          : null,
      min: map['min'] != null ? double.parse(map['min'].toString()) : null,
      max: map['max'] != null ? double.parse(map['max'].toString()) : null,
    );
  }

  Map<String, dynamic> toJson() => {
    if (min != null) 'min': min,
    if (max != null) 'max': max,
    if (size != null) 'size': size,
    if (bucket != null) 'bucket': bucket,
    if (isFile != null) 'isFile': isFile,
    if (isPhone != null) 'isPhone': isPhone,
    if (encrypt != null) 'encrypt': encrypt,
    if (isTextField != null) 'isTextField': isTextField,
    if (elements != null) 'elements': elements,
    if (rowOf != null) 'rowOf': rowOf,
    if (relatedTable != null) 'relatedTable': relatedTable,
    if (relationType != null) 'relationType': relationType!.name,
    if (onDelete != null) 'onDelete': onDelete!.name,
    if (twoWay != null) 'twoWay': twoWay,
    if (twoWayKey != null) 'twoWayKey': twoWayKey,
    if (dateTimeMode != null) 'dateTimeMode': dateTimeMode!.name,
    if (currencyCode != null) 'currencyCode': currencyCode,
    if (minorUnitsPerMajor != null) 'minorUnitsPerMajor': minorUnitsPerMajor,
    if (options != null)
      'options': options!
          .map((x) => {'element': x.element, 'label': x.label})
          .toList(),
  };
}

class AppColumnOption {
  String element;
  List<I18nOption> label;

  AppColumnOption({required this.element, required this.label});

  factory AppColumnOption.fromJson(Map<String, dynamic> map) => AppColumnOption(
    element: map['element'].toString(),
    label: (map['label'] as List).map((x) {
      final data = Map<String, dynamic>.from(x);
      return I18nOption(lang: data['lang'], value: data['value']);
    }).toList(),
  );

  Map<String, dynamic> toJson() => {
    'element': element,
    'label': label.map((x) => x.toJson()).toList(),
  };
}

class AppFunction {
  String key;
  String type;
  List<String>? tables;
  String version;
  String? schedule;

  AppFunction({
    required this.key,
    required this.type,
    this.schedule,
    this.tables,
    required this.version,
  });

  factory AppFunction.fromJson(Map<String, dynamic> map) => AppFunction(
    key: map['key'],
    type: map['type'],
    version: map['version'],
    schedule: map['schedule'],
    tables: map['tables'] != null ? List<String>.from(map['tables']) : null,
  );

  Map<String, dynamic> toJson() => {
    'key': key,
    'type': type,
    'version': version,
    if (tables != null) 'tables': tables,
    if (schedule != null) 'schedule': schedule,
  };

  @override
  String toString() => jsonEncode(toJson());
}

class App {
  String $id;
  int installs;
  String version;
  String category;
  AppStatus status;
  String? appIcon;
  List<String> tags;
  AppPricing pricing;

  /// The monthly fee for the app's licence, in hundredths of
  /// [licenseCurrency] (USD when null). A workspace's first app is free;
  /// each further one is charged this. 0: no fee.
  int licenseFee;
  String? licenseCurrency;

  /// Whether the apps table has the licence columns (they came with the
  /// row). Without them the fee is not written, so saving still works.
  bool hasLicenseColumns;
  List<AppTable> tables;
  List<AppBucket> buckets;
  Map<String, dynamic> ui;
  List<AppFunction> functions;
  List<I18nOption> name;
  Map<String, dynamic> capabilities;
  List<I18nOption> description;
  Map<String, dynamic> engineCompatibility;

  String get appIconUrl => Environment.toUri(Environment.core, appIcon!);

  AppTable getTable(String key) => tables.firstWhere((x) => x.key == key);

  App({
    required this.$id,
    required this.installs,
    this.pricing = AppPricing.enterprise,
    this.licenseFee = 0,
    this.licenseCurrency,
    this.hasLicenseColumns = false,
    required this.category,
    required this.status,
    required this.tables,
    required this.buckets,
    required this.capabilities,
    required this.description,
    required this.engineCompatibility,
    required this.functions,
    required this.name,
    required this.tags,
    required this.ui,
    required this.version,
    this.appIcon,
  });

  /// The oldest ElvenDB that can run the app ('5.0.0'); null when it runs
  /// on any.
  String? get minEngineVersion {
    final v = engineCompatibility['minEngineVersion'];
    return v is String && v.trim().isNotEmpty ? v.trim() : null;
  }

  /// Whether the app needs a newer ElvenDB than [engine] (this one).
  bool needsNewerEngine([String engine = Environment.version]) {
    final min = minEngineVersion;
    return min != null && compareVersions(min, engine) > 0;
  }

  /// Compares dotted versions number by number ('5.0.10' > '5.0.9');
  /// missing parts count as 0 and anything after '+' or '-' is ignored.
  static int compareVersions(String a, String b) {
    List<int> parts(String v) => [
      for (final p in v.split(RegExp(r'[+-]')).first.split('.'))
        int.tryParse(p.trim()) ?? 0,
    ];
    final x = parts(a), y = parts(b);
    for (var i = 0; i < x.length || i < y.length; i++) {
      final d = (i < x.length ? x[i] : 0) - (i < y.length ? y[i] : 0);
      if (d != 0) return d.sign;
    }
    return 0;
  }

  /// A row's list of JSON texts. An import used to save a whole list as
  /// one text ('[{...}, {...}]'); such a row is read as the list it was
  /// meant to be, so the app still loads.
  static List<String> _jsonItems(Object? value) {
    final items = List<String>.from(value as List? ?? const []);
    if (items.length != 1) return items;
    try {
      final inner = jsonDecode(items.single);
      if (inner is List) return [for (final x in inner) jsonEncode(x)];
    } catch (_) {}
    return items;
  }

  factory App.fromRow(Row row) {
    final data = row.data;
    return App(
      $id: row.$id,
      installs: data['installs'],
      category: data['category'],
      appIcon: data['appIcon'],
      status: AppStatus.values.firstWhere((x) => x.name == data['status']),
      pricing: AppPricing.values.firstWhere(
        (x) => x.name == data['pricing'],
        orElse: () => AppPricing.enterprise,
      ),
      licenseFee: (data['licenseFee'] as num?)?.toInt() ?? 0,
      licenseCurrency: data['licenseCurrency'] as String?,
      hasLicenseColumns: data.containsKey('licenseFee'),
      buckets: _jsonItems(data['buckets'] ?? [])
          .map((x) => AppBucket.fromJson(jsonDecode(x)))
          .toList(),
      tables: _jsonItems(data['tables'])
          .map((x) => AppTable.fromJson(jsonDecode(x)))
          .toList(),
      capabilities: jsonDecode(data['capabilities']),
      description: _jsonItems(data['description'])
          .map((x) => I18nOption.fromString(x))
          .toList(),
      engineCompatibility: jsonDecode(data['engineCompatibility']),
      functions: _jsonItems(data['functions'])
          .map((x) => AppFunction.fromJson(jsonDecode(x)))
          .toList(),
      name: _jsonItems(data['name'])
          .map((x) => I18nOption.fromString(x))
          .toList(),
      tags: List<String>.from(data['tags']),
      ui: jsonDecode(data['ui']),
      version: data['version'],
    );
  }

  Map<String, dynamic> toJson() => {
    'category': category,
    'status': status.name,
    'appIcon': appIcon,
    'tables': tables.map((x) => x.toString()).toList(),
    'buckets': buckets.map((x) => x.toString()).toList(),
    'capabilities': jsonEncode(capabilities),
    'description': description.map((x) => x.toString()).toList(),
    'engineCompatibility': jsonEncode(engineCompatibility),
    'functions': functions.map((x) => x.toString()).toList(),
    'name': name.map((x) => x.toString()).toList(),
    'tags': tags,
    'ui': jsonEncode(ui),
    'version': version,
    'pricing': pricing.name,
    if (hasLicenseColumns || licenseFee > 0) ...{
      'licenseFee': licenseFee,
      'licenseCurrency': licenseCurrency,
    },
  };

  List<AppBucket> buildBucketTree() {
    for (final b in buckets) {
      b.folders = [];
    }
    final Map<String, AppBucket> bucketById = {
      for (final b in buckets) b.uid: b,
    };

    final List<AppBucket> roots = [];

    for (final bucket in buckets) {
      if (bucket.parent == null) {
        // TOP LEVEL BUCKET
        roots.add(bucket);
      } else {
        final parentBucket = bucketById[bucket.parent];
        if (parentBucket != null) {
          parentBucket.folders!.add(bucket);
          bucket.parentBucket = parentBucket;
        }
      }
    }

    return roots;
  }

  /// GET BUCKET BY ID
  AppBucket? getBucketById(String id) {
    AppBucket? result;

    for (final root in buckets) {
      walkTree(root, (b) {
        if (b.uid == id) {
          result = b;
        }
      });
      if (result != null) break;
    }
    return result;
  }

  /// WALK TREE
  void walkTree(AppBucket bucket, void Function(AppBucket) vist) {
    vist(bucket);
    for (final child in (bucket.folders ?? [])) {
      walkTree(child, vist);
    }
  }

  /// BUILD BUCKET PATH
  String buildFolderPath(AppBucket bucket, {String separator = '/'}) {
    final segments = <String>[];
    AppBucket? current = bucket;

    while (current != null) {
      segments.add(current.i18nLabel);
      if (current.parent != null) {
        current = current.parentBucket;
      } else {
        break;
      }
    }

    return separator + segments.reversed.join(separator);
  }
}

enum AppInstallStatus { installed, disabled, upgrading, offline }

class AppInstall {
  App app;
  String $id;
  String version;
  String clientId;
  String databaseId;
  AppInstallStatus status;
  Map<String, dynamic> tableBindings;
  Map<String, dynamic> upgradeInfo;
  Map<String, dynamic> health;
  DateTime $createdAt;
  DateTime $updatedAt;

  /// The app's licence: a month's fee in hundredths of [licenseCurrency]
  /// (0 for the workspace's free app), until when it is paid, and whether
  /// a renewal could not be paid. Set by the server.
  int licenseFee;
  String? licenseCurrency;
  DateTime? paidUntil;
  bool licenseOwed;

  /// What the workspace chose for this app (how employee numbers are
  /// given, and the like). Empty where the server has no such column.
  Map<String, dynamic> settings = {};

  AppInstall({
    required this.app,
    required this.$id,
    required this.status,
    required this.health,
    required this.version,
    required this.clientId,
    required this.databaseId,
    required this.upgradeInfo,
    required this.tableBindings,
    required this.$createdAt,
    required this.$updatedAt,
    this.licenseFee = 0,
    this.licenseCurrency,
    this.paidUntil,
    this.licenseOwed = false,
  });

  factory AppInstall.fromRow(Row row) {
    final data = row.data;
    return AppInstall(
      $id: row.$id,
      status: AppInstallStatus.values.firstWhere(
        (x) => x.name == data['status'],
      ),
      app: App.fromRow(Row.fromMap(data['app'])),
      health: jsonDecode(data['health'] ?? '{}'),
      version: data['version'],
      clientId: data['clientId'],
      databaseId: data['databaseId'],
      upgradeInfo: jsonDecode(data['upgradeInfo'] ?? '{}'),
      tableBindings: jsonDecode(data['tableBindings']),
      $createdAt: DateTime.parse(row.$createdAt),
      $updatedAt: DateTime.parse(row.$updatedAt),
      licenseFee: (data['licenseFee'] as num?)?.toInt() ?? 0,
      licenseCurrency: data['licenseCurrency'],
      paidUntil: DateTime.tryParse(data['paidUntil']?.toString() ?? ''),
      licenseOwed: data['licenseOwed'] == true,
    )..settings = _settings(data['settings']);
  }

  static Map<String, dynamic> _settings(Object? raw) {
    try {
      final got = raw is String && raw.isNotEmpty ? jsonDecode(raw) : raw;
      return got is Map ? Map<String, dynamic>.from(got) : {};
    } catch (_) {
      return {};
    }
  }

  Map<String, dynamic> toJson() => {
    'app': app.$id,
    'version': version,
    'clientId': clientId,
    'status': status.name,
    'databaseId': databaseId,
    'health': jsonEncode(health),
    'upgradeInfo': jsonEncode(upgradeInfo),
    'tableBindings': jsonEncode(tableBindings),
  };
  bool get canInstall => checkCanInstall();

  bool checkCanInstall() {
    for (final table in app.tables) {
      final bindings = tableBindings[table.key];
      if (bindings == null) {
        return false;
      }

      for (final column in table.columns) {
        if (!bindings.containsKey(column.key) || bindings[column.key] == null) {
          return false;
        }
      }
    }
    return true;
  }
}
