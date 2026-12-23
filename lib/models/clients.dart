import 'package:intl/intl.dart';
import 'package:appwrite/models.dart';
import 'package:elvendb_mobile/apis/core.dart';
import 'package:elvendb_mobile/config/environment.dart';
import 'package:elvendb_mobile/models/app.dart';
import 'package:flutter/material.dart' show Colors, Color;

enum Cycle { monthly, annual }

enum SubscriptionStatus { active, expired, cancelled, suspended }

enum SummaryMode { monthToDate, sevenDays, thirtyDays, lastMonth, custom }

enum AiMode { all, tanka, reasoning, analyst, genius }

enum AccountStatus { active, deactivated, terminated }

/// CloudAccount [CloudAccount] registered in ElvenDB
class CloudAccount {
  String $id;
  String firstname;
  String lastname;
  String email;
  String? avatar;
  String container;
  DateTime createdAt;
  DateTime updatedAt;
  bool enableTwoFactor;
  bool enableAutoLogout;
  AccountStatus status;

  String team;

  String get avatarUrl => avatar != null
      ? Environment.toUri('core', avatar!)
      : Environment.toUri('core', 'avatar');

  String get displayName => getFormattedName();

  CloudAccount({
    this.avatar,
    required this.$id,
    this.team = 'users',
    required this.email,
    required this.firstname,
    required this.lastname,
    required this.container,
    required this.createdAt,
    required this.updatedAt,
    this.enableAutoLogout = true,
    this.enableTwoFactor = false,
    this.status = AccountStatus.active,
  });

  bool get isOverlord => team == 'overlords';

  bool get isDevAdmin => isOverlord || team == 'admins';

  bool get isAdmin => team == 'clients' || isOverlord;

  factory CloudAccount.fromRow(Row row) => CloudAccount(
    $id: row.$id,
    email: row.data['email'],
    avatar: row.data['avatar'],
    firstname: row.data['firstname'],
    lastname: row.data['lastname'],
    container: row.data['container'],
    status: AccountStatus.values.byName(row.data['status'] ?? 'active'),
    enableAutoLogout: row.data['enableAutoLogout'] ?? true,
    createdAt: DateTime.parse(row.$createdAt),
    updatedAt: DateTime.parse(row.$updatedAt),
  );

  Map<String, dynamic> toJson() => {
    'enableAutoLogout': enableAutoLogout,
    'firstname': firstname,
    'lastname': lastname,
    'avatar': avatar,
  };

  static CloudAccount? fromJson(Map<String, dynamic>? data) {
    if (data == null) return null;
    return CloudAccount.fromRow(Row.fromMap(data));
  }

  bool isCJK(String text) {
    // Regex ranges for CJK, Hiragana, Katakana, and Hangul
    final regex = RegExp(r'[\u4e00-\u9fff\u3040-\u30ff\uac00-\ud7af]');
    return regex.hasMatch(text);
  }

  // --- Usage Example ---

  String getFormattedName() {
    if (isCJK(firstname) && isCJK(lastname)) {
      return '$lastname$firstname';
    } else {
      return '$firstname $lastname';
    }
  }
}

/// ElvenDB Client [EClient] Container
class EClient {
  String $id;
  String name;
  int storage;
  String? logo;
  int licenses;
  String bucket;
  bool isEnabled;
  String database;
  DateTime createdAt;
  DateTime updatedAt;
  String? description;
  CloudAccount? admin;
  bool isNotificationsEnabled;
  ESubscription? subscription;
  List<AppInstall> apps;
  bool enableExtraUsage;
  String? iuid;

  EClient({
    this.iuid,
    this.logo,
    this.admin,
    this.description,
    this.subscription,
    required this.$id,
    required this.name,
    required this.apps,
    required this.storage,
    required this.bucket,
    required this.database,
    required this.isEnabled,
    required this.licenses,
    required this.createdAt,
    required this.updatedAt,
    this.enableExtraUsage = false,
    required this.isNotificationsEnabled,
  });

  factory EClient.fromRow(Row row) {
    final data = row.data;
    return EClient(
      $id: row.$id,
      iuid: data['iuid'],
      logo: data['logo'],
      name: data['name'],
      storage: data['storage'],
      bucket: data['bucket'] ?? row.$id,
      database: data['database'] ?? row.$id,
      isEnabled: data['isEnabled'],
      licenses: data['licenses'],
      description: data['description'],
      enableExtraUsage: data['enableExtraUsage'] ?? false,
      apps: ((data['apps'] as List?) ?? [])
          .map((x) => AppInstall.fromRow(Row.fromMap(x)))
          .toList(),
      admin: CloudAccount.fromJson(data['admin']),
      createdAt: DateTime.parse(row.$createdAt),
      updatedAt: DateTime.parse(row.$updatedAt),
      subscription: ESubscription.fromJson(data['subscription']),
      isNotificationsEnabled: data['isNotificationsEnabled'],
    );
  }
  Map<String, dynamic> toJson({bool withSub = false, bool withAdmin = false}) =>
      {
        'iuid': iuid,
        'name': name,
        'logo': logo,
        'isEnabled': isEnabled,
        'description': description,
        if (withAdmin) 'admin': admin?.$id,
        if (withSub) 'subscription': subscription?.$id,
        'isNotificationsEnabled': isNotificationsEnabled,
      };

  String get logoUrl => logo != null
      ? Environment.toUri('core', logo!)
      : Environment.toUri('core', 'logo');
}

/// Plan [EPlan]
class EPlan {
  String $id;
  String name;

  /// Stored in minor units (1500000 = 15,000.00).
  int price;
  String currency;
  Cycle cycle;
  bool isAiEnabled;
  bool isSMSEnabled;
  bool isBlue4MlEnabled;
  List<String> features;
  int freeTokens;
  int licences;
  int storage;

  EPlan({
    required this.$id,
    required this.name,
    required this.cycle,
    required this.price,
    required this.currency,
    required this.features,
    required this.licences,
    required this.storage,
    required this.freeTokens,
    required this.isSMSEnabled,
    required this.isAiEnabled,
    required this.isBlue4MlEnabled,
  });

  /// The price in major units, as shown to people: "15,000.00".
  String get priceLabel => NumberFormat('#,##0.00').format(price / 100);

  factory EPlan.fromRow(Row row) => EPlan(
    $id: row.$id,
    name: row.data['name'],
    cycle: toCycle(row.data['cycle']),
    price: row.data['price'],
    currency: row.data['currency'],
    freeTokens: row.data['freeTokens'] ?? 0,
    licences: int.parse(row.data['licenses'].toString()),
    storage: int.parse(row.data['storage'].toString()),
    features: List<String>.from(row.data['features']),
    isAiEnabled: row.data['isAiEnabled'],
    isSMSEnabled: row.data['isSMSEnabled'] ?? false,
    isBlue4MlEnabled: row.data['isBlue4MlEnabled'],
  );

  static EPlan? fromJson(Map<String, dynamic>? map) {
    if (map == null) return null;
    return EPlan.fromRow(Row.fromMap(map));
  }

  static Cycle toCycle(String v) {
    switch (v) {
      case 'Monthly':
        return Cycle.monthly;
      default:
        return Cycle.annual;
    }
  }

  Map<String, Color> colors = {
    'basic': Colors.blue,
    'essentials': Colors.orange,
    'pro': Colors.red,
    'enterprise': Colors.teal,
  };

  Color get color => colors[$id]!;
}

/// Subscription [ESubscription] for the client
class ESubscription {
  String $id;
  String owner;
  int duration;
  EPlan? plan;
  int balance;
  int monthLimit;
  DateTime endAt;
  DateTime startAt;
  DateTime createdAt;
  DateTime updatedAt;
  SubscriptionStatus status;

  ESubscription({
    this.plan,
    this.balance = 0,
    required this.$id,
    required this.owner,
    required this.endAt,
    this.monthLimit = 0,
    required this.status,
    required this.startAt,
    required this.duration,
    required this.createdAt,
    required this.updatedAt,
  });

  int total() {
    return endAt.difference(startAt).inDays;
  }

  int daysLeft() {
    final now = DateTime.now();
    if (endAt.isBefore(now)) return 0;
    return endAt.difference(now).inDays;
  }

  double get percentage => _toPercentage();

  double _toPercentage() {
    final left = daysLeft();
    if (left < 1) return 0.0;
    final x = ((left / total()) * 100).toStringAsFixed(2);
    return double.parse(x);
  }

  Map<String, dynamic> toJson() => {
    'plan': plan?.$id,
    'owner': owner,
    'balance': balance,
    'monthLimit': monthLimit,
    'endAt': endAt.toIso8601String(),
    'status': status.name,
    'startAt': startAt.toIso8601String(),
    'duration': duration,
  };

  factory ESubscription.fromRow(Row row) {
    final data = row.data;
    return ESubscription(
      $id: row.$id,
      owner: data['owner'],
      endAt: DateTime.parse(data['endAt']),
      status: SubscriptionStatus.values.firstWhere(
        (x) => x.name == data['status'],
      ),
      balance: data['balance'] ?? 0,
      monthLimit: data['monthLimit'] ?? 0,
      plan: EPlan.fromJson(data['plan']),
      startAt: DateTime.parse(data['startAt']),
      duration: data['duration'],
      createdAt: DateTime.parse(row.$createdAt),
      updatedAt: DateTime.parse(row.$updatedAt),
    );
  }

  static ESubscription? fromJson(Map<String, dynamic>? map) {
    if (map == null) return null;
    return ESubscription.fromRow(Row.fromMap(map));
  }
}

/// Why ElvenAI can't be used now (see [MonthlyUsageSummary.blockReason]).
enum UsageBlock {
  /// Fees the balance couldn't pay: a top-up pays them.
  owed,

  /// Free calls used up, extra usage on, but nothing to pay with.
  noBalance,

  /// Free calls used up and extra usage is off.
  extraOff,

  /// This month's spend limit is reached.
  spendLimit,
}

class MonthlyUsageSummary {
  String $id;
  int amount;

  /// How much of [amount] has been paid from the balance.
  int get paid => _paid ?? 0;
  set paid(int value) => _paid = value;

  // Stored as nullable: a summary created before a hot reload that adds a
  // field gets null for it, which a plain `int` field would throw on.
  int? _paid;
  int freeCalls;
  int totalCalls;
  String currency;
  int billableCalls;
  DateTime periodEndAt;
  DateTime periodStartAt;

  MonthlyUsageSummary({
    required this.$id,
    required this.amount,
    int paid = 0,
    required this.currency,
    required this.freeCalls,
    required this.totalCalls,
    required this.periodEndAt,
    required this.billableCalls,
    required this.periodStartAt,
  }) : _paid = paid; // ignore: prefer_initializing_formals (named, private)

  /// A row the app has just created has no usage yet: missing counts read
  /// as 0, a missing currency as empty.
  factory MonthlyUsageSummary.fromJson(Row row) => MonthlyUsageSummary(
    $id: row.$id,
    amount: row.data['amount'] ?? 0,
    paid: row.data['paid'] ?? 0,
    currency: row.data['currency'] ?? '',
    freeCalls: row.data['freeCalls'] ?? 0,
    totalCalls: row.data['totalCalls'] ?? 0,
    periodEndAt: DateTime.parse(row.data['periodEndAt']),
    billableCalls: row.data['billableCalls'] ?? 0,
    periodStartAt: DateTime.parse(row.data['periodStartAt']),
  );

  // Map<String, dynamic> toJson() => {
  //   '\$id': $id,
  //   'amount': amount,
  //   'currency': currency,
  //   'freeCalls': freeCalls,
  //   'totalCalls': totalCalls,
  //   'periodStartAt': Core.instance.formatDate(periodStartAt),
  //   'periodEndAt': Core.instance.formatDate(periodEndAt),
  //   'billableCalls': billableCalls,
  // };

  int get usedFreeCalls => totalCalls < freeCalls ? totalCalls : freeCalls;

  double get usedPercentage => usedFreeCalls / freeCalls * 100;

  double get toCurrency => amount / 100;

  int get limit => Core.instance.container.subscription?.monthLimit ?? 0;

  double get spendLimitRatio => limit == 0 ? 0 : amount / limit;

  double get spendPercent => spendLimitRatio * 100;

  /// Fees not yet paid from the balance (hundredths of [currency]).
  int get owed => amount > paid ? amount - paid : 0;

  int get balance => Core.instance.container.subscription?.balance ?? 0;

  bool get canUseApi => blockReason == null;

  bool get hasReachedLimit => limit > 0 && spendPercent >= 100;

  /// Why ElvenAI can't be used now, or null when it can. Fees are paid
  /// from the balance as they build up; the server makes the same check.
  /// Fees the balance can cover don't block: the server pays them before
  /// it answers (and when the chat opens, see ChatService.settleUsage).
  UsageBlock? get blockReason {
    if (owed > 0 && balance < owed) return UsageBlock.owed;
    if (totalCalls < freeCalls) return null; // free calls left
    if (!Core.instance.container.enableExtraUsage) return UsageBlock.extraOff;
    if (hasReachedLimit) return UsageBlock.spendLimit;
    if (balance <= 0) return UsageBlock.noBalance;
    return null;
  }
}

class ApiUsageEntry {
  String $id;
  String? model;
  String client;
  String endpoint;
  DateTime createdAt;

  ApiUsageEntry({
    this.model,
    required this.$id,
    required this.client,
    required this.endpoint,
    required this.createdAt,
  });

  factory ApiUsageEntry.fromRow(Row row) => ApiUsageEntry(
    $id: row.$id,
    model: row.data['model'],
    client: row.data['client'],
    endpoint: row.data['endpoint'],
    createdAt: DateTime.parse(row.$createdAt),
  );
}
