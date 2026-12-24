// ElvenAI's reply arrives as server-sent events. However the network
// cuts the text up, the same events must come out, and each must be
// read the way the desktop reads it.
import 'package:elvendb/chat/events.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('events come out whole however the text is cut', () {
    const text =
        'data: {"type":"text_delta","content":"Hel"}\n\n'
        'data: {"type":"text_delta","content":"lo 王丽"}\r\n\r\n'
        ': keep-alive\n\n'
        'data: [DONE]\n\n';
    final whole = SseReader().add(text);
    expect(whole.length, 3);
    for (var size = 1; size < 12; size++) {
      final r = SseReader();
      final got = <String>[];
      for (var i = 0; i < text.length; i += size) {
        final end = i + size > text.length ? text.length : i + size;
        got.addAll(r.add(text.substring(i, end)));
      }
      expect(got, whole, reason: 'pieces of $size');
      expect(r.seen, 3);
    }
  });

  test('nothing comes out until an event is closed by a blank line', () {
    final r = SseReader();
    expect(r.add('data: {"type":"status",'), isEmpty);
    expect(r.add('"content":"x"}\n'), isEmpty);
    expect(r.add('\n'), ['{"type":"status","content":"x"}']);
  });

  test(
    'lines of one event are joined; comments and other fields are not data',
    () {
      final r = SseReader();
      final got = r.add(
        'event: message\nid: 7\ndata: {"type":"text_delta",\ndata: "content":"a"}\n\n'
        ': ping\n\n'
        'retry: 100\n\n'
        'data:no space\n\n',
      );
      expect(got, ['{"type":"text_delta",\n"content":"a"}', 'no space']);
      // Only events that carried data are counted for picking up again.
      expect(r.seen, 2);
      final e = ChatEvent.parse(got.first)!;
      expect(e.kind, ChatEventKind.text);
      expect(e.content, 'a');
    },
  );

  test('the end of a reply', () {
    expect(ChatEvent.parse('[DONE]')!.kind, ChatEventKind.done);
    expect(ChatEvent.parse('[DONE] TOKENS: [812]')!.kind, ChatEventKind.done);
    expect(ChatEvent.parse('{}')!.kind, ChatEventKind.done);
  });

  test('what is not understood is passed over', () {
    expect(ChatEvent.parse('not json'), isNull);
    expect(ChatEvent.parse('[1,2]'), isNull);
    expect(ChatEvent.parse('{"type":"something_new"}'), isNull);
    expect(ChatEvent.parse('{"hello":1}'), isNull);
    expect(ChatEvent.parse('{"type":"plan","steps":"no"}'), isNull);
    expect(ChatEvent.parse('{"type":"activity","kind":"query"}'), isNull);
    expect(ChatEvent.parse('{"type":"chart","chart":{"title":"x"}}'), isNull);
    expect(
      ChatEvent.parse('{"type":"suggested_title","content":"  "}'),
      isNull,
    );
  });

  test('each kind of event', () {
    ChatEvent e(String json) => ChatEvent.parse(json)!;
    expect(e('{"type":"text_delta","content":12}').content, '12');
    expect(e('{"type":"clear_text"}').kind, ChatEventKind.clear);
    expect(e('{"type":"status","content":"Looking"}').content, 'Looking');
    expect(e('{"type":"compacting","content":"start"}').content, 'start');
    expect(e('{"type":"compacting_start"}').content, 'start');
    expect(e('{"type":"compacting_done"}').content, 'completed');
    expect(
      e('{"type":"suggested_title","content":" Loans "}').content,
      'Loans',
    );
    expect(e('{"type":"plan","steps":[]}').kind, ChatEventKind.plan);
    expect(
      e('{"type":"activity","id":"a","kind":"query"}').kind,
      ChatEventKind.activity,
    );
    expect(e('{"type":"chart","chart":{"id":"c"}}').kind, ChatEventKind.chart);
    expect(e('{"type":"action","action":{"id":1}}').kind, ChatEventKind.action);
    expect(
      e('{"type":"design","design":{"id":"d"}}').kind,
      ChatEventKind.design,
    );
    expect(e('{"type":"error","content":"no"}').content, 'no');
    expect(e('{"type":"error","error":"bad"}').content, 'bad');
    // An error with no type ends the reply too.
    final bare = e('{"error":"down"}');
    expect(bare.kind, ChatEventKind.error);
    expect(bare.content, 'down');
  });

  test('references name a record, or are left out', () {
    for (final type in ['data_reference', 'data_response', 'graph_response']) {
      final e = ChatEvent.parse(
        '{"type":"$type","references":[{"tableId":"t","rowId":"r"},'
        '{"tableId":"t","display":"no row"},{"tableId":"a::b","rowId":"1","display":"X"}]}',
      )!;
      final refs = e.data as List<ChatRef>;
      expect(refs.length, 2);
      // No name given: left for the page to word.
      expect(refs[0].display, '');
      expect(refs[0].linked, false);
      expect(refs[1].linked, true);
    }
    const a = ChatRef(tableId: 't', rowId: '1', display: 'A');
    const b = ChatRef(tableId: 't', rowId: '2', display: 'B');
    expect(ChatRef.once([a, b, a]).map((r) => r.display), ['A', 'B']);
  });

  test('a shortened conversation comes as a map or as text', () {
    const history =
        '[{"role":"user","content":" hi "},{"role":"system","content":"x"},'
        '{"role":"user","content":"again"},{"role":"assistant","content":""},'
        '{"role":"assistant","content":"yes"}]';
    final asMap = ChatEvent.parse(
      '{"type":"compacted","content":{"history":$history}}',
    )!;
    final inner = '{"history":$history}'.replaceAll('"', r'\"');
    final asText = ChatEvent.parse('{"type":"compacted","content":"$inner"}')!;
    for (final e in [asMap, asText]) {
      expect(e.kind, ChatEventKind.compacted);
      // Only the two sides' turns, trimmed, with turns in a row joined.
      expect(e.data, [
        {'role': 'user', 'content': 'hi\n\nagain'},
        {'role': 'assistant', 'content': 'yes'},
      ]);
    }
  });

  test('a connection that drops mid-event loses nothing when picked up', () {
    String ev(String word) =>
        'data: {"type":"text_delta","content":"$word"}\n\n';
    final r = SseReader();
    // The line drops half-way through the second event.
    final first = r.add('${ev('A')}data: {"type":"text_del');
    expect(r.seen, 1);
    r.cut();
    // The server sends everything after the first again, whole.
    final rest = r.add('${ev('B')}${ev('C')}');
    expect(r.seen, 3);
    expect(
      [
        for (final p in [...first, ...rest]) ChatEvent.parse(p)?.content,
      ],
      ['A', 'B', 'C'],
    );
  });

  test('a shortened conversation without its turns is passed over', () {
    expect(
      ChatEvent.parse('{"type":"compacted","content":{"stats":{}}}'),
      isNull,
    );
    expect(
      ChatEvent.parse('{"type":"compacted","content":{"history":"x"}}'),
      isNull,
    );
    expect(ChatEvent.parse('{"type":"compacted","content":"[1]"}'), isNull);
  });

  test('turns given as blocks are read by their text, tool turns dropped', () {
    expect(
      ChatHistory.entries([
        {'role': 'user', 'content': 'Q'},
        {
          'role': 'assistant',
          'content': [
            {'type': 'tool_use', 'id': 'x', 'name': 'query'},
          ],
        },
        {
          'role': 'user',
          'content': [
            {'type': 'tool_result', 'tool_use_id': 'x', 'content': []},
          ],
        },
        {
          'role': 'assistant',
          'content': [
            {'type': 'text', 'text': 'answer'},
            'and more',
            {'type': 'tool_use', 'id': 'y'},
          ],
        },
        {
          'role': 'user',
          'content': {'type': 'text', 'text': 'next'},
        },
        {'role': 'assistant', 'content': 7},
        {
          'role': 'assistant',
          'content': {'data': 1},
        },
      ]),
      [
        {'role': 'user', 'content': 'Q'},
        {'role': 'assistant', 'content': 'answer\nand more'},
        {'role': 'user', 'content': 'next'},
      ],
    );
  });
}
