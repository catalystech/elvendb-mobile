// What a paged list is drawn with: the chips that filter it, the pager
// that turns its pages, and the section that puts search, rows and
// every state of the list (reading, empty, failed) together.
import 'package:elvendb/l10n/l10n.dart';
import 'package:elvendb/ui/iconsax.dart';
import 'package:elvendb/ui/paged.dart';
import 'package:elvendb/ui/parts.dart';
import 'package:elvendb/ui/shimmer.dart';
import 'package:elvendb/ui/theme.dart';
import 'package:fluent_ui/fluent_ui.dart';
import 'package:flutter/services.dart';

/// One choice that narrows a list, with how many rows it holds.
class DeckChip extends StatelessWidget {
  const DeckChip({
    super.key,
    required this.label,
    required this.on,
    required this.onTap,
    this.count,
    this.icon,
    this.semanticLabel,
  });

  final String label;

  /// What a chip of only an icon is called aloud.
  final String? semanticLabel;

  /// Shown after the label; a chip that could not be counted has none.
  final String? count;
  final bool on;
  final VoidCallback onTap;

  /// Leads the label, or stands alone when the label is empty.
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    final d = Deck.of(context);
    final fg = on ? d.ground : d.ink;
    return Semantics(
      button: true,
      selected: on,
      label: semanticLabel ?? (label.isEmpty ? null : label),
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        // Drawn 38 high, tapped 44 high.
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 3),
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 160),
            height: 38,
            constraints: const BoxConstraints(minWidth: 44),
            padding: EdgeInsets.symmetric(horizontal: label.isEmpty ? 0 : 14),
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: on ? d.ink : d.sunk,
              borderRadius: BorderRadius.circular(19),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (icon != null) Icon(icon, size: 18, color: fg),
                if (icon != null && label.isNotEmpty) const SizedBox(width: 6),
                if (label.isNotEmpty)
                  ExcludeSemantics(
                    child: Text.rich(
                      TextSpan(
                        children: [
                          TextSpan(text: label),
                          if (count != null)
                            TextSpan(
                              text: '  $count',
                              style: TextStyle(
                                color: (on ? d.ground : d.muted).withValues(
                                  alpha: .8,
                                ),
                                fontWeight: FontWeight.w500,
                              ),
                            ),
                        ],
                      ),
                      style: TextStyle(
                        fontSize: 13.5,
                        fontWeight: FontWeight.w600,
                        color: fg,
                        fontFeatures: const [FontFeature.tabularFigures()],
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// One of the choices a row of chips offers.
class ChipChoice<T> {
  const ChipChoice(this.value, this.label, {this.count});

  final T value;
  final String label;
  final String? count;
}

/// A row of chips to pick one from, run off the screen's edge when
/// they do not all fit. With more than fit, a funnel stands at the
/// head of the row, where it stays while the chips run past it, and
/// opens the same choices as a list.
class DeckChips<T> extends StatefulWidget {
  const DeckChips({
    super.key,
    required this.choices,
    required this.value,
    required this.onChanged,
    this.title,
    this.inset = 20,
  });

  final List<ChipChoice<T>> choices;
  final T value;
  final ValueChanged<T> onChanged;

  /// Heads the list the funnel opens; without it there is no funnel.
  final String? title;

  /// The page's margin, which the row runs through.
  final double inset;

  /// More chips than this seldom fit a phone's width.
  static const fit = 4;

  @override
  State<DeckChips<T>> createState() => _DeckChipsState<T>();
}

class _DeckChipsState<T> extends State<DeckChips<T>> {
  final _keys = <T, GlobalKey>{};
  final _scroll = ScrollController();

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _reveal());
  }

  @override
  void didUpdateWidget(DeckChips<T> old) {
    super.didUpdateWidget(old);
    if (old.value != widget.value) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _reveal());
    }
  }

  /// Brings the chosen chip into view; the later ones start off the
  /// edge of the screen.
  void _reveal() {
    final at = _keys[widget.value]?.currentContext;
    if (at == null) return;
    Scrollable.ensureVisible(
      at,
      alignment: .5,
      duration: const Duration(milliseconds: 220),
      curve: Curves.easeOutCubic,
    );
  }

  void _pick(T value) {
    if (value == widget.value) return;
    HapticFeedback.selectionClick();
    widget.onChanged(value);
  }

  Future<void> _all() async {
    final d = Deck.of(context);
    final got = await deckSheet<ChipChoice<T>>(
      context,
      (context) => ConstrainedBox(
        constraints: BoxConstraints(
          maxHeight: MediaQuery.sizeOf(context).height * .7,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(8, 8, 8, 10),
              child: Text(
                widget.title!,
                style: DeckText.title(d).copyWith(fontSize: 20),
              ),
            ),
            Flexible(
              child: ListView(
                shrinkWrap: true,
                children: [
                  for (final c in widget.choices)
                    DeckRow(
                      title: c.label,
                      trailing: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          if (c.count != null)
                            Text(
                              c.count!,
                              style: DeckText.small(d).copyWith(
                                fontSize: 15,
                                fontFeatures: const [
                                  FontFeature.tabularFigures(),
                                ],
                              ),
                            ),
                          // Every row keeps the tick's room, so the
                          // counts stand in one column.
                          SizedBox(
                            width: 34,
                            child: c.value == widget.value
                                ? Align(
                                    alignment: Alignment.centerRight,
                                    child: MarkIcon(
                                      Mark.check,
                                      color: d.accent,
                                    ),
                                  )
                                : null,
                          ),
                        ],
                      ),
                      onTap: () => Navigator.pop(context, c),
                    ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
    if (got != null && mounted) _pick(got.value);
  }

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    final funnel =
        widget.title != null && widget.choices.length > DeckChips.fit;
    // The chips start this far from the funnel.
    const gap = 8.0;
    final Widget chips = SingleChildScrollView(
      controller: _scroll,
      scrollDirection: Axis.horizontal,
      padding: EdgeInsets.only(
        left: funnel ? gap : widget.inset,
        right: widget.inset,
      ),
      child: Row(
        children: [
          for (final c in widget.choices) ...[
            if (c != widget.choices.first) const SizedBox(width: 8),
            DeckChip(
              key: _keys.putIfAbsent(c.value, GlobalKey.new),
              label: c.label,
              count: c.count,
              on: c.value == widget.value,
              onTap: () => _pick(c.value),
            ),
          ],
        ],
      ),
    );
    return ScrollConfiguration(
      behavior: ScrollConfiguration.of(context).copyWith(scrollbars: false),
      child: !funnel
          ? chips
          : Row(
              children: [
                SizedBox(width: widget.inset),
                DeckChip(
                  label: '',
                  semanticLabel: s.pgFilters,
                  icon: Iconsax.setting_4_outline,
                  on: false,
                  onTap: _all,
                ),
                Expanded(
                  // Chips that have run on fade away beside the funnel
                  // instead of being cut off at it; at rest nothing has.
                  child: ListenableBuilder(
                    listenable: _scroll,
                    builder: (context, child) {
                      final run = _scroll.hasClients ? _scroll.offset : 0.0;
                      final fade = run.clamp(0.0, 28.0);
                      return ShaderMask(
                        blendMode: BlendMode.dstIn,
                        shaderCallback: (box) => LinearGradient(
                          colors: const [Color(0x00000000), Color(0xFF000000)],
                          stops: [gap / box.width, (gap + fade) / box.width],
                        ).createShader(box),
                        child: child,
                      );
                    },
                    child: chips,
                  ),
                ),
              ],
            ),
    );
  }
}

/// Turns the pages of a list: where this page sits in the whole, a
/// step back and a step on, and a tap on the words to go to any page.
class DeckPager extends StatelessWidget {
  const DeckPager({
    super.key,
    required this.span,
    required this.onPage,
    this.busy = false,
  });

  final PageSpan span;

  /// Asked for a page, counted from nought.
  final ValueChanged<int> onPage;
  final bool busy;

  /// "26–50 of 312", "26–50 of 5,000+", or "26–50" with no total known.
  static String range(S s, PageSpan span) {
    final from = countText(span.from), to = countText(span.to);
    final total = span.total;
    return total == null
        ? s.pgRangeOnly(from, to)
        : s.pgRange(from, to, countText(total, plus: span.plus));
  }

  /// "Page 2 of 13", or "Page 2" when the last page is not known.
  static String place(S s, PageSpan span) => span.pages == null
      ? s.pgPage(countText(span.page + 1))
      : s.pgPageOf(countText(span.page + 1), countText(span.pages!));

  void _go(int page) {
    if (page == span.page || page < 0) return;
    HapticFeedback.selectionClick();
    onPage(page);
  }

  Future<void> _jump(BuildContext context) async {
    final to = await deckSheet<int>(context, (_) => _JumpSheet(span: span));
    if (to != null) _go(to);
  }

  @override
  Widget build(BuildContext context) {
    final d = Deck.of(context);
    final s = S.of(context);
    return Container(
      height: 60,
      padding: const EdgeInsets.symmetric(horizontal: 8),
      decoration: BoxDecoration(
        color: d.card,
        borderRadius: BorderRadius.circular(30),
        border: d.isDark ? Border.all(color: d.faint) : null,
        boxShadow: d.isDark ? null : _floating(d),
      ),
      child: Row(
        children: [
          _Turn(
            icon: Iconsax.arrow_left_2_outline,
            label: s.pgPrev,
            onTap: span.hasPrev && !busy ? () => _go(span.page - 1) : null,
          ),
          Expanded(
            child: Semantics(
              button: true,
              hint: s.pgGoTo,
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: () => _jump(context),
                child: AnimatedOpacity(
                  opacity: busy ? .45 : 1,
                  duration: const Duration(milliseconds: 140),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Text(
                          range(s, span),
                          maxLines: 1,
                          style: DeckText.strong(d).copyWith(
                            fontSize: 15,
                            height: 1.2,
                            fontFeatures: const [FontFeature.tabularFigures()],
                          ),
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        place(s, span),
                        maxLines: 1,
                        style: DeckText.small(d).copyWith(
                          fontSize: 12,
                          height: 1.2,
                          fontFeatures: const [FontFeature.tabularFigures()],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
          _Turn(
            icon: Iconsax.arrow_right_3_outline,
            label: s.pgNext,
            onTap: span.hasNext && !busy ? () => _go(span.page + 1) : null,
          ),
        ],
      ),
    );
  }
}

/// A step back or on: 44 across, faint when there is nowhere to go.
class _Turn extends StatelessWidget {
  const _Turn({required this.icon, required this.label, required this.onTap});

  final IconData icon;
  final String label;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final d = Deck.of(context);
    return Semantics(
      button: true,
      enabled: onTap != null,
      label: label,
      child: Tap(
        onTap: onTap,
        child: Container(
          width: 44,
          height: 44,
          decoration: BoxDecoration(color: d.sunk, shape: BoxShape.circle),
          child: Icon(
            icon,
            size: 20,
            color: d.ink.withValues(alpha: onTap == null ? .28 : 1),
          ),
        ),
      ),
    );
  }
}

/// Where to go: the first page, the last where it is known, or any
/// page by its number.
class _JumpSheet extends StatefulWidget {
  const _JumpSheet({required this.span});

  final PageSpan span;

  @override
  State<_JumpSheet> createState() => _JumpSheetState();
}

class _JumpSheetState extends State<_JumpSheet> {
  final _number = TextEditingController();
  final _focus = FocusNode();

  @override
  void initState() {
    super.initState();
    // The sheet is opened to type a number: the cursor is in the field.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _focus.requestFocus();
    });
  }

  @override
  void dispose() {
    _number.dispose();
    _focus.dispose();
    super.dispose();
  }

  /// A number is typed that is past the last page.
  bool get _over {
    final n = int.tryParse(_number.text.trim());
    final pages = widget.span.pages;
    return n != null && pages != null && n > pages;
  }

  /// The page typed, counted from nought; null while it is no page.
  int? get _page {
    final n = int.tryParse(_number.text.trim());
    final pages = widget.span.pages;
    if (n == null || n < 1 || (pages != null && n > pages)) return null;
    return n - 1;
  }

  void _send() {
    final page = _page;
    if (page != null) Navigator.pop(context, page);
  }

  @override
  Widget build(BuildContext context) {
    final d = Deck.of(context);
    final s = S.of(context);
    final span = widget.span;
    final pages = span.pages;
    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(8, 8, 8, 2),
            child: Text(
              s.pgGoTo,
              style: DeckText.title(d).copyWith(fontSize: 20),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(8, 0, 8, 14),
            // Where the list stands; or, in the same line, why the
            // number typed will not do.
            child: Text(
              _over
                  ? s.pgPagesTo(countText(pages!))
                  : [
                      DeckPager.place(s, span),
                      DeckPager.range(s, span),
                    ].join(' · '),
              style: DeckText.small(d).copyWith(
                fontSize: 14,
                color: _over ? d.warm : null,
                fontFeatures: const [FontFeature.tabularFigures()],
              ),
            ),
          ),
          Row(
            children: [
              Expanded(
                child: Container(
                  height: 52,
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: d.sunk,
                    borderRadius: BorderRadius.circular(18),
                  ),
                  child: DeckField(
                    controller: _number,
                    focusNode: _focus,
                    hint: pages == null
                        ? s.pgPageHintOpen
                        : s.pgPageHint(countText(pages)),
                    keyboardType: TextInputType.number,
                    textInputAction: TextInputAction.go,
                    inputFormatters: [
                      FilteringTextInputFormatter.digitsOnly,
                      LengthLimitingTextInputFormatter(7),
                    ],
                    style: DeckText.strong(d).copyWith(
                      fontSize: 17,
                      fontFeatures: const [FontFeature.tabularFigures()],
                    ),
                    onChanged: (_) => setState(() {}),
                    onSubmitted: (_) => _send(),
                  ),
                ),
              ),
              const SizedBox(width: 10),
              SizedBox(
                width: 104,
                child: DeckButton(
                  label: s.pgGo,
                  onPressed: _page == null ? null : _send,
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                child: DeckButton(
                  label: s.pgFirst,
                  kind: DeckButtonKind.quiet,
                  onPressed: span.hasPrev
                      ? () => Navigator.pop(context, 0)
                      : null,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: DeckButton(
                  label: s.pgLast,
                  kind: DeckButtonKind.quiet,
                  // Where the list ends is not known for a total that is
                  // only "at least".
                  onPressed: pages != null && span.page < pages - 1
                      ? () => Navigator.pop(context, pages - 1)
                      : null,
                ),
              ),
            ],
          ),
          const SizedBox(height: 4),
        ],
      ),
    );
  }
}

/// A quiet word that the list has moved since this page was read, and
/// the way to read it again: a small capsule that floats over the
/// list, so the rows under it stay where they are until asked.
class DriftNote extends StatelessWidget {
  const DriftNote({super.key, required this.drift, required this.onRefresh});

  final Drift drift;
  final VoidCallback onRefresh;

  @override
  Widget build(BuildContext context) {
    final d = Deck.of(context);
    final s = S.of(context);
    return Semantics(
      button: true,
      child: Tap(
        onTap: () {
          HapticFeedback.selectionClick();
          onRefresh();
        },
        child: Container(
          height: 44,
          padding: const EdgeInsets.only(left: 16, right: 18),
          decoration: BoxDecoration(
            color: d.card,
            borderRadius: BorderRadius.circular(22),
            border: d.isDark ? Border.all(color: d.faint) : null,
            boxShadow: d.isDark ? null : _floating(d),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 7,
                height: 7,
                decoration: BoxDecoration(
                  color: d.accent,
                  shape: BoxShape.circle,
                ),
              ),
              const SizedBox(width: 9),
              Flexible(
                child: Text(
                  drift == Drift.more ? s.pgNew : s.pgChanged,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: DeckText.small(d).copyWith(fontSize: 14, color: d.ink),
                ),
              ),
              Container(
                width: 1,
                height: 16,
                margin: const EdgeInsets.symmetric(horizontal: 12),
                color: d.faint,
              ),
              Text(
                s.pgRefresh,
                style: DeckText.strong(
                  d,
                ).copyWith(fontSize: 14, color: d.accent),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// The shadow under what floats over a list: the pager, and word of
/// the list having moved.
List<BoxShadow> _floating(Deck d) => [
  BoxShadow(
    color: d.ink.withValues(alpha: .1),
    blurRadius: 28,
    spreadRadius: -6,
    offset: const Offset(0, 12),
  ),
  BoxShadow(
    color: d.ink.withValues(alpha: .05),
    blurRadius: 3,
    offset: const Offset(0, 1),
  ),
];

/// A paged list's own part of a page, top to bottom: the search field,
/// the filters, then the rows or what stands in for them. It sits
/// inside whatever scrolls the page; the pager and word of the list
/// having moved float over that ([PagedFloat]).
class PagedSection<T> extends StatefulWidget {
  const PagedSection({
    super.key,
    required this.controller,
    required this.itemBuilder,
    this.searchHint,
    this.filters,
    this.empty,
    this.skeleton,
    this.inset = 20,
    this.gap = 0,
    this.lead = 12,
  });

  final PagedController<T> controller;
  final Widget Function(BuildContext context, T row) itemBuilder;

  /// The search field's hint; null for a list that cannot be searched.
  final String? searchHint;

  /// The filter chips, hidden while a search is shown: a search looks
  /// through every one of them.
  final Widget? filters;

  /// Said when there is nothing to list and no search to blame.
  final Widget? empty;

  /// The bones shown before the first rows are read, in the shape of
  /// this list's rows; flat rows with a tile when none is given.
  final Widget? skeleton;

  /// The page's margin: the rows keep it, the filters run through it.
  final double inset;

  /// Space under each row, for rows that bring none of their own.
  final double gap;

  /// How much of the page above the section stays in sight when a new
  /// page of rows is scrolled to: breathing room, or a heading's height.
  final double lead;

  @override
  State<PagedSection<T>> createState() => _PagedSectionState<T>();
}

class _PagedSectionState<T> extends State<PagedSection<T>> {
  final _field = TextEditingController();
  late int _page = widget.controller.ask.page;
  late int _slips = widget.controller.slips;

  PagedController<T> get _c => widget.controller;

  @override
  void initState() {
    super.initState();
    _field.text = _c.typed;
    _c.addListener(_changed);
  }

  @override
  void didUpdateWidget(PagedSection<T> old) {
    super.didUpdateWidget(old);
    if (old.controller != widget.controller) {
      old.controller.removeListener(_changed);
      _c.addListener(_changed);
      _field.text = _c.typed;
    }
  }

  @override
  void dispose() {
    _c.removeListener(_changed);
    _field.dispose();
    super.dispose();
  }

  void _changed() {
    if (!mounted) return;
    if (_c.slips != _slips) {
      _slips = _c.slips;
      deckToast(context, S.of(context).couldNotLoad);
    }
    if (_c.ask.page != _page) {
      _page = _c.ask.page;
      WidgetsBinding.instance.addPostFrameCallback((_) => _toTop());
    }
    setState(() {});
  }

  /// A new page starts at its first row, with the search field over it
  /// and [PagedSection.lead] above that. Only ever scrolls up: someone
  /// already above the rows is left where they are.
  void _toTop() {
    if (!mounted) return;
    final box = context.findRenderObject() as RenderBox?;
    final scrollable = Scrollable.maybeOf(context);
    final port = scrollable?.context.findRenderObject();
    if (box == null || scrollable == null || port == null) return;
    final position = scrollable.position;
    // Where the section's top is now, measured from the top of what
    // scrolls it.
    final at = box.localToGlobal(Offset.zero, ancestor: port).dy;
    final top = position.pixels + at - widget.lead;
    if (top >= position.pixels) return;
    position.animateTo(
      top.clamp(position.minScrollExtent, position.maxScrollExtent),
      duration: const Duration(milliseconds: 220),
      curve: Curves.easeOutCubic,
    );
  }

  void _clear() {
    _field.clear();
    _c.type('');
  }

  /// What the search field says of what is typed in it: that it is too
  /// little to ask with, or how many were found.
  String? _note(S s) {
    if (Paged.tooShort(_c.typed)) return s.pgKeepTyping;
    final rows = _c.rows;
    if (!_c.ask.searching || rows == null || rows.isEmpty) return null;
    // Typed on since: the count is of what was asked before.
    if (Paged.query(_c.typed) != _c.ask.search) return null;
    final span = _c.span;
    // A short list of matches is counted as it stands; a paged one by
    // the server.
    return _c.unpaged || span.total == null
        ? s.pgMatches(countText(rows.length, plus: _c.capped), rows.length)
        : s.pgMatches(countText(span.total!, plus: span.plus), span.total!);
  }

  @override
  Widget build(BuildContext context) {
    final d = Deck.of(context);
    final s = S.of(context);
    final rows = _c.rows;
    Widget inset(Widget child) => Padding(
      padding: EdgeInsets.symmetric(horizontal: widget.inset),
      child: child,
    );

    final Widget body;
    if (rows == null) {
      body = _c.error != null
          ? _Failed(
              text: _c.ask.searching ? s.pgSearchFailed : s.couldNotLoad,
              onRetry: _c.refresh,
            )
          // Bones only for a list not yet read; a page being turned
          // keeps its rows, dimmed (below).
          : Shimmer(child: widget.skeleton ?? const BoneRows(count: 8));
    } else if (rows.isEmpty) {
      // A search that found nothing says so in its own words; anything
      // else is the page's to word, where it has words for it.
      body = !_c.ask.searching && widget.empty != null
          ? widget.empty!
          : DeckEmpty(
              icon: _c.ask.searching
                  ? Iconsax.search_normal_1_outline
                  : Iconsax.filter_outline,
              title: s.noMatches,
              sub: _c.ask.searching ? s.pgNoMatchesSub : null,
              top: 56,
            );
    } else {
      body = Arrive(
        child: AnimatedOpacity(
          // The page being left stays in place, dimmed, until the next
          // has been read.
          opacity: _c.busy ? .5 : 1,
          duration: const Duration(milliseconds: 140),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              for (final row in rows)
                Padding(
                  padding: EdgeInsets.only(bottom: widget.gap),
                  child: widget.itemBuilder(context, row),
                ),
              if (_c.capped)
                Padding(
                  padding: const EdgeInsets.fromLTRB(4, 10, 4, 0),
                  child: Text(
                    s.pgFirstMatches(rows.length),
                    textAlign: TextAlign.center,
                    style: DeckText.small(d),
                  ),
                ),
            ],
          ),
        ),
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (widget.searchHint != null) ...[
          inset(
            DeckSearch(
              controller: _field,
              hint: widget.searchHint!,
              busy: _c.waiting || (_c.busy && _c.typed.trim().isNotEmpty),
              note: _note(s),
              onChanged: _c.type,
              onClear: _c.typed.isEmpty ? null : _clear,
            ),
          ),
          const SizedBox(height: 10),
        ],
        if (!_c.ask.searching && widget.filters != null) ...[
          widget.filters!,
          const SizedBox(height: 10),
        ],
        inset(body),
      ],
    );
  }
}

/// Could not be read: says so, and offers to ask again.
class _Failed extends StatelessWidget {
  const _Failed({required this.text, required this.onRetry});

  final String text;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    return Column(
      children: [
        DeckEmpty(icon: Iconsax.info_circle_outline, title: text, top: 56),
        SizedBox(
          width: 168,
          child: DeckButton(
            label: s.tryAgain,
            kind: DeckButtonKind.quiet,
            height: 46,
            radius: 16,
            onPressed: onRetry,
          ),
        ),
        const SizedBox(height: 24),
      ],
    );
  }
}

/// What floats over the bottom of a paged list wherever it scrolls,
/// in reach of a thumb: the pager, whenever there is more than a page,
/// and word of the list having moved since it was read.
/// Neither takes room among the rows, so nothing shifts as they come
/// and go.
class PagedFloat<T> extends StatefulWidget {
  const PagedFloat({
    super.key,
    required this.controller,
    required this.child,
    this.show = true,
    this.bottom,
  });

  final PagedController<T> controller;

  /// Whatever scrolls the list.
  final Widget child;

  /// Off while the list is out of sight on a page that holds more than
  /// the list.
  final bool show;

  /// How far the pager floats above the bottom; above the screen's own
  /// inset when null.
  final double? bottom;

  /// The room a list leaves under its last row so that it scrolls
  /// clear of the pager.
  static const room = 64.0;

  /// Whether [c] has pages to turn, and so a pager afloat.
  static bool paging(PagedController<Object?> c) =>
      c.rows != null && !c.unpaged && !c.span.single;

  @override
  State<PagedFloat<T>> createState() => _PagedFloatState<T>();
}

class _PagedFloatState<T> extends State<PagedFloat<T>> {
  /// What the note last said, kept while it fades away.
  Drift _last = Drift.more;

  @override
  void initState() {
    super.initState();
    widget.controller.addListener(_changed);
  }

  @override
  void didUpdateWidget(PagedFloat<T> old) {
    super.didUpdateWidget(old);
    if (old.controller != widget.controller) {
      old.controller.removeListener(_changed);
      widget.controller.addListener(_changed);
    }
  }

  @override
  void dispose() {
    widget.controller.removeListener(_changed);
    super.dispose();
  }

  void _changed() {
    if (mounted) setState(() {});
  }

  /// Fades and slides [child] in from [from] while [on].
  Widget _afloat({
    required bool on,
    required Offset from,
    required Widget child,
  }) => IgnorePointer(
    ignoring: !on,
    child: AnimatedSlide(
      offset: on ? Offset.zero : from,
      duration: const Duration(milliseconds: 220),
      curve: Curves.easeOutCubic,
      child: AnimatedOpacity(
        opacity: on ? 1 : 0,
        duration: const Duration(milliseconds: 160),
        child: child,
      ),
    ),
  );

  @override
  Widget build(BuildContext context) {
    final c = widget.controller;
    final safe = MediaQuery.paddingOf(context).bottom;
    // Out of the way while the keyboard is up.
    final typing = MediaQuery.viewInsetsOf(context).bottom > 0;
    final paging = widget.show && !typing && PagedFloat.paging(c);
    final moved = widget.show && c.rows != null && c.drift != Drift.none;
    final bottom = widget.bottom ?? (safe > 0 ? safe : 12) + 4;
    return Stack(
      children: [
        Positioned.fill(child: widget.child),
        // Over the pager where there is one, else in its place: at the
        // top it would lie across the page's name.
        AnimatedPositioned(
          duration: const Duration(milliseconds: 220),
          curve: Curves.easeOutCubic,
          left: 20,
          right: 20,
          bottom: bottom + (paging ? 70 : 0),
          child: _afloat(
            on: moved,
            from: const Offset(0, .5),
            child: Center(
              child: DriftNote(
                drift: c.drift == Drift.none ? _last : (_last = c.drift),
                onRefresh: c.refresh,
              ),
            ),
          ),
        ),
        Positioned(
          left: 20,
          right: 20,
          bottom: bottom,
          child: _afloat(
            on: paging,
            from: const Offset(0, .4),
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 420),
                child: DeckPager(span: c.span, busy: c.busy, onPage: c.go),
              ),
            ),
          ),
        ),
      ],
    );
  }
}

/// A pushed page's paged list: [header], then the list's section, in
/// one scroll that pulls down to read again, with the pager afloat
/// over the bottom of it.
class PagedDock<T> extends StatelessWidget {
  const PagedDock({
    super.key,
    required this.controller,
    required this.section,
    this.header,
    this.onRefresh,
    this.scroll,
  });

  final PagedController<T> controller;
  final PagedSection<T> section;

  /// The page's name and whatever else leads it.
  final Widget? header;

  /// Read again on a pull; the controller's own refresh when null.
  final Future<void> Function()? onRefresh;
  final ScrollController? scroll;

  @override
  Widget build(BuildContext context) {
    final d = Deck.of(context);
    final safe = MediaQuery.paddingOf(context).bottom;
    return PagedFloat<T>(
      controller: controller,
      child: DeckRefresh(
        color: d.accent,
        onRefresh: onRefresh ?? controller.refresh,
        child: ListenableBuilder(
          listenable: controller,
          builder: (context, _) => ListView(
            controller: scroll,
            physics: const AlwaysScrollableScrollPhysics(),
            keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
            // The last rows scroll clear of the pager.
            padding: EdgeInsets.only(
              bottom:
                  safe +
                  40 +
                  (PagedFloat.paging(controller) ? PagedFloat.room : 0),
            ),
            children: [?header, section],
          ),
        ),
      ),
    );
  }
}
