// A reply while it is written: what each event does to it, how it ends,
// what the page shows for it, and what is sent as the conversation with
// the next question. The desktop's rules, kept the same here.
import 'package:elvendb/chat/events.dart';
import 'package:elvendb/chat/progress.dart';
import 'package:elvendb/chat/reply.dart';
import 'package:elvendb/chat/store.dart';
import 'package:flutter_test/flutter_test.dart';

ChatEvent ev(String json) => ChatEvent.parse(json)!;

ChatMessage mine(String text) =>
    ChatMessage(id: text, mine: true, at: DateTime(2026, 12, 23), text: text);

ChatMessage reply({String? status, String text = ''}) => ChatMessage(
  id: 'r$text$status',
  mine: false,
  at: DateTime(2026, 12, 23),
  runId: 'run',
  status: status,
  text: text,
);

void main() {
  test('text arrives, is cleared, and the reply ends', () {
    final s = ReplyState();
    s.apply(ev('{"type":"status","content":"Looking"}'));
    expect(s.status, 'Looking');
    s.apply(ev('{"type":"text_delta","content":"Wrong"}'));
    s.apply(ev('{"type":"clear_text"}'));
    s.apply(ev('{"type":"text_delta","content":"Hel"}'));
    s.apply(ev('{"type":"text_delta","content":"lo"}'));
    expect(s.text, 'Hello');
    expect(s.complete, false);
    s.apply(ChatEvent.finished);
    expect(s.complete, true);
    expect(s.savedStatus, 'done');
    // Nothing changes once it is over.
    s.apply(ev('{"type":"text_delta","content":"more"}'));
    expect(s.text, 'Hello');
  });

  test('reconnecting is a state of its own until text comes', () {
    final s = ReplyState();
    s.apply(
      ev('{"type":"status","content":"Reconnecting... (attempt 1 of 3)"}'),
    );
    expect(s.retrying, true);
    s.apply(ev('{"type":"text_delta","content":"a"}'));
    expect(s.retrying, false);
  });

  test('plan, activities and cards', () {
    final s = ReplyState();
    s.apply(
      ev(
        '{"type":"plan","steps":[{"title":"A","status":"active"},{"title":"B","status":"odd"}]}',
      ),
    );
    expect(s.progress.plan.map((p) => p.status), ['active', 'pending']);
    s.apply(
      ev(
        '{"type":"activity","id":"1","kind":"query","status":"running","table":"orders"}',
      ),
    );
    expect(s.progress.running!.table, 'orders');
    // Told about again, what the later word leaves out is kept.
    s.apply(ev('{"type":"activity","id":"1","status":"done","count":4}'));
    final a = s.progress.activities.single;
    expect(
      (a.kind, a.table, a.count, a.status),
      ('query', 'orders', 4, 'done'),
    );
    s.apply(ev('{"type":"activity","id":"2","kind":"pdf","name":"Q4"}'));
    s.apply(ev('{"type":"chart","chart":{"id":"c","title":"One"}}'));
    s.apply(ev('{"type":"chart","chart":{"id":"c","title":"Two"}}'));
    s.apply(ev('{"type":"action","action":{"id":"x","kind":"sms"}}'));
    s.apply(ev('{"type":"design","design":{"id":"y","name":"Board"}}'));
    expect(s.progress.charts.single['title'], 'Two');
    expect(s.progress.actions.length, 1);
    expect(s.progress.designs.length, 1);
    // The plan arrives whole and takes the old one's place.
    s.apply(ev('{"type":"plan","steps":[{"title":"A","status":"done"}]}'));
    expect(s.progress.plan.length, 1);
    expect(s.progress.running!.id, '2');
    s.apply(ChatEvent.finished);
    // Over: nothing is left running.
    expect(s.progress.running, isNull);
    final back = ChatProgress.fromJson(s.progress.toJson());
    expect(back.activities.length, 2);
    expect(back.charts.single['id'], 'c');
    expect(back.plan.single.status, 'done');
  });

  test('the step being worked on', () {
    final p = const ChatProgress().withPlan([
      {'title': 'A', 'status': 'done'},
      {'title': 'B', 'status': 'pending'},
      {'title': 'C', 'status': 'active'},
    ]);
    expect(p.current(true)!.title, 'C');
    expect(p.current(false), isNull);
    expect(p.done, 1);
    final q = const ChatProgress().withPlan([
      {'title': 'A', 'status': 'done'},
      {'title': 'B', 'status': 'pending'},
    ]);
    expect(q.current(true)!.title, 'B');
  });

  test('an error ends the reply and keeps what had arrived', () {
    final s = ReplyState();
    s.apply(ev('{"type":"text_delta","content":"Half"}'));
    s.apply(ev('{"type":"error","content":"Model overloaded"}'));
    expect(s.complete, true);
    expect(s.failed, true);
    expect(s.fault, ReplyFault.server);
    expect(s.note, 'Model overloaded');
    expect(s.text, 'Half');
    expect(s.savedStatus, 'failed');
  });

  test('stopping', () {
    final s = ReplyState();
    s.apply(ev('{"type":"text_delta","content":"Half"}'));
    s.cancel();
    expect(s.savedStatus, 'canceled');
    // A failure after Stop does not turn it into a failed reply.
    s.fail(ReplyFault.network);
    expect(s.failed, false);
  });

  test('references add up; a title and a shortened history are kept', () {
    final s = ReplyState();
    s.apply(
      ev(
        '{"type":"data_reference","references":[{"tableId":"t","rowId":"1"}]}',
      ),
    );
    s.apply(
      ev(
        '{"type":"graph_response","references":[{"tableId":"t","rowId":"2"}]}',
      ),
    );
    expect(s.refs.length, 2);
    s.apply(ev('{"type":"suggested_title","content":"Loans"}'));
    expect(s.title, 'Loans');
    s.apply(ev('{"type":"compacting","content":"start"}'));
    expect((s.compacting, s.compacted), (true, false));
    s.apply(ev('{"type":"compacting","content":"completed"}'));
    expect((s.compacting, s.compacted), (false, true));
    s.apply(
      ev(
        '{"type":"compacted","content":{"history":[{"role":"user","content":"q"}]}}',
      ),
    );
    expect(s.history, [
      {'role': 'user', 'content': 'q'},
    ]);
  });

  test('what the page shows for a reply', () {
    // Saved and done.
    var v = ReplyView(reply(status: 'done', text: 'Hi'), null);
    expect(
      (v.working, v.finished, v.failed, v.answered),
      (false, true, false, true),
    );
    // Being written.
    final live = ReplyState();
    v = ReplyView(reply(), live);
    expect((v.working, v.failed, v.task), (true, false, ReplyTask.thinking));
    live.apply(ev('{"type":"status","content":"Reading"}'));
    expect(v.task, ReplyTask.status);
    live.apply(ev('{"type":"activity","id":"1","kind":"count","table":"t"}'));
    expect(v.task, ReplyTask.activity);
    live.apply(ev('{"type":"activity","id":"1","status":"done"}'));
    live.apply(ev('{"type":"text_delta","content":"So"}'));
    expect(v.task, ReplyTask.writing);
    expect(v.text, 'So');
    live.apply(ChatEvent.finished);
    expect((v.working, v.answered), (false, true));
    // Stopped by the person: not failed, even with nothing written.
    final stopped = ReplyState()..cancel();
    v = ReplyView(reply(), stopped);
    expect((v.canceled, v.failed, v.finished), (true, false, true));
    expect(ReplyView(reply(status: 'canceled'), null).canceled, true);
    // Failed while live, or saved as failed.
    final broke = ReplyState()..fail(ReplyFault.auth);
    v = ReplyView(reply(), broke);
    expect((v.failed, v.fault, v.answered), (true, ReplyFault.auth, false));
    expect(ReplyView(reply(status: 'failed'), null).failed, true);
    // Started and never heard of again.
    v = ReplyView(reply(), null);
    expect((v.orphaned, v.failed, v.working), (true, true, false));
    // A good answer with nothing in it has no buttons.
    expect(ReplyView(reply(status: 'done'), null).answered, false);
  });

  test('the conversation sent with a question', () {
    final messages = [
      mine('One'),
      reply(status: 'done', text: 'First answer'),
      mine('Two'),
      reply(status: 'failed'),
      mine('Three'),
    ];
    // Built from the messages: replies that say nothing are passed
    // over, and the questions left side by side are joined.
    expect(
      ChatTurns.build(messages: messages, saved: null, question: 'Three'),
      [
        {'role': 'user', 'content': 'One'},
        {'role': 'assistant', 'content': 'First answer'},
        {'role': 'user', 'content': 'Two\n\nThree'},
      ],
    );
    // With a shortened conversation kept, that and the question.
    expect(
      ChatTurns.build(
        messages: messages,
        saved: [
          {'role': 'user', 'content': 'Summary so far'},
          {'role': 'assistant', 'content': 'Noted'},
        ],
        question: 'Three',
      ),
      [
        {'role': 'user', 'content': 'Summary so far'},
        {'role': 'assistant', 'content': 'Noted'},
        {'role': 'user', 'content': 'Three'},
      ],
    );
  });

  test('the shortened conversation after a reply', () {
    final done = ReplyState()
      ..apply(ev('{"type":"text_delta","content":"A"}'))
      ..apply(ChatEvent.finished);
    // None kept: none is made.
    expect(ChatTurns.after(saved: null, reply: done, question: 'Q'), isNull);
    final saved = [
      {'role': 'user', 'content': 'Old'},
      {'role': 'assistant', 'content': 'Older'},
    ];
    expect(ChatTurns.after(saved: saved, reply: done, question: 'Q'), [
      ...saved,
      {'role': 'user', 'content': 'Q'},
      {'role': 'assistant', 'content': 'A'},
    ]);
    // Shortened during this reply: it already ends with the question.
    final short = ReplyState()
      ..apply(
        ev(
          '{"type":"compacted","content":{"history":[{"role":"user","content":"Sum. Q"}]}}',
        ),
      )
      ..apply(ev('{"type":"text_delta","content":"A"}'))
      ..apply(ChatEvent.finished);
    expect(ChatTurns.after(saved: saved, reply: short, question: 'Q'), [
      {'role': 'user', 'content': 'Sum. Q'},
      {'role': 'assistant', 'content': 'A'},
    ]);
    // A shortened conversation with nothing in it is not one.
    final empty = ReplyState()
      ..apply(ChatEvent(ChatEventKind.compacted, data: <Map<String, String>>[]))
      ..apply(ev('{"type":"text_delta","content":"A"}'))
      ..apply(ChatEvent.finished);
    expect(ChatTurns.after(saved: null, reply: empty, question: 'Q'), isNull);
    expect(ChatTurns.after(saved: saved, reply: empty, question: 'Q'), [
      ...saved,
      {'role': 'user', 'content': 'Q'},
      {'role': 'assistant', 'content': 'A'},
    ]);
    // Stopped or failed: left as it was.
    final stopped = ReplyState()..cancel();
    expect(
      ChatTurns.after(saved: saved, reply: stopped, question: 'Q'),
      same(saved),
    );
    final failed = ReplyState()..fail(ReplyFault.network);
    expect(
      ChatTurns.after(saved: saved, reply: failed, question: 'Q'),
      same(saved),
    );
  });

  test('which reply can be asked for again', () {
    expect(ChatTurns.retryable([]), -1);
    expect(ChatTurns.retryable([mine('Q')]), -1);
    expect(
      ChatTurns.retryable([mine('Q'), reply(status: 'done', text: 'A')]),
      -1,
    );
    expect(ChatTurns.retryable([mine('Q'), reply(status: 'failed')]), 1);
    expect(ChatTurns.retryable([mine('Q'), reply()]), 1);
    expect(
      ChatTurns.retryable([mine('Q'), reply(status: 'done', text: ' ')]),
      1,
    );
    expect(ChatTurns.retryable([mine('Q'), reply(status: 'canceled')]), -1);
    // Not once something has been asked after it.
    expect(
      ChatTurns.retryable([mine('Q'), reply(status: 'failed'), mine('R')]),
      -1,
    );
  });
}
