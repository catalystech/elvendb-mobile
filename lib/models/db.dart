import 'dart:convert';

import 'package:flutter/foundation.dart' show debugPrint;
import 'package:intl/intl.dart' show NumberFormat;

/// Column Type
enum ColumnType {
  mediumtext,
  longtext,
  varchar,
  relation,
  currency,
  datetime,
  boolean,
  polygon,
  country,
  integer,
  double,
  string,
  phone,
  email,
  point,
  text,
  line,
  xnum,
  url,
  ip,
}

/// Column Status
enum ColumnStatus { processing, available, deleting, stuck, failed }

/// Relationship Type
enum RelationType { oneToOne, oneToMany, manyToOne, manyToMany }

/// On Delete
enum OnDelete { restrict, cascade, setNull }

/// Side
enum Side { parent, child }

class ClientDB {
  int total;
  List<DBTable> tables;

  ClientDB({required this.total, required this.tables});

  factory ClientDB.fromJson(Map<String, dynamic> map) {
    List ts = (map['tables'] as List?) ?? [];
    List customizations = (map['customizations'] as List?) ?? [];
    return ClientDB(
      total: map['total'] ?? 0,
      tables: [
        for (final t in ts)
          // A table that cannot be read is left out, not allowed to take
          // the whole workspace down with it.
          ?_table(t, customizations),
      ],
    );
  }
}

/// Table
DBTable? _table(dynamic t, List customizations) {
  try {
    final i = customizations.indexWhere((x) => x['table'] == t['\$id']);
    final Map<String, dynamic> customization = i > -1
        ? Map<String, dynamic>.from(customizations[i])
        : {};
    return DBTable.fromJson(
      Map<String, dynamic>.from(t),
      customization: customization,
    );
  } catch (e) {
    debugPrint('[ClientDB] Skipped table ${t is Map ? t['\$id'] : t}: $e');
    return null;
  }
}

class DBTable {
  String $id;
  String name;
  bool enabled;
  bool rowSecurity;
  String databaseId;
  DateTime createdAt;
  DateTime updatedAt;
  List<DBColumn> columns;
  List<DBIndex> indexes;
  List<String> permissions;
  List<String>? displayName;
  Map<String, dynamic> layout;
  String? separator;

  DBColumn getColumnByKey(String key) {
    return columns.firstWhere((x) => x.key == key);
  }

  /// What to put in Query.select for [key]: `key.*` for a relationship
  /// column (its related row), `key` otherwise. Appwrite refuses nested
  /// selects on plain columns ("Cannot select nested attribute").
  String selectKey(String key) =>
      columns.any((c) => c.key == key && c is ColumnRelationship)
      ? '$key.*'
      : key;

  DBTable({
    required this.$id,
    required this.name,
    required this.enabled,
    required this.columns,
    required this.indexes,
    required this.createdAt,
    required this.updatedAt,
    required this.databaseId,
    required this.rowSecurity,
    required this.permissions,
    this.layout = const {},
    this.separator = ' ',
  });

  factory DBTable.fromJson(
    Map<String, dynamic> map, {
    Map<String, dynamic>? customization,
  }) {
    List<Map<String, dynamic>> cls = [];

    if (customization != null) {
      List<dynamic> columnStrings = customization['columns'] ?? const [];
      cls = columnStrings.map((col) {
        var decoded = jsonDecode(col);
        if (decoded is String) {
          decoded = jsonDecode(decoded);
        }
        return decoded as Map<String, dynamic>;
      }).toList();
    }

    final tb = DBTable(
      $id: map['\$id'],
      name: map['name'],
      enabled: map['enabled'],
      columns:
          (map['columns'] as List?)?.map((c) {
            return DBColumn.fromJson(
              c,
              customization: cls.firstWhere(
                (x) => x['key'] == c['key'],
                orElse: () => Map<String, dynamic>.from({}),
              ),
            );
          }).toList() ??
          [],
      indexes:
          (map['indexes'] as List?)?.map((i) => DBIndex.fromJson(i)).toList() ??
          [],
      separator: customization?['separator'] ?? ' ',
      createdAt: DateTime.parse(map['\$createdAt']),
      updatedAt: DateTime.parse(map['\$updatedAt']),
      databaseId: map['databaseId'],
      rowSecurity: map['rowSecurity'],
      permissions: List<String>.from(map['\$permissions'] ?? []),
    );

    tb.displayName = List<String>.from(customization?['displayNames'] ?? []);

    try {
      if (customization?['layout'] != null) {
        var decoded = jsonDecode(customization?['layout']);
        if (decoded is String) {
          decoded = jsonDecode(decoded);
        }
        tb.layout = Map<String, dynamic>.from(decoded);
      }
    } catch (_) {}

    return tb;
  }
}

class ColumnOption<T> {
  T element;
  String label;

  ColumnOption({required this.element, required this.label});
}

/// Base DBColumn
abstract class DBColumn<T> {
  String key;
  bool array;
  bool required;
  ColumnType type;
  ColumnStatus status;
  T? defaultValue;
  String? error;
  String? label;
  DateTime createdAt;
  DateTime updatedAt;
  List<ColumnOption<T>>? options;
  bool? isFile;
  String? bucket;
  String? description;
  bool isPhone;

  /// For a text column that holds the id of a row: the table that row is
  /// in. The row page then offers a picker and shows the row's name in
  /// place of its id. Used where a real link is not possible, such as a
  /// table pointing at itself (an employee's manager, a task's parent).
  String? rowOf;

  String getValue(T elm) {
    return options!.firstWhere((x) => x.element == elm).label;
  }

  DBColumn({
    required this.key,
    required this.array,
    required this.required,
    required this.type,
    required this.status,
    required this.createdAt,
    required this.updatedAt,
    this.defaultValue,
    this.error,
    this.label,
    this.bucket,
    this.isFile,
    this.options,
    this.isPhone = false,
    this.description,
  });

  static DBColumn fromJson(
    Map<String, dynamic> map, {
    Map<String, dynamic>? customization,
  }) {
    final column = _parse(map, customization: customization);
    final rowOf = customization?['rowOf'];
    if (column is ColumnString && rowOf is String && rowOf.isNotEmpty) {
      column.rowOf = rowOf;
    }
    return column;
  }

  static DBColumn _parse(
    Map<String, dynamic> map, {
    Map<String, dynamic>? customization,
  }) {
    final typeStr = map['type'] as String;
    final common = {
      'key': map['key'],
      'array': map['array'] ?? false,
      'required': map['required'] ?? false,
      'status': ColumnStatus.values.byName(map['status']),
      'createdAt': DateTime.parse(map['\$createdAt']),
      'updatedAt': DateTime.parse(map['\$updatedAt']),
      'defaultValue': map['default'],
      'error': map['error'],
      'label': customization?['label'],
      'isFile': customization?['isFile'],
      'bucket': customization?['bucket'],
      'options': customization?['options'],
      'isTextField': customization?['isTextField'],
      'maxLines': customization?['maxLines'],
      'description': customization?['description'],
      'mode': customization?['mode'],
      'isPhone': customization?['isPhone'] ?? false,
      'isCurrency': customization?['isCurrency'] ?? false,
      'isCountry': customization?['isCountry'] ?? false,
    };

    switch (typeStr) {
      case 'string':
        if (map['format'] == 'email') {
          return ColumnEmail(
            key: common['key'],
            array: common['array'],
            required: common['required'],
            status: common['status'],
            createdAt: common['createdAt'],
            updatedAt: common['updatedAt'],
            defaultValue: common['defaultValue'],
            error: common['error'],
            label: common['label'],
            description: common['description'],
            options:
                (common['options'] as List?)
                    ?.map(
                      (x) => ColumnOption<String>(
                        element: x['element'],
                        label: x['label'].toString(),
                      ),
                    )
                    .toList() ??
                [],
          );
        }
        if (common['isCountry'] == true) {
          return ColumnCountry(
            key: common['key'],
            array: common['array'],
            required: common['required'],
            status: common['status'],
            createdAt: common['createdAt'],
            updatedAt: common['updatedAt'],
            defaultValue: common['defaultValue'],
            error: common['error'],
            label: common['label'],
            description: common['description'],
          );
        }
        if (common['isPhone']) {
          return ColumnPhone(
            key: common['key'],
            array: common['array'],
            label: common['label'],
            required: common['required'],
            status: common['status'],
            createdAt: common['createdAt'],
            updatedAt: common['updatedAt'],
            encrypt: map['encrypt'] ?? false,
          );
        }
        if (map['format'] == 'enum') {
          return ColumnEnum(
            key: common['key'],
            array: common['array'],
            required: common['required'],
            status: common['status'],
            createdAt: common['createdAt'],
            updatedAt: common['updatedAt'],
            elements: List<String>.from(map['elements'] ?? []),
            defaultValue: common['defaultValue'],
            error: common['error'],
            label: common['label'],
            description: common['description'],
            options:
                (common['options'] as List?)
                    ?.map(
                      (x) => ColumnOption<String>(
                        element: x['element'],
                        label: x['label'].toString(),
                      ),
                    )
                    .toList() ??
                [],
          );
        }
        return ColumnString(
          key: common['key'],
          array: common['array'],
          required: common['required'],
          status: common['status'],
          createdAt: common['createdAt'],
          updatedAt: common['updatedAt'],
          size: map['size'] ?? 255,
          encrypt: map['encrypt'] ?? false,
          defaultValue: common['defaultValue'],
          error: common['error'],
          label: common['label'],
          description: common['description'],
          options:
              (common['options'] as List?)
                  ?.map(
                    (x) => ColumnOption<String>(
                      element: x['element'].toString(),
                      label: x['label'].toString(),
                    ),
                  )
                  .toList() ??
              [],
          isFile: common['isFile'],
          bucket: common['bucket'],
          maxLines: common['maxLines'],
          isTextField: common['isTextField'] ?? false,
        );
      case 'varchar':
        return ColumnVarchar(
          key: common['key'],
          array: common['array'],
          required: common['required'],
          status: common['status'],
          createdAt: common['createdAt'],
          updatedAt: common['updatedAt'],
          size: map['size'] ?? 255,
          encrypt: map['encrypt'] ?? false,
          defaultValue: common['defaultValue'],
          error: common['error'],
          label: common['label'],
          description: common['description'],
          options:
              (common['options'] as List?)
                  ?.map(
                    (x) => ColumnOption<String>(
                      element: x['element'].toString(),
                      label: x['label'].toString(),
                    ),
                  )
                  .toList() ??
              [],
          isFile: common['isFile'],
          bucket: common['bucket'],
          maxLines: common['maxLines'],
          isTextField: common['isTextField'] ?? false,
        );
      case 'text':
        return ColumnText(
          key: common['key'],
          array: common['array'],
          required: common['required'],
          status: common['status'],
          createdAt: common['createdAt'],
          updatedAt: common['updatedAt'],
          encrypt: map['encrypt'] ?? false,
          defaultValue: common['defaultValue'],
          error: common['error'],
          label: common['label'],
          description: common['description'],
          options:
              (common['options'] as List?)
                  ?.map(
                    (x) => ColumnOption<String>(
                      element: x['element'].toString(),
                      label: x['label'].toString(),
                    ),
                  )
                  .toList() ??
              [],
          isFile: common['isFile'],
          bucket: common['bucket'],
          maxLines: common['maxLines'],
          isTextField: common['isTextField'] ?? false,
        );
      case 'mediumtext':
        return ColumnMediumText(
          key: common['key'],
          array: common['array'],
          required: common['required'],
          status: common['status'],
          createdAt: common['createdAt'],
          updatedAt: common['updatedAt'],
          encrypt: map['encrypt'] ?? false,
          defaultValue: common['defaultValue'],
          error: common['error'],
          label: common['label'],
          description: common['description'],
          options:
              (common['options'] as List?)
                  ?.map(
                    (x) => ColumnOption<String>(
                      element: x['element'].toString(),
                      label: x['label'].toString(),
                    ),
                  )
                  .toList() ??
              [],
          maxLines: common['maxLines'],
          isTextField: common['isTextField'] ?? false,
        );
      case 'longtext':
        return ColumnLongText(
          key: common['key'],
          array: common['array'],
          required: common['required'],
          status: common['status'],
          createdAt: common['createdAt'],
          updatedAt: common['updatedAt'],
          encrypt: map['encrypt'] ?? false,
          defaultValue: common['defaultValue'],
          error: common['error'],
          label: common['label'],
          description: common['description'],
          options:
              (common['options'] as List?)
                  ?.map(
                    (x) => ColumnOption<String>(
                      element: x['element'].toString(),
                      label: x['label'].toString(),
                    ),
                  )
                  .toList() ??
              [],
          maxLines: common['maxLines'],
          isTextField: common['isTextField'] ?? false,
        );
      case 'integer':
        if (common['isCurrency'] == true) {
          return ColumnCurrency(
            key: common['key'],
            array: common['array'],
            required: common['required'],
            status: common['status'],
            createdAt: common['createdAt'],
            updatedAt: common['updatedAt'],
            description: common['description'],
            currencyCode: customization?['currencyCode'] ?? 'USD',
            minorUnitsPerMajor: customization?['minorUnitsPerMajor'] ?? 100,
            symbol: customization?['currencySymbol'],
            symbolAfter: customization?['symbolAfter'] ?? false,
            min: map['min'] != null ? int.parse(map['min'].toString()) : null,
            max: map['max'] != null ? int.parse(map['max'].toString()) : null,
            defaultValue: common['defaultValue'],
            error: common['error'],
            label: common['label'],
          );
        }
        return ColumnInteger(
          key: common['key'],
          array: common['array'],
          required: common['required'],
          status: common['status'],
          createdAt: common['createdAt'],
          updatedAt: common['updatedAt'],
          description: common['description'],
          min: map['min'] != null ? int.parse(map['min'].toString()) : null,
          max: map['max'] != null ? int.parse(map['max'].toString()) : null,
          defaultValue: common['defaultValue'],
          error: common['error'],
          label: common['label'],
          options:
              (common['options'] as List?)
                  ?.map(
                    (x) => ColumnOption<int>(
                      element: int.parse(x['element'].toString()),
                      label: x['label'].toString(),
                    ),
                  )
                  .toList() ??
              [],
        );
      case 'double':
        return ColumnFloat(
          key: common['key'],
          array: common['array'],
          required: common['required'],
          status: common['status'],
          createdAt: common['createdAt'],
          updatedAt: common['updatedAt'],
          description: common['description'],
          min: map['min'] != null ? double.parse(map['min'].toString()) : null,
          max: map['max'] != null ? double.parse(map['max'].toString()) : null,
          defaultValue: common['defaultValue'] != null
              ? double.parse(common['defaultValue'].toString())
              : null,
          error: common['error'],
          label: common['label'],
          options:
              (common['options'] as List?)
                  ?.map(
                    (x) => ColumnOption<double>(
                      element: double.parse(x['element'].toString()),
                      label: x['label'].toString(),
                    ),
                  )
                  .toList() ??
              [],
        );

      case 'boolean':
        return ColumnBoolean(
          key: common['key'],
          array: common['array'],
          required: common['required'],
          status: common['status'],
          createdAt: common['createdAt'],
          updatedAt: common['updatedAt'],
          description: common['description'],
          defaultValue: common['defaultValue'],
          error: common['error'],
          label: common['label'],
        );

      case 'relationship':
        return ColumnRelationship(
          key: common['key'],
          array: common['array'],
          status: common['status'],
          createdAt: common['createdAt'],
          updatedAt: common['updatedAt'],
          description: common['description'],
          relatedTable: map['relatedTable'] ?? '',
          side: Side.values.byName(map['side'] ?? 'parent'),
          relationType: RelationType.values.byName(
            map['relationType'] ?? 'oneToOne',
          ),
          onDelete: OnDelete.values.byName(map['onDelete'] ?? 'setNull'),
          twoWay: map['twoWay'] ?? false,
          twoWayKey: map['twoWayKey'],
          error: common['error'],
          label: common['label'],
        );

      case 'datetime':
        return ColumnDateTime(
          key: common['key'],
          array: common['array'],
          required: common['required'],
          status: common['status'],
          createdAt: common['createdAt'],
          updatedAt: common['updatedAt'],
          error: common['error'],
          label: common['label'],
          description: common['description'],
          mode: common['mode'] != null
              ? DateTimeMode.values.firstWhere((x) => x.name == common['mode'])
              : DateTimeMode.datetime,
          options:
              (common['options'] as List?)
                  ?.map(
                    (x) => ColumnOption<DateTime>(
                      element: DateTime.parse(x['element'].toString()),
                      label: x['label'].toString(),
                    ),
                  )
                  .toList() ??
              [],
        );

      default:
        // Fallback for types not explicitly handled yet
        return ColumnString(
          key: common['key'],
          array: common['array'],
          required: common['required'],
          status: common['status'],
          createdAt: common['createdAt'],
          updatedAt: common['updatedAt'],
          size: 255,
          encrypt: false,
          description: common['description'],
          label: common['label'],
          options:
              (common['options'] as List?)
                  ?.map(
                    (x) => ColumnOption<String>(
                      element: x['element'].toString(),
                      label: x['label'].toString(),
                    ),
                  )
                  .toList() ??
              [],
          isFile: common['isFile'],
          bucket: common['bucket'],
          isTextField: common['isTextField'] ?? false,
          maxLines: common['maxLines'],
        );
    }
  }

  Map<String, dynamic> toJson() => {
    'key': key,
    'array': array,
    'required': required,
    'default': required ? null : defaultValue,
  };

  String toCustomization() => json.encode({
    'key': key,
    'label': label,
    'isPhone': isPhone,
    'description': description,
    if (rowOf != null) 'rowOf': rowOf,
    if (isFile == true) 'isFile': true,
    if (isFile == true) 'bucket': bucket,
    if (options != null)
      'options': options!
          .map((x) => {'element': x.element, 'label': x.label})
          .toList(),
  });

  Map<String, dynamic> toPayload() => {'type': type.name, 'payload': toJson()};
}

/// Column Boolean
class ColumnBoolean extends DBColumn<bool> {
  ColumnBoolean({
    required super.key,
    required super.array,
    required super.required,
    required super.status,
    required super.createdAt,
    required super.updatedAt,
    super.defaultValue,
    super.error,
    super.label,
    super.options,
    super.description,
  }) : super(type: ColumnType.boolean);
}

/// Column Integer
class ColumnInteger extends DBColumn<int> {
  int? min;
  int? max;

  ColumnInteger({
    required super.key,
    required super.array,
    required super.required,
    required super.status,
    required super.createdAt,
    required super.updatedAt,
    this.min,
    this.max,
    super.defaultValue,
    super.error,
    super.label,
    super.options,
    super.description,
  }) : super(type: ColumnType.integer);

  @override
  Map<String, dynamic> toJson() {
    Map<String, dynamic> data = super.toJson();
    data['min'] = min;
    data['max'] = max;
    return data;
  }
}

/// Column Currency
/// Values are stiored as integers in the smallest currency unit
/// (e.g. cents for USD/EUR, fen for CNY). The [minorUnitsPerMajor]
/// factor (default 100) is used to convert to/from the display value.
class ColumnCurrency extends DBColumn<int> {
  int? min;
  int? max;

  /// ISO 417 currency code, e.g "USD", "CNY", "UGX".
  String currencyCode;

  /// How many minor units make one major unit (100 for most currencies,
  /// 1000 for KWD/BHD, 1 for JPY, etc.)
  int minorUnitsPerMajor;

  /// Shown with amounts, e.g. "UGX", "Shs", "/=". Empty or null = the
  /// currency's own sign ("\$" for USD, "¥" for CNY) or else its code.
  String? symbol;

  /// The symbol after the amount ("500 /=") rather than before ("UGX 500").
  bool symbolAfter;

  ColumnCurrency({
    required super.key,
    required super.array,
    required super.required,
    required super.status,
    required super.createdAt,
    required super.updatedAt,
    this.min,
    this.max,
    this.currencyCode = 'USD',
    this.minorUnitsPerMajor = 100,
    this.symbol,
    this.symbolAfter = false,
    super.defaultValue,
    super.error,
    super.label,
    super.options,
    super.description,
  }) : super(type: ColumnType.currency);

  /// Convert a raw DB integer value (minor units) to the display double
  double toDisplay(int minorUnits) => minorUnits / minorUnitsPerMajor;

  /// The symbol amounts show with: the chosen one, or the currency's own.
  String get sign {
    final own = symbol?.trim() ?? '';
    if (own.isNotEmpty) return own;
    try {
      return NumberFormat.simpleCurrency(name: currencyCode).currencySymbol;
    } catch (_) {
      return currencyCode;
    }
  }

  /// [amount] with the symbol on its side. Words and longer symbols get a
  /// space ("UGX 500", "500 /="); single signs don't ("\$500").
  String withSign(String amount) {
    final s = sign;
    if (amount.isEmpty || s.isEmpty) return amount;
    final gap = s.runes.length > 1 ? ' ' : '';
    return symbolAfter ? '$amount$gap$s' : '$s$gap$amount';
  }

  /// Convert a user-entered display value to the integer stored in the DB.
  int toStorage(double displayValue) =>
      (displayValue * minorUnitsPerMajor).round();

  @override
  Map<String, dynamic> toJson() {
    Map<String, dynamic> data = super.toJson();
    data['min'] = min;
    data['max'] = max;
    return data;
  }

  /// The DB payload type is 'integer' - currency is a UI-layer concept.
  @override
  Map<String, dynamic> toPayload() => {
    'type': ColumnType.integer.name,
    'payload': toJson(),
  };

  @override
  String toCustomization() => json.encode({
    'key': key,
    'label': label,
    'isCurrency': true,
    'currencyCode': currencyCode,
    'minorUnitsPerMajor': minorUnitsPerMajor,
    if (symbol?.trim().isNotEmpty == true) 'currencySymbol': symbol!.trim(),
    if (symbolAfter) 'symbolAfter': true,
    'description': description,
    if (options != null)
      'options': options!
          .map((x) => {'element': x.element, 'label': x.label})
          .toList(),
  });
}

/// Column Float (Double)
class ColumnFloat extends DBColumn<double> {
  double? min;
  double? max;

  ColumnFloat({
    required super.key,
    required super.array,
    required super.required,
    required super.status,
    required super.createdAt,
    required super.updatedAt,
    this.min,
    this.max,
    super.defaultValue,
    super.error,
    super.label,
    super.options,
    super.description,
  }) : super(type: ColumnType.double);

  @override
  Map<String, dynamic> toJson() {
    Map<String, dynamic> data = super.toJson();
    data['min'] = min;
    data['max'] = max;
    return data;
  }
}

/// Column Phone
class ColumnPhone extends DBColumn<String> {
  String format;
  int size;
  bool encrypt;

  ColumnPhone({
    required super.key,
    required super.array,
    required super.required,
    required super.status,
    required super.createdAt,
    required super.updatedAt,
    this.encrypt = false,
    this.size = 150,
    this.format = 'phone',
    super.defaultValue,
    super.error,
    super.label,
    super.options,
    super.description,
    super.isPhone = true,
  }) : super(type: ColumnType.phone);

  @override
  Map<String, dynamic> toJson() {
    Map<String, dynamic> data = super.toJson();
    data['size'] = size;
    data['encrypt'] = encrypt;
    return data;
  }

  @override
  Map<String, dynamic> toPayload() => {
    'type': ColumnType.string.name,
    'payload': toJson(),
  };
}

/// Column Email
class ColumnEmail extends DBColumn<String> {
  String format;

  ColumnEmail({
    required super.key,
    required super.array,
    required super.required,
    required super.status,
    required super.createdAt,
    required super.updatedAt,
    this.format = 'email',
    super.defaultValue,
    super.error,
    super.label,
    super.options,
    super.description,
  }) : super(type: ColumnType.email);
}

/// Column Country
class ColumnCountry extends DBColumn<String> {
  int size;

  ColumnCountry({
    required super.key,
    required super.array,
    required super.required,
    required super.status,
    required super.createdAt,
    required super.updatedAt,
    super.defaultValue,
    super.error,
    super.label,
    this.size = 150,
    super.description,
  }) : super(type: ColumnType.country);

  @override
  Map<String, dynamic> toJson() {
    Map<String, dynamic> data = super.toJson();
    data['size'] = size;
    return data;
  }

  @override
  Map<String, dynamic> toPayload() => {
    'type': ColumnType.string.name,
    'payload': toJson(),
  };

  @override
  String toCustomization() => json.encode({
    'key': key,
    'label': label,
    'isCountry': true,
    'description': description,
  });
}

/// Column Enum
class ColumnEnum extends DBColumn<String> {
  String format;
  List<String> elements;

  ColumnEnum({
    required super.key,
    required super.array,
    required super.required,
    required super.status,
    required super.createdAt,
    required super.updatedAt,
    required this.elements,
    this.format = 'enum',
    super.defaultValue,
    super.error,
    super.label,
    super.options,
    super.description,
  }) : super(type: ColumnType.xnum);

  @override
  Map<String, dynamic> toJson() {
    Map<String, dynamic> data = super.toJson();
    data['elements'] = elements;
    return data;
  }
}

/// Column Url
class ColumnUrl extends DBColumn<String> {
  String format;

  ColumnUrl({
    required super.key,
    required super.array,
    required super.required,
    required super.status,
    required super.createdAt,
    required super.updatedAt,
    this.format = 'url',
    super.defaultValue,
    super.error,
    super.label,
    super.options,
    super.description,
  }) : super(type: ColumnType.url);
}

/// Column Ip
class ColumnIp extends DBColumn<String> {
  String format;

  ColumnIp({
    required super.key,
    required super.array,
    required super.required,
    required super.status,
    required super.createdAt,
    required super.updatedAt,
    this.format = 'ip',
    super.defaultValue,
    super.error,
    super.label,
    super.options,
    super.description,
  }) : super(type: ColumnType.ip);
}

/// DateTime Mode
enum DateTimeMode { datetime, date, time }

/// Column DateTime
class ColumnDateTime extends DBColumn<DateTime> {
  String format;
  DateTimeMode mode;

  ColumnDateTime({
    required super.key,
    required super.array,
    required super.required,
    required super.status,
    required super.createdAt,
    required super.updatedAt,
    this.mode = DateTimeMode.datetime,
    this.format = 'datetime',
    super.defaultValue,
    super.error,
    super.label,
    super.options,
    super.description,
  }) : super(type: ColumnType.datetime);

  @override
  Map<String, dynamic> toJson() {
    Map<String, dynamic> data = super.toJson();
    data['default'] = required ? null : defaultValue?.toIso8601String();
    return data;
  }

  @override
  String toCustomization() => json.encode({
    'key': key,
    'label': label,
    'mode': mode.name,
    'description': description,
  });
}

/// Column DateTime
class ColumnRelationship extends DBColumn<String> {
  Side side;
  bool twoWay;
  OnDelete onDelete;
  String? twoWayKey;
  String relatedTable;
  RelationType relationType;

  ColumnRelationship({
    this.twoWayKey,
    required this.side,
    required super.key,
    required this.twoWay,
    required super.array,
    required this.onDelete,
    required super.status,
    required super.createdAt,
    required super.updatedAt,
    required this.relatedTable,
    required this.relationType,
    super.error,
    super.label,
    super.description,
  }) : super(type: ColumnType.relation, required: false);

  @override
  Map<String, dynamic> toJson() => {
    'key': key,
    'side': side.name,
    'twoWay': twoWay,
    'onDelete': onDelete.name,
    'twoWayKey': twoWayKey,
    'relatedTable': relatedTable,
    'relationType': relationType.name,
  };

  @override
  String toCustomization() =>
      json.encode({'key': key, 'label': label, 'description': description});
}

typedef Point = List<double>;

typedef Line = List<Point>;

typedef Polygon = List<Point>;

/// Column Point
class ColumnPoint extends DBColumn<Point> {
  ColumnPoint({
    required super.key,
    required super.array,
    required super.status,
    required super.required,
    required super.createdAt,
    required super.updatedAt,
    super.defaultValue,
    super.error,
    super.label,
    super.options,
  }) : super(type: ColumnType.point);

  @override
  String toCustomization() =>
      json.encode({'key': key, 'label': label, 'description': description});
}

/// Column Point
class ColumnLine extends DBColumn<Line> {
  ColumnLine({
    required super.key,
    required super.array,
    required super.status,
    required super.required,
    required super.createdAt,
    required super.updatedAt,
    super.defaultValue,
    super.error,
    super.label,
    super.options,
    super.description,
  }) : super(type: ColumnType.line);

  @override
  String toCustomization() =>
      json.encode({'key': key, 'label': label, 'description': description});
}

/// Column Point
class ColumnPolygon extends DBColumn<Polygon> {
  ColumnPolygon({
    required super.key,
    required super.array,
    required super.status,
    required super.required,
    required super.createdAt,
    required super.updatedAt,
    super.defaultValue,
    super.error,
    super.label,
    super.options,
    super.description,
  }) : super(type: ColumnType.polygon);

  @override
  String toCustomization() =>
      json.encode({'key': key, 'label': label, 'description': description});
}

/// Column String
class ColumnString extends DBColumn<String> {
  int size;
  bool encrypt;

  int? maxLines;
  bool isTextField;

  ColumnString({
    required this.size,
    required super.key,
    required super.array,
    required this.encrypt,
    required super.status,
    required super.required,
    required super.createdAt,
    required super.updatedAt,
    this.isTextField = false,
    this.maxLines,
    super.defaultValue,
    super.error,
    super.label,
    super.options,
    super.bucket,
    super.isFile,
    super.description,
  }) : super(type: ColumnType.string);

  @override
  Map<String, dynamic> toJson() {
    Map<String, dynamic> data = super.toJson();
    data['size'] = encrypt && size < 150 ? 150 : size;
    data['encrypt'] = encrypt;
    return data;
  }

  @override
  String toCustomization() => json.encode({
    'key': key,
    'label': label,
    if (rowOf != null) 'rowOf': rowOf,
    if (isFile == true) 'isFile': true,
    if (isFile == true) 'bucket': bucket,
    'maxLines': maxLines,
    'isTextField': isTextField,
    'description': description,
    if (options != null)
      'options': options!
          .map((x) => {'element': x.element, 'label': x.label})
          .toList(),
  });
}

/// Column Varchar
class ColumnVarchar extends DBColumn<String> {
  int size;
  bool encrypt;

  int? maxLines;
  bool isTextField;

  ColumnVarchar({
    required this.size,
    required super.key,
    required super.array,
    required this.encrypt,
    required super.status,
    required super.required,
    required super.createdAt,
    required super.updatedAt,
    this.isTextField = false,
    this.maxLines,
    super.defaultValue,
    super.error,
    super.label,
    super.options,
    super.bucket,
    super.isFile,
    super.description,
  }) : super(type: ColumnType.varchar);

  @override
  Map<String, dynamic> toJson() {
    Map<String, dynamic> data = super.toJson();
    data['size'] = encrypt && size < 150 ? 150 : size;
    data['encrypt'] = encrypt;
    return data;
  }

  @override
  String toCustomization() => json.encode({
    'key': key,
    'label': label,
    if (rowOf != null) 'rowOf': rowOf,
    if (isFile == true) 'isFile': true,
    if (isFile == true) 'bucket': bucket,
    'maxLines': maxLines,
    'isTextField': isTextField,
    'description': description,
    if (options != null)
      'options': options!
          .map((x) => {'element': x.element, 'label': x.label})
          .toList(),
  });
}

/// Column Text
class ColumnText extends DBColumn<String> {
  bool encrypt;

  int? maxLines;
  bool isTextField;

  ColumnText({
    required super.key,
    required super.array,
    required this.encrypt,
    required super.status,
    required super.required,
    required super.createdAt,
    required super.updatedAt,
    this.isTextField = false,
    this.maxLines,
    super.defaultValue,
    super.error,
    super.label,
    super.options,
    super.bucket,
    super.isFile,
    super.description,
  }) : super(type: ColumnType.text);

  @override
  Map<String, dynamic> toJson() {
    Map<String, dynamic> data = super.toJson();
    data['encrypt'] = encrypt;
    return data;
  }

  @override
  String toCustomization() => json.encode({
    'key': key,
    'label': label,
    if (rowOf != null) 'rowOf': rowOf,
    if (isFile == true) 'isFile': true,
    if (isFile == true) 'bucket': bucket,
    'maxLines': maxLines,
    'isTextField': isTextField,
    'description': description,
    if (options != null)
      'options': options!
          .map((x) => {'element': x.element, 'label': x.label})
          .toList(),
  });
}

/// Column MediumText
class ColumnMediumText extends DBColumn<String> {
  bool encrypt;

  int? maxLines;
  bool isTextField;

  ColumnMediumText({
    required super.key,
    required super.array,
    required this.encrypt,
    required super.status,
    required super.required,
    required super.createdAt,
    required super.updatedAt,
    this.isTextField = false,
    this.maxLines,
    super.defaultValue,
    super.error,
    super.label,
    super.options,
    super.bucket,
    super.description,
  }) : super(type: ColumnType.mediumtext);

  @override
  Map<String, dynamic> toJson() {
    Map<String, dynamic> data = super.toJson();
    data['encrypt'] = encrypt;
    return data;
  }

  @override
  String toCustomization() => json.encode({
    'key': key,
    'label': label,
    'maxLines': maxLines,
    'isTextField': isTextField,
    'description': description,
    if (options != null)
      'options': options!
          .map((x) => {'element': x.element, 'label': x.label})
          .toList(),
  });
}

/// Column MediumText
class ColumnLongText extends DBColumn<String> {
  bool encrypt;

  int? maxLines;
  bool isTextField;

  ColumnLongText({
    required super.key,
    required super.array,
    required this.encrypt,
    required super.status,
    required super.required,
    required super.createdAt,
    required super.updatedAt,
    this.isTextField = false,
    this.maxLines,
    super.defaultValue,
    super.error,
    super.label,
    super.options,
    super.bucket,
    super.description,
  }) : super(type: ColumnType.longtext);

  @override
  Map<String, dynamic> toJson() {
    Map<String, dynamic> data = super.toJson();
    data['encrypt'] = encrypt;
    return data;
  }

  @override
  String toCustomization() => json.encode({
    'key': key,
    'label': label,
    'maxLines': maxLines,
    'isTextField': isTextField,
    'description': description,
    if (options != null)
      'options': options!
          .map((x) => {'element': x.element, 'label': x.label})
          .toList(),
  });
}

/// Index
class DBIndex {
  String $id;
  String key;
  String type;
  String? error;
  DateTime createdAt;
  DateTime updatedAt;
  ColumnStatus status;
  List<String> columns;
  List<int> lengths;
  List orders;

  DBIndex({
    this.error,
    required this.$id,
    required this.key,
    required this.type,
    required this.status,
    required this.columns,
    required this.orders,
    required this.lengths,
    required this.createdAt,
    required this.updatedAt,
  });

  void remove(int i) {
    columns.removeAt(i);
    orders.removeAt(i);
    lengths.removeAt(1);
  }

  void push(String column, String order, int length) {
    lengths.add(length);
    columns.add(column);
    orders.add(order);
  }

  Map<String, dynamic> toJson() => {
    'key': key,
    'type': type,
    'columns': columns,
    'lenghts': lengths,
    'orders': orders,
  };

  factory DBIndex.fromJson(Map<String, dynamic> map) {
    return DBIndex(
      $id: map['\$id'] ?? '',
      key: map['key'] ?? '',
      type: map['type'] ?? '',
      status: ColumnStatus.values.firstWhere(
        (e) => e.name == (map['status'] ?? 'processing'),
        orElse: () => ColumnStatus.failed,
      ),
      error: map['error'],
      createdAt: DateTime.parse(map['\$createdAt']),
      updatedAt: DateTime.parse(map['\$updatedAt']),
      columns: List<String>.from(map['columns'] ?? []),
      lengths: List<int>.from(map['lengths'] ?? []),
      orders: List<dynamic>.from(map['orders'] ?? []),
    );
  }
}
