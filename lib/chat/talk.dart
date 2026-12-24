// A conversation while it is open: its messages, the reply being
// written, and what Send, Stop and Try again do. The page listens and
// draws; nothing here knows about widgets.
import 'dart:async';

import 'package:appwrite/appwrite.dart' show ID;
import 'package:elvendb/apis/core.dart';
import 'package:elvendb/chat/disk.dart';
import 'package:elvendb/chat/events.dart';
import 'package:elvendb/chat/modes.dart';
import 'package:elvendb/chat/reply.dart';
import 'package:elvendb/chat/service.dart';
import 'package:elvendb/chat/store.dart';
import 'package:elvendb/chat/usage.dart';
import 'package:elvendb/dev/demo.dart';
import 'package:elvendb/dev/demo_chat.dart';
import 'package:flutter/foundation.dart' show ChangeNotifier, Listenable;

/// The signed-in person's conversations in this workspace.
class ChatBook {
  ChatBook._();

  static String? _key;
  static Future<ChatStore>? _store;

  static Future<ChatStore> open() {
    final core = Core.instance;
    final key = '${core.container.$id}.${core.current?.$id}';
    if (_key == key && _store != null) return _store!;
    _key = key;
    return _store = () async {
      final store = ChatStore(
        // The demo keeps nothing between runs.
        kDemo ? MemoryDisk() : ChatDisk.device(),
        workspace: core.container.$id,
        person: core.current?.$id ?? '',
      );
      if (kDemo) await DemoChat.seed(store);
      return store;
    }();
  }

  /// Removes a conversation; a reply still being written for it on the
  /// server is told to stop first, so it does not go on costing.
  static Future<void> delete(ChatStore store, Conversation c) async {
    for (final m in await store.messages(c.id)) {
      if (!m.mine && m.status == null && m.runId != null) {
        unawaited(ChatService.cancel(m.runId!));
      }
    }
    await store.delete(c.id);
  }

  /// Someone else may sign in next.
  static void forget() {
    _key = null;
    _store = null;
    ChatService.forget();
    ChatUsage.forget();
  }
}

class _Ticks extends ChangeNotifier {
  void tick() => notifyListeners();
}

/// Tells its listeners when the conversation itself changes: a message
/// added, a reply ended, a new name. More of the reply being written
/// is told through [writing] instead, so only that reply is redrawn.
class Talk extends ChangeNotifier {
  Talk(this.store, this.conversation);

  final ChatStore store;
  final Conversation conversation;

  /// Null until read from the phone.
  List<ChatMessage>? messages;

  /// The reply being written, and the message it belongs to.
  ReplyState? live;
  String? liveId;

  StreamSubscription<ChatSignal>? _line;
  List<Map<String, String>>? _saved;
  bool _gone = false;
  Timer? _beat;
  final _ticks = _Ticks();

  /// Ticks as the reply being written grows.
  Listenable get writing => _ticks;

  /// How long the server keeps a reply that nobody is following.
  static const kept = Duration(days: 7);

  bool get working => live != null && !live!.complete;

  ReplyView view(ChatMessage m) => ReplyView(m, m.id == liveId ? live : null);

  /// Whether the last reply can be asked for again.
  bool get canRetry =>
      !working && messages != null && ChatTurns.retryable(messages!) >= 0;

  /// The question a reply answers.
  String questionOf(ChatMessage reply) {
    final all = messages ?? const <ChatMessage>[];
    for (var i = all.indexOf(reply) - 1; i >= 0; i--) {
      if (all[i].mine) return all[i].text;
    }
    return '';
  }

  // Tokens arrive faster than the screen needs drawing.
  void _tell({bool now = false}) {
    if (_gone) return;
    if (now) {
      _beat?.cancel();
      _beat = null;
      notifyListeners();
      return;
    }
    _beat ??= Timer(const Duration(milliseconds: 40), () {
      _beat = null;
      if (!_gone) _ticks.tick();
    });
  }

  Future<void> open() async {
    var all = <ChatMessage>[];
    try {
      if (kDemo) await Demo.read(() {});
      all = await store.messages(conversation.id);
      _saved = await store.history(conversation.id);
    } catch (_) {
      // What cannot be read is the same as nothing kept: the page
      // opens empty rather than waiting for good.
    }
    if (_gone) return;
    messages = all;
    _tell(now: true);
    // Fees the balance covers are paid on the way in.
    unawaited(
      ChatUsage.load().then((_) => ChatUsage.settle()).catchError((_) {}),
    );
    _recover();
  }

  /// Replies cut short when the app last closed: the newest is picked
  /// up from the server, which went on writing it; older ones are lost.
  void _recover() {
    final all = messages!;
    final open = [
      for (final m in all)
        if (!m.mine && m.status == null) m,
    ];
    if (open.isEmpty) return;
    final last = open.removeLast();
    for (final m in open) {
      m
        ..status = 'failed'
        ..fault = ReplyFault.gone;
    }
    final fresh =
        last.runId != null && DateTime.now().difference(last.at) < kept;
    if (!fresh) {
      last
        ..status = 'failed'
        ..fault = ReplyFault.gone;
    }
    if (open.isNotEmpty || !fresh) {
      unawaited(store.keep(conversation, all));
    }
    if (fresh) {
      _follow(last, questionOf(last), ChatService.resume(last.runId!), true);
    }
    _tell(now: true);
  }

  void _follow(
    ChatMessage stub,
    String question,
    Stream<ChatSignal> line,
    bool resumed,
  ) {
    final state = live = ReplyState();
    liveId = stub.id;
    void end() {
      _line = null;
      _settle(stub, state, question, resumed);
    }

    _line = line.listen(
      (signal) {
        if (state.complete) return;
        final failure = signal.failure;
        if (failure != null) {
          state.fail(failure.fault, failure.note);
        } else {
          state.apply(signal.event!);
        }
        final title = state.title;
        final renamed =
            title != null && !conversation.named && conversation.title != title;
        if (renamed) conversation.title = title;
        if (state.complete) {
          end();
        } else {
          // A new name is drawn by the page, not by the reply.
          _tell(now: renamed);
        }
      },
      onError: (_) {
        if (state.complete) return;
        state.fail(ReplyFault.network);
        end();
      },
      onDone: () {
        if (state.complete) return;
        state.apply(ChatEvent.finished);
        end();
      },
    );
  }

  void _settle(
    ChatMessage stub,
    ReplyState state,
    String question,
    bool resumed,
  ) {
    // A reply that could not be reached again is shown as failed for
    // now and left as it was, so the next visit tries once more.
    if (resumed && state.fault == ReplyFault.network) {
      _tell(now: true);
      return;
    }
    stub
      ..status = state.savedStatus
      ..text = state.text
      ..refs = ChatRef.once(state.refs)
      ..progress = state.progress
      ..fault = state.fault
      ..note = state.note;
    live = null;
    liveId = null;
    final next = ChatTurns.after(
      saved: _saved,
      reply: state,
      question: question,
    );
    if (next != null && !identical(next, _saved)) {
      _saved = next;
      unawaited(store.keepHistory(conversation.id, next));
    }
    conversation.updatedAt = DateTime.now();
    unawaited(store.keep(conversation, messages!));
    // The month's count has moved.
    unawaited(ChatUsage.load().catchError((_) {}));
    _tell(now: true);
  }

  /// Sends [raw] as the next question. With [again] the question is
  /// already the last message and only the reply is asked for.
  Future<void> send(
    String raw, {
    bool again = false,
    ChatModes modes = ChatModes.plain,
  }) async {
    final text = raw.trim();
    final all = messages;
    if (text.isEmpty || all == null || working || !ChatUsage.canChat) return;
    final now = DateTime.now();
    // What is left of a reply that never came makes way.
    live = null;
    liveId = null;
    if (!again) {
      all.add(
        ChatMessage(
          id: ID.unique(),
          mine: true,
          at: now,
          text: text,
          modes: modes.any ? modes : null,
        ),
      );
    }
    final history = ChatTurns.build(
      messages: all,
      saved: _saved,
      question: text,
    );
    final runId = ID.unique();
    final stub = ChatMessage(id: runId, mine: false, at: now, runId: runId);
    all.add(stub);
    conversation.updatedAt = now;
    // Named after the question until the server suggests better.
    if (conversation.title.isEmpty) {
      final line = text.replaceAll(RegExp(r'\s+'), ' ');
      conversation.title = line.length > 60
          ? '${line.substring(0, 60)}…'
          : line;
    }
    _follow(
      stub,
      text,
      ChatService.ask(
        runId: runId,
        conversationId: conversation.id,
        question: text,
        history: history,
        modes: modes,
      ),
      false,
    );
    _tell(now: true);
    await store.keep(conversation, all);
  }

  /// Stops the reply being written, here and on the server.
  void stop() {
    final state = live;
    final all = messages;
    if (state == null || state.complete || all == null) return;
    final stub = all.firstWhere((m) => m.id == liveId);
    _line?.cancel();
    _line = null;
    if (stub.runId != null) unawaited(ChatService.cancel(stub.runId!));
    state.cancel();
    _settle(stub, state, questionOf(stub), false);
  }

  /// Asks the last question again in place of the reply that failed.
  Future<void> retry() async {
    final all = messages;
    if (all == null || working) return;
    final at = ChatTurns.retryable(all);
    if (at < 0) return;
    final question = all[at - 1].text;
    // Asked again the way it was asked, whatever the switches say now.
    final modes = all[at - 1].modes ?? ChatModes.plain;
    final old = all.removeAt(at);
    // The first try may still be at work on the server (the line
    // dropped, or the app closed on it): it is told to stop, so two
    // replies are not written and paid for.
    final run = old.runId;
    if (run != null &&
        (old.status == null || old.fault == ReplyFault.network)) {
      unawaited(ChatService.cancel(run));
    }
    await send(question, again: true, modes: modes);
  }

  /// Thumbs up or down on an answer.
  void rate(ChatMessage reply, String rating) {
    if (reply.rating == rating) return;
    reply.rating = rating;
    unawaited(store.keep(conversation, messages!));
    unawaited(
      ChatService.rate(
        question: questionOf(reply),
        answer: reply.text,
        rating: rating,
      ),
    );
    _tell(now: true);
  }

  /// The page closed. A reply still being written goes on at the
  /// server and is picked up the next time the conversation opens.
  @override
  void dispose() {
    _gone = true;
    _beat?.cancel();
    _line?.cancel();
    _ticks.dispose();
    super.dispose();
  }
}
