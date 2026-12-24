// Logging time on a task by hand: how long, which day, and a note. The
// entry is written the way the desktop writes its own.
import 'package:elvendb/apps/projects/settings.dart';
import 'package:elvendb/apps/projects/tasks_repo.dart';
import 'package:elvendb/apps/projects/work_page.dart';
import 'package:elvendb/l10n/l10n.dart';
import 'package:elvendb/ui/iconsax.dart';
import 'package:elvendb/ui/paged_parts.dart';
import 'package:elvendb/ui/parts.dart';
import 'package:elvendb/ui/theme.dart';
import 'package:fluent_ui/fluent_ui.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';

/// Asks for the time and logs it. Gives back the hours logged, or null
/// when the person backed out.
Future<double?> openLogTime(BuildContext context, TaskDetail task) =>
    deckSheet<double>(context, (_) => _LogSheet(task: task));

class _LogSheet extends StatefulWidget {
  const _LogSheet({required this.task});

  final TaskDetail task;

  @override
  State<_LogSheet> createState() => _LogSheetState();
}

class _LogSheetState extends State<_LogSheet> {
  final _hours = TextEditingController(text: '1');
  final _minutes = TextEditingController();
  final _note = TextEditingController();
  final _set = PmSettings.current;
  late final DateTime _today = LogTime.day(workToday());
  late DateTime _day = _today;
  bool _sending = false;

  @override
  void dispose() {
    _hours.dispose();
    _minutes.dispose();
    _note.dispose();
    super.dispose();
  }

  double? get _value => LogTime.hours(_hours.text, _minutes.text, _set);

  void _quick(int minutes) {
    HapticFeedback.selectionClick();
    setState(() {
      _hours.text = minutes >= 60 ? '${minutes ~/ 60}' : '';
      _minutes.text = minutes % 60 == 0 ? '' : '${minutes % 60}';
    });
  }

  Future<void> _pick() async {
    final got = await pickDay(
      context,
      initial: _day,
      first: _today.subtract(const Duration(days: 366)),
      last: _today,
    );
    if (got != null && mounted) setState(() => _day = LogTime.day(got));
  }

  Future<void> _send() async {
    final hours = _value;
    if (hours == null || _sending) return;
    setState(() => _sending = true);
    try {
      await TasksRepo.logByHand(widget.task, hours, _day, note: _note.text);
      if (mounted) Navigator.of(context).pop(hours);
    } catch (_) {
      if (!mounted) return;
      setState(() => _sending = false);
      deckToast(context, S.of(context).errorMsg);
    }
  }

  // Chips side by side; they slide when the words are long.
  Widget _line(List<Widget> chips) => SingleChildScrollView(
    scrollDirection: Axis.horizontal,
    child: Row(
      children: [
        for (final (i, c) in chips.indexed) ...[
          if (i > 0) const SizedBox(width: 8),
          c,
        ],
      ],
    ),
  );

  Widget _box(Deck d, String label, Widget field) => Expanded(
    child: Container(
      padding: const EdgeInsets.fromLTRB(16, 10, 16, 6),
      decoration: BoxDecoration(
        color: d.sunk,
        borderRadius: BorderRadius.circular(16),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label, style: DeckText.label(d)),
          field,
        ],
      ),
    ),
  );

  @override
  Widget build(BuildContext context) {
    final d = Deck.of(context);
    final s = S.of(context);
    final lang = Localizations.localeOf(context).languageCode;
    final value = _value;
    final yesterday = _today.subtract(const Duration(days: 1));
    final other = !sameDay(_day, _today) && !sameDay(_day, yesterday);
    final figure = DeckText.title(
      d,
    ).copyWith(fontFeatures: const [FontFeature.tabularFigures()]);

    return Padding(
      padding: EdgeInsets.only(
        left: 4,
        right: 4,
        bottom: MediaQuery.viewInsetsOf(context).bottom,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(s.pmLogTime, style: DeckText.small(d).copyWith(fontSize: 14)),
          const SizedBox(height: 2),
          Text(
            widget.task.title,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: DeckText.strong(d).copyWith(fontSize: 17),
          ),
          const SizedBox(height: 14),
          Row(
            children: [
              _box(
                d,
                s.pmHoursLabel,
                DeckField(
                  controller: _hours,
                  hint: '0',
                  style: figure,
                  keyboardType: const TextInputType.numberWithOptions(
                    decimal: true,
                  ),
                  maxLength: 5,
                  inputFormatters: [
                    FilteringTextInputFormatter.allow(RegExp('[0-9.,]')),
                  ],
                  onChanged: (_) => setState(() {}),
                ),
              ),
              const SizedBox(width: 10),
              _box(
                d,
                s.pmMinutesLabel,
                DeckField(
                  controller: _minutes,
                  hint: '0',
                  style: figure,
                  keyboardType: TextInputType.number,
                  maxLength: 2,
                  inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                  onChanged: (_) => setState(() {}),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          _line([
            for (final m in const [30, 60, 120, 240, 480])
              DeckChip(
                label: LogTime.text(m / 60, s),
                on: value == m / 60,
                onTap: () => _quick(m),
              ),
          ]),
          const SizedBox(height: 8),
          Container(height: 1, color: d.sunk),
          const SizedBox(height: 8),
          _line([
            DeckChip(
              label: s.today,
              on: sameDay(_day, _today),
              onTap: () => setState(() => _day = _today),
            ),
            DeckChip(
              label: s.pmYesterday,
              on: sameDay(_day, yesterday),
              onTap: () => setState(() => _day = yesterday),
            ),
            DeckChip(
              icon: Iconsax.calendar_1_outline,
              label: other
                  ? DateFormat(
                      lang == 'zh' ? 'M月d日' : 'd MMM',
                      lang,
                    ).format(_day)
                  : s.pmOtherDay,
              on: other,
              onTap: _pick,
            ),
          ]),
          const SizedBox(height: 10),
          Container(
            // Tall enough to tap, like the boxes above it.
            constraints: const BoxConstraints(minHeight: 48),
            alignment: Alignment.centerLeft,
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
            decoration: BoxDecoration(
              color: d.sunk,
              borderRadius: BorderRadius.circular(16),
            ),
            child: DeckField(
              controller: _note,
              hint: s.pmWorkedOn,
              minLines: 1,
              maxLines: 3,
              maxLength: 1000,
            ),
          ),
          if (_set.roundTo > 1) ...[
            const SizedBox(height: 10),
            Text(s.pmRoundedTo(_set.roundTo), style: DeckText.small(d)),
          ],
          const SizedBox(height: 14),
          DeckButton(
            label: s.pmLogButton(LogTime.text(value ?? 0, s)),
            busy: _sending,
            onPressed: value == null ? null : _send,
          ),
        ],
      ),
    );
  }
}
