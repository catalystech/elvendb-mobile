// A project's board on a phone: one column at a time, the columns along
// the top with their counts, and a card moved by choosing where it goes.
import 'package:elvendb/apps/projects/keys.dart';
import 'package:elvendb/apps/projects/task_page.dart';
import 'package:elvendb/apps/projects/tasks_repo.dart';
import 'package:elvendb/apps/projects/work_page.dart';
import 'package:elvendb/apps/projects/work_repo.dart';
import 'package:elvendb/dev/demo.dart';
import 'package:elvendb/l10n/l10n.dart';
import 'package:elvendb/ui/iconsax.dart';
import 'package:elvendb/ui/parts.dart';
import 'package:elvendb/ui/shimmer.dart';
import 'package:elvendb/ui/theme.dart';
import 'package:fluent_ui/fluent_ui.dart';
import 'package:flutter/services.dart';

String statusWords(S s, String status) => !kDemo
    ? TasksRepo.statusLabel(status)
    : switch (status) {
        'todo' => s.statusTodo,
        'inProgress' => s.statusInProgress,
        'review' => s.statusReview,
        'done' => s.statusDone,
        _ => status,
      };

class BoardPage extends StatefulWidget {
  const BoardPage({super.key, required this.project});

  final WorkProject project;

  @override
  State<BoardPage> createState() => _BoardPageState();
}

class _BoardPageState extends State<BoardPage> {
  List<WorkTask>? tasks;
  bool failed = false;
  int column = 0;
  final _pages = PageController();

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _pages.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    try {
      final got = await WorkRepo.board(widget.project);
      if (mounted) setState(() => tasks = got);
    } catch (_) {
      if (mounted) setState(() => failed = true);
    }
  }

  Future<void> _move(WorkTask task) async {
    final s = S.of(context);
    final d = Deck.of(context);
    final to = await deckSheet<String>(
      context,
      (context) => Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(8, 4, 8, 8),
            child: Text(
              s.moveTo,
              style: DeckText.small(d).copyWith(fontSize: 14),
            ),
          ),
          for (final st in Pm.boardStatuses)
            DeckRow(
              title: statusWords(s, st),
              trailing: st == task.status
                  ? Icon(Iconsax.tick_circle_bold, color: d.accent)
                  : null,
              onTap: () => Navigator.pop(context, st),
            ),
        ],
      ),
    );
    if (to == null || to == task.status || !mounted) return;
    final was = task.status;
    HapticFeedback.mediumImpact();
    setState(() => task.status = to);
    try {
      await WorkRepo.move(task, to);
    } catch (_) {
      if (!mounted) return;
      setState(() => task.status = was);
      deckToast(context, s.errorMsg);
    }
  }

  @override
  Widget build(BuildContext context) {
    final d = Deck.of(context);
    final s = S.of(context);
    final all = tasks;
    final today = workToday();
    final done = all == null || all.isEmpty
        ? widget.project.progress
        : (all.where((t) => t.status == 'done').length * 100 / all.length)
              .round();

    return DeckPage(
      body: SafeArea(
        bottom: false,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 12, 20, 0),
              child: Align(
                alignment: Alignment.centerLeft,
                child: RoundButton(
                  icon: Iconsax.arrow_left_2_outline,
                  label: s.back,
                  onPressed: () => Navigator.of(context).maybePop(),
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(24, 16, 24, 0),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Semantics(
                    header: true,
                    child: Text(
                      widget.project.name,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: DeckText.headline(
                        d,
                      ).copyWith(fontSize: 26, letterSpacing: -.6),
                    ),
                  ),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      Expanded(
                        child: ClipRRect(
                          borderRadius: BorderRadius.circular(3),
                          child: TweenAnimationBuilder<double>(
                            tween: Tween(end: done / 100),
                            duration: const Duration(milliseconds: 400),
                            curve: Curves.easeOutCubic,
                            builder: (context, v, _) => DeckBar(
                              value: v,
                              minHeight: 6,
                              backgroundColor: d.faint,
                              color: Deck.appHue(
                                Pm.appId,
                                Deck.brightnessOf(context),
                              ),
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Text(s.pctDone(done), style: DeckText.small(d)),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(height: 18),
            SizedBox(
              height: 44,
              child: ListView.separated(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.symmetric(horizontal: 24),
                itemCount: Pm.boardStatuses.length,
                separatorBuilder: (_, _) => const SizedBox(width: 8),
                itemBuilder: (context, i) {
                  final st = Pm.boardStatuses[i];
                  final on = i == column;
                  final n = all?.where((t) => t.status == st).length;
                  return Semantics(
                    button: true,
                    selected: on,
                    child: GestureDetector(
                      onTap: () => _pages.animateToPage(
                        i,
                        duration: const Duration(milliseconds: 260),
                        curve: Curves.easeOutCubic,
                      ),
                      child: AnimatedContainer(
                        duration: const Duration(milliseconds: 180),
                        padding: const EdgeInsets.symmetric(horizontal: 16),
                        alignment: Alignment.center,
                        decoration: BoxDecoration(
                          color: on ? d.ink : d.card,
                          borderRadius: BorderRadius.circular(18),
                          border: Border.all(color: on ? d.ink : d.faint),
                        ),
                        child: Text(
                          n == null
                              ? statusWords(s, st)
                              : '${statusWords(s, st)}  $n',
                          style: TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w700,
                            color: on ? d.ground : d.ink,
                          ),
                        ),
                      ),
                    ),
                  );
                },
              ),
            ),
            const SizedBox(height: 14),
            Expanded(
              child: all == null
                  ? (failed
                        ? Center(
                            child: Text(
                              s.couldNotLoad,
                              style: DeckText.small(d),
                            ),
                          )
                        : const BonePage(
                            padding: EdgeInsets.fromLTRB(24, 0, 24, 0),
                            child: BoneCards(gap: 8, leading: true),
                          ))
                  : PageView.builder(
                      controller: _pages,
                      itemCount: Pm.boardStatuses.length,
                      onPageChanged: (i) => setState(() => column = i),
                      itemBuilder: (context, i) {
                        final here = [
                          for (final t in all)
                            if (t.status == Pm.boardStatuses[i]) t,
                        ];
                        if (here.isEmpty) {
                          return Align(
                            alignment: const Alignment(0, -.5),
                            child: Text(
                              s.nothingHere,
                              style: DeckText.body(d).copyWith(color: d.muted),
                            ),
                          );
                        }
                        return ListView(
                          padding: const EdgeInsets.fromLTRB(24, 0, 24, 32),
                          children: [
                            for (final t in here)
                              TaskRow(
                                key: ValueKey(t.id),
                                task: t,
                                today: today,
                                showProject: false,
                                onTap: () async {
                                  await Navigator.of(context).push(
                                    deckRoute(
                                      builder: (_) => TaskPage(taskId: t.id),
                                    ),
                                  );
                                  if (kDemo && mounted) {
                                    setState(
                                      () => t.status = Demo.task(t.id).status,
                                    );
                                  }
                                },
                                trailing: Semantics(
                                  button: true,
                                  label: s.moveTo,
                                  child: Tap(
                                    onTap: () => _move(t),
                                    child: Padding(
                                      padding: const EdgeInsets.all(10),
                                      child: Icon(
                                        Iconsax.arrow_swap_horizontal_outline,
                                        size: 22,
                                        color: d.muted,
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                          ],
                        );
                      },
                    ),
            ),
          ],
        ),
      ),
    );
  }
}
