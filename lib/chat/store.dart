// Conversations with ElvenAI, kept on this phone only: the desktop keeps
// its own in a file of its own, and the server keeps none. Each person
// has their own list in each workspace.
import 'dart:convert';

import 'package:elvendb/chat/disk.dart';
import 'package:elvendb/chat/events.dart';
import 'package:elvendb/chat/modes.dart';
import 'package:elvendb/chat/progress.dart';
import 'package:elvendb/chat/reply.dart';

DateTime? _date(Object? value) =>
    value is String ? DateTime.tryParse(value) : null;

class Conversation {
  Conversation({
    required this.id,
    required this.title,
    required this.createdAt,
    required this.updatedAt,
    this.named = false,
    this.preview = '',
  });

  final String id;

  /// Empty until the first answer names it.
  String title;
  final DateTime createdAt;
  DateTime updatedAt;

  /// The person named it, so the server's suggestions are passed over.
  bool named;

  /// The start of the last thing said, for the list.
  String preview;

  /// Null for an entry that cannot be read: it is passed over, so one
  /// bad entry does not take the rest of the file with it.
  static Conversation? read(Object? json) {
    if (json is! Map) return null;
    final id = json['id'];
    final created = _date(json['createdAt']);
    final updated = _date(json['updatedAt']) ?? created;
    if (id is! String || id.isEmpty || updated == null) return null;
    return Conversation(
      id: id,
      title: '${json['title'] ?? ''}',
      createdAt: created ?? updated,
      updatedAt: updated,
      named: json['named'] == true,
      preview: '${json['preview'] ?? ''}',
    );
  }

  Map<String, dynamic> toJson() => {
    'id': id,
    'title': title,
    'createdAt': createdAt.toUtc().toIso8601String(),
    'updatedAt': updatedAt.toUtc().toIso8601String(),
    if (named) 'named': true,
    if (preview.isNotEmpty) 'preview': preview,
  };
}

class ChatMessage {
  ChatMessage({
    required this.id,
    required this.mine,
    required this.at,
    this.text = '',
    this.runId,
    this.status,
    this.refs = const [],
    this.progress = const ChatProgress(),
    this.fault,
    this.note = '',
    this.rating,
    this.modes,
  });

  final String id;

  /// The person's own words; otherwise a reply.
  final bool mine;
  final DateTime at;
  String text;

  /// A reply's id on the server, which keeps it for a week.
  final String? runId;

  /// A reply's end: 'done', 'canceled' or 'failed'. Null while it is
  /// being written, or when the app closed before it ended.
  String? status;
  List<ChatRef> refs;
  ChatProgress progress;
  ReplyFault? fault;
  String note;

  /// 'up' or 'down' once the person has said.
  String? rating;

  /// How a question was asked, when any switch was on.
  final ChatModes? modes;

  /// Null for an entry that cannot be read; see [Conversation.read].
  static ChatMessage? read(Object? json) {
    if (json is! Map) return null;
    final id = json['id'];
    final at = _date(json['at']);
    if (id is! String || id.isEmpty || at == null) return null;
    try {
      return ChatMessage(
        id: id,
        mine: json['mine'] == true,
        at: at,
        text: '${json['text'] ?? ''}',
        runId: json['runId'] is String ? json['runId'] : null,
        status: json['status'] is String ? json['status'] : null,
        refs: ChatRef.list(json['refs']),
        progress: ChatProgress.fromJson(json['progress']),
        fault: ReplyFault.values.asNameMap()[json['fault']],
        note: '${json['note'] ?? ''}',
        rating: json['rating'] is String ? json['rating'] : null,
        modes: ChatModes.read(json['modes']),
      );
    } catch (_) {
      return null;
    }
  }

  Map<String, dynamic> toJson() => {
    'id': id,
    'at': at.toUtc().toIso8601String(),
    'text': text,
    if (mine) 'mine': true,
    'runId': ?runId,
    'status': ?status,
    if (refs.isNotEmpty) 'refs': [for (final r in refs) r.toJson()],
    if (!progress.blank) 'progress': progress.toJson(),
    'fault': ?fault?.name,
    if (note.isNotEmpty) 'note': note,
    'rating': ?rating,
    if (modes != null && modes!.any) 'modes': modes!.toJson(),
  };
}

class ChatStore {
  ChatStore(this.disk, {required String workspace, required String person})
    : _base = '$workspace.$person';

  final ChatDisk disk;
  final String _base;

  /// How much is kept. The conversations touched longest ago go first;
  /// within one, the oldest messages.
  static const maxConversations = 50;
  static const maxMessages = 200;

  /// How much of the last message the list shows.
  static const _previewLength = 120;

  String get _listName => '$_base.list';

  String _messagesName(String id) => '$_base.m.$id';

  String _historyName(String id) => '$_base.h.$id';

  List<Conversation>? _list;

  // One write at a time, in the order asked for.
  Future<void> _queue = Future.value();

  Future<void> _then(Future<void> Function() job) =>
      _queue = _queue.then((_) => job()).catchError((_) {});

  Object? _decode(String? text) {
    if (text == null) return null;
    try {
      return jsonDecode(text);
    } catch (_) {
      // A file that cannot be read is the same as none.
      return null;
    }
  }

  /// Every conversation, the one touched last first.
  Future<List<Conversation>> conversations() async {
    var list = _list;
    if (list == null) {
      final json = _decode(await disk.read(_listName));
      list = _list = [
        if (json is List)
          for (final c in json) ?Conversation.read(c),
      ];
    }
    list.sort((a, b) => b.updatedAt.compareTo(a.updatedAt));
    return list;
  }

  Future<void> _saveList() async {
    final list = await conversations();
    final over = list.length > maxConversations
        ? list.sublist(maxConversations)
        : const <Conversation>[];
    if (over.isNotEmpty) list.removeRange(maxConversations, list.length);
    await _then(() async {
      await disk.write(
        _listName,
        jsonEncode([for (final c in list) c.toJson()]),
      );
      for (final c in over) {
        await disk.remove(_messagesName(c.id));
        await disk.remove(_historyName(c.id));
      }
    });
  }

  /// Adds or changes a conversation.
  Future<void> put(Conversation c) async {
    final list = await conversations();
    if (!list.any((x) => x.id == c.id)) list.add(c);
    await _saveList();
  }

  Future<void> rename(Conversation c, String title, DateTime now) async {
    c
      ..title = title
      ..named = true
      ..updatedAt = now;
    await put(c);
  }

  Future<void> delete(String id) async {
    final list = await conversations();
    list.removeWhere((c) => c.id == id);
    await _saveList();
    await _then(() async {
      await disk.remove(_messagesName(id));
      await disk.remove(_historyName(id));
    });
  }

  Future<List<ChatMessage>> messages(String id) async {
    await _queue;
    final json = _decode(await disk.read(_messagesName(id)));
    return [
      if (json is List)
        for (final m in json) ?ChatMessage.read(m),
    ];
  }

  /// The newest [maxMessages] of [all], starting at a question so no
  /// answer is left without what it answers.
  static List<ChatMessage> capped(List<ChatMessage> all) {
    if (all.length <= maxMessages) return all;
    var from = all.length - maxMessages;
    while (from < all.length && !all[from].mine) {
      from++;
    }
    return all.sublist(from);
  }

  /// Keeps a conversation's messages, and what the list shows of them.
  Future<void> keep(Conversation c, List<ChatMessage> all) async {
    final kept = capped(all);
    if (kept.length != all.length) {
      all
        ..clear()
        ..addAll(kept);
    }
    final last = all.lastWhere(
      (m) => m.text.trim().isNotEmpty,
      orElse: () => ChatMessage(id: '', mine: true, at: c.updatedAt),
    );
    final flat = last.text.replaceAll(RegExp(r'[*_`#>\[\]]'), '');
    final line = flat.replaceAll(RegExp(r'\s+'), ' ').trim();
    c.preview = line.length > _previewLength
        ? '${line.substring(0, _previewLength)}…'
        : line;
    final text = jsonEncode([for (final m in all) m.toJson()]);
    await _then(() => disk.write(_messagesName(c.id), text));
    await put(c);
  }

  /// The conversation as the server last shortened it; null when it
  /// never has.
  Future<List<Map<String, String>>?> history(String id) async {
    await _queue;
    final json = _decode(await disk.read(_historyName(id)));
    if (json is! List) return null;
    final list = ChatHistory.entries(json);
    return list.isEmpty ? null : list;
  }

  Future<void> keepHistory(String id, List<Map<String, String>> history) =>
      _then(() => disk.write(_historyName(id), jsonEncode(history)));
}
