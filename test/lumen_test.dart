// The two other boot animation designs paint at any time and size, in
// both themes, and stop their clock when they go away.
import 'dart:io';
import 'dart:ui' as ui;

import 'package:elvendb/config/environment.dart';
import 'package:elvendb/ui/lumen.dart';
import 'package:fluent_ui/fluent_ui.dart';
import 'package:flutter_test/flutter_test.dart';

CustomPainter _painter(LumenDesign d, double t, bool dark, Color bg) =>
    switch (d) {
      LumenDesign.tide => TidePainter(
        time: ValueNotifier(t),
        dark: dark,
        background: bg,
      ),
      LumenDesign.orb => OrbPainter(
        time: ValueNotifier(t),
        dark: dark,
        background: bg,
      ),
      LumenDesign.morph => MorphPainter(
        time: ValueNotifier(t),
        dark: dark,
        background: bg,
      ),
    };

Future<ui.Image> _frame(
  LumenDesign d,
  double t,
  bool dark,
  Size size,
  double scale,
) {
  final bg = dark ? const Color(0xFF0A0A0A) : const Color(0xFFFFFFFF);
  final recorder = ui.PictureRecorder();
  final canvas = Canvas(recorder);
  canvas.scale(scale);
  canvas.drawRect(Offset.zero & size, Paint()..color = bg);
  _painter(d, t, dark, bg).paint(canvas, size);
  return recorder.endRecording().toImage(
    (size.width * scale).round(),
    (size.height * scale).round(),
  );
}

void main() {
  test('the sea and the sphere stay within their range', () {
    for (var i = 0; i < 300; i++) {
      final a = i * .37, b = i * .11;
      expect(TidePainter.height(a, b, i * .5), inInclusiveRange(-1, 1));
      expect(
        OrbPainter.lift(a % 1, b % 1, .3, i * .5),
        inInclusiveRange(-1, 1),
      );
    }
  });

  test('the release under the logo: name, then a short version', () {
    expect(Environment.releaseLabel('Andromeda', '4.1.0'), 'Andromeda 4.1');
    expect(Environment.releaseLabel('Andromeda', '4.0.2'), 'Andromeda 4.0.2');
    expect(Environment.release, 'Atoms for Peace 5.0');
    expect(Environment.mobile, '1.0');
  });

  test('the change goes sphere, sea, sphere and repeats without a jump', () {
    expect(MorphPainter.progress(0), 0);
    expect(
      MorphPainter.progress(MorphPainter.holdOrb + MorphPainter.change),
      1,
    );
    expect(MorphPainter.progress(MorphPainter.period), 0);
    var last = MorphPainter.progress(0);
    for (var t = 0.0; t < MorphPainter.period * 2; t += 0.05) {
      final p = MorphPainter.progress(t);
      expect(p, inInclusiveRange(0, 1));
      expect((p - last).abs(), lessThan(0.02)); // never jumps
      last = p;
    }
  });

  testWidgets('each paints at any time and size, in both themes', (
    tester,
  ) async {
    await tester.runAsync(() async {
      // With a folder given, save frames to look at.
      final out = Platform.environment['LUMEN_PREVIEW'];
      final only = Platform.environment['LUMEN_DESIGN'];
      for (final d in LumenDesign.values) {
        if (only != null && only != d.name) continue;
        // The change runs over a whole cycle; the others loop sooner.
        final count = out == null
            ? 2
            : d == LumenDesign.morph
            ? (MorphPainter.period * 12).round()
            : 96;
        for (final dark in [true, false]) {
          for (var i = 0; i < count; i++) {
            final image = await _frame(
              d,
              (d == LumenDesign.morph ? 4 : 30) + i / 12,
              dark,
              const Size(290, 290),
              out == null ? 1 : 1.5,
            );
            final bytes = await image.toByteData(
              format: ui.ImageByteFormat.png,
            );
            expect(bytes!.lengthInBytes, greaterThan(1500));
            if (out != null) {
              File(
                '$out/${d.name}-${dark ? 'dark' : 'light'}-'
                '${i.toString().padLeft(3, '0')}.png',
              ).writeAsBytesSync(bytes.buffer.asUint8List());
            }
          }
        }
        await _frame(d, 1234.5, true, const Size(3, 3), 1);
        _painter(
          d,
          1,
          true,
          const Color(0xFF000000),
        ).paint(Canvas(ui.PictureRecorder()), Size.zero);
      }
    });
  });

  testWidgets('the change can be steered, on a stage of any size', (
    tester,
  ) async {
    final shift = ValueNotifier<double>(0);
    for (final size in const [Size(1200, 800), Size(300, 120)]) {
      tester.view.physicalSize = size;
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(
        FluentApp(
          home: ScaffoldPage(
            padding: EdgeInsets.zero,
            content: MorphStage(shift: shift),
          ),
        ),
      );
      for (final v in [0.0, 0.3, 0.7, 1.0]) {
        shift.value = v;
        await tester.pump(const Duration(milliseconds: 200));
        expect(tester.takeException(), isNull, reason: '$size at $v');
      }
    }
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('each animates, and stops when removed', (tester) async {
    for (final d in LumenDesign.values) {
      await tester.pumpWidget(
        FluentApp(
          home: ScaffoldPage(
            content: LumenAlternative(brightness: Brightness.dark, design: d),
          ),
        ),
      );
      await tester.pump(const Duration(milliseconds: 500));
      await tester.pump(const Duration(milliseconds: 500));
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox());
      await tester.pump(const Duration(seconds: 1));
      expect(tester.binding.transientCallbackCount, 0);
    }
  });
}
