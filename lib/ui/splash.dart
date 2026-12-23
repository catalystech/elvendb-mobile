// The first thing seen: the desktop's boot animation, a sphere of light
// that opens into a sea and closes again, with the ElvenDB mark at the
// foot of the screen.
import 'package:elvendb/config/environment.dart';
import 'package:elvendb/ui/lumen.dart';
import 'package:fluent_ui/fluent_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_svg/flutter_svg.dart';

class Splash extends StatelessWidget {
  const Splash({super.key});

  /// How long the splash stays at the least, so the animation is seen
  /// and not blinked past.
  static const hold = Duration(milliseconds: 2400);

  @override
  Widget build(BuildContext context) {
    final dark = FluentTheme.of(context).brightness == Brightness.dark;
    final tones = MorphStage.tonesOf(dark);
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: dark ? SystemUiOverlayStyle.light : SystemUiOverlayStyle.dark,
      child: ColoredBox(
        color: MorphStage.groundOf(dark),
        child: Stack(
          fit: StackFit.expand,
          children: [
            MorphStage(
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
                        Environment.release,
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
