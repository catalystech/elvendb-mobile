// Made-up ElvenAI conversations for the demo build: a few already held,
// and an answer written out word by word to whatever is asked, with no
// server. Nothing in this file is reachable in a normal build.
import 'dart:async';

import 'package:elvendb/apis/core.dart';
import 'package:elvendb/apps/finaxt/data.dart';
import 'package:elvendb/base/cells.dart';
import 'package:elvendb/chat/events.dart';
import 'package:elvendb/chat/modes.dart';
import 'package:elvendb/chat/progress.dart';
import 'package:elvendb/chat/reply.dart';
import 'package:elvendb/chat/store.dart';
import 'package:elvendb/dev/demo.dart';
import 'package:elvendb/dev/demo_finaxt.dart';
import 'package:elvendb/models/clients.dart';

/// How much of the month's ElvenAI the demo workspace has used.
enum DemoUsage { free, billed, blocked }

class DemoChat {
  DemoChat._();

  /// Switched from Me, so one build shows the composer each way.
  static DemoUsage mode = DemoUsage.free;

  static void setMode(DemoUsage to) {
    mode = to;
    usage();
    Demo.flips.value++;
  }

  /// The blocked state is shown as someone who is not the admin sees
  /// it: told to ask, with nothing to press.
  static bool get admin => mode != DemoUsage.blocked;

  /// This month's count, with a plan to go with it.
  static MonthlyUsageSummary usage() {
    final now = DateTime.now();
    final blocked = mode == DemoUsage.blocked;
    Core.instance.container
      ..enableExtraUsage = mode == DemoUsage.billed
      ..subscription = ESubscription(
        $id: 'demo',
        owner: 'demo',
        balance: blocked ? 0 : 50000,
        endAt: DateTime(now.year + 1),
        startAt: DateTime(now.year),
        duration: 12,
        status: SubscriptionStatus.active,
        createdAt: now,
        updatedAt: now,
        plan: EPlan(
          $id: 'pro',
          name: 'Pro',
          cycle: Cycle.annual,
          price: 1500000,
          currency: 'CNY',
          features: const [],
          licences: 10,
          storage: 50,
          freeTokens: 200,
          isSMSEnabled: true,
          isAiEnabled: true,
          isBlue4MlEnabled: false,
        ),
      );
    return MonthlyUsageSummary(
      $id: 'demo',
      amount: mode == DemoUsage.billed ? 1260 : 0,
      paid: mode == DemoUsage.billed ? 1260 : 0,
      currency: 'CNY',
      freeCalls: 200,
      totalCalls: switch (mode) {
        DemoUsage.free => 64,
        DemoUsage.billed => 214,
        DemoUsage.blocked => 200,
      },
      billableCalls: mode == DemoUsage.billed ? 14 : 0,
      periodStartAt: DateTime(now.year, now.month),
      periodEndAt: DateTime(now.year, now.month + 1),
    );
  }

  // ── what is asked, and what comes back ───────────────────────────

  static bool _cjk(String text) => RegExp(r'[\u4e00-\u9fff]').hasMatch(text);

  static String _topic(String q) {
    final t = q.toLowerCase();
    bool has(List<String> words) => words.any(t.contains);
    if (has(['loan', 'overdue', 'repay', '贷', '逾期', '还款'])) return 'loans';
    if (has(['leave', 'holiday', 'day off', 'days off', '假'])) return 'leave';
    if (has(['task', 'due', 'project', '任务', '项目', '到期'])) return 'tasks';
    if (has(['order', 'customer', 'unpaid', 'amount', '订单', '客户'])) {
      return 'orders';
    }
    return 'week';
  }

  static String _money(int? minor) => Cells.money(DemoFinaxt.coin, minor);

  static _Script _script(String question) {
    final zh = _cjk(question);
    switch (_topic(question)) {
      case 'loans':
        final book = DemoFinaxt.money(true).book!;
        final late = [
          ...book.of(LoanList.overdue),
          ...book.of(LoanList.highRisk),
          ...book.of(LoanList.defaulted),
        ];
        final total = late.fold<int>(0, (n, l) => n + (l.balance ?? 0));
        final rows = [
          for (final l in late.take(6))
            '| ${l.borrower} | ${l.account} | ${_money(l.balance)} |',
        ].join('\n');
        return _Script(
          title: zh ? '逾期贷款' : 'Overdue loans',
          table: 'Loans',
          kind: 'aggregate',
          count: late.length,
          plan: zh
              ? ['查找逾期的贷款', '汇总未还余额', '整理结果']
              : [
                  'Find the loans that are late',
                  'Add up what is owed',
                  'Lay it out',
                ],
          text: zh
              ? '目前有 **${late.length} 笔贷款逾期**，未还余额合计 **${_money(total)}**。\n\n'
                    '| 借款人 | 账户 | 未还余额 |\n|---|---|---|\n$rows\n\n'
                    '建议先联系逾期时间最长的客户；其中由你负责的贷款可以直接在手机上登记还款。'
              : '**${late.length} loans are late**, with **${_money(total)}** '
                    'still owed between them.\n\n'
                    '| Borrower | Account | Still owed |\n|---|---|---|\n$rows\n\n'
                    'I would start with whoever has been late longest. A payment '
                    'on a loan you look after can be recorded from the phone.',
          refs: [
            for (final l in late.take(4))
              // Named as the real assistant names them: who, then how much.
              ChatRef(
                tableId: 'loans',
                rowId: l.id,
                display: '${l.borrower} — ${_money(l.balance)}',
              ),
          ],
        );
      case 'leave':
        return _Script(
          title: zh ? '我的年假' : 'Leave left this year',
          table: 'Leave requests',
          kind: 'query',
          count: 6,
          plan: zh
              ? ['读取你的假期额度', '查看本周谁在休假']
              : ['Read your leave allowances', 'See who is off this week'],
          text: zh
              ? '你今年还有 **7.5 天年假**（共 12 天，已用 4.5 天）。病假 10 天和事假 2 天都还没有用过。\n\n'
                    '### 本周休假\n'
                    '- **李娜** — 病假，今天\n'
                    '- **刘洋** — 休假至 12月26日\n'
                    '- **陈伟** — 申请了 12月29日至31日的年假，*还在等待批准*\n\n'
                    '如果要请假，点击底部的 **+** 即可提交申请。'
              : 'You have **7.5 days of annual leave** left this year (12 '
                    'allowed, 4.5 taken). Your 10 days of sick leave and 2 of '
                    'personal leave are untouched.\n\n'
                    '### Off this week\n'
                    '- **李娜** — sick leave, today\n'
                    '- **刘洋** — away until 26 Dec\n'
                    '- **陈伟** — asked for 29–31 Dec, *still waiting for approval*\n\n'
                    'To ask for time off, use **+** on the bar at the bottom.',
          refs: const [
            ChatRef(
              tableId: 'leaveTypes',
              rowId: 'annual',
              display: 'Annual leave',
            ),
            ChatRef(
              tableId: 'leaveRequests',
              rowId: 'a',
              display: '陈伟 · 29–31 Dec',
            ),
          ],
        );
      case 'tasks':
        return _Script(
          title: zh ? '今天到期的任务' : 'Tasks due today',
          table: 'Tasks',
          kind: 'query',
          count: 4,
          plan: zh
              ? ['查找分配给你的任务', '按到期日排序', '查看相关文件']
              : [
                  'Find the tasks that are yours',
                  'Sort them by due date',
                  'Look at their files',
                ],
          text: zh
              ? '你有 **4 项未完成的任务**，其中两项需要今天处理：\n\n'
                    '1. **Compare supplier quotes** — *已逾期 1 天*（Office Move），3 个步骤都还没开始。\n'
                    '2. **Site survey report** — 今天到期，5 个步骤已完成 3 个。\n'
                    '3. **Book the electrician** — 12月25日到期。\n'
                    '4. **Draft the seating plan** — 1月6日到期。\n\n'
                    '> 陈伟留言：3 号装卸口周五前无法使用，先用 2 号口的照片。\n\n'
                    '现场照片 `Dock 3 loading.jpg` 已在文件中。'
              : 'You have **4 open tasks**, and two of them want you today:\n\n'
                    '1. **Compare supplier quotes** — *1 day late* (Office Move). None of its 3 steps is ticked.\n'
                    '2. **Site survey report** — due today, 3 of 5 steps done.\n'
                    '3. **Book the electrician** — due 25 Dec.\n'
                    '4. **Draft the seating plan** — due 6 Jan.\n\n'
                    '> 陈伟 left a note: bay 3 is blocked until Friday, so use the bay 2 photos for now.\n\n'
                    'The site photo `Dock 3 loading.jpg` is already in Files.',
          refs: const [
            ChatRef(
              tableId: 'tasks',
              rowId: '2',
              display: 'Compare supplier quotes',
            ),
            ChatRef(
              tableId: 'tasks',
              rowId: '1',
              display: 'Site survey report',
            ),
            ChatRef(
              tableId: 'schema_files',
              rowId: 'file-6',
              display: 'Dock 3 loading.jpg',
            ),
          ],
        );
      case 'orders':
        return _Script(
          title: zh ? '未付款的订单' : 'Orders not yet paid',
          table: 'Orders',
          kind: 'aggregate',
          count: 3,
          plan: zh
              ? ['查找未付款的订单', '按客户汇总']
              : ['Find the orders not yet paid', 'Add them up by customer'],
          text: zh
              ? '有 **3 张订单尚未付款**，合计 **¥483,400**：\n\n'
                    '| 客户 | 订单 | 金额 |\n|---|---|---|\n'
                    '| 宁波海通物流 | SO-2026-1179 | ¥345,000 |\n'
                    '| 上海明远电器有限公司 | SO-2026-1184 | ¥128,600 |\n'
                    '| Harbour Lighting Co. | SO-2026-1163 | ¥9,800 |\n\n'
                    '宁波海通物流的订单 **12月30日** 到期，金额最大，建议优先跟进。'
              : '**3 orders are not yet paid**, worth **¥483,400** together:\n\n'
                    '| Customer | Order | Amount |\n|---|---|---|\n'
                    '| 宁波海通物流 | SO-2026-1179 | ¥345,000 |\n'
                    '| 上海明远电器有限公司 | SO-2026-1184 | ¥128,600 |\n'
                    '| Harbour Lighting Co. | SO-2026-1163 | ¥9,800 |\n\n'
                    'The largest, from 宁波海通物流, falls due on **30 Dec** and is '
                    'the one to chase first.',
          refs: const [
            ChatRef(tableId: 'orders', rowId: 'o2', display: 'SO-2026-1179'),
            ChatRef(tableId: 'orders', rowId: 'o1', display: 'SO-2026-1184'),
            ChatRef(tableId: 'customers', rowId: 'c5', display: '宁波海通物流'),
          ],
        );
    }
    return _Script(
      title: zh ? '本周概览' : 'This week at a glance',
      table: 'Orders',
      kind: 'query',
      count: 5,
      plan: zh
          ? ['查看本周更新的记录', '找出需要你处理的事项']
          : ['Look at what changed this week', 'Pick out what needs you'],
      text: zh
          ? '这是兰亭贸易本周的情况：\n\n'
                '- **订单**：新增 2 张，`SO-2026-1184` 已确认，将送往浦东仓库。\n'
                '- **任务**：1 项逾期，1 项今天到期。\n'
                '- **请假**：有 2 个申请等待你批准。\n\n'
                '需要我展开其中哪一项吗？'
          : 'Here is 兰亭贸易 this week:\n\n'
                '- **Orders** — 2 new ones; `SO-2026-1184` is confirmed and goes to the Pudong warehouse.\n'
                '- **Tasks** — 1 is late and 1 is due today.\n'
                '- **Leave** — 2 requests are waiting for you.\n\n'
                'Tell me which of these to open up.',
      refs: const [
        ChatRef(tableId: 'orders', rowId: 'o1', display: 'SO-2026-1184'),
        ChatRef(tableId: 'customers', rowId: 'c1', display: '上海明远电器有限公司'),
      ],
    );
  }

  // A few characters at a time, as the server sends them.
  static Iterable<String> _pieces(String text) sync* {
    final words = RegExp(r'\s+|[\u4e00-\u9fff]{1,3}|[^\s\u4e00-\u9fff]+');
    for (final m in words.allMatches(text)) {
      yield m[0]!;
    }
  }

  static final _asked = <String, (String, ChatModes)>{};

  /// The answer to [question], arriving as it would from the server.
  /// The switches show in the plan: more steps, and a slower hand.
  static Stream<ChatEvent> reply(
    String runId,
    String question, [
    ChatModes modes = ChatModes.plain,
  ]) {
    _asked[runId] = (question, modes);
    return _play(
      _script(question).inMode(modes, _cjk(question)),
      Duration(milliseconds: modes.genius ? 46 : 34),
    );
  }

  /// A reply that was left while it was being written, picked up again.
  static Stream<ChatEvent> replay(String runId) {
    final (question, modes) = _asked[runId] ?? ('', ChatModes.plain);
    return _play(
      _script(question).inMode(modes, _cjk(question)),
      const Duration(milliseconds: 6),
    );
  }

  static Stream<ChatEvent> _play(_Script s, Duration beat) async* {
    Future<void> wait(int beats) => Future<void>.delayed(beat * beats);
    List<Map<String, String>> plan(int active) => [
      for (var i = 0; i < s.plan.length; i++)
        {
          'title': s.plan[i],
          'status': i < active ? 'done' : (i == active ? 'active' : 'pending'),
        },
    ];
    await wait(22);
    yield ChatEvent(ChatEventKind.plan, data: plan(0));
    await wait(8);
    yield ChatEvent(
      ChatEventKind.activity,
      data: {'id': 'a1', 'kind': s.kind, 'status': 'running', 'table': s.table},
    );
    await wait(34);
    yield ChatEvent(
      ChatEventKind.activity,
      data: {'id': 'a1', 'status': 'done', 'count': s.count},
    );
    yield ChatEvent(ChatEventKind.plan, data: plan(1));
    await wait(20);
    yield ChatEvent(ChatEventKind.title, content: s.title);
    yield ChatEvent(ChatEventKind.plan, data: plan(s.plan.length - 1));
    for (final piece in _pieces(s.text)) {
      yield ChatEvent(ChatEventKind.text, content: piece);
      await wait(1);
    }
    yield ChatEvent(ChatEventKind.plan, data: plan(s.plan.length));
    yield ChatEvent(ChatEventKind.references, data: s.refs);
    yield ChatEvent.finished;
  }

  // ── conversations already held ───────────────────────────────────

  static ChatMessage _q(String id, DateTime at, String text) =>
      ChatMessage(id: id, mine: true, at: at, text: text);

  static ChatMessage _a(
    String id,
    DateTime at,
    String question, {
    ChatProgress? progress,
    String? text,
  }) {
    final s = _script(question);
    return ChatMessage(
      id: id,
      mine: false,
      at: at,
      runId: id,
      status: 'done',
      text: text ?? s.text,
      refs: text == null ? s.refs : const [],
      progress:
          progress ??
          ChatProgress(
            plan: [for (final p in s.plan) PlanStep(p, 'done')],
            activities: [
              Activity(
                id: 'a1',
                kind: s.kind,
                status: 'done',
                table: s.table,
                count: s.count,
              ),
            ],
          ),
    );
  }

  /// Puts the demo's conversations into [store], once.
  static Future<void> seed(ChatStore store) async {
    final now = DateTime.now();
    Future<void> add(
      String id,
      String title,
      DateTime at,
      List<ChatMessage> Function(DateTime at) messages,
    ) => store.keep(
      Conversation(id: id, title: title, createdAt: at, updatedAt: at),
      messages(at),
    );

    const leave =
        'How much annual leave do I have left, and who is off this week?';
    await add(
      'd1',
      'Leave left this year',
      now.subtract(const Duration(hours: 2)),
      (at) => [_q('d1q', at, leave), _a('d1a', at, leave)],
    );

    const loans = '现在有哪些贷款逾期了？';
    const remind = '给这几位借款人发一条还款提醒短信。';
    await add(
      'd2',
      '逾期贷款',
      now.subtract(const Duration(days: 1, hours: 3)),
      (at) => [
        _q('d2q', at, loans),
        _a('d2a', at, loans),
        _q('d2q2', at, remind),
        _a(
          'd2a2',
          at,
          remind,
          text: '我已经为逾期的借款人起草了还款提醒短信，每条都写明了账户和未还余额。\n\n在你批准之前，不会发送任何内容。',
          progress: const ChatProgress(
            plan: [PlanStep('查找逾期借款人的手机号', 'done'), PlanStep('起草提醒短信', 'done')],
            activities: [
              Activity(
                id: 'a1',
                kind: 'query',
                status: 'done',
                table: 'Loans',
                count: 3,
              ),
              Activity(
                id: 'a2',
                kind: 'action',
                status: 'done',
                table: 'Loans',
              ),
            ],
            actions: [
              {
                'id': 'act1',
                'kind': 'sms',
                'tableId': 'loans',
                'title': '还款提醒',
              },
            ],
          ),
        ),
      ],
    );

    const tasks = 'What tasks are due today?';
    const chart = 'Show that as a chart by project.';
    await add(
      'd3',
      'Tasks due today',
      now.subtract(const Duration(days: 5)),
      (at) => [
        _q('d3q', at, tasks),
        _a('d3a', at, tasks),
        _q('d3q2', at, chart),
        _a(
          'd3a2',
          at,
          chart,
          text:
              'Three of your open tasks are on **Pudong Warehouse Fit-out** and '
              'two on **Office Move**. I drew that as a column chart.',
          progress: const ChatProgress(
            activities: [
              Activity(
                id: 'a1',
                kind: 'aggregate',
                status: 'done',
                table: 'Tasks',
                count: 5,
              ),
            ],
            charts: [
              {'id': 'c1', 'title': 'Open tasks by project'},
            ],
          ),
        ),
      ],
    );

    // One that did not get its answer, to try again.
    final old = now.subtract(const Duration(days: 19));
    await add(
      'd4',
      'Orders not yet paid',
      old,
      (at) => [
        _q('d4q', at, 'Which customers have orders that are not paid yet?'),
        ChatMessage(
          id: 'd4a',
          mine: false,
          at: at,
          runId: 'd4a',
          status: 'failed',
          fault: ReplyFault.network,
        ),
      ],
    );
  }
}

class _Script {
  const _Script({
    required this.title,
    required this.table,
    required this.kind,
    required this.count,
    required this.plan,
    required this.text,
    required this.refs,
  });

  final String title;
  final String table;
  final String kind;
  final int count;
  final List<String> plan;
  final String text;
  final List<ChatRef> refs;

  /// The same answer with the plan a switch would give it.
  _Script inMode(ChatModes m, bool zh) => m.any
      ? _Script(
          title: title,
          table: table,
          kind: kind,
          count: count,
          plan: [
            ...plan,
            if (m.reasoning)
              zh ? '逐步推理，核对结论' : 'Reason it through step by step',
            if (m.deepDive) ...[
              zh ? '与相关记录交叉比对' : 'Cross-check the related records',
              zh ? '分析背后的原因' : 'Work out what is behind it',
            ],
            if (m.genius) zh ? '以天才模式复核答案' : 'Review the answer in Genius Mode',
          ],
          text: text,
          refs: refs,
        )
      : this;
}
