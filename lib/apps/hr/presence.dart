// Who is in today: a face per person in a small team, a dot per person
// in a large one, with the signed-in person's own clock button.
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
    final notIn = d.muted.withValues(alpha: .3);
    final all = people.everyone;
    final inNow = people.present.length;
    final out = all.length - inNow - people.away.length;
    final clock = people.clock;
    final t = DateFormat('HH:mm');

    Color state(Person p) => p.awayUntil != null
        ? d.warm
        : p.cameIn
        ? hue
        : notIn;
    // In first, then away, then not yet: it reads like a gauge.
    int rank(Person p) => p.awayUntil != null
        ? 1
        : p.cameIn
        ? 0
        : 2;
    final ordered = [...all]..sort((a, b) => rank(a).compareTo(rank(b)));
    final faces = all.length <= 14;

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
      padding: const EdgeInsets.fromLTRB(20, 18, 16, 18),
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
                              fontSize: 20,
                              fontWeight: FontWeight.w500,
                              letterSpacing: -.4,
                              color: d.muted,
                            ),
                          ),
                        ],
                      ),
                      style: TextStyle(
                        fontSize: 44,
                        height: 1,
                        fontWeight: FontWeight.w600,
                        letterSpacing: -2,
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
                      style: DeckText.small(d),
                    ),
                  ],
                ),
              ),
              if (clock != null && clock.left == null)
                RoundAction(
                  label: clock.cameIn == null ? s.clockIn : s.clockOut,
                  filled: true,
                  busy: busy,
                  size: 48,
                  color: d.slab,
                  onPressed: busy ? null : onClock,
                  child: Icon(
                    clock.cameIn == null
                        ? Iconsax.login_outline
                        : Iconsax.logout_outline,
                    size: 22,
                    color: const Color(0xFFFFFFFF),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 18),
          if (faces)
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final p in ordered)
                  SizedBox(
                    width: 36,
                    height: 36,
                    child: Stack(
                      children: [
                        Opacity(
                          opacity: rank(p) == 0 ? 1 : .55,
                          child: PersonDisc(name: p.name, size: 36),
                        ),
                        Positioned(
                          right: 0,
                          bottom: 0,
                          child: Container(
                            width: 11,
                            height: 11,
                            decoration: BoxDecoration(
                              color: rank(p) == 2 ? d.faint : state(p),
                              shape: BoxShape.circle,
                              border: Border.all(color: d.card, width: 2),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
              ],
            )
          else
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: [
                for (final p in ordered)
                  Container(
                    width: 14,
                    height: 14,
                    decoration: BoxDecoration(
                      color: state(p),
                      shape: BoxShape.circle,
                    ),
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
                key(d.warm, s.legendAway(people.away.length)),
              if (out > 0) key(notIn, s.legendOut(out)),
            ],
          ),
        ],
      ),
    );
  }
}
