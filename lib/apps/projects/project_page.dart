// A project on the phone, to read: how far along it is and what it adds
// up to, then its tasks, its milestones and its files. Changing the
// project itself stays on the desktop.
import 'package:elvendb/apps/projects/board_page.dart';
import 'package:elvendb/apps/projects/data.dart';
import 'package:elvendb/apps/projects/keys.dart';
import 'package:elvendb/apps/projects/project_repo.dart';
import 'package:elvendb/apps/projects/task_page.dart';
import 'package:elvendb/apps/projects/work_page.dart';
import 'package:elvendb/apps/projects/work_repo.dart';
import 'package:elvendb/base/cells.dart';
import 'package:elvendb/base/file_view.dart';
import 'package:elvendb/l10n/l10n.dart';
import 'package:elvendb/apps/projects/tasks_repo.dart' show LogTime;
import 'package:elvendb/ui/iconsax.dart';
import 'package:elvendb/ui/parts.dart';
import 'package:elvendb/ui/shimmer.dart';
import 'package:elvendb/ui/theme.dart';
import 'package:fluent_ui/fluent_ui.dart';
import 'package:intl/intl.dart';

class ProjectPage extends StatefulWidget {
  const ProjectPage({super.key, required this.project});

  final WorkProject project;

  @override
  State<ProjectPage> createState() => _ProjectPageState();
}

class _ProjectPageState extends State<ProjectPage> {
  /// How many rows a list shows before it is asked for more.
  static const _few = 8;

  ProjectView? view;
  bool failed = false;
  bool showDone = false;
  int tasksShown = _few;
  bool allFiles = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final got = await ProjectRepo.open(widget.project);
      if (mounted) {
        setState(() {
          view = got;
          failed = false;
        });
      }
    } catch (_) {
      if (mounted) setState(() => failed = view == null);
    }
  }

  Future<void> _open(Widget page) async {
    await Navigator.of(context).push(deckRoute(builder: (_) => page));
    _load();
  }

  String _status(S s, ProjectView v) => v.statusLabel.isNotEmpty
      ? v.statusLabel
      : switch (v.status) {
          'planning' => s.pmPlanning,
          'active' => s.pmActive,
          'onHold' => s.pmOnHold,
          'completed' => s.pmCompleted,
          'cancelled' => s.pmCancelled,
          _ => v.status ?? '',
        };

  @override
  Widget build(BuildContext context) {
    final d = Deck.of(context);
    final s = S.of(context);
    final v = view;
    final lang = Localizations.localeOf(context).languageCode;
    String day(DateTime at) =>
        DateFormat(lang == 'zh' ? 'M月d日' : 'd MMM', lang).format(at);

    Widget body;
    if (v == null) {
      body = failed
          ? DeckEmpty(icon: Iconsax.info_circle_outline, title: s.couldNotLoad)
          : const BonePage(
              padding: EdgeInsets.fromLTRB(20, 14, 20, 0),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  // The project's block, its four figures, its tasks.
                  BoneSlab(height: 216),
                  SizedBox(height: 10),
                  BoneTiles(height: 92, gap: 10, mark: false),
                  SizedBox(height: 10),
                  BoneTiles(height: 110, gap: 10, mark: false),
                  SizedBox(height: 70),
                  BoneSection(),
                  BoneCards(count: 3, gap: 8, leading: true),
                ],
              ),
            );
    } else {
      final today = workToday();
      final sums = ProjectFigures.of(v.tasks, today);
      final next = ProjectFigures.next(v.milestones);
      // Open ones by when they are due, the undated last; done ones
      // with the latest first.
      final shown = [
        for (final t in v.tasks)
          if (t.status != 'cancelled' && (t.status == 'done') == showDone) t,
      ];
      shown.sort((a, b) {
        if (a.due == null || b.due == null) {
          return a.due == b.due ? 0 : (a.due == null ? 1 : -1);
        }
        return showDone ? b.due!.compareTo(a.due!) : a.due!.compareTo(b.due!);
      });
      final left = v.due == null ? null : PmData.daysTo(v.due!, today);
      final files = allFiles ? v.files : v.files.take(_few).toList();

      final figures = <Widget>[
        if (v.due != null)
          _Figure(
            label: s.pmDue,
            value: day(v.due!),
            note: left! >= 0 ? s.daysLeft('$left', left) : s.pmDaysLate(-left),
            late: left < 0 && v.status != 'completed',
          ),
        _Figure(
          label: s.pmTimeLogged,
          value: LogTime.text(sums.logged, s),
          note: sums.estimate > 0
              ? s.pmEstimated(LogTime.text(sums.estimate, s))
              : null,
          late: sums.estimate > 0 && sums.logged > sums.estimate,
        ),
        if (v.budget.isNotEmpty) _Figure(label: s.pmBudget, value: v.budget),
        if (next != null)
          _Figure(
            label: s.pmNextMilestone,
            value: next.name,
            note: next.due == null ? null : day(next.due!),
          )
        else if (v.owner.isNotEmpty)
          _Figure(label: s.pmLedBy, value: v.owner),
      ];

      body = DeckRefresh(
        color: d.accent,
        onRefresh: _load,
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.fromLTRB(20, 14, 20, 40),
          children: [
            _Hero(
              view: v,
              sums: sums,
              status: _status(s, v),
              dates: [
                if (v.start != null) day(v.start!),
                if (v.due != null) day(v.due!),
              ].join(' – '),
            ),
            const SizedBox(height: 10),
            // Two to a row; one left over takes the whole row.
            for (var i = 0; i < figures.length; i += 2)
              Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: IntrinsicHeight(
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Expanded(child: figures[i]),
                      if (i + 1 < figures.length) ...[
                        const SizedBox(width: 10),
                        Expanded(child: figures[i + 1]),
                      ],
                    ],
                  ),
                ),
              ),
            const SizedBox(height: 2),
            DeckButton(
              label: s.pmOpenBoard,
              kind: DeckButtonKind.quiet,
              onPressed: () => _open(BoardPage(project: widget.project)),
            ),
            DeckSection(s.pmTasks, trailing: '${sums.mix.total}'),
            DeckSegments<bool>(
              options: [
                (false, '${s.pmOpenSeg} · ${sums.mix.open}'),
                (true, '${s.statusDone} · ${sums.mix.done}'),
              ],
              value: showDone,
              onChanged: (to) => setState(() {
                showDone = to;
                tasksShown = _few;
              }),
            ),
            const SizedBox(height: 12),
            if (shown.isEmpty)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 14),
                child: Text(
                  s.pmNoTasks,
                  style: DeckText.body(d).copyWith(color: d.muted),
                ),
              ),
            for (final t in shown.take(tasksShown))
              TaskRow(
                task: t,
                today: today,
                showProject: false,
                onTap: () => _open(TaskPage(taskId: t.id)),
              ),
            if (shown.length > tasksShown)
              _More(
                label: s.pmShowMore(shown.length - tasksShown),
                onTap: () => setState(() => tasksShown = shown.length),
              ),
            if (v.milestones.isNotEmpty) ...[
              DeckSection(s.pmMilestones, trailing: '${v.milestones.length}'),
              Tray(
                radius: 18,
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: Column(
                  children: [
                    for (final (i, m) in v.milestones.indexed) ...[
                      if (i > 0) Container(height: 1, color: d.sunk),
                      _MilestoneRow(
                        milestone: m,
                        mix: ProjectFigures.under(v.tasks, m.id),
                        due: m.due == null ? null : day(m.due!),
                        late:
                            !m.done &&
                            m.due != null &&
                            PmData.daysTo(m.due!, today) < 0,
                      ),
                    ],
                  ],
                ),
              ),
            ],
            DeckSection(
              s.files,
              trailing: v.files.isEmpty ? null : '${v.files.length}',
            ),
            if (v.files.isEmpty)
              Text(
                s.pmNoFiles,
                style: DeckText.body(d).copyWith(color: d.muted),
              )
            else
              Tray(
                radius: 18,
                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
                child: Column(
                  children: [
                    for (final f in files)
                      DeckRow(
                        leading: FileGlyph(file: f, size: 40),
                        title: f.name,
                        subtitle:
                            '${Cells.bytes(f.size)} · ${day(f.$createdAt)}',
                        onTap: () => openFile(context, f),
                      ),
                  ],
                ),
              ),
            if (v.files.length > files.length)
              _More(
                label: s.pmShowMore(v.files.length - files.length),
                onTap: () => setState(() => allFiles = true),
              ),
          ],
        ),
      );
    }

    return DeckPage(
      body: SafeArea(
        bottom: false,
        child: Column(
          children: [
            const DeckHead(),
            Expanded(
              // What was read fades in where the bones were.
              child: Arrive(key: ValueKey(v == null), child: body),
            ),
          ],
        ),
      ),
    );
  }
}

/// What the project is and how far along, on the dark block.
class _Hero extends StatelessWidget {
  const _Hero({
    required this.view,
    required this.sums,
    required this.status,
    required this.dates,
  });

  final ProjectView view;
  final ProjectFigures sums;
  final String status, dates;

  @override
  Widget build(BuildContext context) {
    final d = Deck.of(context);
    final s = S.of(context);
    const white = Color(0xFFFFFFFF);
    const soft = Color(0xFFA9B4C6);
    final hue = Deck.appHue(Pm.appId, Brightness.dark);
    final late = sums.late > 0;
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: d.slab,
        borderRadius: BorderRadius.circular(22),
        border: d.isDark ? Border.all(color: d.faint) : null,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              if (late || status.isNotEmpty)
                DeckPill(
                  late ? s.overdueCount(sums.late) : status,
                  color: late
                      ? const Color(0x33FCA5A5)
                      : white.withValues(alpha: .14),
                  onColor: late ? const Color(0xFFFCA5A5) : white,
                ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  dates,
                  textAlign: TextAlign.end,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontSize: 13, color: soft),
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          Semantics(
            header: true,
            child: Text(
              view.name,
              style: DeckText.title(d).copyWith(fontSize: 26, color: white),
            ),
          ),
          const SizedBox(height: 18),
          Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Text(
                '${sums.mix.percent}%',
                style: const TextStyle(
                  fontSize: 40,
                  height: 1,
                  fontWeight: FontWeight.w700,
                  letterSpacing: -1.2,
                  color: white,
                  fontFeatures: [FontFeature.tabularFigures()],
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.only(bottom: 4),
                  child: Text(
                    s.pmTasksDone(sums.mix.done, sums.mix.total),
                    style: const TextStyle(fontSize: 13, color: soft),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          ClipRRect(
            borderRadius: BorderRadius.circular(3),
            child: DeckBar(
              value: sums.mix.percent / 100,
              minHeight: 6,
              color: hue,
              backgroundColor: white.withValues(alpha: .16),
            ),
          ),
        ],
      ),
    );
  }
}

/// One figure of the project: a label over a value, and what it means.
class _Figure extends StatelessWidget {
  const _Figure({
    required this.label,
    required this.value,
    this.note,
    this.late = false,
  });

  final String label, value;
  final String? note;

  /// Whether the note is a warning: past its day, or over its hours.
  final bool late;

  @override
  Widget build(BuildContext context) {
    final d = Deck.of(context);
    return Tray(
      radius: 18,
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label, style: DeckText.label(d)),
          const SizedBox(height: 6),
          Text(
            value,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: DeckText.strong(d).copyWith(fontSize: 17, height: 1.2),
          ),
          if (note != null) ...[
            const SizedBox(height: 2),
            Text(
              note!,
              style: DeckText.small(
                d,
              ).copyWith(color: late ? lateColor(context) : d.muted),
            ),
          ],
        ],
      ),
    );
  }
}

class _MilestoneRow extends StatelessWidget {
  const _MilestoneRow({
    required this.milestone,
    required this.mix,
    required this.late,
    this.due,
  });

  final Milestone milestone;
  final TaskMix mix;
  final String? due;
  final bool late;

  @override
  Widget build(BuildContext context) {
    final d = Deck.of(context);
    final s = S.of(context);
    final done = milestone.done;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 13),
      child: Row(
        children: [
          if (done)
            const Icon(
              Iconsax.tick_circle_bold,
              size: 24,
              color: Color(0xFF16A34A),
            )
          else
            Container(
              width: 20,
              height: 20,
              margin: const EdgeInsets.all(2),
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                border: Border.all(color: d.muted, width: 2),
              ),
            ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  milestone.name,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: DeckText.strong(
                    d,
                  ).copyWith(color: done ? d.muted : d.ink),
                ),
                if (mix.total > 0)
                  Text(
                    s.pmCountDone(mix.done, mix.total),
                    style: DeckText.small(d),
                  ),
              ],
            ),
          ),
          if (due != null) ...[
            const SizedBox(width: 10),
            DeckPill(
              due!,
              color: late ? lateColor(context).withValues(alpha: .1) : d.sunk,
              onColor: late ? lateColor(context) : d.ink,
            ),
          ],
        ],
      ),
    );
  }
}

/// The row under a list cut short, that shows the rest.
class _More extends StatelessWidget {
  const _More({required this.label, required this.onTap});

  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final d = Deck.of(context);
    return Semantics(
      button: true,
      child: Tap(
        onTap: onTap,
        child: Container(
          height: 44,
          alignment: Alignment.center,
          child: Text(
            label,
            style: DeckText.strong(d).copyWith(fontSize: 14, color: d.accent),
          ),
        ),
      ),
    );
  }
}
