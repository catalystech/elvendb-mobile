// The signed-in app: its pages and the floating bar that moves between them.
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

  @override
  Widget build(BuildContext context) {
    final d = Deck.of(context);
    final s = S.of(context);
    final tabs = [
      (s.home, Iconsax.home_2_outline, Iconsax.home_2_bold),
      (s.apps, Iconsax.element_3_outline, Iconsax.element_3_bold),
      (s.me, Iconsax.user_outline, Iconsax.user_bold),
    ];
    return Scaffold(
      extendBody: true,
      body: IndexedStack(
        index: _tab,
        children: const [HomePage(), AppsPage(), MePage()],
      ),
      bottomNavigationBar: SafeArea(
        minimum: const EdgeInsets.only(bottom: 16),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 4),
          child: Container(
            height: 64,
            padding: const EdgeInsets.symmetric(horizontal: 8),
            decoration: BoxDecoration(
              color: d.card,
              borderRadius: BorderRadius.circular(32),
              boxShadow: [BoxShadow(color: d.shadow, blurRadius: 24, offset: const Offset(0, 8))],
            ),
            child: Row(
              children: [
                for (final (i, (label, off, on)) in tabs.indexed)
                  Expanded(
                    child: Semantics(
                      button: true,
                      selected: _tab == i,
                      label: label,
                      child: InkResponse(
                        radius: 32,
                        onTap: () {
                          HapticFeedback.selectionClick();
                          setState(() => _tab = i);
                        },
                        child: SizedBox(
                          height: 56,
                          child: Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Icon(_tab == i ? on : off, size: 24, color: _tab == i ? d.ink : d.muted),
                              const SizedBox(height: 3),
                              ExcludeSemantics(
                                child: Text(
                                  label,
                                  style: TextStyle(
                                    fontSize: 11,
                                    height: 1.1,
                                    fontWeight: _tab == i ? FontWeight.w700 : FontWeight.w500,
                                    color: _tab == i ? d.ink : d.muted,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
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
