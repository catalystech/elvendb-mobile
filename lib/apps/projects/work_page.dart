// Work: the projects across the top, then the tasks that are mine, by
// when they are due.
import 'package:elvendb_mobile/apps/projects/board_page.dart';
import 'package:elvendb_mobile/apps/projects/keys.dart';
import 'package:elvendb_mobile/apps/projects/task_page.dart';
import 'package:elvendb_mobile/apps/projects/work_repo.dart';
import 'package:elvendb_mobile/dev/demo.dart';
import 'package:elvendb_mobile/l10n/l10n.dart';
import 'package:elvendb_mobile/ui/parts.dart';
import 'package:elvendb_mobile/ui/theme.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

/// The day it is; fixed in the demo so its dates read as written.
DateTime workToday() => kDemo ? DateTime(2026, 12, 23) : DateTime.now();

class WorkPage extends StatefulWidget {
  const WorkPage({super.key});

  @override
  State<WorkPage> createState() => _WorkPageState();
}

class _WorkPageState extends State<WorkPage> {
  Work? work;
  bool failed = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final got = await WorkRepo.load();
      if (mounted)
        setState(() {
          work = got;
          failed = false;
        });
    } catch (_) {
      if (mounted) setState(() => failed = true);
    }
  }

  Future<void> _open(Widget page) async {
    await Navigator.of(context).push(MaterialPageRoute(builder: (_) => page));
    _load();
  }

  @override
  Widget build(BuildContext context) {
    final d = Deck.of(context);
    final s = S.of(context);
    final w = work;
    final today = workToday();
    final groups = <String, List<WorkTask>>{};
    for (final t in w?.tasks ?? const <WorkTask>[]) {
      groups.putIfAbsent(t.bucket(today), () => []).add(t);
    }
    final late = groups['late']?.length ?? 0;

    return SafeArea(
      bottom: false,
      child: RefreshIndicator(
        color: d.accent,
        backgroundColor: d.card,
        onRefresh: _load,
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.fromLTRB(0, 20, 0, 24),
          children: [
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 24),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Semantics(
                    header: true,
                    child: Text(s.work, style: DeckText.headline(d)),
                  ),
                  if (w != null && w.tasks.isNotEmpty) ...[
                    const SizedBox(height: 6),
                    Text.rich(
                      TextSpan(
                        children: [
                          TextSpan(text: s.openCount(w.tasks.length)),
                          if (late > 0)
                            TextSpan(
                              text: ' · ${s.overdueCount(late)}',
                              style: TextStyle(
                                color: lateColor(context),
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                        ],
                      ),
                      style: DeckText.body(d).copyWith(color: d.muted),
                    ),
                  ],
                ],
              ),
            ),
            if (w == null)
              Padding(
                padding: const EdgeInsets.only(top: 140),
                child: failed
                    ? Center(
                        child: Text(s.couldNotLoad, style: DeckText.small(d)),
                      )
                    : const DeckLoading(),
              )
            else ...[
              if (w.projects.isNotEmpty) ...[
                const SizedBox(height: 20),
                SizedBox(
                  height: 148,
                  child: ListView.separated(
                    scrollDirection: Axis.horizontal,
                    padding: const EdgeInsets.symmetric(horizontal: 24),
                    itemCount: w.projects.length,
                    separatorBuilder: (_, _) => const SizedBox(width: 12),
                    itemBuilder: (context, i) => _ProjectCard(
                      project: w.projects[i],
                      lead: i == 0,
                      onTap: () => _open(BoardPage(project: w.projects[i])),
                    ),
                  ),
                ),
              ],
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 24),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    if (w.tasks.isEmpty)
                      Padding(
                        padding: const EdgeInsets.only(top: 40),
                        child: Text(
                          w.linked ? s.nothingAssigned : s.pmNotLinked,
                          style: DeckText.body(d).copyWith(color: d.muted),
                        ),
                      ),
                    for (final (key, label) in [
                      ('late', s.overdue),
                      ('today', s.today),
                      ('week', s.thisWeek),
                      ('later', s.later),
                    ])
                      if (groups[key] != null) ...[
                        DeckSection(label, trailing: '${groups[key]!.length}'),
                        for (final t in groups[key]!)
                          TaskRow(
                            task: t,
                            today: today,
                            onTap: () => _open(TaskPage(taskId: t.id)),
                          ),
                      ],
                  ],
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

Color lateColor(BuildContext context) =>
    Theme.of(context).brightness == Brightness.dark
    ? const Color(0xFFFCA5A5)
    : const Color(0xFFB91C1C);

/// A project as a card: the first on the ink, the rest white.
class _ProjectCard extends StatelessWidget {
  const _ProjectCard({
    required this.project,
    required this.lead,
    required this.onTap,
  });

  final WorkProject project;
  final bool lead;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final d = Deck.of(context);
    final s = S.of(context);
    final dark = Theme.of(context).brightness == Brightness.dark;
    final onInk = lead && !dark;
    final fg = onInk ? Colors.white : d.ink;
    final sub = onInk ? const Color(0xFFCBD5E1) : d.muted;
    final lang = Localizations.localeOf(context).languageCode;
    final due = project.due == null
        ? null
        : s.dueOn(
            DateFormat(
              lang == 'zh' ? 'M月d日' : 'd MMM',
              lang,
            ).format(project.due!),
          );
    return Material(
      color: onInk ? d.ink : d.card,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(24),
        side: onInk ? BorderSide.none : BorderSide(color: d.faint),
      ),
      child: InkWell(
        borderRadius: BorderRadius.circular(24),
        onTap: onTap,
        child: SizedBox(
          width: 208,
          child: Padding(
            padding: const EdgeInsets.all(18),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  project.name,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 17,
                    height: 1.2,
                    fontWeight: FontWeight.w700,
                    letterSpacing: -.2,
                    color: fg,
                  ),
                ),
                const Spacer(),
                Row(
                  crossAxisAlignment: CrossAxisAlignment.baseline,
                  textBaseline: TextBaseline.alphabetic,
                  children: [
                    Text(
                      '${project.progress}%',
                      style: TextStyle(
                        fontSize: 22,
                        fontWeight: FontWeight.w800,
                        letterSpacing: -.5,
                        color: fg,
                        fontFeatures: const [FontFeature.tabularFigures()],
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        [
                          if (project.open > 0) s.openCount(project.open),
                          ?due,
                        ].join(' · '),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        textAlign: TextAlign.right,
                        style: TextStyle(fontSize: 12, color: sub),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                ClipRRect(
                  borderRadius: BorderRadius.circular(3),
                  child: LinearProgressIndicator(
                    value: project.progress / 100,
                    minHeight: 5,
                    backgroundColor: onInk ? const Color(0x33FFFFFF) : d.sunk,
                    color: onInk
                        ? Colors.white
                        : Deck.appHue(Pm.appId, Theme.of(context).brightness),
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

/// A task as a row: how far along it is, what it is, and when it is due.
class TaskRow extends StatelessWidget {
  const TaskRow({
    super.key,
    required this.task,
    required this.today,
    required this.onTap,
    this.showProject = true,
    this.trailing,
  });

  final WorkTask task;
  final DateTime today;
  final VoidCallback onTap;
  final bool showProject;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    final d = Deck.of(context);
    final s = S.of(context);
    final lang = Localizations.localeOf(context).languageCode;
    final bucket = task.open ? task.bucket(today) : 'done';
    final due = task.due == null
        ? null
        : bucket == 'today'
        ? s.today
        : DateFormat(lang == 'zh' ? 'M月d日' : 'd MMM', lang).format(task.due!);
    final hue = Deck.appHue(Pm.appId, Theme.of(context).brightness);
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Material(
        color: d.card,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(20),
          side: BorderSide(color: d.faint),
        ),
        child: InkWell(
          borderRadius: BorderRadius.circular(20),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 14, 14, 14),
            child: Row(
              children: [
                SizedBox(
                  width: 26,
                  height: 26,
                  child: CircularProgressIndicator(
                    value: task.status == 'done'
                        ? 1
                        : task.steps > 0
                        ? task.stepsDone / task.steps
                        : switch (task.status) {
                            'inProgress' => .4,
                            'review' => .8,
                            _ => 0,
                          },
                    strokeWidth: 3,
                    strokeCap: StrokeCap.round,
                    backgroundColor: d.faint,
                    color: hue,
                  ),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        task.title,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: DeckText.body(d).copyWith(
                          fontWeight: FontWeight.w600,
                          height: 1.25,
                          color: task.open ? d.ink : d.muted,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text.rich(
                        TextSpan(
                          children: [
                            if (due != null)
                              TextSpan(
                                text: due,
                                style: bucket == 'late'
                                    ? TextStyle(
                                        color: lateColor(context),
                                        fontWeight: FontWeight.w600,
                                      )
                                    : null,
                              ),
                            if (due != null &&
                                (showProject ? task.project : task.assignee)
                                    .isNotEmpty)
                              const TextSpan(text: ' · '),
                            TextSpan(
                              text: showProject ? task.project : task.assignee,
                            ),
                          ],
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: DeckText.small(d),
                      ),
                    ],
                  ),
                ),
                ?trailing,
              ],
            ),
          ),
        ),
      ),
    );
  }
}
