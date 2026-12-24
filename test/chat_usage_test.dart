// Whether ElvenAI may be asked anything: the desktop's monthly usage
// rule, which the server enforces too. The phone must agree with both.
import 'package:elvendb/apis/core.dart';
import 'package:elvendb/chat/usage.dart';
import 'package:elvendb/models/clients.dart';
import 'package:elvendb/models/db.dart';
import 'package:flutter_test/flutter_test.dart';

final _day = DateTime(2026, 12, 23);

/// A workspace with this [balance] and month [limit], extra usage on or off.
void workspace({int balance = 0, int limit = 0, bool extra = false}) {
  Core.instance.central.adopt(
    EClient(
      $id: 'c1',
      name: 'Test',
      apps: [],
      storage: 0,
      bucket: 'b',
      database: 'd',
      isEnabled: true,
      licenses: 1,
      createdAt: _day,
      updatedAt: _day,
      isNotificationsEnabled: false,
      enableExtraUsage: extra,
      subscription: ESubscription(
        $id: 's1',
        owner: 'o',
        balance: balance,
        monthLimit: limit,
        endAt: DateTime(2027, 12),
        startAt: DateTime(2026),
        duration: 12,
        status: SubscriptionStatus.active,
        createdAt: _day,
        updatedAt: _day,
      ),
    ),
    ClientDB.fromJson({'total': 0, 'tables': []}),
  );
}

MonthlyUsageSummary used({
  int total = 0,
  int free = 100,
  int amount = 0,
  int paid = 0,
}) => MonthlyUsageSummary(
  $id: 'c1_elvenai_202612',
  amount: amount,
  paid: paid,
  currency: 'USD',
  freeCalls: free,
  totalCalls: total,
  billableCalls: 0,
  periodStartAt: ChatUsage.periodStart(_day),
  periodEndAt: ChatUsage.periodEnd(_day),
);

void main() {
  test('the month\'s row and its period', () {
    // The month is not padded: the server names the row the same way.
    expect(ChatUsage.rowId('c1', DateTime(2026, 12, 23)), 'c1_elvenai_202612');
    expect(ChatUsage.rowId('c1', DateTime(2027, 1, 2)), 'c1_elvenai_20271');
    expect(ChatUsage.periodStart(_day), DateTime(2026, 12));
    expect(ChatUsage.periodEnd(_day), DateTime(2026, 12, 31, 23, 59, 59));
    expect(
      ChatUsage.periodEnd(DateTime(2027, 2, 10)),
      DateTime(2027, 2, 28, 23, 59, 59),
    );
  });

  test('free calls left: nothing blocks', () {
    workspace();
    expect(used(total: 99).blockReason, isNull);
    expect(used(total: 99).canUseApi, true);
  });

  test('free calls used up', () {
    workspace(extra: false, balance: 5000);
    expect(used(total: 100).blockReason, UsageBlock.extraOff);
    workspace(extra: true, balance: 0);
    expect(used(total: 100).blockReason, UsageBlock.noBalance);
    workspace(extra: true, balance: 5000);
    expect(used(total: 100).blockReason, isNull);
    // The spending limit, once what was spent reaches it.
    workspace(extra: true, balance: 5000, limit: 2000);
    expect(used(total: 150, amount: 1999, paid: 1999).blockReason, isNull);
    expect(
      used(total: 150, amount: 2000, paid: 2000).blockReason,
      UsageBlock.spendLimit,
    );
  });

  test('fees the balance cannot pay block before anything else', () {
    workspace(extra: true, balance: 300);
    final s = used(total: 10, amount: 1200, paid: 700);
    expect(s.owed, 500);
    expect(s.blockReason, UsageBlock.owed);
    // Fees the balance can cover do not: the server pays them first.
    workspace(extra: true, balance: 500);
    expect(used(total: 10, amount: 1200, paid: 700).blockReason, isNull);
    expect(used(amount: 700, paid: 900).owed, 0);
  });

  test('whether a message may be sent', () {
    workspace(extra: false);
    final blocked = used(total: 100);
    // No plan: never.
    expect(
      ChatUsage.allowed(subscribed: false, summary: null, now: _day),
      false,
    );
    // No count yet this month is the same as nothing used.
    expect(ChatUsage.allowed(subscribed: true, summary: null, now: _day), true);
    expect(
      ChatUsage.allowed(subscribed: true, summary: blocked, now: _day),
      false,
    );
    // A count from a month that is over blocks nothing.
    expect(
      ChatUsage.allowed(
        subscribed: true,
        summary: blocked,
        now: DateTime(2027, 1, 1, 0, 0, 1),
      ),
      true,
    );
    expect(
      ChatUsage.allowed(subscribed: true, summary: used(total: 3), now: _day),
      true,
    );
  });

  test('the free quota is used up', () {
    expect(ChatUsage.quotaHit(used(total: 99)), false);
    expect(ChatUsage.quotaHit(used(total: 100)), true);
    expect(ChatUsage.quotaHit(used(total: 140)), true);
    // A plan with no free calls at all.
    expect(ChatUsage.quotaHit(used(total: 0, free: 0)), false);
    expect(ChatUsage.quotaHit(used(total: 1, free: 0)), true);
  });
}
