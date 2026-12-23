// The first thing seen: the desktop's boot animation, a sphere of light
// that opens into a sea and closes again, with the ElvenDB mark at the
// foot of the screen.
import 'package:elvendb/config/environment.dart';
import 'package:elvendb/ui/lumen.dart';
import 'package:fluent_ui/fluent_ui.dart';
import 'package:flutter_svg/flutter_svg.dart';

class Splash extends StatefulWidget {
  const Splash({super.key});

  /// How long the splash stays at the least: long enough for the sphere
  /// to open into the sea, which is the point of it.
  static const hold = Duration(milliseconds: 3400);

  @override
  State<Splash> createState() => _SplashState();
}

class _SplashState extends State<Splash> with SingleTickerProviderStateMixin {
  // On its own clock the animation rests on the sphere for seven seconds
  // before it changes, longer than a splash lasts. So the splash walks it
  // through: the sphere for a moment, the change, then the sea.
  late final _run = AnimationController(vsync: this, duration: Splash.hold)
    ..forward();
  late final Animation<double> _shift = CurvedAnimation(
    parent: _run,
    curve: const Interval(.16, .84, curve: Curves.easeInOutCubic),
  );

  @override
  void dispose() {
    _run.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final dark = FluentTheme.of(context).brightness == Brightness.dark;
    final tones = MorphStage.tonesOf(dark);
    return ExcludeSemantics(
      child: ColoredBox(
        color: MorphStage.groundOf(dark),
        child: Stack(
          fit: StackFit.expand,
          children: [
            MorphStage(
              shift: _shift,
              dark: dark,
              orbAt: const Offset(.5, .4),
              orbSize: .3,
              seaAt: .56,
              horizonAt: .3,
            ),
            SafeArea(
              child: Align(
                alignment: Alignment.bottomCenter,
                child: Padding(
                  padding: const EdgeInsets.only(bottom: 30),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      SvgPicture.asset(
                        'assets/images/elven-logo-variant-${dark ? 'dark' : 'light'}.svg',
                        height: 24,
                        fit: BoxFit.contain,
                      ),
                      const SizedBox(height: 8),
                      Text(
                        Environment.mobile,
                        style: TextStyle(
                          fontSize: 10.5,
                          letterSpacing: .4,
                          color: tones.faint,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
