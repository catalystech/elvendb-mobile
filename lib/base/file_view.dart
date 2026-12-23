// Looking at a file: pictures and plain text open in the app, anything
// else is brought down and handed to whatever the phone opens it with.
import 'dart:convert';
import 'dart:typed_data';

import 'package:elvendb/base/cells.dart';
import 'package:elvendb/base/files_repo.dart';
import 'package:elvendb/dev/demo.dart';
import 'package:elvendb/l10n/l10n.dart';
import 'package:elvendb/models/storage.dart';
import 'package:elvendb/ui/iconsax.dart';
import 'package:elvendb/ui/parts.dart';
import 'package:elvendb/ui/theme.dart';
import 'package:fluent_ui/fluent_ui.dart';
import 'package:open_filex/open_filex.dart';

/// The icon for a kind of file, on its tint.
class FileGlyph extends StatelessWidget {
  const FileGlyph({super.key, this.file, this.size = 44});

  final ElvenFile? file;
  final double size;

  static (IconData, Color) of(String family) => switch (family) {
    'image' => (Iconsax.gallery_outline, const Color(0xFFDB2777)),
    'pdf' => (Iconsax.document_text_outline, const Color(0xFFDC2626)),
    'video' => (Iconsax.video_play_outline, const Color(0xFF7C3AED)),
    'audio' => (Iconsax.music_outline, const Color(0xFF0891B2)),
    'sheet' => (Iconsax.chart_square_outline, const Color(0xFF15803D)),
    'doc' => (Iconsax.document_text_outline, const Color(0xFF2563EB)),
    'slides' => (Iconsax.document_outline, const Color(0xFFD97706)),
    'zip' => (Iconsax.archive_1_outline, const Color(0xFF64748B)),
    _ => (Iconsax.document_outline, const Color(0xFF64748B)),
  };

  @override
  Widget build(BuildContext context) {
    final (icon, hue) = of(file?.family ?? 'other');
    final f = file;
    if (f == null || !f.isImage || kDemo) {
      return HueTile(hue: hue, icon: icon, size: size);
    }
    return ClipRRect(
      borderRadius: BorderRadius.circular(size * .3),
      child: SizedBox(
        width: size,
        height: size,
        child: FutureBuilder<Uint8List?>(
          future: FilesRepo.thumb(f),
          builder: (context, snap) => snap.data == null
              ? HueTile(hue: hue, icon: icon, size: size)
              : Image.memory(
                  snap.data!,
                  fit: BoxFit.cover,
                  gaplessPlayback: true,
                  errorBuilder: (_, _, _) =>
                      HueTile(hue: hue, icon: icon, size: size),
                ),
        ),
      ),
    );
  }
}

/// Opens [file] the best way the phone can.
Future<void> openFile(BuildContext context, ElvenFile file) async {
  if (file.isImage || file.isText) {
    await Navigator.of(
      context,
    ).push(deckRoute(builder: (_) => FileView(file: file)));
    return;
  }
  await openElsewhere(context, file);
}

/// Brings the file down and hands it to another app.
Future<void> openElsewhere(BuildContext context, ElvenFile file) async {
  final s = S.of(context);
  if (kDemo) return deckToast(context, s.noPreview);
  if (file.size > FilesRepo.openLimit) return deckToast(context, s.tooLarge);
  deckToast(context, s.fetching);
  try {
    final path = await FilesRepo.fetch(file);
    final res = await OpenFilex.open(path, type: file.mime);
    if (res.type != ResultType.done && context.mounted) {
      deckToast(
        context,
        res.type == ResultType.noAppToOpen ? s.noPreview : s.couldNotOpen,
      );
    }
  } catch (_) {
    if (context.mounted) deckToast(context, s.couldNotOpen);
  }
}

class FileView extends StatefulWidget {
  const FileView({super.key, required this.file});

  final ElvenFile file;

  @override
  State<FileView> createState() => _FileViewState();
}

class _FileViewState extends State<FileView> {
  late final Future<Uint8List> _bytes = widget.file.isImage && !kDemo
      ? FilesRepo.picture(widget.file)
      : FilesRepo.bytes(widget.file);

  @override
  Widget build(BuildContext context) {
    final d = Deck.of(context);
    final s = S.of(context);
    final file = widget.file;
    return DeckPage(
      body: SafeArea(
        bottom: false,
        child: Column(
          children: [
            DeckHead(
              title: file.name,
              actions: [
                RoundButton(
                  icon: Iconsax.export_1_outline,
                  label: s.openElsewhere,
                  onPressed: () => openElsewhere(context, file),
                ),
              ],
            ),
            Padding(
              padding: const EdgeInsets.only(top: 6),
              child: Text(Cells.bytes(file.size), style: DeckText.small(d)),
            ),
            Expanded(
              child: FutureBuilder<Uint8List>(
                future: _bytes,
                builder: (context, snap) {
                  if (snap.hasError) {
                    return DeckEmpty(
                      icon: Iconsax.info_circle_outline,
                      title: s.couldNotOpen,
                    );
                  }
                  final data = snap.data;
                  if (data == null) return const DeckLoading();
                  if (file.isText || (kDemo && !file.isImage)) {
                    return SingleChildScrollView(
                      padding: const EdgeInsets.fromLTRB(20, 18, 20, 40),
                      child: Tray(
                        child: Text(
                          utf8.decode(data, allowMalformed: true),
                          style: DeckText.body(
                            d,
                          ).copyWith(fontSize: 14, height: 1.55),
                        ),
                      ),
                    );
                  }
                  if (kDemo) {
                    return DeckEmpty(
                      icon: Iconsax.gallery_outline,
                      title: file.name,
                      sub: s.noPreview,
                    );
                  }
                  return InteractiveViewer(
                    maxScale: 5,
                    child: Center(
                      child: Image.memory(
                        data,
                        fit: BoxFit.contain,
                        cacheWidth: 2400,
                        errorBuilder: (_, _, _) => DeckEmpty(
                          icon: Iconsax.info_circle_outline,
                          title: s.couldNotOpen,
                        ),
                      ),
                    ),
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }
}
