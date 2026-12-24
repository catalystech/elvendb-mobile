// What ElvenAI's server sends while it answers: the reply arrives as
// server-sent events on the one response, and each is read into a
// ChatEvent here. Nothing in this file touches the network.
import 'dart:convert';

/// Cuts the text of a response into the payloads of its `data:` events.
/// Text is fed in as it arrives, in pieces of any size.
class SseReader {
  String _held = '';

  /// Events read so far, counting the ones the app has no use for: the
  /// server takes this number to pick a broken reply up where it stopped.
  int seen = 0;

  /// The connection ended. Half an event may be left over from it; the
  /// next connection sends that event again whole, so the half goes.
  /// The count stays: it is where the next connection starts.
  void cut() => _held = '';

  /// Adds [chunk] and returns the payloads it completed.
  List<String> add(String chunk) {
    _held += chunk;
    // A line end cut in two by the network is put back together first.
    var text = _held.replaceAll('\r\n', '\n');
    var kept = '';
    if (text.endsWith('\r')) {
      kept = '\r';
      text = text.substring(0, text.length - 1);
    }
    final out = <String>[];
    var from = 0;
    while (true) {
      final end = text.indexOf('\n\n', from);
      if (end < 0) break;
      final data = _data(text.substring(from, end));
      if (data != null) {
        seen++;
        out.add(data);
      }
      from = end + 2;
    }
    _held = text.substring(from) + kept;
    return out;
  }

  /// What one event carries: its `data:` lines joined, or null when it
  /// has none (a comment the server sends to keep the line open).
  static String? _data(String block) {
    final lines = <String>[];
    for (final line in block.split('\n')) {
      if (line.startsWith(':')) continue;
      if (!line.startsWith('data:')) continue;
      final value = line.substring(5);
      lines.add(value.startsWith(' ') ? value.substring(1) : value);
    }
    return lines.isEmpty ? null : lines.join('\n');
  }
}

enum ChatEventKind {
  /// More of the reply's text.
  text,

  /// The text so far is thrown away.
  clear,

  /// A line about what the server is doing.
  status,

  /// The server is shortening a long conversation ('start'), or has
  /// ('completed').
  compacting,

  /// The shortened conversation to send from now on.
  compacted,

  /// A name for the conversation.
  title,

  /// The whole plan, each time it changes.
  plan,

  /// One thing the assistant does, starting or finishing.
  activity,

  /// A chart, an action to approve, or a design: kept, never drawn on
  /// the phone.
  chart,
  action,
  design,

  /// Records and files the answer rests on.
  references,
  error,
  done,
}

class ChatEvent {
  const ChatEvent(this.kind, {this.content = '', this.data});

  final ChatEventKind kind;
  final String content;

  /// The plan's steps, an activity, a card, the references or the
  /// shortened history, as sent.
  final Object? data;

  static const finished = ChatEvent(ChatEventKind.done);

  /// Reads one payload. Null for anything the app does not know or
  /// cannot read: those are passed over.
  static ChatEvent? parse(String payload) {
    if (payload.startsWith('[DONE]')) return finished;
    Object? json;
    try {
      json = jsonDecode(payload);
    } catch (_) {
      return null;
    }
    if (json is! Map) return null;
    if (json.isEmpty) return finished;
    final type = json['type'];
    final content = _text(json['content']);
    if (type == null) {
      return json['error'] != null
          ? ChatEvent(ChatEventKind.error, content: _text(json['error']))
          : null;
    }
    switch (type) {
      case 'text_delta':
        return ChatEvent(ChatEventKind.text, content: content);
      case 'clear_text':
        return const ChatEvent(ChatEventKind.clear);
      case 'status':
        return ChatEvent(ChatEventKind.status, content: content);
      case 'compacting':
        return ChatEvent(ChatEventKind.compacting, content: content);
      case 'compacting_start':
        return const ChatEvent(ChatEventKind.compacting, content: 'start');
      case 'compacting_done':
        return const ChatEvent(ChatEventKind.compacting, content: 'completed');
      case 'compacted':
        Object? body = json['content'];
        if (body is String) {
          try {
            body = jsonDecode(body);
          } catch (_) {
            return null;
          }
        }
        // Without a list of turns there is nothing to take over; an
        // empty one would wipe what the conversation has kept.
        if (body is! Map || body['history'] is! List) return null;
        return ChatEvent(
          ChatEventKind.compacted,
          data: ChatHistory.entries(body['history']),
        );
      case 'suggested_title':
        final title = content.trim();
        return title.isEmpty
            ? null
            : ChatEvent(ChatEventKind.title, content: title);
      case 'plan':
        final steps = json['steps'];
        return steps is List
            ? ChatEvent(ChatEventKind.plan, data: steps)
            : null;
      case 'activity':
        final id = json['id'];
        return id is String && id.isNotEmpty
            ? ChatEvent(ChatEventKind.activity, data: json)
            : null;
      case 'chart':
        return _card(ChatEventKind.chart, json['chart']);
      case 'action':
        return _card(ChatEventKind.action, json['action']);
      case 'design':
        return _card(ChatEventKind.design, json['design']);
      case 'data_reference':
      case 'data_response':
      case 'graph_response':
        return ChatEvent(
          ChatEventKind.references,
          data: ChatRef.list(json['references']),
        );
      case 'error':
        return ChatEvent(
          ChatEventKind.error,
          content: json['content'] != null ? content : _text(json['error']),
        );
    }
    return null;
  }

  static ChatEvent? _card(ChatEventKind kind, Object? body) {
    if (body is! Map) return null;
    final id = body['id'];
    if (id == null || '$id'.isEmpty) return null;
    return ChatEvent(kind, data: Map<String, dynamic>.from(body));
  }

  static String _text(Object? value) =>
      value == null ? '' : (value is String ? value : '$value');
}

/// A record or file an answer rests on.
class ChatRef {
  const ChatRef({
    required this.tableId,
    required this.rowId,
    required this.display,
  });

  final String tableId;
  final String rowId;

  /// What the server calls it.
  final String display;

  /// A record of another workspace linked to this one: it cannot be
  /// opened from here.
  bool get linked => tableId.contains('::');

  Map<String, dynamic> toJson() => {
    'tableId': tableId,
    'rowId': rowId,
    'display': display,
  };

  /// Reads a list of references, leaving out what names no record.
  static List<ChatRef> list(Object? json) => [
    if (json is List)
      for (final r in json)
        if (r is Map && r['tableId'] is String && r['rowId'] is String)
          ChatRef(
            tableId: r['tableId'],
            rowId: r['rowId'],
            // Left empty when the server names none; the page finds
            // the words for that in the person's language.
            display: r['display'] is String ? r['display'] : '',
          ),
  ];

  /// Each record once, in the order first named.
  static List<ChatRef> once(List<ChatRef> refs) {
    final had = <String>{};
    return [
      for (final r in refs)
        if (had.add('${r.tableId}/${r.rowId}')) r,
    ];
  }
}

/// What is sent to the model as the conversation so far.
class ChatHistory {
  ChatHistory._();

  /// Keeps the person's and the assistant's turns that say something,
  /// and joins turns in a row by the same side into one.
  static List<Map<String, String>> entries(Object? json) {
    final out = <Map<String, String>>[];
    if (json is! List) return out;
    for (final e in json) {
      if (e is! Map) continue;
      final role = e['role'];
      if (role != 'user' && role != 'assistant') continue;
      final text = _words(e['content']).trim();
      if (text.isEmpty) continue;
      if (out.isNotEmpty && out.last['role'] == role) {
        out.last['content'] = '${out.last['content']}\n\n$text';
      } else {
        out.add({'role': role, 'content': text});
      }
    }
    return out;
  }

  /// A turn's content as plain text: a string as it is, a list of
  /// blocks by their text. A turn of tool calls or results alone has
  /// none and is left out, as on the desktop.
  static String _words(Object? content) {
    if (content is String) return content;
    if (content is List) {
      return [
        for (final b in content)
          if (b is String)
            b
          else if (b is Map && b['text'] is String)
            b['text'] as String,
      ].join('\n');
    }
    return content is Map && content['text'] is String
        ? content['text'] as String
        : '';
  }
}
