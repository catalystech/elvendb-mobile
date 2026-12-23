// The signed-in app: its pages and the bar along the bottom that moves
// between them. The installed apps are not listed anywhere: Projects
// becomes Work and Human Resources becomes People, each a page of its
// own, and what they have to say shows up on Home.
import 'package:elvendb_mobile/apis/core.dart';
import 'package:elvendb_mobile/apps/hr/keys.dart';
import 'package:elvendb_mobile/apps/hr/people_page.dart';
import 'package:elvendb_mobile/apps/hr/people_repo.dart';
import 'package:elvendb_mobile/apps/projects/keys.dart';
import 'package:elvendb_mobile/apps/projects/work_page.dart';
import 'package:elvendb_mobile/dev/demo.dart';
import 'package:elvendb_mobile/home/home.dart';
import 'package:elvendb_mobile/l10n/l10n.dart';
import 'package:elvendb_mobile/me/me.dart';
import 'package:elvendb_mobile/ui/iconsax.dart';
import 'package:elvendb_mobile/ui/parts.dart';
import 'package:elvendb_mobile/ui/theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

class Shell extends StatefulWidget {
  const Shell({super.key});

  @override
  State<Shell> createState() => _ShellState();
}

class _ShellState extends State<Shell> {
  String _tab = 'home';
  final _people = GlobalKey<PeoplePageState>();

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
    final central = Core.instance.central;
    final hr = kDemo || central.appInstalled(Hr.appId);
    final pm = kDemo || central.appInstalled(Pm.appId);

    final pages = <(String, String, IconData, IconData, Widget)>[
      (
        'home',
        s.home,
        Iconsax.home_2_outline,
        Iconsax.home_2_bold,
        const HomePage(),
      ),
      if (pm)
        (
          'work',
          s.work,
          Iconsax.task_square_outline,
          Iconsax.task_square_bold,
          const WorkPage(),
        ),
      if (hr)
        (
          'people',
          s.people,
          Iconsax.people_outline,
          Iconsax.people_bold,
          PeoplePage(key: _people),
        ),
      (
        'me',
        s.me,
        Iconsax.profile_circle_outline,
        Iconsax.profile_circle_bold,
        const MePage(),
      ),
    ];
    if (!pages.any((p) => p.$1 == _tab)) _tab = 'home';

    Widget item(String label, IconData icon, bool active, VoidCallback onTap) =>
        Expanded(
          child: Semantics(
            button: true,
            selected: active,
            label: label,
            child: InkResponse(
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

    return Scaffold(
      body: Stack(
        children: [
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
      bottomNavigationBar: DecoratedBox(
        decoration: BoxDecoration(
          color: d.ground,
          border: Border(top: BorderSide(color: d.faint)),
        ),
        child: SafeArea(
          top: false,
          minimum: const EdgeInsets.only(bottom: 10),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(12, 4, 12, 0),
            child: Row(children: items),
          ),
        ),
      ),
    );
  }
}
