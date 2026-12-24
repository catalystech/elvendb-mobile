import 'package:elvendb/chat/history.dart';
import 'package:elvendb/chat/store.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final now = DateTime(2026, 3, 10, 9, 30);
  Conversation chat(String id, String title, DateTime at) =>
      Conversation(id: id, title: title, createdAt: at, updatedAt: at);

  group('age', () {
    test('goes by the calendar day, not by hours', () {
      expect(ChatDays.age(DateTime(2026, 3, 10, 0, 5), now), ChatAge.today);
      // Ten hours ago, but last night.
      expect(
        ChatDays.age(DateTime(2026, 3, 9, 23, 30), now),
        ChatAge.yesterday,
      );
      expect(ChatDays.age(DateTime(2026, 3, 8, 12), now), ChatAge.week);
      expect(ChatDays.age(DateTime(2026, 3, 3, 12), now), ChatAge.week);
      expect(ChatDays.age(DateTime(2026, 3, 2, 23), now), ChatAge.earlier);
    });

    test('a clock that ran ahead still reads as today', () {
      expect(ChatDays.age(DateTime(2026, 3, 11, 8), now), ChatAge.today);
    });
  });

  group('groups', () {
    final all = [
      chat('a', 'Old budget', DateTime(2026, 1, 4)),
      chat('b', 'Leave left this year', DateTime(2026, 3, 10, 8)),
      chat('c', 'Overdue loans', DateTime(2026, 3, 9, 14)),
      chat('d', 'Budget for March', DateTime(2026, 3, 10, 9)),
      chat('e', 'Tasks due', DateTime(2026, 3, 6)),
    ];

    test('newest first, under their ages', () {
      final got = ChatDays.groups(all, now);
      expect([for (final g in got) g.$1], ChatAge.values);
      expect([for (final c in got[0].$2) c.id], ['d', 'b']);
      expect([for (final c in got[1].$2) c.id], ['c']);
      expect([for (final c in got[2].$2) c.id], ['e']);
      expect([for (final c in got[3].$2) c.id], ['a']);
    });

    test('an age with nothing in it is left out', () {
      final got = ChatDays.groups(all.take(2), now);
      expect([for (final g in got) g.$1], [ChatAge.today, ChatAge.earlier]);
    });

    test('finds by name, whatever the case', () {
      final got = ChatDays.groups(all, now, find: '  BUDGET ');
      expect(
        [
          for (final g in got)
            for (final c in g.$2) c.id,
        ],
        ['d', 'a'],
      );
      expect(ChatDays.groups(all, now, find: 'nothing like it'), isEmpty);
    });

    test('does not reorder the list it was given', () {
      final before = [for (final c in all) c.id];
      ChatDays.groups(all, now);
      expect([for (final c in all) c.id], before);
    });
  });
}
