// Demo only: what the demo person searched for and opened before, and
// the marks that let Home's search be seen failing. Nothing in here is
// reachable in a normal build.
import 'package:elvendb/dev/demo_finaxt.dart';
import 'package:elvendb/home/search_rank.dart';
import 'package:elvendb/home/search_repo.dart';

class DemoSearch {
  DemoSearch._();

  /// What the demo person searched for before.
  static const recent = ['overdue 3 days', '8841'];

  /// What they opened from a search: the borrower 张伟.
  static List<String> get opened {
    final found = DemoFinaxt.holders('张伟');
    if (found.isEmpty) return const [];
    final h = found.first;
    return [
      Opened(
        kind: HitKind.borrower,
        id: h.key,
        title: h.name,
        line: h.mobile,
        data: Opened.ofHolder(h),
      ).write(),
    ];
  }

  /// The text to look for: what was typed without the marks below.
  static String text(String q) => q.replaceAll(RegExp(r'!+$'), '').trim();

  /// "LED!!" fails every place searched; "LED!" fails the customers
  /// table and the people, and searches the rest for "LED".
  static void reach(String q, String place) {
    if (q.endsWith('!!') ||
        (q.endsWith('!') && (place == 'customers' || place == 'people'))) {
      throw StateError('The demo is told to fail this search');
    }
  }
}
