// How the conversations kept on this phone are set out in the history
// drawer: filtered by what was typed, then under the day they were last
// touched. Nothing here knows about widgets.
import 'package:elvendb/chat/store.dart';

/// How long ago a conversation was last touched, as the drawer says it.
enum ChatAge { today, yesterday, week, earlier }

class ChatDays {
  ChatDays._();

  /// Counted in calendar days, so last night is yesterday even when it
  /// is an hour ago.
  static ChatAge age(DateTime at, DateTime now) {
    final day = DateTime(now.year, now.month, now.day);
    final then = at.toLocal();
    final days = day
        .difference(DateTime(then.year, then.month, then.day))
        .inDays;
    if (days <= 0) return ChatAge.today;
    if (days == 1) return ChatAge.yesterday;
    return days <= 7 ? ChatAge.week : ChatAge.earlier;
  }

  /// Whether [c] is one of those [find] asks for: its name holds the
  /// words, whatever their case. Nothing typed finds everything.
  static bool matches(Conversation c, String find) {
    final words = find.trim().toLowerCase();
    return words.isEmpty || c.title.toLowerCase().contains(words);
  }

  /// The conversations that match [find], newest first, under their
  /// ages. An age with nothing in it is left out.
  static List<(ChatAge, List<Conversation>)> groups(
    Iterable<Conversation> all,
    DateTime now, {
    String find = '',
  }) {
    final shown = [
      for (final c in all)
        if (matches(c, find)) c,
    ]..sort((a, b) => b.updatedAt.compareTo(a.updatedAt));
    return [
      for (final a in ChatAge.values)
        if (shown.any((c) => age(c.updatedAt, now) == a))
          (
            a,
            [
              for (final c in shown)
                if (age(c.updatedAt, now) == a) c,
            ],
          ),
    ];
  }
}
