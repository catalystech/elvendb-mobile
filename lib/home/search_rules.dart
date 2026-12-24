// The rules of Home's search that need no server: how much must be
// typed, how many matches a group shows, how many requests go out at
// once, and how the list of recent searches is kept.
import 'dart:math' as math;

import 'package:elvendb/ui/paged.dart';

/// What a group shows of what was found for it.
class Found<T> {
  const Found(this.shown, {required this.more});

  final List<T> shown;

  /// There are matches beyond the ones shown, or there may be: the
  /// server was asked only for the first few.
  final bool more;
}

class SearchRules {
  SearchRules._();

  /// Matches shown under one heading.
  static const perGroup = 5;

  /// Rows asked for in one request, as the desktop's search of every
  /// table asks.
  static const perRequest = 10;

  /// Tables searched side by side. Each is a request for every indexed
  /// column, so a large workspace is not asked for everything at once.
  static const atOnce = 4;

  /// What is asked for what was typed; empty while it is too short.
  /// The same rule as every list's own search: three characters, or
  /// two where one is Chinese, Japanese or Korean.
  static String query(String typed) => Paged.query(typed);

  /// The first few of [rows] for a group. [capped] says the server
  /// stopped at its limit, so there may be more than came back.
  static Found<T> cap<T>(
    List<T> rows, {
    bool capped = false,
    int max = perGroup,
  }) => Found(rows.take(max).toList(), more: capped || rows.length > max);

  /// Runs [jobs] in order, never more than [atOnce] at a time. A job
  /// deals with its own failure.
  static Future<void> pooled(
    List<Future<void> Function()> jobs, {
    int atOnce = SearchRules.atOnce,
  }) async {
    var next = 0;
    Future<void> lane() async {
      while (next < jobs.length) {
        await jobs[next++]();
      }
    }

    await Future.wait([
      for (var i = 0; i < math.min(atOnce, jobs.length); i++) lane(),
    ]);
  }
}

/// The searches a person ran lately, newest first.
class Recent {
  Recent._();

  static const max = 8;

  /// [had] with [text] put first. The same words in other capitals are
  /// the same search, kept as typed last.
  static List<String> add(List<String> had, String text) {
    final q = text.trim();
    if (q.isEmpty) return had;
    return [
      q,
      for (final r in had)
        if (r.toLowerCase() != q.toLowerCase()) r,
    ].take(max).toList();
  }
}
