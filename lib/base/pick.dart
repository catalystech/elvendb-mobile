// Getting a file onto the server from the phone: a photo taken now, one
// from the library, or any file.
import 'package:elvendb/base/files_repo.dart';
import 'package:elvendb/dev/demo.dart';
import 'package:elvendb/l10n/l10n.dart';
import 'package:elvendb/models/storage.dart';
import 'package:elvendb/ui/iconsax.dart';
import 'package:elvendb/ui/parts.dart';
import 'package:elvendb/ui/theme.dart';
import 'package:file_picker/file_picker.dart';
import 'package:fluent_ui/fluent_ui.dart';
import 'package:image_picker/image_picker.dart';

/// Asks where the file comes from, sends it into [folder] and gives back
/// what was stored, or null if the person backed out or it failed.
Future<ElvenFile?> pickAndUpload(BuildContext context, {String? folder}) async {
  final s = S.of(context);
  final d = Deck.of(context);
  final from = await deckSheet<String>(
    context,
    (context) => Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(8, 4, 8, 8),
          child: Text(
            s.addFile,
            style: DeckText.small(d).copyWith(fontSize: 14),
          ),
        ),
        DeckRow(
          icon: Iconsax.camera_outline,
          title: s.takePhoto,
          onTap: () => Navigator.pop(context, 'camera'),
        ),
        DeckRow(
          icon: Iconsax.gallery_outline,
          title: s.photoLibrary,
          onTap: () => Navigator.pop(context, 'library'),
        ),
        DeckRow(
          icon: Iconsax.document_outline,
          title: s.chooseFile,
          onTap: () => Navigator.pop(context, 'file'),
        ),
      ],
    ),
  );
  if (from == null || !context.mounted) return null;

  String? path;
  String? name;
  try {
    if (kDemo) {
      name = from == 'file' ? 'Packing list.pdf' : 'Photo 2026-12-23.jpg';
    } else if (from == 'file') {
      final picked = await FilePicker.pickFiles();
      if (picked.isEmpty) return null;
      path = picked.first.path;
      name = picked.first.name;
    } else {
      final shot = await ImagePicker().pickImage(
        source: from == 'camera' ? ImageSource.camera : ImageSource.gallery,
        maxWidth: 2560,
        maxHeight: 2560,
        imageQuality: 88,
      );
      if (shot == null) return null;
      path = shot.path;
      name = shot.name;
    }
  } catch (_) {
    if (context.mounted) deckToast(context, s.errorMsg);
    return null;
  }
  if (!context.mounted || (path == null && !kDemo)) return null;

  final progress = ValueNotifier<double>(0);
  final sheetGone = deckSheet<void>(
    context,
    (context) => PopScope(
      canPop: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(8, 10, 8, 18),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              s.uploading(name!),
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: DeckText.strong(d),
            ),
            const SizedBox(height: 14),
            ValueListenableBuilder<double>(
              valueListenable: progress,
              builder: (_, v, _) => DeckBar(value: v, minHeight: 6),
            ),
          ],
        ),
      ),
    ),
  );
  var open = true;
  sheetGone.whenComplete(() => open = false);

  ElvenFile? stored;
  try {
    stored = await FilesRepo.upload(
      path: path,
      name: name,
      folder: folder,
      onProgress: (v) => progress.value = v,
    );
  } catch (_) {
    stored = null;
  }
  if (context.mounted && open) Navigator.of(context).pop();
  if (context.mounted) {
    deckToast(context, stored == null ? s.uploadFailed : s.uploaded);
  }
  return stored;
}
