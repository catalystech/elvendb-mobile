// Asking for time off, as a sentence: how long, of what, from when. The
// working days, the return date and what is left follow as it is filled in.
import 'package:elvendb_mobile/apps/hr/leave_repo.dart';
import 'package:elvendb_mobile/apps/hr/pages/data.dart';
import 'package:elvendb_mobile/l10n/l10n.dart';
import 'package:elvendb_mobile/ui/iconsax.dart';
import 'package:elvendb_mobile/ui/parts.dart';
import 'package:elvendb_mobile/ui/theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';

class RequestLeavePage extends StatefulWidget {
  const RequestLeavePage({super.key, this.today});

  /// The day it is, for the demo and tests.
  final DateTime? today;

  @override
  State<RequestLeavePage> createState() => _RequestLeavePageState();
}

class _RequestLeavePageState extends State<RequestLeavePage> {
  List<LeaveKind>? kinds;
  bool failed = false;
  bool sending = false;
  LeaveKind? kind;
  late DateTime from;

  /// Whole days asked for, or .5; null when the last day was picked.
  double? length = 1;
  DateTime? pickedTo;
  final _note = TextEditingController();

  DateTime get _today => widget.today ?? DateTime.now();

  @override
  void initState() {
    super.initState();
    from = LeaveRepo.nextWorkingDay(
      DateTime(_today.year, _today.month, _today.day + 1),
    );
    _load();
  }

  @override
  void dispose() {
    _note.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    try {
      final got = await LeaveRepo.kinds();
      if (!mounted) return;
      setState(() {
        kinds = got;
        kind = got.isEmpty ? null : got.first;
      });
    } catch (_) {
      if (mounted) setState(() => failed = true);
    }
  }

  DateTime get to => length == null
      ? pickedTo!
      : length! < 1
      ? from
      : LeaveRepo.endOf(from, length!.toInt());

  double get days =>
      length ?? LeaveRepo.workingDays(from, pickedTo!).toDouble();

  DateTime get backOn =>
      LeaveRepo.nextWorkingDay(DateTime(to.year, to.month, to.day + 1));

  Future<DateTime?> _pickDate(DateTime initial, DateTime first) =>
      showDatePicker(
        context: context,
        initialDate: initial.isBefore(first) ? first : initial,
        firstDate: first,
        lastDate: DateTime(_today.year + 2),
      );

  Future<void> _pickFrom() async {
    final got = await _pickDate(
      from,
      DateTime(_today.year, _today.month, _today.day),
    );
    if (got == null) return;
    setState(() {
      from = LeaveRepo.nextWorkingDay(got);
      if (pickedTo != null && pickedTo!.isBefore(from)) pickedTo = from;
    });
  }

  Future<void> _pickTo() async {
    final got = await _pickDate(pickedTo ?? to, from);
    if (got == null) return;
    setState(() {
      pickedTo = got;
      length = null;
    });
  }

  Future<void> _pickKind() async {
    final d = Deck.of(context);
    final got = await showModalBottomSheet<LeaveKind>(
      context: context,
      backgroundColor: d.card,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
      ),
      builder: (context) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 20, 16, 12),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              for (final k in kinds!)
                ListTile(
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(16),
                  ),
                  title: Text(
                    k.name,
                    style: DeckText.strong(d).copyWith(fontSize: 17),
                  ),
                  subtitle: k.limited
                      ? Text(
                          S.of(context).leftN(HrData.days(k.left)),
                          style: DeckText.small(d),
                        )
                      : null,
                  trailing: k.id == kind?.id
                      ? Icon(Iconsax.tick_circle_bold, color: d.accent)
                      : null,
                  onTap: () => Navigator.pop(context, k),
                ),
            ],
          ),
        ),
      ),
    );
    if (got != null) setState(() => kind = got);
  }

  Future<void> _send() async {
    final s = S.of(context);
    setState(() => sending = true);
    try {
      await LeaveRepo.send(
        typeId: kind!.id,
        from: from,
        to: to,
        days: days,
        reason: _note.text,
      );
      if (!mounted) return;
      deckToast(context, s.requestSent);
      Navigator.of(context).pop(true);
    } catch (_) {
      if (!mounted) return;
      setState(() => sending = false);
      deckToast(context, s.errorMsg);
    }
  }

  @override
  Widget build(BuildContext context) {
    final d = Deck.of(context);
    final s = S.of(context);
    final lang = Localizations.localeOf(context).languageCode;
    final fmt = DateFormat(lang == 'zh' ? 'M月d日 EEE' : 'EEE d MMM', lang);
    final k = kind;

    Widget content;
    if (kinds == null) {
      content = Center(
        child: failed
            ? Text(s.errorMsg, style: DeckText.body(d))
            : SizedBox(
                width: 24,
                height: 24,
                child: CircularProgressIndicator(
                  strokeWidth: 2.4,
                  color: d.muted,
                ),
              ),
      );
    } else if (LeaveRepo.employeeId == null || k == null) {
      content = Padding(
        padding: const EdgeInsets.all(8),
        child: Text(
          LeaveRepo.employeeId == null ? s.notLinkedMsg : s.noLeaveTypes,
          style: DeckText.body(d).copyWith(color: d.muted, fontSize: 17),
        ),
      );
    } else {
      final n = days;
      final amount = n == .5
          ? s.halfDay
          : n == n.roundToDouble()
          ? s.daysCount(n.toInt())
          : s.daysText(HrData.days(n));
      final over = k.limited && n > k.left;
      final leftAfter = (k.left - n).clamp(0, k.allowance).toDouble();
      final words = TextStyle(
        fontSize: 22,
        height: 1.2,
        fontWeight: FontWeight.w700,
        letterSpacing: -.3,
        color: d.ink,
      );
      content = ListView(
        padding: EdgeInsets.zero,
        children: [
          DeckCard(
            padding: const EdgeInsets.fromLTRB(20, 22, 20, 20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Wrap(
                  spacing: 8,
                  runSpacing: 10,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    Text(s.leaveSentence1, style: words),
                    _Pill(text: amount, onTap: null),
                    Text(s.leaveSentence2, style: words),
                    _Pill(text: k.name.toLowerCase(), onTap: _pickKind),
                    Text(s.leaveSentence3, style: words),
                    _Pill(text: fmt.format(from), onTap: _pickFrom),
                  ],
                ),
                const SizedBox(height: 16),
                Text(
                  [
                    if (!DateUtils.isSameDay(from, to))
                      '${fmt.format(from)} – ${fmt.format(to)}.',
                    s.backOn(fmt.format(backOn)),
                  ].join(' '),
                  style: DeckText.small(d).copyWith(fontSize: 14),
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              for (final (value, label) in <(double?, String)>[
                (.5, '½'),
                (1, '1'),
                (2, '2'),
                (3, '3'),
                (5, '5'),
                (null, s.other),
              ])
                Expanded(
                  flex: value == null ? 14 : 10,
                  child: Padding(
                    padding: EdgeInsets.only(left: value == .5 ? 0 : 6),
                    child: _Chip(
                      label: label,
                      on: value == length,
                      onTap: () {
                        HapticFeedback.selectionClick();
                        if (value == null) {
                          _pickTo();
                        } else {
                          setState(() => length = value);
                        }
                      },
                    ),
                  ),
                ),
            ],
          ),
          if (k.limited) ...[
            const SizedBox(height: 12),
            DeckCard(
              radius: 24,
              padding: const EdgeInsets.fromLTRB(18, 16, 18, 16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.baseline,
                    textBaseline: TextBaseline.alphabetic,
                    children: [
                      Expanded(child: Text(k.name, style: DeckText.strong(d))),
                      Text(
                        over
                            ? s.overAllowance(HrData.days(k.left))
                            : s.leftAfter(
                                HrData.days(leftAfter),
                                HrData.days(k.allowance),
                              ),
                        style: DeckText.small(d).copyWith(
                          color: over
                              ? (Theme.of(context).brightness == Brightness.dark
                                    ? const Color(0xFFFCA5A5)
                                    : const Color(0xFFB91C1C))
                              : d.muted,
                          fontWeight: over ? FontWeight.w600 : FontWeight.w400,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  ClipRRect(
                    borderRadius: BorderRadius.circular(6),
                    child: SizedBox(
                      height: 12,
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          if (k.used > 0)
                            Expanded(
                              flex: (k.used * 100).round(),
                              child: ColoredBox(color: d.ink),
                            ),
                          if (k.used > 0) const SizedBox(width: 3),
                          Expanded(
                            flex: (n.clamp(0, k.left) * 100).round().clamp(
                              1,
                              1 << 20,
                            ),
                            child: ColoredBox(color: d.accent),
                          ),
                          if (leftAfter > 0) const SizedBox(width: 3),
                          if (leftAfter > 0)
                            Expanded(
                              flex: (leftAfter * 100).round(),
                              child: ColoredBox(color: d.faint),
                            ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 10),
                  Wrap(
                    spacing: 16,
                    runSpacing: 4,
                    children: [
                      _Legend(color: d.ink, text: s.used(HrData.days(k.used))),
                      _Legend(
                        color: d.accent,
                        text: s.thisRequest(HrData.days(n)),
                      ),
                      _Legend(
                        color: d.faint,
                        text: s.leftN(HrData.days(leftAfter)),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ],
          const SizedBox(height: 12),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 6),
            decoration: BoxDecoration(
              color: d.card,
              borderRadius: BorderRadius.circular(20),
              border: Border.all(color: d.faint),
            ),
            child: TextField(
              controller: _note,
              minLines: 1,
              maxLines: 3,
              style: TextStyle(fontSize: 15, color: d.ink),
              decoration: InputDecoration(
                hintText: s.noteOptional,
                hintStyle: TextStyle(color: d.muted),
                border: InputBorder.none,
              ),
            ),
          ),
        ],
      );
    }

    final ready = kinds != null && k != null && LeaveRepo.employeeId != null;
    return Scaffold(
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  RoundButton(
                    icon: Iconsax.close_circle_outline,
                    label: s.close,
                    onPressed: () => Navigator.of(context).maybePop(),
                  ),
                  Expanded(
                    child: Semantics(
                      header: true,
                      child: Text(
                        s.timeOff,
                        textAlign: TextAlign.center,
                        style: DeckText.label(d),
                      ),
                    ),
                  ),
                  const SizedBox(width: 44),
                ],
              ),
              const SizedBox(height: 14),
              Expanded(child: content),
              if (ready) ...[
                const SizedBox(height: 12),
                DeckButton(
                  label: s.sendRequest,
                  height: 58,
                  radius: 20,
                  busy: sending,
                  onPressed: _send,
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

/// A blank of the sentence, filled in: tap to change it.
class _Pill extends StatelessWidget {
  const _Pill({required this.text, required this.onTap});

  final String text;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final d = Deck.of(context);
    return Semantics(
      button: onTap != null,
      child: Material(
        color: d.accentSoft,
        borderRadius: BorderRadius.circular(12),
        child: InkWell(
          borderRadius: BorderRadius.circular(12),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
            child: Text(
              text,
              style: TextStyle(
                fontSize: 22,
                height: 1.2,
                fontWeight: FontWeight.w700,
                letterSpacing: -.3,
                color: d.onAccentSoft,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _Chip extends StatelessWidget {
  const _Chip({required this.label, required this.on, required this.onTap});

  final String label;
  final bool on;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final d = Deck.of(context);
    return Semantics(
      button: true,
      selected: on,
      child: Material(
        color: on ? d.ink : d.card,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: on ? BorderSide.none : BorderSide(color: d.faint),
        ),
        child: InkWell(
          borderRadius: BorderRadius.circular(16),
          onTap: onTap,
          child: SizedBox(
            height: 46,
            child: Center(
              child: Text(
                label,
                maxLines: 1,
                style: TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w700,
                  color: on ? d.ground : d.ink,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _Legend extends StatelessWidget {
  const _Legend({required this.color, required this.text});

  final Color color;
  final String text;

  @override
  Widget build(BuildContext context) => Row(
    mainAxisSize: MainAxisSize.min,
    children: [
      Container(
        width: 8,
        height: 8,
        decoration: BoxDecoration(color: color, shape: BoxShape.circle),
      ),
      const SizedBox(width: 6),
      Text(
        text,
        style: DeckText.small(Deck.of(context)).copyWith(fontSize: 12),
      ),
    ],
  );
}
