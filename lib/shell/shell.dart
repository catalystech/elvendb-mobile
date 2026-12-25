import 'dart:async';

// The signed-in app: its pages and the bar along the bottom that moves
// between them. The installed apps are not listed anywhere: Projects
// becomes Work, Finaxt becomes Money and Human Resources becomes People,
// each a page of its own, and what they have to say shows up on Home.
import 'package:elvendb/apps/projects/task_page.dart';
import 'package:elvendb/apps/projects/tasks_repo.dart';
import 'package:elvendb/base/files_page.dart';
import 'package:elvendb/base/storage_access.dart';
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

/// A tab's icon in a colour: a glyph of the font, or one that is drawn.
typedef _Glyph = Widget Function(Color color);

const _glyph = 26.0;

_Glyph _font(IconData icon) =>
    (color) => Icon(icon, size: _glyph, color: color);

class Shell extends StatefulWidget {
  const Shell({super.key});

  @override
  State<Shell> createState() => _ShellState();
}

class _ShellState extends State<Shell> {
  String _tab = 'home';

  /// Only ever counted in the slow demo.
  int _visits = 0;

  void _flipped() => setState(() {});

  @override
  void initState() {
    super.initState();
    if (kDemo) Demo.flips.addListener(_flipped);
    // Nothing read for whoever was signed in before is carried over.
    PeopleRepo.forget();
    TaskTimer.restore();
  }

  @override
  void dispose() {
    if (kDemo) Demo.flips.removeListener(_flipped);
    super.dispose();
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

    final pages = <(String, String, _Glyph, _Glyph, Widget)>[
      (
        'home',
        s.home,
        _font(Iconsax.home_2_outline),
        _font(Iconsax.home_2_bold),
        HomePage(
          // Read afresh when the demo changes which apps there are.
          key: ValueKey((base, Demo.solo)),
          onTab: (tab) => setState(() => _tab = tab),
        ),
      ),
      if (base) ...[
        (
          'tables',
          s.tables,
          _font(Iconsax.grid_1_outline),
          _font(Iconsax.grid_1_bold),
          const TablesPage(),
        ),
        // Storage is for administrators and roles that allow it.
        if (StorageAccess.canOpen)
          (
            'files',
            s.storage,
            _font(Iconsax.folder_2_outline),
            _font(Iconsax.folder_2_bold),
            const FilesPage(),
          ),
      ],
      if (pm)
        (
          'work',
          s.work,
          _font(Iconsax.note_2_outline),
          _font(Iconsax.note_2_bold),
          const WorkPage(),
        ),
      if (fx)
        (
          'money',
          s.money,
          _font(Iconsax.wallet_1_outline),
          _font(Iconsax.wallet_1_bold),
          const MoneyPage(),
        ),
      if (hr)
        (
          'people',
          s.people,
          _font(Iconsax.profile_2user_outline),
          _font(Iconsax.profile_2user_bold),
          const PeoplePage(),
        ),
      (
        'me',
        s.me,
        // The font has this one filled only, so its outline is drawn.
        (color) => UserSquareOutline(size: _glyph, color: color),
        _font(Iconsax.user_square_bold),
        // The demo's switches live on Me and redraw the whole frame.
        MePage(key: ValueKey(Demo.flips.value)),
      ),
    ];
    if (!pages.any((p) => p.$1 == _tab)) _tab = 'home';

    Widget item(String key, String label, _Glyph off, _Glyph on) {
      final active = _tab == key;
      return Expanded(
        child: Semantics(
          button: true,
          selected: active,
          label: label,
          child: Tap(
            radius: 30,
            onTap: () {
              HapticFeedback.selectionClick();
              // The slow demo reads a tab again each time it is come
              // to, so its bones can be seen.
              if (kDemo && Demo.slow && _tab != key) _visits++;
              setState(() => _tab = key);
            },
            child: SizedBox(
              height: 56,
              child: AnimatedScale(
                scale: active ? 1.08 : 1,
                duration: const Duration(milliseconds: 180),
                curve: Curves.easeOutBack,
                child: Center(
                  child: active
                      ? on(d.ink)
                      : off(d.muted.withValues(alpha: .7)),
                ),
              ),
            ),
          ),
        ),
      );
    }

    final items = [
      for (final (key, label, off, on, _) in pages) item(key, label, off, on),
    ];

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
                    child: KeyedSubtree(
                      key: ValueKey((p.$1, _visits)),
                      child: p.$5,
                    ),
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
                // Few tabs are kept from drifting apart: each has at
                // most a little over the room it has among four.
                child: Center(
                  child: ConstrainedBox(
                    constraints: BoxConstraints(maxWidth: 104.0 * items.length),
                    child: Row(children: items),
                  ),
                ),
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
