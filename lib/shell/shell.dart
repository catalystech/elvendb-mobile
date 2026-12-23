// The signed-in app: its pages and the bar along the bottom that moves
// between them. Icons only: outlined, and filled for the page you are on.
import 'package:elvendb_mobile/apis/core.dart';
import 'package:elvendb_mobile/apps/hr/keys.dart';
import 'package:elvendb_mobile/apps/hr/request_leave_page.dart';
import 'package:elvendb_mobile/dev/demo.dart';
import 'package:elvendb_mobile/home/home.dart';
import 'package:elvendb_mobile/l10n/l10n.dart';
import 'package:elvendb_mobile/me/me.dart';
import 'package:elvendb_mobile/shell/apps_page.dart';
import 'package:elvendb_mobile/ui/iconsax.dart';
import 'package:elvendb_mobile/ui/theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

class Shell extends StatefulWidget {
  const Shell({super.key});

  @override
  State<Shell> createState() => _ShellState();
}

class _ShellState extends State<Shell> {
  int _tab = 0;

  void _askLeave() => Navigator.of(context).push(
    MaterialPageRoute(
      fullscreenDialog: true,
      builder: (_) =>
          RequestLeavePage(today: kDemo ? DateTime(2026, 12, 23) : null),
    ),
  );

  @override
  Widget build(BuildContext context) {
    final d = Deck.of(context);
    final s = S.of(context);
    final canAskLeave = kDemo || Core.instance.central.appInstalled(Hr.appId);

    Widget item(
      String label,
      IconData off,
      IconData on,
      bool active,
      VoidCallback onTap,
    ) => Expanded(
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
            child: Icon(
              active ? on : off,
              size: 27,
              color: active ? d.ink : d.muted.withValues(alpha: .7),
            ),
          ),
        ),
      ),
    );

    return Scaffold(
      body: IndexedStack(
        index: _tab,
        children: const [HomePage(), AppsPage(), MePage()],
      ),
      bottomNavigationBar: ColoredBox(
        color: d.ground,
        child: SafeArea(
          top: false,
          minimum: const EdgeInsets.only(bottom: 10),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(12, 4, 12, 0),
            child: Row(
              children: [
                item(
                  s.home,
                  Iconsax.home_2_outline,
                  Iconsax.home_2_bold,
                  _tab == 0,
                  () => setState(() => _tab = 0),
                ),
                item(
                  s.apps,
                  Iconsax.element_3_outline,
                  Iconsax.element_3_bold,
                  _tab == 1,
                  () => setState(() => _tab = 1),
                ),
                if (canAskLeave)
                  item(
                    s.requestLeave,
                    Iconsax.add_square_outline,
                    Iconsax.add_square_bold,
                    false,
                    _askLeave,
                  ),
                item(
                  s.me,
                  Iconsax.profile_circle_outline,
                  Iconsax.profile_circle_bold,
                  _tab == 2,
                  () => setState(() => _tab = 2),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
