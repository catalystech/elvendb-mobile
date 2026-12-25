// Work: the projects across the top, then the tasks that are mine, by
// when they are due.
import 'package:elvendb/apps/projects/project_page.dart';
import 'package:elvendb/apps/projects/keys.dart';
import 'package:elvendb/apps/projects/task_page.dart';
import 'package:elvendb/apps/projects/work_repo.dart';
import 'package:elvendb/dev/demo.dart';
import 'package:elvendb/l10n/l10n.dart';
import 'package:elvendb/ui/iconsax.dart';
import 'package:elvendb/ui/parts.dart';
import 'package:elvendb/ui/shimmer.dart';
import 'package:elvendb/ui/theme.dart';
import 'package:fluent_ui/fluent_ui.dart';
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
      if (mounted) {
        setState(() {
          work = got;
          failed = false;
        });
      }
    } catch (_) {
      if (mounted) setState(() => failed = true);
    }
  }

  Future<void> _open(Widget page) async {
    await Navigator.of(context).push(deckRoute(builder: (_) => page));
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
      child: DeckRefresh(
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
              failed
                  ? Padding(
                      padding: const EdgeInsets.only(top: 140),
                      child: Center(
                        child: Text(s.couldNotLoad, style: DeckText.small(d)),
                      ),
                    )
                  : Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 24),
                      child: Shimmer(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            // The line that counts what is open.
                            const SizedBox(height: 6),
                            Align(
                              alignment: Alignment.centerLeft,
                              child: Bone.line(132),
                            ),
                            const SizedBox(height: 20),
                            const Row(
                              children: [
                                Bone(width: 216, height: 178, radius: 22),
                                SizedBox(width: 12),
                                Expanded(child: Bone(height: 178, radius: 22)),
                              ],
                            ),
                            const BoneSection(),
                            const BoneCards(count: 2, gap: 8, leading: true),
                            const BoneSection(),
                            const BoneCards(count: 2, gap: 8, leading: true),
                          ],
                        ),
                      ),
                    )
            else
              ...arrive([
                if (w.projects.isNotEmpty) ...[
                  const SizedBox(height: 20),
                  SizedBox(
                    height: 178,
                    child: ListView.separated(
                      scrollDirection: Axis.horizontal,
                      padding: const EdgeInsets.symmetric(horizontal: 24),
                      itemCount: w.projects.length,
                      separatorBuilder: (_, _) => const SizedBox(width: 12),
                      itemBuilder: (context, i) => _ProjectCard(
                        project: w.projects[i],
                        index: i,
                        onTap: () => _open(ProjectPage(project: w.projects[i])),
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
                        DeckEmpty(
                          icon: w.linked
                              ? Iconsax.tick_square_outline
                              : Iconsax.note_2_outline,
                          title: w.linked ? s.nothingAssigned : s.pmNotLinked,
                          // Under the projects it sits closer.
                          top: w.projects.isEmpty ? 96 : 48,
                        ),
                      for (final (key, label) in [
                        ('late', s.overdue),
                        ('today', s.today),
                        ('week', s.thisWeek),
                        ('later', s.later),
                      ])
                        if (groups[key] != null) ...[
                          DeckSection(
                            label,
                            trailing: '${groups[key]!.length}',
                          ),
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
              ]),
          ],
        ),
      ),
    );
  }
}

Color lateColor(BuildContext context) =>
    Deck.of(context).isDark ? const Color(0xFFFCA5A5) : const Color(0xFFB91C1C);

/// A project as a card, each in a tint of its own.
class _ProjectCard extends StatelessWidget {
  const _ProjectCard({
    required this.project,
    required this.index,
    required this.onTap,
  });

  final WorkProject project;
  final int index;
  final VoidCallback onTap;

  static const _tints = [
    (Color(0xFFE8EAFF), Color(0xFF3730A3)),
    (Color(0xFFDDF3F7), Color(0xFF155E75)),
    (Color(0xFFFBEED5), Color(0xFF92400E)),
    (Color(0xFFFBE4EF), Color(0xFF9D174D)),
  ];

  @override
  Widget build(BuildContext context) {
    final d = Deck.of(context);
    final s = S.of(context);
    final (soft, deep) = _tints[index % _tints.length];
    final bg = d.isDark ? Color.lerp(d.card, deep, .35)! : soft;
    final fg = d.isDark ? soft : deep;
    final lang = Localizations.localeOf(context).languageCode;
    return Tap(
      onTap: onTap,
      child: Container(
        width: 216,
        padding: const EdgeInsets.all(18),
        decoration: BoxDecoration(
          color: bg,
          borderRadius: BorderRadius.circular(18),
        ),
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
                color: d.ink,
              ),
            ),
            const Spacer(),
            Row(
              children: [
                Expanded(
                  child: Text(
                    s.pctDone(project.progress),
                    style: TextStyle(fontSize: 13, color: d.ink),
                  ),
                ),
                if (project.open > 0)
                  Text(
                    s.openCount(project.open),
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w700,
                      color: fg,
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 8),
            ClipRRect(
              borderRadius: BorderRadius.circular(3),
              child: DeckBar(
                value: project.progress / 100,
                minHeight: 6,
                backgroundColor: d.card.withValues(alpha: d.isDark ? .2 : .8),
                color: fg,
              ),
            ),
            if (project.due != null) ...[
              const SizedBox(height: 12),
              DeckPill(
                DateFormat(
                  lang == 'zh' ? 'M月d日' : 'd MMM',
                  lang,
                ).format(project.due!),
                color: d.card,
                onColor: fg,
              ),
            ],
          ],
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
    final hue = Deck.appHue(Pm.appId, Deck.brightnessOf(context));
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Surface(
        color: d.card,
        shadows: d.lift,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
        child: Tap(
          borderRadius: BorderRadius.circular(18),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 14, 14, 14),
            child: Row(
              children: [
                // A finished task gets a tick: a full ring reads as an
                // empty circle still to be ticked.
                if (task.status == 'done')
                  Icon(Iconsax.tick_circle_bold, size: 26, color: hue)
                else
                  SizedBox(
                    width: 26,
                    height: 26,
                    child: DeckRing(
                      value: task.steps > 0
                          ? task.stepsDone / task.steps
                          : switch (task.status) {
                              'inProgress' => .4,
                              'review' => .8,
                              _ => 0,
                            },
                      strokeWidth: 3,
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
                      Text(
                        showProject ? task.project : task.assignee,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: DeckText.small(d),
                      ),
                    ],
                  ),
                ),
                if (due != null) ...[
                  const SizedBox(width: 10),
                  DeckPill(
                    due,
                    color: bucket == 'late'
                        ? lateColor(context).withValues(alpha: .1)
                        : bucket == 'today'
                        ? d.ink
                        : d.sunk,
                    onColor: bucket == 'late'
                        ? lateColor(context)
                        : bucket == 'today'
                        ? d.ground
                        : d.ink,
                  ),
                ],
                ?trailing,
              ],
            ),
          ),
        ),
      ),
    );
  }
}
