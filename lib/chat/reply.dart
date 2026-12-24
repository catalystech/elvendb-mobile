// One reply as it is written: what each event from the server does to
// it, and what the page should show for it at any moment. The rules are
// the desktop's (lib/chat/analyst_stream_manager.dart and
// stream_message.dart), kept free of widgets so they can be tested.
import 'package:elvendb/chat/events.dart';
import 'package:elvendb/chat/progress.dart';
import 'package:elvendb/chat/store.dart';

/// Why a reply could not be finished, for the line under it.
enum ReplyFault {
  /// The server would not take the sign-in.
  auth,

  /// Usage fees stand in the way; the server's own words say which.
  usage,

  /// The line dropped and could not be picked up again.
  network,

  /// The server kept the reply for a while and no longer has it.
  gone,

  /// The server said so itself, in [ReplyState.note].
  server,
}

/// The reply being written now. Changed in place as events arrive.
class ReplyState {
  String text = '';
  List<ChatRef> refs = [];
  ChatProgress progress = const ChatProgress();

  /// The server's line about what it is doing.
  String status = '';
  bool compacting = false;
  bool compacted = false;
  bool retrying = false;
  bool complete = false;
  bool canceled = false;
  ReplyFault? fault;

  /// What the server said went wrong, in its words.
  String note = '';

  /// A name the server suggests for the conversation.
  String? title;

  /// The conversation, shortened by the server during this reply.
  List<Map<String, String>>? history;

  bool get failed => fault != null;

  /// Takes one event. Nothing changes once the reply is over.
  void apply(ChatEvent e) {
    if (complete) return;
    switch (e.kind) {
      case ChatEventKind.text:
        text += e.content;
        retrying = false;
      case ChatEventKind.clear:
        text = '';
      case ChatEventKind.status:
        status = e.content;
        retrying = e.content.startsWith('Reconnecting...');
      case ChatEventKind.compacting:
        compacting = e.content == 'start';
        compacted = e.content == 'completed';
      case ChatEventKind.compacted:
        final got = e.data;
        if (got is List<Map<String, String>>) history = got;
      case ChatEventKind.title:
        title = e.content;
      case ChatEventKind.plan:
        progress = progress.withPlan(e.data);
      case ChatEventKind.activity:
        progress = progress.withActivity(e.data);
      case ChatEventKind.chart:
        progress = progress.withChart(e.data);
      case ChatEventKind.action:
        progress = progress.withAction(e.data);
      case ChatEventKind.design:
        progress = progress.withDesign(e.data);
      case ChatEventKind.references:
        final got = e.data;
        if (got is List<ChatRef>) refs = [...refs, ...got];
      case ChatEventKind.error:
        fail(ReplyFault.server, e.content);
      case ChatEventKind.done:
        complete = true;
        progress = progress.settled();
    }
  }

  /// Ends the reply as one that did not work. What had arrived stays.
  void fail(ReplyFault why, [String words = '']) {
    if (complete) return;
    fault = why;
    note = words;
    complete = true;
    progress = progress.settled();
  }

  /// The person pressed Stop.
  void cancel() {
    if (complete) return;
    canceled = true;
    complete = true;
    progress = progress.settled();
  }

  /// What to keep of this reply once it is over.
  String get savedStatus =>
      failed ? 'failed' : (canceled ? 'canceled' : 'done');
}

/// What the line under a working reply says.
enum ReplyTask {
  compacting,
  compacted,
  activity,
  writing,
  reconnecting,
  status,
  thinking,
}

/// What the page shows for one reply: the saved reply, with the live
/// state over it while it is the one being written.
class ReplyView {
  ReplyView(this.message, this.live);

  final ChatMessage message;

  /// Set only for the reply being written now.
  final ReplyState? live;

  String get text =>
      live != null && live!.text.isNotEmpty ? live!.text : message.text;

  List<ChatRef> get refs => ChatRef.once(
    live != null && live!.refs.isNotEmpty ? live!.refs : message.refs,
  );

  ChatProgress get progress =>
      live != null && !live!.progress.blank ? live!.progress : message.progress;

  bool get canceled =>
      message.status == 'canceled' ||
      (live != null && live!.complete && live!.canceled && !live!.failed);

  /// Started and never heard of again: no word saved, and not the one
  /// being written.
  bool get orphaned => message.status == null && live == null;

  bool get failed =>
      !canceled &&
      ((live != null && live!.complete && live!.failed) ||
          message.status == 'failed' ||
          orphaned);

  bool get finished =>
      (live != null && live!.complete) ||
      failed ||
      canceled ||
      message.status != null;

  bool get working => !finished;

  ReplyFault? get fault => live?.fault ?? message.fault;

  String get note =>
      live != null && live!.note.isNotEmpty ? live!.note : message.note;

  /// Whether the buttons under a good answer belong here.
  bool get answered => finished && !failed && text.trim().isNotEmpty;

  /// What the assistant is busy with, for the one line that says so.
  ReplyTask get task {
    final l = live;
    if (l == null) return ReplyTask.thinking;
    if (l.compacting) return ReplyTask.compacting;
    if (l.compacted && l.text.isEmpty) return ReplyTask.compacted;
    if (l.retrying) return ReplyTask.reconnecting;
    if (l.progress.running != null) return ReplyTask.activity;
    if (l.text.isNotEmpty) return ReplyTask.writing;
    if (l.status.isNotEmpty) return ReplyTask.status;
    return ReplyTask.thinking;
  }
}

/// The turns to send with a new question.
class ChatTurns {
  ChatTurns._();

  /// The conversation as the model should read it: the shortened one
  /// the server last gave with [question] after it, else every message
  /// that says something ([messages] already ends with the question).
  static List<Map<String, String>> build({
    required List<ChatMessage> messages,
    required List<Map<String, String>>? saved,
    required String question,
  }) => ChatHistory.entries([
    if (saved != null) ...[
      ...saved,
      {'role': 'user', 'content': question},
    ] else
      for (final m in messages)
        if (m.mine)
          {'role': 'user', 'content': m.text}
        else if (m.text.trim().isNotEmpty)
          {'role': 'assistant', 'content': m.text},
  ]);

  /// The shortened conversation after a reply, or null when none is
  /// kept (then it is built from the messages next time).
  static List<Map<String, String>>? after({
    required List<Map<String, String>>? saved,
    required ReplyState reply,
    required String question,
  }) {
    if (reply.canceled || reply.failed) return saved;
    final text = reply.text;
    // The server's shortened version already ends with this question.
    if (reply.history != null && reply.history!.isNotEmpty) {
      return ChatHistory.entries([
        ...reply.history!,
        {'role': 'assistant', 'content': text},
      ]);
    }
    if (saved == null) return null;
    return ChatHistory.entries([
      ...saved,
      {'role': 'user', 'content': question},
      {'role': 'assistant', 'content': text},
    ]);
  }

  /// Whether the last reply can be asked for again, and which: the last
  /// message is a reply that failed or came back empty. Returns its
  /// index, or -1.
  static int retryable(List<ChatMessage> messages) {
    if (messages.length < 2) return -1;
    final last = messages.last;
    if (last.mine || !messages[messages.length - 2].mine) return -1;
    final bad =
        last.status == 'failed' ||
        last.status == null ||
        (last.status == 'done' && last.text.trim().isEmpty);
    return bad ? messages.length - 1 : -1;
  }
}
