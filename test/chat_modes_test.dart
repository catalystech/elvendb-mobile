// The switches by ElvenAI's composer: what each combination sends, that
// Reasoning and Deep dive exclude each other and are remembered, and
// that Genius never is.
import 'dart:convert';

import 'package:elvendb/chat/modes.dart';
import 'package:elvendb/chat/store.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  group('what the request says', () {
    Map<String, dynamic> sent(ChatModes m) =>
        jsonDecode(jsonEncode({'runId': 'r', ...m.wire}));

    test('everyday: both false and no mode field at all', () {
      final body = sent(ChatModes.plain);
      expect(body['reasoning'], false);
      expect(body['deepdive'], false);
      expect(body.containsKey('mode'), false);
    });

    test('reasoning', () {
      expect(sent(const ChatModes(reasoning: true)), {
        'runId': 'r',
        'reasoning': true,
        'deepdive': false,
      });
    });

    test('deep dive, spelt as the server reads it', () {
      expect(sent(const ChatModes(deepDive: true)), {
        'runId': 'r',
        'reasoning': false,
        'deepdive': true,
      });
    });

    test('genius alone, and with either of the others', () {
      expect(sent(const ChatModes(genius: true)), {
        'runId': 'r',
        'reasoning': false,
        'deepdive': false,
        'mode': 'genius',
      });
      expect(sent(const ChatModes(genius: true, reasoning: true)), {
        'runId': 'r',
        'reasoning': true,
        'deepdive': false,
        'mode': 'genius',
      });
      expect(sent(const ChatModes(genius: true, deepDive: true)), {
        'runId': 'r',
        'reasoning': false,
        'deepdive': true,
        'mode': 'genius',
      });
    });
  });

  group('the switches', () {
    test('reasoning and deep dive turn each other off', () {
      var m = ChatModes.plain.flip(ChatMode.reasoning);
      expect((m.reasoning, m.deepDive), (true, false));
      m = m.flip(ChatMode.deepDive);
      expect((m.reasoning, m.deepDive), (false, true));
      m = m.flip(ChatMode.reasoning);
      expect((m.reasoning, m.deepDive), (true, false));
      m = m.flip(ChatMode.reasoning);
      expect(m, ChatModes.plain);
    });

    test('genius goes with either and is left alone by them', () {
      var m = ChatModes.plain.flip(ChatMode.genius).flip(ChatMode.reasoning);
      expect((m.reasoning, m.deepDive, m.genius), (true, false, true));
      m = m.flip(ChatMode.deepDive);
      expect((m.reasoning, m.deepDive, m.genius), (false, true, true));
      m = m.flip(ChatMode.genius);
      expect((m.reasoning, m.deepDive, m.genius), (false, true, false));
    });
  });

  group('what is remembered', () {
    test('reasoning and deep dive, under the desktop\'s keys', () async {
      SharedPreferences.setMockInitialValues({});
      final prefs = await SharedPreferences.getInstance();
      expect(ChatModes.remembered(prefs), ChatModes.plain);

      await ChatModes.plain.flip(ChatMode.reasoning).remember(prefs);
      expect(prefs.getBool('isReasoning'), true);
      expect(prefs.getBool('isDeepDive'), false);
      expect(ChatModes.remembered(prefs), const ChatModes(reasoning: true));

      await ChatModes.remembered(prefs).flip(ChatMode.deepDive).remember(prefs);
      expect(prefs.getBool('isReasoning'), false);
      expect(prefs.getBool('isDeepDive'), true);
      expect(ChatModes.remembered(prefs), const ChatModes(deepDive: true));
    });

    test('genius never is', () async {
      SharedPreferences.setMockInitialValues({});
      final prefs = await SharedPreferences.getInstance();
      const on = ChatModes(genius: true, reasoning: true);
      await on.remember(prefs);
      expect(prefs.getKeys(), {'isReasoning', 'isDeepDive'});
      final next = ChatModes.remembered(prefs);
      expect(next.genius, false);
      expect(next.reasoning, true);
    });

    test('nothing to remember with in the demo', () async {
      expect(ChatModes.remembered(null), ChatModes.plain);
      await const ChatModes(reasoning: true).remember(null);
    });

    test('both set by hand reads as one', () async {
      SharedPreferences.setMockInitialValues({
        'isReasoning': true,
        'isDeepDive': true,
      });
      final m = ChatModes.remembered(await SharedPreferences.getInstance());
      expect((m.reasoning, m.deepDive), (false, true));
    });
  });

  test('a question keeps how it was asked, for Try again', () {
    final at = DateTime(2026, 12, 24);
    ChatMessage back(ChatMessage m) =>
        ChatMessage.read(jsonDecode(jsonEncode(m.toJson())))!;
    final asked = back(
      ChatMessage(
        id: 'q',
        mine: true,
        at: at,
        text: 'hi',
        modes: const ChatModes(deepDive: true, genius: true),
      ),
    );
    expect(asked.modes, const ChatModes(deepDive: true, genius: true));
    final plain = ChatMessage(id: 'p', mine: true, at: at, text: 'hi');
    expect(plain.toJson().containsKey('modes'), false);
    expect(back(plain).modes, isNull);
  });
}
