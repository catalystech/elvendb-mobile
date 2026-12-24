// A task on the phone: what is next, ticking steps, status, the timer and
// the conversation. Editing the task itself stays on the desktop.
import 'dart:async';

import 'package:elvendb/apps/projects/keys.dart';
import 'package:elvendb/apps/projects/log_time.dart';
import 'package:elvendb/apps/projects/work_page.dart' show lateColor;
import 'package:elvendb/base/files_repo.dart';
import 'package:elvendb/base/pick.dart';
import 'package:elvendb/base/row_page.dart' show FileChip;
import 'package:elvendb/ui/paged.dart' show cappedCount;
import 'package:elvendb/apps/projects/tasks_repo.dart';
import 'package:elvendb/dev/demo.dart';
import 'package:elvendb/l10n/l10n.dart';
import 'package:elvendb/ui/iconsax.dart';
import 'package:elvendb/ui/parts.dart';
import 'package:elvendb/ui/shimmer.dart';
import 'package:elvendb/ui/theme.dart';
import 'package:fluent_ui/fluent_ui.dart';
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
      // A read that fails later keeps what is on screen.
      if (mounted) setState(() => failed = task == null);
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
    final to = await deckSheet<String>(
      context,
      (context) => Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (final st in Pm.boardStatuses)
            DeckRow(
              title: _statusLabel(s, st),
              trailing: st == t.status
                  ? Icon(Iconsax.tick_circle_bold, color: d.accent)
                  : null,
              onTap: () => Navigator.pop(context, st),
            ),
        ],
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
      if (TaskTimer.running.value != null) {
        return deckToast(context, s.timerElsewhere);
      }
      TaskTimer.start(t.id, t.title);
      return;
    }
    final ran = TaskTimer.stop();
    if (ran == null) return;
    // To the minute, and never nothing for a timer someone ran.
    final minutes = ran.inSeconds < 60 ? 1 : (ran.inSeconds / 60).round();
    final hours = minutes / 60;
    try {
      await TasksRepo.logTime(t, hours);
    } catch (_) {
      if (mounted) deckToast(context, s.errorMsg);
      return;
    }
    if (!mounted) return;
    deckToast(context, s.timeLogged(LogTime.text(hours, s)));
    // Read again, so the total and the entries are the server's.
    await _load();
  }

  String _hours(double h) => LogTime.text(h, S.of(context));

  /// Logs time typed in by hand, then reads the task again so the total
  /// and the entries are the server's.
  Future<void> _log() async {
    final hours = await openLogTime(context, task!);
    if (hours == null || !mounted) return;
    deckToast(context, S.of(context).timeLogged(_hours(hours)));
    await _load();
  }

  /// Sends a photo or a file up and puts it on the task.
  Future<void> _attach() async {
    final t = task!;
    final file = await pickAndUpload(context, folder: t.folder);
    if (file == null) return;
    try {
      await TasksRepo.attach(t, file.$id);
    } catch (_) {
      if (mounted) deckToast(context, S.of(context).errorMsg);
    }
    if (mounted) setState(() {});
  }

  Future<void> _detach(String id) async {
    final t = task!;
    final s = S.of(context);
    final name = (await FilesRepo.byId(id))?.name ?? s.fileGone;
    if (!mounted) return;
    final sure = await deckConfirm(
      context,
      title: s.deleteFile,
      message: s.deleteFileAsk(name),
      action: s.delete,
    );
    if (!sure || !mounted) return;
    try {
      await TasksRepo.detach(t, id);
    } catch (_) {
      if (mounted) deckToast(context, s.couldNotDelete);
    }
    if (mounted) setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final d = Deck.of(context);
    final s = S.of(context);
    final t = task;
    final lang = Localizations.localeOf(context).languageCode;
    final hue = Deck.appHue(Pm.appId, Deck.brightnessOf(context));

    Widget body;
    if (t == null) {
      body = failed
          ? Center(
              child: Padding(
                padding: const EdgeInsets.all(32),
                child: Text(
                  s.errorMsg,
                  style: DeckText.body(d),
                  textAlign: TextAlign.center,
                ),
              ),
            )
          : BonePage(
              padding: const EdgeInsets.fromLTRB(20, 8, 20, 0),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Where it belongs, its name, its steps, the timer.
                  Padding(
                    padding: const EdgeInsets.fromLTRB(4, 8, 4, 14),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Bone.line(148, size: 13),
                        const SizedBox(height: 4),
                        Bone.line(236, size: 30, leading: 1.15),
                      ],
                    ),
                  ),
                  const BoneCards(
                    count: 3,
                    gap: 8,
                    leading: true,
                    trailing: false,
                  ),
                  const SizedBox(height: 8),
                  const BoneSlab(height: 135, radius: 22),
                ],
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
          : sameDay(t.due, DateTime.now()) || kDemo && t.id == '1'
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
                style: DeckText.strong(
                  d,
                ).copyWith(fontSize: 14, color: d.muted),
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
              borderRadius: BorderRadius.circular(18),
              border: Deck.of(context).isDark
                  ? Border.all(color: d.faint)
                  : null,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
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
                    if (t.canLog)
                      Surface(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(18),
                        child: Tap(
                          borderRadius: BorderRadius.circular(18),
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
                if (t.canLog) ...[
                  const SizedBox(height: 12),
                  // Time worked away from the phone, typed in afterwards.
                  Padding(
                    padding: const EdgeInsets.only(right: 6),
                    child: Surface(
                      color: const Color(0x1FFFFFFF),
                      borderRadius: BorderRadius.circular(14),
                      child: Tap(
                        onTap: _log,
                        child: Container(
                          height: 44,
                          alignment: Alignment.center,
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              const Icon(
                                Iconsax.add_outline,
                                size: 18,
                                color: Colors.white,
                              ),
                              const SizedBox(width: 6),
                              Text(
                                s.pmLogTime,
                                style: const TextStyle(
                                  fontWeight: FontWeight.w600,
                                  color: Colors.white,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ),
          if (t.entries.isNotEmpty) ...[
            DeckSection(
              s.pmTimeLogged,
              trailing: cappedCount(t.entries.length, TasksRepo.entryLimit),
            ),
            Tray(
              radius: 18,
              padding: const EdgeInsets.fromLTRB(16, 6, 16, 6),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (t.estimate > 0) ...[
                    const SizedBox(height: 10),
                    Text(
                      s.pmOfEstimate(_hours(t.logged), _hours(t.estimate)),
                      style: DeckText.strong(d).copyWith(
                        color: t.logged > t.estimate
                            ? lateColor(context)
                            : d.ink,
                      ),
                    ),
                    const SizedBox(height: 8),
                    ClipRRect(
                      borderRadius: BorderRadius.circular(3),
                      child: DeckBar(
                        value: (t.logged / t.estimate).clamp(0, 1).toDouble(),
                        minHeight: 6,
                        backgroundColor: d.sunk,
                        color: t.logged > t.estimate ? lateColor(context) : hue,
                      ),
                    ),
                    const SizedBox(height: 10),
                  ],
                  // The latest few; the whole sheet is on the desktop.
                  for (final (i, e) in t.entries.take(4).indexed) ...[
                    if (i > 0 || t.estimate > 0)
                      Container(height: 1, color: d.sunk),
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 11),
                      child: Row(
                        children: [
                          Expanded(
                            child: Text(
                              [
                                DateFormat(
                                  lang == 'zh' ? 'M月d日' : 'd MMM',
                                  lang,
                                ).format(e.day),
                                if (e.note.isNotEmpty) e.note,
                              ].join(' · '),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: DeckText.body(d).copyWith(fontSize: 14),
                            ),
                          ),
                          const SizedBox(width: 10),
                          Text(
                            _hours(e.hours),
                            style: DeckText.strong(d).copyWith(
                              fontSize: 14,
                              fontFeatures: const [
                                FontFeature.tabularFigures(),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ],
          if (t.files case final files?
              when files.isNotEmpty || t.canAttach) ...[
            DeckSection(
              s.pmAttachments,
              trailing: files.isEmpty ? null : '${files.length}',
            ),
            for (final id in files)
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: FileChip(
                  key: ValueKey(id),
                  id: id,
                  onRemove: t.canAttach ? () => _detach(id) : null,
                ),
              ),
            if (t.canAttach)
              DeckButton(
                label: s.addFile,
                kind: DeckButtonKind.quiet,
                height: 46,
                radius: 14,
                onPressed: _attach,
              ),
          ],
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
                                      ' · ${DateFormat(sameDay(c.at, DateTime.now()) || kDemo ? 'HH:mm' : (lang == 'zh' ? 'M月d日 HH:mm' : 'd MMM HH:mm'), lang).format(c.at)}',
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

    return DeckPage(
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
                      child: Surface(
                        color: d.card,
                        shape: StadiumBorder(side: BorderSide(color: d.faint)),
                        child: Tap(
                          borderRadius: BorderRadius.circular(18),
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
            Expanded(
              // What was read fades in where the bones were.
              child: Arrive(key: ValueKey(t == null), child: body),
            ),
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
                            borderRadius: BorderRadius.circular(18),
                            border: Border.all(color: d.faint),
                          ),
                          child: DeckField(
                            controller: _comment,
                            textInputAction: TextInputAction.send,
                            onSubmitted: (_) => _send(),
                            style: TextStyle(fontSize: 15, color: d.ink),
                            hint: s.addComment,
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
      child: Surface(
        color: color ?? d.card,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(18),
          side: color == null ? BorderSide(color: d.faint) : BorderSide.none,
        ),
        child: Tap(
          borderRadius: BorderRadius.circular(18),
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
