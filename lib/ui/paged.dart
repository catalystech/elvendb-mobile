// A long list read a page at a time: what is asked for, where a page
// sits in the whole, and the controller that keeps page, search,
// filters and order together. Nothing here draws; paged_parts.dart does.
import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:intl/intl.dart';

/// A count as a person reads it: "5,000", and "5,000+" when there may
/// be more.
String countText(int n, {bool plus = false}) =>
    '${NumberFormat.decimalPattern('en').format(n)}${plus ? '+' : ''}';

/// The count of a read that stops at [limit] rows: one that came back
/// full may not be all there is, and says so.
String cappedCount(int n, int limit) => countText(n, plus: n >= limit);

/// The rules every paged list shares.
class Paged {
  Paged._();

  /// Rows to a page: about three screens of them.
  static const size = 25;

  /// The server is not asked to search for less than this many
  /// characters, as on the desktop.
  static const minSearch = 3;

  /// A count the server may have stopped at rather than reached: older
  /// servers count no further than this.
  static const cap = 5000;

  /// How long typing rests before the server is asked.
  static const debounce = Duration(milliseconds: 450);

  /// What is sent to the server for what was typed: the text trimmed,
  /// or nothing while it is too short to ask with. Two characters are
  /// enough when one of them is Chinese, Japanese or Korean, where a
  /// whole name is often two.
  static String query(String typed) {
    final text = typed.trim();
    if (text.length >= minSearch) return text;
    return text.length == 2 && text.runes.any(_wide) ? text : '';
  }

  /// Something is typed, but not yet enough to ask with.
  static bool tooShort(String typed) =>
      typed.trim().isNotEmpty && query(typed).isEmpty;

  static bool _wide(int rune) =>
      (rune >= 0x2E80 && rune <= 0x9FFF) ||
      (rune >= 0xAC00 && rune <= 0xD7AF) ||
      (rune >= 0xF900 && rune <= 0xFAFF);

  /// Where a list's total comes from. The table's kept count stands
  /// only for the whole table, never for part of it; anything searched
  /// or filtered is counted by the server with the page itself.
  static TotalFrom totalFrom({
    required bool wholeTable,
    required PageAsk ask,
    bool counter = true,
  }) => wholeTable && counter && !ask.searching && !ask.filtered
      ? TotalFrom.counter
      : TotalFrom.asked;
}

enum TotalFrom {
  /// The count the server keeps for the whole table.
  counter,

  /// Counted by the server for exactly what is listed.
  asked,
}

typedef PageSort = ({String column, bool ascending});

/// What a list asks for.
class PageAsk {
  const PageAsk({
    this.page = 0,
    this.size = Paged.size,
    this.search = '',
    this.filters = const {},
    this.sort,
  });

  /// Counted from nought.
  final int page;
  final int size;

  /// What to search for, as [Paged.query] gives it; empty for no search.
  final String search;

  /// What each filter is set to, by its name. One that is not set is
  /// not here.
  final Map<String, Object> filters;
  final PageSort? sort;

  int get offset => page * size;
  bool get searching => search.isNotEmpty;
  bool get filtered => filters.isNotEmpty;

  PageAsk at(int page) => PageAsk(
    page: page,
    size: size,
    search: search,
    filters: filters,
    sort: sort,
  );

  PageAsk searched(String search) =>
      PageAsk(size: size, search: search, filters: filters, sort: sort);

  PageAsk sorted(PageSort? sort) =>
      PageAsk(size: size, search: search, filters: filters, sort: sort);

  /// With [key] set to [value], or cleared when that is null. Back to
  /// the first page: the rows are other rows now.
  PageAsk filter(String key, Object? value) => PageAsk(
    size: size,
    search: search,
    filters: {
      for (final e in filters.entries)
        if (e.key != key) e.key: e.value,
      key: ?value,
    },
    sort: sort,
  );

  /// The same rows are being asked for, whichever page of them.
  bool sameList(PageAsk other) =>
      size == other.size &&
      search == other.search &&
      sort == other.sort &&
      mapEquals(filters, other.filters);
}

/// One page as it was read.
class PageOf<T> {
  const PageOf(
    this.rows, {
    this.total,
    this.unpaged = false,
    this.capped = false,
  });

  final List<T> rows;

  /// How many rows there are in all; null when the server was not
  /// asked, or cannot say.
  final int? total;

  /// A short list of what was found, not a page of something longer:
  /// it has no total and no next page.
  final bool unpaged;

  /// An unpaged list that stopped at its limit; there may be more.
  final bool capped;
}

/// Where a page sits in the whole list, ready to be worded.
class PageSpan {
  const PageSpan({
    required this.page,
    required this.from,
    required this.to,
    required this.total,
    required this.plus,
    required this.pages,
    required this.hasNext,
  });

  /// Works it out from the page number, the page size, how many rows
  /// came back ([count]) and the total as far as it is known.
  factory PageSpan.of({
    required int page,
    required int size,
    required int count,
    int? total,
    bool floor = false,
  }) {
    final from = count == 0 ? 0 : page * size + 1;
    final to = page * size + count;
    final full = count >= size;
    var plus = false;
    if (total != null) {
      // A total the rows have already passed was not the whole of it.
      if (to > total) {
        total = to;
        plus = full;
      } else if (floor || total == Paged.cap) {
        // At the cap the count may have stopped short, unless this very
        // page ends the list there.
        plus = full || to < total;
      }
    }
    final exact = total != null && !plus;
    final pages = exact ? (total <= 0 ? 1 : (total - 1) ~/ size + 1) : null;
    return PageSpan(
      page: page,
      from: from,
      to: to,
      total: total,
      plus: plus,
      pages: pages,
      // Without a total to go by, a full page says there may be another.
      hasNext: pages != null ? page < pages - 1 : full,
    );
  }

  final int page;

  /// The first and last row on the page, counted from one; both nought
  /// on an empty page.
  final int from, to;

  /// Null when it is not known.
  final int? total;

  /// The total is at least this, and may be more: "5,000+".
  final bool plus;

  /// Null when the total is unknown or only a floor.
  final int? pages;
  final bool hasNext;

  bool get hasPrev => page > 0;

  /// Everything fits one page, so there is nothing to page through.
  bool get single => !hasPrev && !hasNext;
}

/// Reads one page. [total] says whether the server should count the
/// rows as well; a loader that is not asked to leaves [PageOf.total]
/// null.
typedef PageLoader<T> =
    Future<PageOf<T>> Function(PageAsk ask, {required bool total});

/// The count kept for a whole table, and word of it changing.
class LiveCount {
  const LiveCount({required this.read, this.watch});

  /// The count as it stands; null when none is kept.
  final Future<int?> Function() read;

  /// The count each time it changes, for as long as it is listened to.
  final Stream<int?> Function()? watch;
}

/// How the list has moved since the page on screen was read.
enum Drift { none, more, changed }

/// Holds a list's page, search, filters and order, reads a page at a
/// time, and drops the answer to any question but the latest.
class PagedController<T> extends ChangeNotifier {
  PagedController({
    required this.load,
    PageAsk initial = const PageAsk(),
    this.live,
    this.count,
    this.wholeTable = false,
    this.debounce = Paged.debounce,
  }) : _ask = initial;

  final PageLoader<T> load;

  /// The table's kept count and its changes; null where there is none.
  final LiveCount? live;

  /// Counts the rows a question matches without reading them, to see
  /// whether a filtered list has moved. Optional. Null for an answer
  /// says the count cannot be had cheaply: the list then only says
  /// that it may have changed.
  final Future<int?> Function(PageAsk ask)? count;

  /// With no search and no filter the list is the whole of its table,
  /// so the table's kept count is its total.
  final bool wholeTable;
  final Duration debounce;

  PageAsk _ask;

  /// What the rows on screen answer.
  PageAsk get ask => _ask;

  /// The latest question put, answered yet or not. The next one is
  /// built on it, so a page turned while a search is on its way does
  /// not undo the search.
  late PageAsk _want = _ask;

  /// The page on screen; null until the first has been read.
  List<T>? rows;
  int? total;

  /// The rows are a short list of matches, not a page.
  bool unpaged = false;
  bool capped = false;

  /// A read is on its way.
  bool busy = false;

  /// Why nothing could be read; only while there are no rows to show.
  Object? error;

  /// Counts the reads that failed with rows still on screen, so the
  /// page can say so once each time.
  int slips = 0;

  /// The list moved under the page on screen.
  Drift drift = Drift.none;

  /// What is in the search field, however short.
  String typed = '';

  /// Typing has stopped being answered: the server is about to be asked.
  bool waiting = false;

  int _gen = 0;
  bool _noCounter = false;
  bool _disposed = false;
  Timer? _typing, _recount;
  StreamSubscription<int?>? _watching;

  PageSpan get span => PageSpan.of(
    page: _ask.page,
    size: _ask.size,
    count: rows?.length ?? 0,
    total: total,
  );

  TotalFrom _from(PageAsk ask) => Paged.totalFrom(
    wholeTable: wholeTable,
    ask: ask,
    counter: live != null && !_noCounter,
  );

  /// The first read; also begins listening for the count changing.
  Future<void> start() {
    _listen();
    return _run(_ask, fresh: true);
  }

  Future<void> go(int page) {
    if (page < 0 || unpaged) return Future.value();
    return _run(_want.at(page));
  }

  Future<void> next() => span.hasNext ? go(_ask.page + 1) : Future.value();

  Future<void> prev() => span.hasPrev ? go(_ask.page - 1) : Future.value();

  /// The last page, where the total says which it is.
  Future<void> last() {
    final pages = span.pages;
    return pages == null ? Future.value() : go(pages - 1);
  }

  /// Reads the list again, and the total with it: the page on screen,
  /// or whatever was asked for last if that has not been answered yet,
  /// so a chip or a search just chosen is not undone by a pull.
  Future<void> refresh() => _run(
    // Typing that is still resting has not been asked for at all yet.
    _typing?.isActive ?? false ? _want.searched(Paged.query(typed)) : _want,
    fresh: true,
  );

  /// What was typed into the search field. The server is asked once
  /// typing has rested, and not at all for too little.
  void type(String text) {
    typed = text;
    _typing?.cancel();
    final q = Paged.query(text);
    if (q == _want.search) {
      // Already asked for, or already on screen.
      waiting = false;
      notifyListeners();
      return;
    }
    waiting = true;
    notifyListeners();
    _typing = Timer(debounce, () {
      waiting = false;
      _run(_want.searched(q));
    });
  }

  /// Sets one filter, or clears it with null.
  Future<void> setFilter(String key, Object? value) {
    if (_want.filters[key] == value) return Future.value();
    return _run(_want.filter(key, value));
  }

  Future<void> setSort(PageSort? sort) {
    if (_want.sort == sort) return Future.value();
    return _run(_want.sorted(sort));
  }

  /// Puts [fresh] in place of the row [which] picks out, or takes that
  /// row away when [fresh] is null; the page stays where it is.
  void patch(bool Function(T row) which, T? fresh) {
    final list = rows;
    if (list == null) return;
    final i = list.indexWhere(which);
    if (i < 0) return;
    if (fresh != null) {
      list[i] = fresh;
    } else {
      list.removeAt(i);
      if (total != null && total! > 0) total = total! - 1;
    }
    notifyListeners();
  }

  Future<void> _run(PageAsk next, {bool fresh = false, int tries = 0}) async {
    final gen = ++_gen;
    _typing?.cancel();
    _want = next;
    waiting = false;
    busy = true;
    notifyListeners();
    try {
      final same = next.sameList(_ask) && rows != null;
      final from = _from(next);
      // The server counts on the first page of a list; later pages
      // keep that count.
      final wantTotal =
          from == TotalFrom.asked &&
          (fresh || !same || next.page == 0 || total == null);
      final kept = from == TotalFrom.counter && (fresh || !same)
          ? live!.read().then<int?>((n) => n, onError: (_) => null)
          : null;
      var page = await load(next, total: wantTotal);
      if (gen != _gen || _disposed) return;
      var sum = same && !fresh ? total : null;
      if (page.unpaged) {
        sum = null;
      } else if (kept != null) {
        final n = await kept;
        if (gen != _gen || _disposed) return;
        if (n == null || n < 0) {
          // No count is kept for this table: the server counts instead,
          // from now on.
          _noCounter = true;
          page = await load(next, total: true);
          if (gen != _gen || _disposed) return;
          sum = page.total;
        } else {
          sum = n;
        }
      } else if (wantTotal) {
        sum = page.total;
      }
      // Past the end: rows were removed, or the kept count ran ahead.
      if (!page.unpaged && page.rows.isEmpty && next.page > 0 && tries < 2) {
        if (from == TotalFrom.counter) _noCounter = true;
        final known = _from(next) == TotalFrom.asked ? page.total : null;
        final back = known != null && known > 0
            ? ((known - 1) ~/ next.size).clamp(0, next.page - 1)
            : tries == 0
            ? next.page - 1
            : 0;
        await _run(next.at(back), fresh: true, tries: tries + 1);
        return;
      }
      // A page that came back short is the end of the list, whatever
      // the count said: a kept count runs ahead of what this person may
      // read, and one asked for pages ago may have gone stale.
      final short =
          page.rows.length < next.size &&
          (page.rows.isNotEmpty || next.page == 0);
      if (!page.unpaged && short) {
        final end = next.offset + page.rows.length;
        if (sum != end && from == TotalFrom.counter) _noCounter = true;
        sum = end;
      }
      _ask = next;
      rows = page.rows;
      total = sum;
      unpaged = page.unpaged;
      capped = page.capped;
      error = null;
      if (fresh || !same) drift = Drift.none;
      busy = false;
      notifyListeners();
    } catch (e) {
      if (gen != _gen || _disposed) return;
      busy = false;
      if (rows == null || !next.sameList(_ask)) {
        // A new question with no answer: the old rows are not its rows.
        _ask = next;
        rows = null;
        total = null;
        unpaged = false;
        capped = false;
        error = e;
      } else {
        // The rows on screen stay, and stay the ones to turn from.
        _want = _ask;
        slips++;
      }
      notifyListeners();
    }
  }

  void _listen() {
    final watch = live?.watch;
    if (watch == null || _watching != null) return;
    try {
      // Live word of the count is a bonus: without it the list still
      // reads, and is as fresh as its last read.
      _watching = watch().listen(_moved, onError: (_) {}, cancelOnError: false);
    } catch (_) {}
  }

  void _moved(int? kept) {
    if (_disposed || rows == null) return;
    if (_from(_ask) == TotalFrom.counter) {
      if (kept == null || kept == total) return;
      _drifted(total == null || kept > total! ? Drift.more : Drift.changed);
      return;
    }
    // Already said, and nothing more is learnt until it is read again.
    if (drift != Drift.none) return;
    // The table changed somewhere; whether this list did is asked for,
    // once the changes have settled.
    _recount?.cancel();
    _recount = Timer(const Duration(milliseconds: 600), () async {
      final counter = count;
      if (counter == null || unpaged) return _drifted(Drift.changed);
      final gen = _gen;
      try {
        final n = await counter(_ask);
        if (_disposed || gen != _gen || n == total) return;
        _drifted(
          n != null && total != null && n > total! ? Drift.more : Drift.changed,
        );
      } catch (_) {}
    });
  }

  void _drifted(Drift to) {
    if (_disposed || drift == to) return;
    drift = to;
    notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    _typing?.cancel();
    _recount?.cancel();
    _watching?.cancel();
    super.dispose();
  }
}
