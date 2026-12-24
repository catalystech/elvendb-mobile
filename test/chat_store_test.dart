// Conversations kept on the phone: what is written is what is read back,
// each person and workspace has their own, and no more is kept than the
// caps allow.
import 'package:elvendb/chat/disk.dart';
import 'package:elvendb/chat/events.dart';
import 'package:elvendb/chat/progress.dart';
import 'package:elvendb/chat/reply.dart';
import 'package:elvendb/chat/store.dart';
import 'package:flutter_test/flutter_test.dart';

final _t = DateTime.utc(2026, 12, 23, 9);

Conversation talk(String id, {int minutes = 0, String title = ''}) =>
    Conversation(
      id: id,
      title: title,
      createdAt: _t,
      updatedAt: _t.add(Duration(minutes: minutes)),
    );

ChatMessage q(String id, [String text = 'Why?']) =>
    ChatMessage(id: id, mine: true, at: _t, text: text);

ChatMessage a(String id, [String text = 'Because.']) => ChatMessage(
  id: id,
  mine: false,
  at: _t,
  runId: id,
  status: 'done',
  text: text,
);

void main() {
  test('a conversation and its messages come back as written', () async {
    final disk = MemoryDisk();
    final store = ChatStore(disk, workspace: 'w', person: 'p');
    final c = talk('c1', title: '逾期贷款');
    await store.keep(c, [
      q('m1', '哪些贷款逾期了？'),
      ChatMessage(
        id: 'm2',
        mine: false,
        at: _t,
        runId: 'run-1',
        status: 'failed',
        text: '**5 笔**贷款逾期',
        refs: const [ChatRef(tableId: 'loans', rowId: 'l4', display: '黄丽华')],
        progress: const ChatProgress(
          plan: [PlanStep('查找', 'done')],
          activities: [
            Activity(
              id: 'a',
              kind: 'query',
              status: 'done',
              table: 'loans',
              count: 5,
            ),
          ],
          actions: [
            {'id': 'x', 'kind': 'sms'},
          ],
        ),
        fault: ReplyFault.server,
        note: 'cut off',
        rating: 'down',
      ),
    ]);
    await store.keepHistory('c1', [
      {'role': 'user', 'content': 'q'},
      {'role': 'assistant', 'content': 'a'},
    ]);

    // Read by a store that has nothing in memory.
    final again = ChatStore(disk, workspace: 'w', person: 'p');
    final list = await again.conversations();
    expect(list.single.title, '逾期贷款');
    expect(list.single.updatedAt, _t);
    // What the list shows of it: the last words, without their marks.
    expect(list.single.preview, '5 笔贷款逾期');
    final got = await again.messages('c1');
    expect(got.length, 2);
    expect((got[0].mine, got[0].text), (true, '哪些贷款逾期了？'));
    final r = got[1];
    expect(
      (r.mine, r.runId, r.status, r.rating),
      (false, 'run-1', 'failed', 'down'),
    );
    expect((r.fault, r.note), (ReplyFault.server, 'cut off'));
    expect((r.refs.single.rowId, r.refs.single.display), ('l4', '黄丽华'));
    expect(r.progress.plan.single.title, '查找');
    expect(r.progress.activities.single.count, 5);
    expect(r.progress.actions.single['kind'], 'sms');
    expect(await again.history('c1'), [
      {'role': 'user', 'content': 'q'},
      {'role': 'assistant', 'content': 'a'},
    ]);
    expect(await again.history('none'), isNull);
  });

  test('a reply still being written is kept without an end', () async {
    final disk = MemoryDisk();
    final store = ChatStore(disk, workspace: 'w', person: 'p');
    await store.keep(talk('c'), [
      q('m1'),
      ChatMessage(id: 'm2', mine: false, at: _t, runId: 'run'),
    ]);
    final got = await ChatStore(
      disk,
      workspace: 'w',
      person: 'p',
    ).messages('c');
    expect(got.last.status, isNull);
    expect(got.last.runId, 'run');
  });

  test('each person and workspace has their own', () async {
    final disk = MemoryDisk();
    final mine = ChatStore(disk, workspace: 'w', person: 'me');
    await mine.keep(talk('c'), [q('m')]);
    expect(
      await ChatStore(disk, workspace: 'w', person: 'you').conversations(),
      isEmpty,
    );
    expect(
      await ChatStore(disk, workspace: 'other', person: 'me').conversations(),
      isEmpty,
    );
    expect(
      (await ChatStore(
        disk,
        workspace: 'w',
        person: 'me',
      ).conversations()).length,
      1,
    );
  });

  test('newest first; renaming moves a conversation to the top', () async {
    final store = ChatStore(MemoryDisk(), workspace: 'w', person: 'p');
    final old = talk('old', minutes: 1);
    await store.keep(old, [q('a')]);
    await store.keep(talk('new', minutes: 5), [q('b')]);
    expect((await store.conversations()).map((c) => c.id), ['new', 'old']);
    await store.rename(old, 'Named', _t.add(const Duration(minutes: 9)));
    final list = await store.conversations();
    expect(list.map((c) => c.id), ['old', 'new']);
    expect((list.first.title, list.first.named), ('Named', true));
  });

  test('deleting removes the messages too', () async {
    final disk = MemoryDisk();
    final store = ChatStore(disk, workspace: 'w', person: 'p');
    await store.keep(talk('c'), [q('m')]);
    await store.keepHistory('c', [
      {'role': 'user', 'content': 'q'},
    ]);
    await store.delete('c');
    await store.conversations();
    expect(await store.messages('c'), isEmpty);
    expect(await store.history('c'), isNull);
    expect(disk.held.keys, ['w.p.list']);
  });

  test('no more conversations are kept than the cap', () async {
    final disk = MemoryDisk();
    final store = ChatStore(disk, workspace: 'w', person: 'p');
    const n = ChatStore.maxConversations + 5;
    for (var i = 0; i < n; i++) {
      await store.keep(talk('c$i', minutes: i), [q('m$i')]);
    }
    final list = await store.conversations();
    expect(list.length, ChatStore.maxConversations);
    // The ones touched longest ago went, with their messages.
    expect(list.first.id, 'c${n - 1}');
    expect(list.last.id, 'c5');
    expect(await store.messages('c0'), isEmpty);
    expect(await store.messages('c4'), isEmpty);
    expect((await store.messages('c5')).length, 1);
    expect(disk.held.length, 1 + ChatStore.maxConversations);
  });

  test(
    'no more messages are kept than the cap, starting at a question',
    () async {
      final store = ChatStore(MemoryDisk(), workspace: 'w', person: 'p');
      final all = <ChatMessage>[
        for (var i = 0; i < 130; i++) ...[q('q$i'), a('a$i')],
      ];
      // One more answer, so the cut would fall on an answer.
      all.add(a('extra'));
      final c = talk('c');
      await store.keep(c, all);
      final got = await store.messages('c');
      expect(got.length, lessThanOrEqualTo(ChatStore.maxMessages));
      expect(got.length, ChatStore.maxMessages - 1);
      expect(got.first.mine, true);
      expect(got.last.id, 'extra');
      // The list given is cut to match what was kept.
      expect(all.length, got.length);
      expect(ChatStore.capped([q('a'), a('b')]).length, 2);
    },
  );

  test('a file that cannot be read is the same as none', () async {
    final disk = MemoryDisk();
    disk.held['w.p.list'] = '{not json';
    disk.held['w.p.m.c'] = '[1, 2';
    final store = ChatStore(disk, workspace: 'w', person: 'p');
    expect(await store.conversations(), isEmpty);
    expect(await store.messages('c'), isEmpty);
  });

  test('an entry that cannot be read is passed over, the rest kept', () async {
    final disk = MemoryDisk();
    final at = _t.toIso8601String();
    disk.held['w.p.list'] =
        '[{"id":"x"},7,{"id":"bad","createdAt":"soon","updatedAt":null},'
        '{"title":"no id","createdAt":"$at","updatedAt":"$at"},'
        '{"id":"ok","title":"Kept","createdAt":"$at","updatedAt":"$at"},'
        '{"id":"half","updatedAt":"$at"}]';
    disk.held['w.p.m.ok'] =
        '[{"id":"a","text":"no date"},"x",{"id":"b","at":12},'
        '{"id":"c","mine":true,"at":"$at","text":"Why?"},'
        '{"id":"d","at":"$at","text":"So.","progress":"odd","refs":3}]';
    final store = ChatStore(disk, workspace: 'w', person: 'p');
    final list = await store.conversations();
    expect(list.map((c) => c.id), unorderedEquals(['ok', 'half']));
    final got = await store.messages('ok');
    expect(got.map((m) => m.id), ['c', 'd']);
    // The list can be written to again.
    await store.put(talk('new', minutes: 5));
    expect((await store.conversations()).first.id, 'new');
  });
}
