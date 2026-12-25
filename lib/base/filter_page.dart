// Narrowing a list of records by rules, the desktop's rule builder made
// for a thumb: the rules as sentences to tap and change, one page that
// builds a rule from a field, a comparison and a value, and the row of
// chips a list shows its rules as.
import 'package:elvendb/apis/core.dart';
import 'package:elvendb/base/cells.dart';
import 'package:elvendb/base/filter_rules.dart';
import 'package:elvendb/base/row_form.dart' show pickRow;
import 'package:elvendb/l10n/l10n.dart';
import 'package:elvendb/models/db.dart';
import 'package:elvendb/ui/iconsax.dart';
import 'package:elvendb/ui/paged_parts.dart';
import 'package:elvendb/ui/parts.dart';
import 'package:elvendb/ui/theme.dart';
import 'package:fluent_ui/fluent_ui.dart';
import 'package:flutter/services.dart';

/// How rules read on screen.
class FilterWords {
  FilterWords._();

  static String column(S s, FilterColumn c) =>
      c.label ??
      switch (c.key) {
        r'$createdAt' => s.createdOn,
        r'$updatedAt' => s.updatedOn,
        _ => c.key,
      };

  /// The comparison as part of a sentence: a number "equals", a date
  /// is "on or after", anything else "is".
  static String op(S s, FilterColumn c, FilterOp op) {
    final number = c.type == FilterType.number;
    final date = c.type == FilterType.date;
    return switch (op) {
      FilterOp.equal => number ? s.filterOpEquals : s.filterOpIs,
      FilterOp.notEqual => number ? s.filterOpNotEquals : s.filterOpIsNot,
      FilterOp.contains => s.filterOpContains,
      FilterOp.notContains => s.filterOpNotContains,
      FilterOp.startsWith => s.filterOpStarts,
      FilterOp.endsWith => s.filterOpEnds,
      FilterOp.greaterThan => date ? s.filterOpAfter : s.filterOpGreater,
      FilterOp.greaterThanEqual =>
        date ? s.filterOpOnAfter : s.filterOpGreaterEq,
      FilterOp.lessThan => date ? s.filterOpBefore : s.filterOpLess,
      FilterOp.lessThanEqual => date ? s.filterOpOnBefore : s.filterOpLessEq,
      FilterOp.isNull => s.filterOpEmpty,
      FilterOp.isNotNull => s.filterOpNotEmpty,
    };
  }

  /// The comparison where room is short: a number's as its sign.
  static String short(S s, FilterColumn c, FilterOp op) =>
      c.type != FilterType.number
      ? FilterWords.op(s, c, op)
      : switch (op) {
          FilterOp.equal => '=',
          FilterOp.notEqual => '≠',
          FilterOp.greaterThan => '>',
          FilterOp.greaterThanEqual => '≥',
          FilterOp.lessThan => '<',
          FilterOp.lessThanEqual => '≤',
          _ => FilterWords.op(s, c, op),
        };

  static String one(S s, FilterRule r, Object v) {
    final c = r.column;
    return switch (c.editor) {
      FilterEditor.choice => Cells.choiceLabel(c.column!, v),
      FilterEditor.money =>
        v is num ? Cells.money(c.column as ColumnCurrency, v) : '$v',
      FilterEditor.whole || FilterEditor.decimal => Cells.grouped(
        v is double && v == v.roundToDouble() ? '${v.toInt()}' : '$v',
      ),
      FilterEditor.date =>
        v is DateTime ? Core.instance.formatDate(v, dateOnly: true) : '$v',
      FilterEditor.tick => v == true ? s.yes : s.no,
      FilterEditor.link => r.names['$v'] ?? '$v',
      // Typed text is quoted, so a space at its end can be seen.
      FilterEditor.text => '“$v”',
    };
  }

  /// What the rule compares with; empty for a rule that needs nothing.
  static String values(S s, FilterRule r) =>
      r.op.valueless ? '' : [for (final v in r.values) one(s, r, v)].join(', ');

  static IconData icon(FilterEditor e) => switch (e) {
    FilterEditor.text => Iconsax.text_outline,
    FilterEditor.choice => Iconsax.task_square_outline,
    FilterEditor.whole || FilterEditor.decimal => Iconsax.hashtag_outline,
    FilterEditor.money => Iconsax.dollar_circle_outline,
    FilterEditor.date => Iconsax.calendar_1_outline,
    FilterEditor.tick => Iconsax.tick_square_outline,
    FilterEditor.link => Iconsax.link_2_outline,
  };
}

/// The rules of a list, to add to, change and take away. Nothing
/// reaches the list until Apply; the cross leaves it as it was.
class FilterPage extends StatefulWidget {
  const FilterPage({super.key, required this.columns, required this.rules});

  /// Opens the builder; gives back the rules to apply, or null when
  /// the person backed out.
  static Future<List<FilterRule>?> open(
    BuildContext context, {
    required List<FilterColumn> columns,
    required List<FilterRule> rules,
  }) => Navigator.of(context).push<List<FilterRule>>(
    deckRoute(
      fullscreenDialog: true,
      builder: (_) => FilterPage(columns: columns, rules: rules),
    ),
  );

  final List<FilterColumn> columns;
  final List<FilterRule> rules;

  @override
  State<FilterPage> createState() => _FilterPageState();
}

class _FilterPageState extends State<FilterPage> {
  late final _rules = [...widget.rules];

  /// How many fields are offered as a start: what fits without the
  /// page becoming the list of fields.
  static const _starts = 9;

  /// Adds a rule; with [column], one that starts from that field.
  Future<void> _add([FilterColumn? column]) async {
    final made = await ConditionPage.open(
      context,
      columns: widget.columns,
      column: column,
    );
    if (made != null && mounted) setState(() => _rules.add(made));
  }

  Future<void> _edit(int i) async {
    final made = await ConditionPage.open(
      context,
      columns: widget.columns,
      rule: _rules[i],
    );
    if (made != null && mounted) setState(() => _rules[i] = made);
  }

  @override
  Widget build(BuildContext context) {
    final d = Deck.of(context);
    final s = S.of(context);
    return DeckPage(
      body: SafeArea(
        bottom: false,
        child: Column(
          children: [
            DeckHead(
              close: true,
              actions: [
                // Holds the cross's width when there is nothing to
                // clear, so the head does not shift.
                if (_rules.isEmpty)
                  const SizedBox(width: 44, height: 44)
                else
                  Tap(
                    onTap: () {
                      HapticFeedback.selectionClick();
                      setState(_rules.clear);
                    },
                    child: Container(
                      height: 44,
                      alignment: Alignment.center,
                      padding: const EdgeInsets.symmetric(horizontal: 6),
                      child: Text(
                        s.filterClearAll,
                        style: DeckText.strong(d).copyWith(color: d.muted),
                      ),
                    ),
                  ),
              ],
            ),
            Expanded(
              child: ListView(
                padding: const EdgeInsets.fromLTRB(20, 18, 20, 24),
                children: [
                  Semantics(
                    header: true,
                    child: Text(s.filterTitle, style: DeckText.headline(d)),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    s.filterSub,
                    style: DeckText.small(d).copyWith(fontSize: 14),
                  ),
                  const SizedBox(height: 22),
                  for (final (i, rule) in _rules.indexed) ...[
                    if (i > 0) const _And(),
                    _RuleCard(
                      rule: rule,
                      onTap: () => _edit(i),
                      onRemove: () => setState(() => _rules.removeAt(i)),
                    ),
                  ],
                  if (_rules.isNotEmpty) const _And(),
                  _AddRow(onTap: _add),
                  // With nothing yet, the fields themselves are a way
                  // in: one tap less than going through the list.
                  if (_rules.isEmpty) ...[
                    const SizedBox(height: 30),
                    Padding(
                      padding: const EdgeInsets.only(left: 2),
                      child: Text(s.filterStart, style: DeckText.label(d)),
                    ),
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 8,
                      runSpacing: 2,
                      children: [
                        for (final c in widget.columns.take(_starts))
                          // Only as wide as its words: left to itself
                          // a chip fills the line it wraps on.
                          IntrinsicWidth(
                            child: DeckChip(
                              icon: FilterWords.icon(c.editor),
                              label: FilterWords.column(s, c),
                              on: false,
                              onTap: () => _add(c),
                            ),
                          ),
                      ],
                    ),
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
      bottomBar: Container(
        color: d.ground,
        child: SafeArea(
          top: false,
          minimum: const EdgeInsets.fromLTRB(20, 10, 20, 14),
          child: DeckButton(
            label: s.filterApply,
            onPressed: () => Navigator.of(context).pop(_rules),
          ),
        ),
      ),
    );
  }
}

/// The disc that says what kind of value a field holds.
class _Disc extends StatelessWidget {
  const _Disc(this.icon, {this.color});

  final IconData icon;
  final Color? color;

  static const size = 40.0;

  @override
  Widget build(BuildContext context) {
    final d = Deck.of(context);
    return Container(
      width: size,
      height: size,
      alignment: Alignment.center,
      decoration: BoxDecoration(color: color ?? d.sunk, shape: BoxShape.circle),
      child: Icon(icon, size: 20, color: d.ink),
    );
  }
}

/// The word between two rules: both must hold.
class _And extends StatelessWidget {
  const _And();

  @override
  Widget build(BuildContext context) {
    final d = Deck.of(context);
    return Padding(
      // Under the discs, so the rules read down as one chain.
      padding: const EdgeInsets.only(left: 14),
      child: Align(
        alignment: Alignment.centerLeft,
        child: SizedBox(
          width: _Disc.size,
          height: 28,
          child: Center(
            child: Text(
              S.of(context).filterAnd,
              style: DeckText.label(d).copyWith(fontSize: 12),
            ),
          ),
        ),
      ),
    );
  }
}

/// One rule as a sentence: tap to change it, the cross to drop it.
class _RuleCard extends StatelessWidget {
  const _RuleCard({
    required this.rule,
    required this.onTap,
    required this.onRemove,
  });

  final FilterRule rule;
  final VoidCallback onTap;
  final VoidCallback onRemove;

  @override
  Widget build(BuildContext context) {
    final d = Deck.of(context);
    final s = S.of(context);
    final c = rule.column;
    final values = FilterWords.values(s, rule);
    final said = DeckText.strong(d).copyWith(fontSize: 16, height: 1.3);
    return Tray(
      radius: 18,
      padding: EdgeInsets.zero,
      child: Row(
        children: [
          Expanded(
            child: Tap(
              onTap: onTap,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(14, 13, 0, 13),
                child: Row(
                  children: [
                    _Disc(FilterWords.icon(c.editor)),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            FilterWords.column(s, c),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: DeckText.label(d),
                          ),
                          const SizedBox(height: 2),
                          Text.rich(
                            TextSpan(
                              children: [
                                TextSpan(
                                  text: FilterWords.op(s, c, rule.op),
                                  style: values.isEmpty
                                      ? null
                                      : TextStyle(
                                          color: d.muted,
                                          fontWeight: FontWeight.w500,
                                        ),
                                ),
                                if (values.isNotEmpty)
                                  TextSpan(text: '  $values'),
                              ],
                            ),
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: said.copyWith(
                              fontFeatures: const [
                                FontFeature.tabularFigures(),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
          Semantics(
            button: true,
            label: s.filterRemove,
            child: Tap(
              onTap: () {
                HapticFeedback.selectionClick();
                onRemove();
              },
              child: SizedBox(
                width: 50,
                height: 56,
                child: Center(
                  child: MarkIcon(Mark.cross, color: d.muted, size: 12),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// "Add condition", shaped as the rule it will become.
class _AddRow extends StatelessWidget {
  const _AddRow({required this.onTap});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final d = Deck.of(context);
    return Semantics(
      button: true,
      child: Tap(
        onTap: () {
          HapticFeedback.selectionClick();
          onTap();
        },
        child: Container(
          height: 66,
          padding: const EdgeInsets.symmetric(horizontal: 14),
          decoration: BoxDecoration(
            color: d.sunk,
            borderRadius: BorderRadius.circular(18),
          ),
          child: Row(
            children: [
              _Disc(Iconsax.add_outline, color: d.card),
              const SizedBox(width: 12),
              Text(
                S.of(context).filterAdd,
                style: DeckText.strong(d).copyWith(fontSize: 16),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// One rule being made or changed: the field, how to compare, and the
/// value, each with the input its kind calls for.
class ConditionPage extends StatefulWidget {
  const ConditionPage({
    super.key,
    required this.columns,
    this.rule,
    this.column,
  });

  /// Gives back the finished rule, or null when the person backed out.
  static Future<FilterRule?> open(
    BuildContext context, {
    required List<FilterColumn> columns,
    FilterRule? rule,
    FilterColumn? column,
  }) => Navigator.of(context).push<FilterRule>(
    deckRoute(
      builder: (_) =>
          ConditionPage(columns: columns, rule: rule, column: column),
    ),
  );

  final List<FilterColumn> columns;

  /// The rule to change; null to make a new one.
  final FilterRule? rule;

  /// For a new rule: the field to start from, already chosen.
  final FilterColumn? column;

  @override
  State<ConditionPage> createState() => _ConditionPageState();
}

class _ConditionPageState extends State<ConditionPage> {
  FilterColumn? _column;
  late FilterOp _op;

  /// The field is being chosen: at the start, and when it is tapped.
  bool _choosing = true;

  /// What is typed: a number, an amount, or text not yet made a pill.
  final _typed = TextEditingController();
  final _focus = FocusNode();

  /// Text values already added, where several are taken.
  final _pills = <String>[];

  /// What was chosen rather than typed: choices, a day, a tick, a
  /// record's id.
  final _picked = <Object>[];
  final _names = <String, String>{};

  @override
  void initState() {
    super.initState();
    final rule = widget.rule;
    if (rule == null) {
      if (widget.column case final c?) {
        _column = c;
        _op = c.ops.first;
        _choosing = false;
      }
      return;
    }
    final c = rule.column;
    _column = c;
    _op = rule.op;
    _choosing = false;
    _names.addAll(rule.names);
    final first = rule.values.firstOrNull;
    switch (c.editor) {
      case FilterEditor.text:
        if (c.several(rule.op)) {
          _pills.addAll([for (final v in rule.values) '$v']);
        } else {
          _typed.text = '${first ?? ''}';
        }
      case FilterEditor.whole || FilterEditor.decimal:
        _typed.text = '${first ?? ''}';
      case FilterEditor.money:
        _typed.text = Cells.major(
          first as num?,
          (c.column as ColumnCurrency).minorUnitsPerMajor,
        );
      case _:
        _picked.addAll(rule.values);
    }
  }

  @override
  void dispose() {
    _typed.dispose();
    _focus.dispose();
    super.dispose();
  }

  void _setColumn(FilterColumn c) {
    HapticFeedback.selectionClick();
    setState(() {
      _choosing = false;
      if (c == _column) return;
      // Another field: nothing said of the last one still stands.
      _column = c;
      _op = c.ops.first;
      _typed.clear();
      _pills.clear();
      _picked.clear();
      _names.clear();
    });
  }

  void _setOp(FilterOp op) {
    if (op == _op) return;
    HapticFeedback.selectionClick();
    final c = _column!;
    setState(() {
      _op = op;
      if (c.several(op)) return;
      // From several values to one: the first is the one kept.
      if (_picked.length > 1) _picked.removeRange(1, _picked.length);
      if (_pills.isNotEmpty) {
        if (_typed.text.trim().isEmpty) _typed.text = _pills.first;
        _pills.clear();
      }
    });
  }

  List<Object> get _values {
    final c = _column!;
    final text = _typed.text.trim();
    switch (c.editor) {
      case FilterEditor.text:
        if (!c.several(_op)) return [if (text.isNotEmpty) text];
        // What is typed and not yet added counts too.
        return [..._pills, if (text.isNotEmpty && !_pills.contains(text)) text];
      case FilterEditor.whole:
        final n = Cells.number(text);
        return [if (n != null && n == n.roundToDouble()) n.toInt()];
      case FilterEditor.decimal:
        return [?Cells.number(text)];
      case FilterEditor.money:
        final per = (c.column as ColumnCurrency).minorUnitsPerMajor;
        return [?Cells.minor(text, per)];
      case _:
        return [..._picked];
    }
  }

  FilterRule get _rule => FilterRule(
    _column!,
    _op,
    _op.valueless ? const [] : _values,
    _column!.editor == FilterEditor.link ? {..._names} : const {},
  );

  void _done() {
    final rule = _rule;
    if (rule.isComplete) Navigator.of(context).pop(rule);
  }

  void _addPill() {
    final text = _typed.text.trim();
    if (text.isEmpty) return;
    setState(() {
      if (!_pills.contains(text)) _pills.add(text);
      _typed.clear();
    });
    // The keyboard's own key lets go of the field; the next value is
    // typed straight on.
    _focus.requestFocus();
  }

  Future<void> _day() async {
    final had = _picked.firstOrNull as DateTime?;
    final picked = await pickDay(
      context,
      initial: had ?? DateTime.now(),
      first: DateTime(1900),
      last: DateTime(2100, 12, 31),
    );
    if (picked == null || !mounted) return;
    setState(() {
      _picked
        ..clear()
        ..add(DateTime(picked.year, picked.month, picked.day));
    });
  }

  Future<void> _record(DBTable table) async {
    final row = await pickRow(
      context,
      table,
      chosen: _picked.firstOrNull as String?,
    );
    if (row == null || !mounted) return;
    setState(() {
      _picked
        ..clear()
        ..add(row.$id);
      _names
        ..clear()
        ..[row.$id] = Cells.title(table, row.data, row.$id);
    });
  }

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    final column = _column;
    // Back from choosing another field returns to the rule, not out
    // of it.
    final inner = _choosing && column != null;
    return PopScope(
      canPop: !inner,
      onPopInvokedWithResult: (popped, _) {
        if (!popped && inner) setState(() => _choosing = false);
      },
      child: DeckPage(
        body: SafeArea(
          child: Column(
            children: [
              const DeckHead(),
              Expanded(
                child: _choosing || column == null
                    ? _fields(context)
                    : _form(context, column),
              ),
              // In the page, not under it, so it rides over the keys
              // while a value is typed.
              if (!_choosing && column != null)
                Padding(
                  padding: const EdgeInsets.fromLTRB(20, 10, 20, 14),
                  child: DeckButton(
                    label: widget.rule == null ? s.filterAdd : s.done,
                    onPressed: _rule.isComplete ? _done : null,
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _fields(BuildContext context) {
    final d = Deck.of(context);
    final s = S.of(context);
    return ListView(
      padding: const EdgeInsets.fromLTRB(12, 18, 12, 24),
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(8, 0, 8, 12),
          child: Semantics(
            header: true,
            child: Text(
              s.filterField,
              style: DeckText.headline(d).copyWith(fontSize: 28),
            ),
          ),
        ),
        for (final c in widget.columns)
          DeckRow(
            leading: _Disc(FilterWords.icon(c.editor)),
            title: FilterWords.column(s, c),
            trailing: c == _column
                ? MarkIcon(Mark.check, color: d.accent)
                : null,
            onTap: () => _setColumn(c),
          ),
      ],
    );
  }

  Widget _form(BuildContext context, FilterColumn c) {
    final d = Deck.of(context);
    final s = S.of(context);
    return ListView(
      keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
      padding: const EdgeInsets.fromLTRB(20, 18, 20, 24),
      children: [
        Text(s.filterWhere, style: DeckText.small(d).copyWith(fontSize: 14)),
        const SizedBox(height: 4),
        // The field leads as the page's name, and is the way back to
        // the list of fields.
        Tap(
          onTap: () => setState(() => _choosing = true),
          child: Row(
            children: [
              Flexible(
                child: Text(
                  FilterWords.column(s, c),
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: DeckText.headline(d).copyWith(fontSize: 28),
                ),
              ),
              const SizedBox(width: 8),
              Padding(
                padding: const EdgeInsets.only(top: 4),
                child: Icon(
                  Iconsax.arrow_down_1_outline,
                  size: 20,
                  color: d.muted,
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 16),
        Wrap(
          spacing: 8,
          runSpacing: 2,
          children: [
            for (final op in c.ops)
              IntrinsicWidth(
                child: DeckChip(
                  label: FilterWords.op(s, c, op),
                  on: op == _op,
                  onTap: () => _setOp(op),
                ),
              ),
          ],
        ),
        const SizedBox(height: 20),
        _op.valueless
            ? Text(s.filterNoValue, style: DeckText.small(d))
            : _editor(context, c),
      ],
    );
  }

  Widget _editor(BuildContext context, FilterColumn c) {
    final d = Deck.of(context);
    final s = S.of(context);
    final several = c.several(_op);
    switch (c.editor) {
      case FilterEditor.choice:
        final choices = Cells.choices(c.column!);
        return _Options(
          several: several,
          labels: [for (final (_, label) in choices) label],
          on: [
            for (final (stored, _) in choices)
              _picked.any((v) => '$v' == '$stored'),
          ],
          onTap: (i) {
            HapticFeedback.selectionClick();
            final stored = choices[i].$1;
            setState(() {
              final had = _picked.any((v) => '$v' == '$stored');
              if (!several) _picked.clear();
              _picked.removeWhere((v) => '$v' == '$stored');
              if (!had || !several) _picked.add(stored);
            });
          },
        );
      case FilterEditor.tick:
        final now = _picked.firstOrNull;
        void set(bool v) {
          HapticFeedback.selectionClick();
          setState(() {
            _picked
              ..clear()
              ..add(v);
          });
        }
        return Row(
          children: [
            Expanded(
              child: _Tile(
                label: s.yes,
                mark: Mark.check,
                on: now == true,
                onTap: () => set(true),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: _Tile(
                label: s.no,
                mark: Mark.cross,
                on: now == false,
                onTap: () => set(false),
              ),
            ),
          ],
        );
      case FilterEditor.date:
        final day = _picked.firstOrNull;
        return _PickBox(
          icon: Iconsax.calendar_1_outline,
          text: day is DateTime
              ? Core.instance.formatDate(day, dateOnly: true)
              : null,
          hint: s.filterChooseDate,
          onTap: _day,
        );
      case FilterEditor.link:
        final table = Cells.table(c.related ?? '');
        final id = _picked.firstOrNull;
        return _PickBox(
          icon: Iconsax.link_2_outline,
          text: id == null ? null : _names['$id'] ?? '$id',
          hint: s.filterChooseRecord,
          onTap: table == null ? null : () => _record(table),
        );
      case FilterEditor.whole || FilterEditor.decimal || FilterEditor.money:
        final money = c.column is ColumnCurrency
            ? c.column as ColumnCurrency
            : null;
        final value = _values.firstOrNull;
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _Box(
              child: Row(
                children: [
                  if (money != null) ...[
                    Text(
                      money.sign,
                      style: TextStyle(
                        fontSize: 22,
                        fontWeight: FontWeight.w600,
                        color: d.muted,
                      ),
                    ),
                    const SizedBox(width: 10),
                  ],
                  Expanded(
                    child: DeckField(
                      controller: _typed,
                      hint: '0',
                      keyboardType: TextInputType.numberWithOptions(
                        signed: true,
                        decimal: c.editor != FilterEditor.whole,
                      ),
                      textInputAction: TextInputAction.done,
                      style: TextStyle(
                        fontSize: 24,
                        fontWeight: FontWeight.w600,
                        letterSpacing: -.4,
                        color: d.ink,
                        fontFeatures: const [FontFeature.tabularFigures()],
                      ),
                      onChanged: (_) => setState(() {}),
                      onSubmitted: (_) => _done(),
                    ),
                  ),
                ],
              ),
            ),
            // The amount as it will be read back, so a slipped digit
            // shows before the list does.
            if (money != null && value is int)
              Padding(
                padding: const EdgeInsets.fromLTRB(4, 10, 4, 0),
                child: Text(
                  Cells.money(money, value),
                  style: DeckText.small(d).copyWith(
                    fontSize: 14,
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                ),
              ),
          ],
        );
      case FilterEditor.text:
        final pending = _typed.text.trim().isNotEmpty;
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (several && _pills.isNotEmpty) ...[
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final text in _pills)
                    _ValuePill(
                      text: text,
                      onRemove: () => setState(() => _pills.remove(text)),
                    ),
                ],
              ),
              const SizedBox(height: 12),
            ],
            _Box(
              height: 56,
              child: Row(
                children: [
                  Expanded(
                    child: DeckField(
                      controller: _typed,
                      focusNode: _focus,
                      hint: s.filterTypeValue,
                      autocorrect: false,
                      textInputAction: TextInputAction.done,
                      style: DeckText.body(d).copyWith(fontSize: 17),
                      onChanged: (_) => setState(() {}),
                      // With several taken, the keyboard's own key
                      // adds one and stays for the next.
                      onSubmitted: (_) => several ? _addPill() : _done(),
                    ),
                  ),
                  if (several && pending)
                    Tap(
                      onTap: _addPill,
                      child: Padding(
                        padding: const EdgeInsets.fromLTRB(12, 10, 0, 10),
                        child: Text(
                          s.filterAddValue,
                          style: DeckText.strong(d).copyWith(color: d.accent),
                        ),
                      ),
                    ),
                ],
              ),
            ),
            if (several)
              Padding(
                padding: const EdgeInsets.fromLTRB(4, 10, 4, 0),
                child: Text(
                  _op.negative ? s.filterNoneNote : s.filterAnyNote,
                  style: DeckText.small(d),
                ),
              ),
          ],
        );
    }
  }
}

/// The soft box a typed value sits in.
class _Box extends StatelessWidget {
  const _Box({required this.child, this.height = 64});

  final Widget child;
  final double height;

  @override
  Widget build(BuildContext context) {
    final d = Deck.of(context);
    return Container(
      height: height,
      alignment: Alignment.centerLeft,
      padding: const EdgeInsets.symmetric(horizontal: 18),
      decoration: BoxDecoration(
        color: d.sunk,
        borderRadius: BorderRadius.circular(18),
      ),
      child: child,
    );
  }
}

/// A value that is chosen elsewhere: a day from the calendar, a record
/// from its table.
class _PickBox extends StatelessWidget {
  const _PickBox({
    required this.icon,
    required this.text,
    required this.hint,
    required this.onTap,
  });

  final IconData icon;
  final String? text;
  final String hint;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final d = Deck.of(context);
    return Tap(
      onTap: onTap,
      child: _Box(
        child: Row(
          children: [
            Icon(icon, size: 22, color: text == null ? d.muted : d.ink),
            const SizedBox(width: 14),
            Expanded(
              child: Text(
                text ?? hint,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: DeckText.strong(d).copyWith(
                  fontSize: 17,
                  color: text == null ? d.muted : d.ink,
                  fontWeight: text == null ? FontWeight.w500 : FontWeight.w600,
                ),
              ),
            ),
            const SizedBox(width: 8),
            Icon(Iconsax.arrow_right_3_outline, size: 18, color: d.muted),
          ],
        ),
      ),
    );
  }
}

/// Yes or no, as two tiles a thumb cannot miss.
class _Tile extends StatelessWidget {
  const _Tile({
    required this.label,
    required this.mark,
    required this.on,
    required this.onTap,
  });

  final String label;
  final Mark mark;
  final bool on;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final d = Deck.of(context);
    final fg = on ? d.ground : d.ink;
    return Semantics(
      button: true,
      selected: on,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 160),
          height: 64,
          decoration: BoxDecoration(
            color: on ? d.ink : d.sunk,
            borderRadius: BorderRadius.circular(18),
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              MarkIcon(mark, color: fg, size: 13),
              const SizedBox(width: 10),
              Text(
                label,
                style: DeckText.strong(d).copyWith(fontSize: 17, color: fg),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// A column's choices by their labels, ticked as they are chosen.
class _Options extends StatelessWidget {
  const _Options({
    required this.labels,
    required this.on,
    required this.several,
    required this.onTap,
  });

  final List<String> labels;
  final List<bool> on;
  final bool several;
  final ValueChanged<int> onTap;

  @override
  Widget build(BuildContext context) {
    final d = Deck.of(context);
    return Container(
      decoration: BoxDecoration(
        color: d.card,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: d.faint),
      ),
      child: Column(
        children: [
          for (final (i, label) in labels.indexed)
            Semantics(
              button: true,
              selected: on[i],
              child: Tap(
                onTap: () => onTap(i),
                child: Container(
                  constraints: const BoxConstraints(minHeight: 54),
                  padding: const EdgeInsets.fromLTRB(18, 10, 16, 10),
                  decoration: BoxDecoration(
                    border: i == 0
                        ? null
                        : Border(top: BorderSide(color: d.faint)),
                  ),
                  child: Row(
                    children: [
                      Expanded(
                        child: Text(
                          label,
                          style: DeckText.strong(d).copyWith(
                            fontSize: 16,
                            fontWeight: on[i]
                                ? FontWeight.w600
                                : FontWeight.w500,
                          ),
                        ),
                      ),
                      const SizedBox(width: 12),
                      _Check(on: on[i], square: several),
                    ],
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

/// A tick in its box: square where several may be ticked, round where
/// one is.
class _Check extends StatelessWidget {
  const _Check({required this.on, required this.square});

  final bool on;
  final bool square;

  @override
  Widget build(BuildContext context) {
    final d = Deck.of(context);
    return AnimatedContainer(
      duration: const Duration(milliseconds: 140),
      width: 24,
      height: 24,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: on ? d.accent : null,
        borderRadius: BorderRadius.circular(square ? 8 : 12),
        border: on
            ? null
            : Border.all(color: d.muted.withValues(alpha: .45), width: 1.5),
      ),
      child: on ? MarkIcon(Mark.check, color: d.onAccent, size: 12) : null,
    );
  }
}

/// One typed value among several, with a cross to take it out.
class _ValuePill extends StatelessWidget {
  const _ValuePill({required this.text, required this.onRemove});

  final String text;
  final VoidCallback onRemove;

  @override
  Widget build(BuildContext context) {
    final d = Deck.of(context);
    return Container(
      height: 38,
      padding: const EdgeInsets.only(left: 14),
      decoration: BoxDecoration(
        color: d.accentSoft,
        borderRadius: BorderRadius.circular(19),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Flexible(
            child: Text(
              text,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.w600,
                color: d.onAccentSoft,
              ),
            ),
          ),
          Semantics(
            button: true,
            label: S.of(context).filterRemove,
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: onRemove,
              child: SizedBox(
                width: 36,
                height: 38,
                child: Center(
                  child: MarkIcon(Mark.cross, color: d.onAccentSoft, size: 9),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// The rules a list is narrowed by, as a row of chips over it that
/// runs off the screen's edge: tap one to change it, its cross to drop
/// it.
class RuleChips extends StatelessWidget {
  const RuleChips({
    super.key,
    required this.rules,
    required this.onEdit,
    required this.onRemove,
    this.onClear,
    this.inset = 20,
  });

  final List<FilterRule> rules;
  final ValueChanged<FilterRule> onEdit;
  final ValueChanged<FilterRule> onRemove;

  /// Drops every rule; offered once there is more than one to drop.
  final VoidCallback? onClear;

  /// The page's margin, which the row runs through.
  final double inset;

  @override
  Widget build(BuildContext context) {
    final d = Deck.of(context);
    final s = S.of(context);
    return ScrollConfiguration(
      behavior: ScrollConfiguration.of(context).copyWith(scrollbars: false),
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        padding: EdgeInsets.symmetric(horizontal: inset),
        child: Row(
          children: [
            for (final rule in rules) ...[
              _RuleChip(
                rule: rule,
                onTap: () => onEdit(rule),
                onRemove: () => onRemove(rule),
              ),
              const SizedBox(width: 8),
            ],
            if (onClear != null && rules.length > 1)
              Tap(
                onTap: onClear,
                child: Container(
                  height: 44,
                  alignment: Alignment.center,
                  padding: const EdgeInsets.symmetric(horizontal: 8),
                  child: Text(
                    s.filterClearAll,
                    style: TextStyle(
                      fontSize: 13.5,
                      fontWeight: FontWeight.w600,
                      color: d.muted,
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _RuleChip extends StatelessWidget {
  const _RuleChip({
    required this.rule,
    required this.onTap,
    required this.onRemove,
  });

  final FilterRule rule;
  final VoidCallback onTap;
  final VoidCallback onRemove;

  @override
  Widget build(BuildContext context) {
    final d = Deck.of(context);
    final s = S.of(context);
    final c = rule.column;
    final values = FilterWords.values(s, rule);
    // Drawn 38 high, tapped 44 high, as the list's other chips are.
    return SizedBox(
      height: 44,
      child: Stack(
        children: [
          Positioned.fill(
            top: 3,
            bottom: 3,
            child: DecoratedBox(
              decoration: BoxDecoration(
                color: d.accentSoft,
                borderRadius: BorderRadius.circular(19),
              ),
            ),
          ),
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Semantics(
                button: true,
                child: GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTap: onTap,
                  child: Container(
                    height: 44,
                    padding: const EdgeInsets.only(left: 14),
                    // A long value gives way before the chip outgrows
                    // the screen.
                    constraints: const BoxConstraints(maxWidth: 250),
                    // Only as wide as its words.
                    child: Center(
                      widthFactor: 1,
                      child: Text.rich(
                        TextSpan(
                          children: [
                            TextSpan(
                              text:
                                  '${FilterWords.column(s, c)} '
                                  '${FilterWords.short(s, c, rule.op)}',
                              style: TextStyle(
                                fontWeight: FontWeight.w500,
                                color: d.onAccentSoft.withValues(alpha: .78),
                              ),
                            ),
                            if (values.isNotEmpty) TextSpan(text: ' $values'),
                          ],
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 13.5,
                          fontWeight: FontWeight.w600,
                          color: d.onAccentSoft,
                          fontFeatures: const [FontFeature.tabularFigures()],
                        ),
                      ),
                    ),
                  ),
                ),
              ),
              Semantics(
                button: true,
                label: s.filterRemove,
                child: GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTap: () {
                    HapticFeedback.selectionClick();
                    onRemove();
                  },
                  child: SizedBox(
                    width: 36,
                    height: 44,
                    child: Center(
                      child: MarkIcon(
                        Mark.cross,
                        color: d.onAccentSoft,
                        size: 9,
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
