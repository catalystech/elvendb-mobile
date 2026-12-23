import 'dart:async';

// The signed-in app: its pages and the bar along the bottom that moves
// between them. The installed apps are not listed anywhere: Projects
// becomes Work, Finaxt becomes Money and Human Resources becomes People,
// each a page of its own, and what they have to say shows up on Home.
import 'package:elvendb/apps/projects/task_page.dart';
import 'package:elvendb/apps/projects/tasks_repo.dart';
import 'package:elvendb/base/files_page.dart';
import 'package:elvendb/base/tables_page.dart';
import 'package:elvendb/apps/finaxt/keys.dart';
import 'package:elvendb/apps/finaxt/money_page.dart';
import 'package:elvendb/apps/finaxt/money_repo.dart';
import 'package:elvendb/apps/hr/keys.dart';
import 'package:elvendb/apps/hr/people_page.dart';
import 'package:elvendb/apps/hr/people_repo.dart';
import 'package:elvendb/apps/projects/keys.dart';
import 'package:elvendb/apps/projects/work_page.dart';
import 'package:elvendb/dev/demo.dart';
import 'package:elvendb/home/home.dart';
import 'package:elvendb/l10n/l10n.dart';
import 'package:elvendb/me/me.dart';
import 'package:elvendb/ui/iconsax.dart';
import 'package:elvendb/ui/parts.dart';
import 'package:elvendb/ui/theme.dart';
import 'package:fluent_ui/fluent_ui.dart';
import 'package:flutter/services.dart';

class Shell extends StatefulWidget {
  const Shell({super.key});

  @override
  State<Shell> createState() => _ShellState();
}

class _ShellState extends State<Shell> {
  String _tab = 'home';
  final _people = GlobalKey<PeoplePageState>();

  void _flipped() => setState(() {});

  @override
  void initState() {
    super.initState();
    if (kDemo) Demo.flips.addListener(_flipped);
    TaskTimer.restore();
  }

  @override
  void dispose() {
    if (kDemo) Demo.flips.removeListener(_flipped);
    super.dispose();
  }

  /// The things to start from anywhere: what the installed apps let a
  /// person capture on the go.
  Future<void> _new() async {
    final s = S.of(context);
    final d = Deck.of(context);
    ClockDay? clock;
    if (kDemo) {
      clock = Demo.clockDay;
    } else {
      clock = _people.currentState?.people?.clock;
    }
    final pick = await deckSheet<String>(
      context,
      (context) => Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(8, 4, 8, 8),
            child: Text(
              s.newThing,
              style: DeckText.small(d).copyWith(fontSize: 14),
            ),
          ),
          DeckRow(
            icon: Iconsax.calendar_1_outline,
            title: s.requestLeave,
            onTap: () => Navigator.pop(context, 'leave'),
          ),
          if (clock != null && clock.left == null)
            DeckRow(
              icon: Iconsax.clock_outline,
              title: clock.cameIn == null ? s.clockIn : s.clockOut,
              onTap: () => Navigator.pop(context, 'clock'),
            ),
        ],
      ),
    );
    if (!mounted || pick == null) return;
    if (pick == 'leave') return openRequestLeave(context);
    await clockNow(context, clock!);
    _people.currentState?.load();
  }

  @override
  Widget build(BuildContext context) {
    final d = Deck.of(context);
    final s = S.of(context);
    final hr = hasApp(Hr.appId);
    final pm = hasApp(Pm.appId);
    // Money is for those whose role shows them loans or vaults.
    final fx = hasApp(Fx.appId) && MoneyRepo.access.enter;
    // With no app to work in, the workspace's own tables and files are
    // what the phone is for, so they take the bar.
    final base = !hr && !pm && !fx;

    final pages = <(String, String, IconData, IconData, Widget)>[
      (
        'home',
        s.home,
        Iconsax.home_2_outline,
        Iconsax.home_2_bold,
        HomePage(
          key: ValueKey(base),
          onTab: (tab) => setState(() => _tab = tab),
        ),
      ),
      if (base) ...[
        (
          'tables',
          s.tables,
          Iconsax.grid_1_outline,
          Iconsax.grid_1_bold,
          const TablesPage(),
        ),
        (
          'files',
          s.files,
          Iconsax.folder_2_outline,
          Iconsax.folder_2_bold,
          const FilesPage(),
        ),
      ],
      if (pm)
        (
          'work',
          s.work,
          Iconsax.note_2_outline,
          Iconsax.note_2_bold,
          const WorkPage(),
        ),
      if (fx)
        (
          'money',
          s.money,
          Iconsax.wallet_3_outline,
          Iconsax.wallet_3_bold,
          const MoneyPage(),
        ),
      if (hr)
        (
          'people',
          s.people,
          Iconsax.profile_2user_outline,
          Iconsax.profile_2user_bold,
          PeoplePage(key: _people),
        ),
      (
        'me',
        s.me,
        Iconsax.profile_circle_outline,
        Iconsax.profile_circle_bold,
        // The demo's switches live on Me and redraw the whole frame.
        MePage(key: ValueKey(Demo.flips.value)),
      ),
    ];
    if (!pages.any((p) => p.$1 == _tab)) _tab = 'home';

    Widget item(String label, IconData icon, bool active, VoidCallback onTap) =>
        Expanded(
          child: Semantics(
            button: true,
            selected: active,
            label: label,
            child: Tap(
              radius: 30,
              onTap: () {
                HapticFeedback.selectionClick();
                onTap();
              },
              child: SizedBox(
                height: 56,
                child: AnimatedScale(
                  scale: active ? 1.08 : 1,
                  duration: const Duration(milliseconds: 180),
                  curve: Curves.easeOutBack,
                  child: Icon(
                    icon,
                    size: 26,
                    color: active ? d.ink : d.muted.withValues(alpha: .7),
                  ),
                ),
              ),
            ),
          ),
        );

    final items = [
      for (final (key, label, off, on, _) in pages)
        item(
          label,
          _tab == key ? on : off,
          _tab == key,
          () => setState(() => _tab = key),
        ),
    ];
    // What can be started from here sits in the middle of the bar.
    if (hr) {
      items.insert(
        (items.length / 2).ceil(),
        item(s.newThing, Iconsax.add_square_outline, false, _new),
      );
    }

    return DeckPage(
      body: Stack(
        children: [
          const Positioned(top: 0, left: 0, right: 0, child: DeckWash()),
          for (final p in pages)
            Positioned.fill(
              child: IgnorePointer(
                ignoring: p.$1 != _tab,
                child: AnimatedOpacity(
                  opacity: p.$1 == _tab ? 1 : 0,
                  duration: const Duration(milliseconds: 160),
                  child: TickerMode(
                    enabled: p.$1 == _tab,
                    child: KeyedSubtree(key: ValueKey(p.$1), child: p.$5),
                  ),
                ),
              ),
            ),
        ],
      ),
      bottomBar: DecoratedBox(
        decoration: BoxDecoration(color: d.ground),
        child: SafeArea(
          top: false,
          minimum: const EdgeInsets.only(bottom: 10),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              // A running timer stays in sight on every tab.
              if (pm) const _TimerPill(),
              Padding(
                padding: const EdgeInsets.fromLTRB(12, 4, 12, 0),
                child: Row(children: items),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// The task being timed and how long for, above the bar; a touch opens
/// the task, where it is stopped.
class _TimerPill extends StatefulWidget {
  const _TimerPill();

  @override
  State<_TimerPill> createState() => _TimerPillState();
}

class _TimerPillState extends State<_TimerPill> {
  Timer? _tick;

  @override
  void initState() {
    super.initState();
    TaskTimer.running.addListener(_changed);
    _changed();
  }

  @override
  void dispose() {
    TaskTimer.running.removeListener(_changed);
    _tick?.cancel();
    super.dispose();
  }

  void _changed() {
    _tick?.cancel();
    _tick = TaskTimer.running.value == null
        ? null
        : Timer.periodic(const Duration(seconds: 1), (_) {
            if (mounted) setState(() {});
          });
    if (mounted) setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final on = TaskTimer.running.value;
    if (on == null) return const SizedBox.shrink();
    final d = Deck.of(context);
    final s = S.of(context);
    final ran = DateTime.now().difference(on.$3);
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 6, 20, 2),
      child: Semantics(
        button: true,
        label: '${s.timerRunning}, ${on.$2}',
        child: Surface(
          color: d.slab,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
          ),
          child: Tap(
            borderRadius: BorderRadius.circular(14),
            onTap: () => Navigator.of(
              context,
            ).push(deckRoute(builder: (_) => TaskPage(taskId: on.$1))),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(14, 0, 14, 0),
              child: SizedBox(
                height: 44,
                child: Row(
                  children: [
                    Container(
                      width: 8,
                      height: 8,
                      decoration: const BoxDecoration(
                        color: Color(0xFF34D399),
                        shape: BoxShape.circle,
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        on.$2,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w600,
                          color: Color(0xFFFFFFFF),
                        ),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Text(
                      TaskTimer.clock(ran),
                      style: const TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w600,
                        color: Color(0xFFFFFFFF),
                        fontFeatures: [FontFeature.tabularFigures()],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
