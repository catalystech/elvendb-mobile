// The line to ElvenAI's server: a question goes up over HTTPS with the
// person's short-lived token, and the reply comes back on the same
// response as a stream of events. A port of the desktop's
// lib/chat/service.dart; the waits and retries are the same.
import 'dart:async';
import 'dart:convert';

import 'package:elvendb/apis/core.dart';
import 'package:elvendb/chat/events.dart';
import 'package:elvendb/chat/modes.dart';
import 'package:elvendb/chat/reply.dart';
import 'package:elvendb/chat/usage.dart';
import 'package:elvendb/config/environment.dart';
import 'package:elvendb/dev/demo.dart';
import 'package:elvendb/dev/demo_chat.dart';
import 'package:http/http.dart' as http;

/// How one try at the reply ended when it did not end well.
class _Broken implements Exception {
  const _Broken(this.fault, {this.again = false, this.note = ''});

  final ReplyFault fault;

  /// Worth trying again.
  final bool again;
  final String note;
}

/// A reply that ended for a reason the page should show.
class ChatFailure {
  const ChatFailure(this.fault, [this.note = '']);

  final ReplyFault fault;
  final String note;
}

/// What a reply's stream carries: events, then at most one failure.
typedef ChatSignal = ({ChatEvent? event, ChatFailure? failure});

class ChatService {
  ChatService._();

  static const _connect = Duration(seconds: 30);
  static const _silence = Duration(seconds: 60);
  static const _tries = 3;

  // The token lasts 15 minutes and making one is rate-limited, so one
  // is used for 10. Held in memory only; never written or logged.
  static String? _token;
  static DateTime? _tokenAt;

  static Future<String?> _bearer() async {
    final core = Core.instance;
    if (core.user == null) return null;
    final at = _tokenAt;
    if (_token != null &&
        at != null &&
        DateTime.now().difference(at) < const Duration(minutes: 10)) {
      return _token;
    }
    try {
      _token = (await core.account.createJWT()).jwt;
      _tokenAt = DateTime.now();
    } catch (_) {
      // Sent without one; the server decides.
      _token = null;
    }
    return _token;
  }

  /// Forgets the token: the server refused it, or the person signed out.
  static void forget() {
    _token = null;
    _tokenAt = null;
  }

  static Future<Map<String, String>> _headers({bool json = false}) async {
    final token = await _bearer();
    return {
      if (json) 'Content-Type': 'application/json',
      if (token != null) 'Authorization': 'Bearer $token',
    };
  }

  static Map<String, dynamic> get _who => {
    'clientId': Core.instance.container.$id,
    'userId': Core.instance.current?.$id,
  };

  /// A plain call to the server. (0, null) when no answer came.
  static Future<(int, Object?)> post(
    String path,
    Map<String, dynamic> body, {
    Duration timeout = const Duration(seconds: 20),
  }) async {
    try {
      final res = await http
          .post(
            Uri.parse('${Environment.mcpEndpoint}$path'),
            headers: await _headers(json: true),
            body: jsonEncode({..._who, ...body}),
          )
          .timeout(timeout);
      if (res.statusCode == 401) forget();
      Object? data;
      try {
        data = jsonDecode(utf8.decode(res.bodyBytes));
      } catch (_) {}
      return (res.statusCode, data);
    } catch (_) {
      return (0, null);
    }
  }

  /// Asks a question and follows the reply [runId].
  static Stream<ChatSignal> ask({
    required String runId,
    required String conversationId,
    required String question,
    required List<Map<String, String>> history,
    ChatModes modes = ChatModes.plain,
  }) {
    if (kDemo) return _events(DemoChat.reply(runId, question, modes));
    final core = Core.instance;
    final client = core.container;
    return _follow(
      runId,
      body: {
        'runId': runId,
        'history': history,
        ...modes.wire,
        'name': core.current?.displayName ?? '',
        'clientName': client.name,
        'clientId': client.$id,
        'databaseId': client.database,
        'subId': client.subscription?.$id,
        'logmode': 'enabled',
        'userId': core.current?.$id,
        'conversationId': conversationId,
      },
    );
  }

  /// Follows a reply that was started earlier, from its first event.
  static Stream<ChatSignal> resume(String runId) =>
      kDemo ? _events(DemoChat.replay(runId)) : _follow(runId);

  static Stream<ChatSignal> _events(Stream<ChatEvent> from) =>
      from.map((e) => (event: e, failure: null));

  /// Tells the server to stop working on [runId]. Closing the line alone
  /// does not: the reply would go on, and go on costing.
  static Future<void> cancel(String runId) async {
    if (kDemo) return;
    final user = Uri.encodeQueryComponent(Core.instance.current?.$id ?? '');
    final uri = Uri.parse(
      '${Environment.mcpEndpoint}/chat/runs/$runId/cancel?userId=$user',
    );
    for (var i = 0; i < _tries; i++) {
      try {
        final res = await http
            .post(uri, headers: await _headers())
            .timeout(const Duration(seconds: 15));
        // Not found: Stop came before the server had started the reply.
        if (res.statusCode != 404) return;
      } catch (_) {
        return;
      }
      await Future<void>.delayed(const Duration(milliseconds: 1500));
    }
  }

  /// Thumbs up or down on an answer. Sent and forgotten.
  static Future<void> rate({
    required String question,
    required String answer,
    required String rating,
  }) async {
    if (kDemo) return;
    await post('/chat/feedback', {
      'question': question,
      'answer': answer.length > 3000 ? answer.substring(0, 3000) : answer,
      'rating': rating,
    });
  }

  /// The reply as a stream that tries again by itself: the question is
  /// sent anew only while nothing has come back, and after that the
  /// reply is picked up where it broke.
  static Stream<ChatSignal> _follow(
    String runId, {
    Map<String, dynamic>? body,
  }) {
    late final StreamController<ChatSignal> out;
    http.Client? client;
    var stopped = false;
    final reader = SseReader();

    void say(ChatEvent e) {
      if (!stopped) out.add((event: e, failure: null));
    }

    // One request. True when the reply came to its end.
    Future<bool> once({required bool send}) async {
      // What the last connection left half-read is sent again whole.
      reader.cut();
      final c = client = http.Client();
      try {
        final http.Request req;
        if (send) {
          req = http.Request(
            'POST',
            Uri.parse('${Environment.mcpEndpoint}/chat'),
          )..body = jsonEncode(body);
        } else {
          final user = Uri.encodeQueryComponent(
            Core.instance.current?.$id ?? '',
          );
          req = http.Request(
            'GET',
            Uri.parse(
              '${Environment.mcpEndpoint}/chat/runs/$runId'
              '?after=${reader.seen}&userId=$user',
            ),
          );
        }
        req.headers.addAll({
          ...await _headers(json: send),
          'Accept': 'text/event-stream',
        });
        final http.StreamedResponse res;
        try {
          res = await c.send(req).timeout(_connect);
        } on TimeoutException {
          throw const _Broken(ReplyFault.network, again: true);
        }
        final code = res.statusCode;
        if (code != 200) {
          if (code == 401) forget();
          if (code == 401 || code == 403) throw const _Broken(ReplyFault.auth);
          if (code == 402) {
            var note = '';
            try {
              final data = jsonDecode(await res.stream.bytesToString());
              if (data is Map && data['error'] is String) note = data['error'];
            } catch (_) {}
            // The figures changed under the page: read them again.
            unawaited(ChatUsage.refresh());
            throw _Broken(ReplyFault.usage, note: note);
          }
          if (code == 404 && !send) throw const _Broken(ReplyFault.gone);
          throw _Broken(ReplyFault.network, again: code == 429 || code >= 500);
        }
        final text = res.stream
            .timeout(_silence)
            .transform(const Utf8Decoder(allowMalformed: true));
        await for (final chunk in text) {
          for (final payload in reader.add(chunk)) {
            final e = ChatEvent.parse(payload);
            if (e == null) continue;
            say(e);
            if (e.kind == ChatEventKind.done || e.kind == ChatEventKind.error) {
              return true;
            }
          }
        }
        // Closed without saying so: the reply ends with what arrived.
        say(ChatEvent.finished);
        return true;
      } on _Broken {
        rethrow;
      } catch (_) {
        // The line dropped, or went quiet for too long.
        throw const _Broken(ReplyFault.network, again: true);
      } finally {
        c.close();
      }
    }

    Future<void> run() async {
      var send = body != null;
      var tries = 0;
      while (!stopped) {
        final before = reader.seen;
        try {
          if (await once(send: send)) break;
        } on _Broken catch (b) {
          if (stopped) break;
          // Once anything has come back the question is never sent
          // again: that would do the work twice.
          if (reader.seen > 0) send = false;
          if (reader.seen > before) tries = 0;
          if (!b.again || tries >= _tries) {
            out.add((event: null, failure: ChatFailure(b.fault, b.note)));
            break;
          }
          tries++;
          say(
            ChatEvent(
              ChatEventKind.status,
              content: 'Reconnecting... (attempt $tries of $_tries)',
            ),
          );
          await Future<void>.delayed(Duration(seconds: 1 << tries));
        }
      }
      if (!out.isClosed) await out.close();
    }

    out = StreamController<ChatSignal>(
      onListen: run,
      onCancel: () {
        stopped = true;
        client?.close();
      },
    );
    return out.stream;
  }
}
