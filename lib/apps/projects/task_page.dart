// A task on the phone: what is next, ticking steps, status, the timer and
// the conversation. Editing the task itself stays on the desktop.
import 'dart:async';

import 'package:elvendb_mobile/apps/projects/keys.dart';
import 'package:elvendb_mobile/apps/projects/tasks_repo.dart';
import 'package:elvendb_mobile/dev/demo.dart';
import 'package:elvendb_mobile/l10n/l10n.dart';
import 'package:elvendb_mobile/ui/iconsax.dart';
import 'package:elvendb_mobile/ui/parts.dart';
import 'package:elvendb_mobile/ui/theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';

class TaskPage extends StatefulWidget {
  const TaskPage({super.key, required this.taskId});

  final String taskId;

  @override
  State<TaskPage> createState() => _TaskPageState();
}

class _TaskPageState extends State<TaskPage> {
  TaskDetail? task;
  bool failed = false;
  bool showDone = false;
  bool sending = false;
  final _comment = TextEditingController();
  Timer? _tick;

  @override
  void initState() {
    super.initState();
    _load();
    TaskTimer.running.addListener(_onTimer);
    _onTimer();
  }

  @override
  void dispose() {
    TaskTimer.running.removeListener(_onTimer);
    _tick?.cancel();
    _comment.dispose();
    super.dispose();
  }

  void _onTimer() {
    _tick?.cancel();
    if (TaskTimer.isOn(widget.taskId)) {
      _tick = Timer.periodic(const Duration(seconds: 1), (_) {
        if (mounted) setState(() {});
      });
    }
    if (mounted) setState(() {});
  }

  Future<void> _load() async {
    try {
      final got = await TasksRepo.open(widget.taskId);
      if (mounted) setState(() => task = got);
    } catch (_) {
      if (mounted) setState(() => failed = true);
    }
  }

  String _statusLabel(S s, String status) => switch (status) {
    'todo' when kDemo => s.statusTodo,
    'inProgress' when kDemo => s.statusInProgress,
    'review' when kDemo => s.statusReview,
    'done' when kDemo => s.statusDone,
    _ => TasksRepo.statusLabel(status),
  };

  /// Shows a change at once and takes it back if the save fails.
  Future<void> _try(
    VoidCallback change,
    VoidCallback undo,
    Future<void> Function() save,
  ) async {
    setState(change);
    try {
      await save();
    } catch (_) {
      if (!mounted) return;
      setState(undo);
      deckToast(context, S.of(context).errorMsg);
    }
  }

  void _toggle(TaskStep step) {
    HapticFeedback.lightImpact();
    final to = !step.done;
    _try(
      () => step.done = to,
      () => step.done = !to,
      () => TasksRepo.tick(step, to),
    );
  }

  Future<void> _pickStatus() async {
    final t = task!;
    final d = Deck.of(context);
    final s = S.of(context);
    final to = await showModalBottomSheet<String>(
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
              for (final st in Pm.boardStatuses)
                ListTile(
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(16),
                  ),
                  title: Text(
                    _statusLabel(s, st),
                    style: DeckText.strong(d).copyWith(fontSize: 17),
                  ),
                  trailing: st == t.status
                      ? Icon(Iconsax.tick_circle_bold, color: d.accent)
                      : null,
                  onTap: () => Navigator.pop(context, st),
                ),
            ],
          ),
        ),
      ),
    );
    if (to == null || to == t.status) return;
    final was = t.status;
    _try(
      () => t.status = to,
      () => t.status = was,
      () => TasksRepo.setStatus(t, to),
    );
  }

  Future<void> _send() async {
    final body = _comment.text.trim();
    if (body.isEmpty || sending) return;
    setState(() => sending = true);
    try {
      final c = await TasksRepo.comment(task!, body);
      if (!mounted) return;
      setState(() {
        task!.comments.add(c);
        _comment.clear();
        sending = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() => sending = false);
      deckToast(context, S.of(context).errorMsg);
    }
  }

  Future<void> _timer() async {
    final t = task!;
    final s = S.of(context);
    HapticFeedback.mediumImpact();
    if (!TaskTimer.isOn(t.id)) {
      if (TaskTimer.running.value != null)
        return deckToast(context, s.timerElsewhere);
      TaskTimer.start(t.id, t.title);
      return;
    }
    final ran = TaskTimer.stop();
    if (ran == null) return;
    // To the minute, and never nothing for a timer someone ran.
    final minutes = ran.inSeconds < 60 ? 1 : (ran.inSeconds / 60).round();
    final hours = minutes / 60;
    final text = _hours(hours);
    await _try(
      () => t.logged += hours,
      () => t.logged -= hours,
      () => TasksRepo.logTime(t.id, hours),
    );
    if (mounted) deckToast(context, s.timeLogged(text));
  }

  static String _hours(double h) {
    final m = (h * 60).round();
    if (m < 60) return '$m min';
    return m % 60 == 0 ? '${m ~/ 60} h' : '${m ~/ 60} h ${m % 60} min';
  }

  @override
  Widget build(BuildContext context) {
    final d = Deck.of(context);
    final s = S.of(context);
    final t = task;
    final lang = Localizations.localeOf(context).languageCode;
    final hue = Deck.appHue(Pm.appId, Theme.of(context).brightness);

    Widget body;
    if (t == null) {
      body = Center(
        child: failed
            ? Padding(
                padding: const EdgeInsets.all(32),
                child: Text(
                  s.errorMsg,
                  style: DeckText.body(d),
                  textAlign: TextAlign.center,
                ),
              )
            : SizedBox(
                width: 24,
                height: 24,
                child: CircularProgressIndicator(
                  strokeWidth: 2.4,
                  color: d.muted,
                ),
              ),
      );
    } else {
      final open = [
        for (final x in t.steps)
          if (!x.done) x,
      ];
      final done = [
        for (final x in t.steps)
          if (x.done) x,
      ];
      final due = t.due == null
          ? null
          : DateUtils.isSameDay(t.due, DateTime.now()) || kDemo && t.id == '1'
          ? s.dueToday.toLowerCase()
          : s.dueOn(
              DateFormat(lang == 'zh' ? 'M月d日' : 'd MMM', lang).format(t.due!),
            );
      final timing = TaskTimer.isOn(t.id);
      final ran = timing
          ? DateTime.now().difference(TaskTimer.running.value!.$3)
          : Duration.zero;
      body = ListView(
        padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(4, 8, 4, 14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Container(
                      width: 8,
                      height: 8,
                      decoration: BoxDecoration(
                        color: hue,
                        shape: BoxShape.circle,
                      ),
                    ),
                    const SizedBox(width: 6),
                    Expanded(
                      child: Text(
                        [
                          t.project,
                          ?due,
                        ].where((x) => x.isNotEmpty).join(' · '),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: DeckText.label(d),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                Semantics(
                  header: true,
                  child: Text(
                    t.title,
                    style: DeckText.headline(d).copyWith(fontSize: 32),
                  ),
                ),
              ],
            ),
          ),
          if (done.isNotEmpty)
            _Row(
              color: d.sunk,
              height: 48,
              onTap: () => setState(() => showDone = !showDone),
              leading: _Check(done: true, color: d.ink, onColor: d.ground),
              title: Text(
                s.stepsDone(done.length),
                style: DeckText.strong(d)
                    .copyWith(fontSize: 14, color: d.muted),
              ),
              trailing: AnimatedRotation(
                turns: showDone ? .5 : 0,
                duration: const Duration(milliseconds: 160),
                child: Icon(
                  Iconsax.arrow_down_1_outline,
                  size: 18,
                  color: d.muted,
                ),
              ),
            ),
          if (showDone)
            for (final x in done)
              _Row(
                onTap: t.canEdit ? () => _toggle(x) : null,
                leading: _Check(done: true, color: d.muted, onColor: d.card),
                title: Text(
                  x.title,
                  style: DeckText.body(d).copyWith(color: d.muted),
                ),
              ),
          for (final (i, x) in open.indexed)
            _Row(
              onTap: t.canEdit ? () => _toggle(x) : null,
              leading: _Check(
                done: false,
                color: i == 0 ? d.accent : d.muted,
                onColor: d.card,
              ),
              title: Text(
                x.title,
                style: DeckText.body(d).copyWith(
                  fontWeight: i == 0 ? FontWeight.w600 : FontWeight.w500,
                ),
              ),
              trailing: i == 0
                  ? Text(
                      s.next,
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                        color: d.accent,
                      ),
                    )
                  : null,
            ),
          const SizedBox(height: 6),
          // The timer, on the ink.
          Container(
            padding: const EdgeInsets.fromLTRB(20, 14, 14, 14),
            decoration: BoxDecoration(
              color: Deck.light.ink,
              borderRadius: BorderRadius.circular(24),
              border: Theme.of(context).brightness == Brightness.dark
                  ? Border.all(color: d.faint)
                  : null,
            ),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        timing
                            ? TaskTimer.clock(ran)
                            : (t.logged > 0 ? _hours(t.logged) : '0:00:00'),
                        style: const TextStyle(
                          fontSize: 30,
                          height: 1.1,
                          fontWeight: FontWeight.w700,
                          letterSpacing: -.6,
                          color: Colors.white,
                          fontFeatures: [FontFeature.tabularFigures()],
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        timing
                            ? [
                                s.timerRunning,
                                if (t.logged > 0)
                                  s.loggedSoFar(_hours(t.logged)),
                              ].join(' · ')
                            : t.logged > 0
                            ? s.loggedSoFar('').trim()
                            : s.noTimeLogged,
                        style: const TextStyle(
                          fontSize: 12,
                          color: Color(0xFFA9B4C6),
                        ),
                      ),
                    ],
                  ),
                ),
                if (t.canEdit)
                  Material(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(24),
                    child: InkWell(
                      borderRadius: BorderRadius.circular(24),
                      onTap: _timer,
                      child: Container(
                        height: 48,
                        padding: const EdgeInsets.symmetric(horizontal: 20),
                        alignment: Alignment.center,
                        child: Text(
                          timing ? s.stop : s.startTimer,
                          style: TextStyle(
                            fontWeight: FontWeight.w700,
                            color: Deck.light.ink,
                          ),
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ),
          if (!t.canEdit) ...[
            const SizedBox(height: 12),
            Text(s.readOnlyTask, style: DeckText.small(d)),
          ],
          if (t.comments.isNotEmpty)
            DeckSection(s.comments, trailing: '${t.comments.length}')
          else
            const SizedBox(height: 10),
          for (final c in t.comments)
            Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: DeckCard(
                radius: 22,
                padding: const EdgeInsets.fromLTRB(14, 14, 16, 14),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    PersonDisc(name: c.who, size: 34),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text.rich(
                            TextSpan(
                              children: [
                                TextSpan(
                                  text: c.who,
                                  style: TextStyle(
                                    fontWeight: FontWeight.w700,
                                    color: d.ink,
                                  ),
                                ),
                                TextSpan(
                                  text:
                                      ' · ${DateFormat(DateUtils.isSameDay(c.at, DateTime.now()) || kDemo ? 'HH:mm' : (lang == 'zh' ? 'M月d日 HH:mm' : 'd MMM HH:mm'), lang).format(c.at)}',
                                ),
                              ],
                            ),
                            style: DeckText.small(d).copyWith(fontSize: 12),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            c.body,
                            style: DeckText.body(d).copyWith(fontSize: 14),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
        ],
      );
    }

    return Scaffold(
      body: SafeArea(
        bottom: false,
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 12, 20, 0),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  RoundButton(
                    icon: Iconsax.arrow_left_2_outline,
                    label: s.back,
                    onPressed: () => Navigator.of(context).maybePop(),
                  ),
                  if (t != null)
                    Semantics(
                      button: true,
                      label: s.changeStatus,
                      child: Material(
                        color: d.card,
                        shape: StadiumBorder(side: BorderSide(color: d.faint)),
                        child: InkWell(
                          borderRadius: BorderRadius.circular(22),
                          onTap: t.canEdit ? _pickStatus : null,
                          child: Container(
                            height: 44,
                            padding: const EdgeInsets.only(left: 18, right: 14),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Container(
                                  width: 8,
                                  height: 8,
                                  margin: const EdgeInsets.only(right: 8),
                                  decoration: BoxDecoration(
                                    color: t.status == 'done'
                                        ? const Color(0xFF16A34A)
                                        : t.status == 'todo'
                                        ? d.muted
                                        : hue,
                                    shape: BoxShape.circle,
                                  ),
                                ),
                                Text(
                                  _statusLabel(s, t.status),
                                  style: TextStyle(
                                    fontSize: 14,
                                    fontWeight: FontWeight.w700,
                                    color: d.ink,
                                  ),
                                ),
                                if (t.canEdit) ...[
                                  const SizedBox(width: 6),
                                  Icon(
                                    Iconsax.arrow_down_1_outline,
                                    size: 16,
                                    color: d.ink,
                                  ),
                                ],
                              ],
                            ),
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ),
            Expanded(child: body),
            if (t != null)
              SafeArea(
                top: false,
                minimum: const EdgeInsets.only(bottom: 16),
                child: Padding(
                  padding: EdgeInsets.fromLTRB(
                    20,
                    8,
                    20,
                    MediaQuery.viewInsetsOf(context).bottom > 0 ? 8 : 4,
                  ),
                  child: Row(
                    children: [
                      Expanded(
                        child: Container(
                          height: 52,
                          padding: const EdgeInsets.symmetric(horizontal: 20),
                          alignment: Alignment.center,
                          decoration: BoxDecoration(
                            color: d.card,
                            borderRadius: BorderRadius.circular(26),
                            border: Border.all(color: d.faint),
                          ),
                          child: TextField(
                            controller: _comment,
                            textInputAction: TextInputAction.send,
                            onSubmitted: (_) => _send(),
                            style: TextStyle(fontSize: 15, color: d.ink),
                            decoration: InputDecoration(
                              hintText: s.addComment,
                              hintStyle: TextStyle(color: d.muted),
                              border: InputBorder.none,
                              isCollapsed: true,
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      RoundButton(
                        icon: Iconsax.send_2_outline,
                        label: s.send,
                        size: 52,
                        onPressed: _send,
                      ),
                    ],
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

/// One row of the steps list.
class _Row extends StatelessWidget {
  const _Row({
    required this.leading,
    required this.title,
    this.trailing,
    this.onTap,
    this.color,
    this.height = 58,
  });

  final Widget leading, title;
  final Widget? trailing;
  final VoidCallback? onTap;
  final Color? color;
  final double height;

  @override
  Widget build(BuildContext context) {
    final d = Deck.of(context);
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Material(
        color: color ?? d.card,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(20),
          side: color == null ? BorderSide(color: d.faint) : BorderSide.none,
        ),
        child: InkWell(
          borderRadius: BorderRadius.circular(20),
          onTap: onTap,
          child: ConstrainedBox(
            constraints: BoxConstraints(minHeight: height),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
              child: Row(
                children: [
                  leading,
                  const SizedBox(width: 14),
                  Expanded(child: title),
                  if (trailing != null) ...[
                    const SizedBox(width: 8),
                    trailing!,
                  ],
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _Check extends StatelessWidget {
  const _Check({
    required this.done,
    required this.color,
    required this.onColor,
  });

  final bool done;
  final Color color, onColor;

  @override
  Widget build(BuildContext context) => done
      ? Icon(Iconsax.tick_circle_bold, size: 30, color: color)
      : Container(
          width: 26,
          height: 26,
          margin: const EdgeInsets.all(2),
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            border: Border.all(color: color, width: 2),
          ),
        );
}
