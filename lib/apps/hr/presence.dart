// Who is in today, as one dot per person, with the signed-in person's
// own clock button. Shown on Home and at the top of People.
import 'package:elvendb/apps/hr/keys.dart';
import 'package:elvendb/apps/hr/people_repo.dart';
import 'package:elvendb/l10n/l10n.dart';
import 'package:elvendb/ui/iconsax.dart';
import 'package:elvendb/ui/parts.dart';
import 'package:elvendb/ui/theme.dart';
import 'package:fluent_ui/fluent_ui.dart';
import 'package:intl/intl.dart';

class PresenceTray extends StatelessWidget {
  const PresenceTray({
    super.key,
    required this.people,
    required this.onClock,
    this.busy = false,
  });

  final People people;
  final VoidCallback onClock;
  final bool busy;

  @override
  Widget build(BuildContext context) {
    final d = Deck.of(context);
    final s = S.of(context);
    final hue = Deck.appHue(Hr.appId, Deck.brightnessOf(context));
    final away = d.isDark ? const Color(0xFFFBBF24) : const Color(0xFFF2A65A);
    final notIn = d.muted.withValues(alpha: .28);
    final all = people.everyone;
    final inNow = people.present.length;
    final out = all.length - inNow - people.away.length;
    final clock = people.clock;
    final t = DateFormat('HH:mm');

    // In first, then away, then not yet: the grid reads like a gauge.
    final dots = [
      for (final p in all)
        if (p.cameIn && p.awayUntil == null) hue,
      for (final p in all)
        if (p.awayUntil != null) away,
      for (final p in all)
        if (!p.cameIn && p.awayUntil == null) notIn,
    ];
    final dot = all.length > 40 ? 14.0 : 20.0;

    Widget key(Color c, String text) => Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 8,
          height: 8,
          decoration: BoxDecoration(color: c, shape: BoxShape.circle),
        ),
        const SizedBox(width: 6),
        Text(text, style: DeckText.small(d).copyWith(fontSize: 12)),
      ],
    );

    return Tray(
      padding: const EdgeInsets.fromLTRB(22, 20, 18, 20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text.rich(
                      TextSpan(
                        children: [
                          TextSpan(text: '$inNow'),
                          TextSpan(
                            text: ' / ${all.length}',
                            style: TextStyle(
                              fontSize: 22,
                              fontWeight: FontWeight.w600,
                              letterSpacing: -.4,
                              color: d.muted,
                            ),
                          ),
                        ],
                      ),
                      style: TextStyle(
                        fontSize: 44,
                        height: 1,
                        fontWeight: FontWeight.w800,
                        letterSpacing: -1.6,
                        color: d.ink,
                        fontFeatures: const [FontFeature.tabularFigures()],
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      [
                        s.inToday,
                        if (clock != null)
                          clock.left != null
                              ? s.youLeft(t.format(clock.left!))
                              : clock.cameIn != null
                              ? s.youAreIn(t.format(clock.cameIn!))
                              : s.youAreNotIn,
                      ].join(' · '),
                      style: DeckText.small(d).copyWith(fontSize: 14),
                    ),
                  ],
                ),
              ),
              if (clock != null && clock.left == null)
                RoundAction(
                  label: clock.cameIn == null ? s.clockIn : s.clockOut,
                  filled: true,
                  busy: busy,
                  size: 52,
                  color: clock.cameIn == null ? d.accent : d.ink,
                  onPressed: busy ? null : onClock,
                  child: Icon(
                    clock.cameIn == null
                        ? Iconsax.login_outline
                        : Iconsax.logout_outline,
                    size: 24,
                    color: clock.cameIn == null ? d.onAccent : d.ground,
                  ),
                ),
            ],
          ),
          const SizedBox(height: 18),
          Wrap(
            spacing: dot * .4,
            runSpacing: dot * .4,
            children: [
              for (final c in dots)
                Container(
                  width: dot,
                  height: dot,
                  decoration: BoxDecoration(color: c, shape: BoxShape.circle),
                ),
            ],
          ),
          const SizedBox(height: 16),
          Wrap(
            spacing: 16,
            runSpacing: 4,
            children: [
              key(hue, s.legendIn(inNow)),
              if (people.away.isNotEmpty)
                key(away, s.legendAway(people.away.length)),
              if (out > 0) key(notIn, s.legendOut(out)),
            ],
          ),
        ],
      ),
    );
  }
}
