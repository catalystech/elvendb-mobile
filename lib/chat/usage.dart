// Whether ElvenAI may be asked anything right now. The server counts
// each workspace's calls by the month and makes the same check itself;
// this reads that count so the page can say why before a message is sent.
// The rule is the desktop's (lib/models/clients.dart:411-443 there,
// lib/apis/core.dart:502-527 and lib/apis/central.dart:195-255).
import 'package:appwrite/appwrite.dart';
import 'package:elvendb/apis/core.dart';
import 'package:elvendb/apps/helpers/access.dart';
import 'package:elvendb/chat/service.dart';
import 'package:elvendb/config/environment.dart';
import 'package:elvendb/dev/demo.dart';
import 'package:elvendb/dev/demo_chat.dart';
import 'package:elvendb/models/clients.dart';
import 'package:flutter/foundation.dart' show ValueNotifier;

class ChatUsage {
  ChatUsage._();

  /// This month's count, once read. Null means no count yet, which is
  /// the same as nothing used.
  static MonthlyUsageSummary? summary;

  /// Counts the times the figures were read again; pages listen.
  static final changed = ValueNotifier<int>(0);

  /// Whether this person is offered ElvenAI at all: the workspace's plan
  /// has it and their role may use it.
  static bool get offered {
    if (kDemo) return true;
    try {
      return AppAccessHelper.instance.canUseElvenAI;
    } catch (_) {
      return false;
    }
  }

  /// The admin is told to top up; everyone else to ask the admin.
  static bool get admin =>
      kDemo ? DemoChat.admin : Core.instance.current?.isAdmin == true;

  /// The month's row for a workspace. The month is not padded: the
  /// server and the desktop name it the same way.
  static String rowId(String client, DateTime now) =>
      '${client}_elvenai_${now.year}${now.month}';

  static DateTime periodStart(DateTime now) => DateTime(now.year, now.month);

  /// The last second of the month.
  static DateTime periodEnd(DateTime now) =>
      DateTime(now.year, now.month + 1).subtract(const Duration(seconds: 1));

  /// The free calls are used up. A plan with none has used them up with
  /// its first call.
  static bool quotaHit(MonthlyUsageSummary s) =>
      s.freeCalls > 0 ? s.totalCalls >= s.freeCalls : s.totalCalls > 0;

  /// Whether a message may be sent. A count from a month that is over
  /// blocks nothing.
  static bool allowed({
    required bool subscribed,
    required MonthlyUsageSummary? summary,
    required DateTime now,
  }) {
    if (!subscribed) return false;
    if (summary == null) return true;
    if (now.isAfter(summary.periodEndAt)) return true;
    return summary.canUseApi;
  }

  static bool get canChat {
    try {
      return allowed(
        subscribed: Core.instance.container.subscription != null,
        summary: summary,
        now: DateTime.now(),
      );
    } catch (_) {
      return false;
    }
  }

  /// Why not, when [canChat] is false and the count says.
  static UsageBlock? get block => canChat ? null : summary?.blockReason;

  /// Messages go through but are now paid for.
  static bool get billed {
    final s = summary;
    if (s == null || !canChat) return false;
    if (DateTime.now().isAfter(s.periodEndAt)) return false;
    return quotaHit(s) && Core.instance.container.enableExtraUsage;
  }

  /// Reads this month's count, making its row when the month is new.
  static Future<void> load() async {
    if (kDemo) {
      summary = DemoChat.usage();
      changed.value++;
      return;
    }
    final core = Core.instance;
    final client = core.container;
    final plan = client.subscription?.plan;
    if (plan == null) return;
    final now = DateTime.now();
    final id = rowId(client.$id, now);
    if (summary?.$id != id) summary = null;
    Future<MonthlyUsageSummary> read() async => MonthlyUsageSummary.fromJson(
      await core.tablesDB.getRow(
        databaseId: Environment.core,
        tableId: Environment.apiEventSummary,
        rowId: id,
      ),
    );
    try {
      summary = await read();
    } catch (_) {
      try {
        summary = MonthlyUsageSummary.fromJson(
          await core.tablesDB.createRow(
            databaseId: Environment.core,
            tableId: Environment.apiEventSummary,
            rowId: id,
            data: {
              'client': client.$id,
              'endpoint': 'elvenai',
              'freeCalls': plan.freeTokens,
              'periodStartAt': periodStart(now).toIso8601String(),
              'periodEndAt': periodEnd(now).toIso8601String(),
            },
          ),
        );
      } on AppwriteException catch (e) {
        // Someone else made the row first.
        if (e.code == 409) {
          try {
            summary = await read();
          } catch (_) {}
        }
      } catch (_) {
        // No count: the server still decides.
      }
    }
    changed.value++;
  }

  /// Fees the balance can cover are paid before the first question, so
  /// they do not stand in the way.
  static Future<void> settle() async {
    if (kDemo || (summary?.owed ?? 0) <= 0) return;
    final (status, _) = await ChatService.post('/chat/usage', const {});
    if (status == 200) await refresh();
  }

  /// The workspace and its count, read again: after the server refused
  /// for fees, and after they were paid.
  static Future<void> refresh() async {
    if (kDemo) return load();
    await Core.instance.central.reloadContainer();
    summary = null;
    await load();
  }

  static void forget() => summary = null;
}
