// The workspace's files: folders first, then what is in them. A file
// can be opened, renamed, removed, and new ones sent up into the folder
// on screen. Making and moving folders stays on the desktop.
import 'package:elvendb/apis/core.dart';
import 'package:elvendb/base/cells.dart';
import 'package:elvendb/base/file_view.dart';
import 'package:elvendb/base/files_repo.dart';
import 'package:elvendb/base/pick.dart';
import 'package:elvendb/l10n/l10n.dart';
import 'package:elvendb/models/storage.dart';
import 'package:elvendb/ui/iconsax.dart';
import 'package:elvendb/ui/parts.dart';
import 'package:elvendb/ui/theme.dart';
import 'package:fluent_ui/fluent_ui.dart';

class FilesPage extends StatefulWidget {
  const FilesPage({super.key, this.folder, this.pushed = false});

  /// The folder shown; none for the top.
  final Bucket? folder;

  /// Reached from another page rather than standing as a tab.
  final bool pushed;

  @override
  State<FilesPage> createState() => _FilesPageState();
}

class _FilesPageState extends State<FilesPage> {
  Listing? _listing;
  bool _failed = false;
  String _query = '';
  final _search = TextEditingController();

  bool get _inside => widget.folder != null || widget.pushed;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    try {
      final listing = await FilesRepo.list(widget.folder?.$id);
      if (!mounted) return;
      setState(() {
        _listing = listing;
        _failed = false;
      });
    } catch (e) {
      debugPrint('[Files] $e');
      if (mounted) setState(() => _failed = _listing == null);
    }
  }

  Future<void> _upload() async {
    final file = await pickAndUpload(context, folder: widget.folder?.$id);
    if (file != null && mounted) _load();
  }

  Future<void> _more(ElvenFile file) async {
    final s = S.of(context);
    final d = Deck.of(context);
    final pick = await deckSheet<String>(
      context,
      (context) => Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(8, 6, 8, 10),
            child: Row(
              children: [
                FileGlyph(file: file),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        file.name,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: DeckText.strong(d),
                      ),
                      Text(
                        '${Cells.bytes(file.size)} · '
                        '${Core.instance.formatDate(file.$createdAt.toLocal(), dateOnly: true)}',
                        style: DeckText.small(d),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          DeckRow(
            icon: Iconsax.export_1_outline,
            title: s.openElsewhere,
            onTap: () => Navigator.pop(context, 'open'),
          ),
          DeckRow(
            icon: Iconsax.edit_2_outline,
            title: s.rename,
            onTap: () => Navigator.pop(context, 'rename'),
          ),
          DeckRow(
            icon: Iconsax.trash_outline,
            title: s.delete,
            onTap: () => Navigator.pop(context, 'delete'),
          ),
        ],
      ),
    );
    if (pick == null || !mounted) return;
    switch (pick) {
      case 'open':
        await openElsewhere(context, file);
      case 'rename':
        await _rename(file);
      case 'delete':
        final go = await deckConfirm(
          context,
          title: s.deleteFile,
          message: s.deleteFileAsk(file.name),
          action: s.delete,
        );
        if (!go || !mounted) return;
        try {
          await FilesRepo.delete(file);
          if (!mounted) return;
          setState(() => _listing?.files.remove(file));
          deckToast(context, s.deleted);
        } catch (_) {
          if (mounted) deckToast(context, s.couldNotDelete);
        }
    }
  }

  Future<void> _rename(ElvenFile file) async {
    final s = S.of(context);
    final d = Deck.of(context);
    final field = TextEditingController(text: file.name);
    final name = await deckSheet<String>(
      context,
      (context) => Padding(
        padding: EdgeInsets.only(
          bottom: MediaQuery.viewInsetsOf(context).bottom,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(8, 8, 8, 12),
              child: Text(
                s.rename,
                style: DeckText.title(d).copyWith(fontSize: 20),
              ),
            ),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
              decoration: BoxDecoration(
                color: d.sunk,
                borderRadius: BorderRadius.circular(16),
              ),
              child: DeckField(
                controller: field,
                hint: s.name,
                autocorrect: false,
                onSubmitted: (v) => Navigator.pop(context, v),
              ),
            ),
            const SizedBox(height: 14),
            DeckButton(
              label: s.save,
              onPressed: () => Navigator.pop(context, field.text),
            ),
            const SizedBox(height: 4),
          ],
        ),
      ),
    );
    final next = name?.trim() ?? '';
    if (next.isEmpty || next == file.name || !mounted) return;
    try {
      await FilesRepo.rename(file, next);
      if (mounted) setState(() {});
    } catch (_) {
      if (mounted) deckToast(context, s.couldNotRename);
    }
  }

  @override
  Widget build(BuildContext context) {
    final d = Deck.of(context);
    final s = S.of(context);
    final listing = _listing;
    final q = _query.trim().toLowerCase();
    int byName(String a, String b) =>
        a.toLowerCase().compareTo(b.toLowerCase());
    final folders = [
      for (final f in listing?.folders ?? const <Bucket>[])
        if (q.isEmpty || f.name.toLowerCase().contains(q)) f,
    ]..sort((a, b) => byName(a.name, b.name));
    final files = [
      for (final f in listing?.files ?? const <ElvenFile>[])
        if (q.isEmpty || f.name.toLowerCase().contains(q)) f,
    ]..sort((a, b) => byName(a.name, b.name));
    final total = (listing?.folders.length ?? 0) + (listing?.files.length ?? 0);

    final upload = RoundAction(
      label: s.upload,
      filled: true,
      color: d.slab,
      onPressed: _upload,
      child: const Icon(
        Iconsax.document_upload_outline,
        size: 20,
        color: Color(0xFFFFFFFF),
      ),
    );

    final list = DeckRefresh(
      color: d.accent,
      onRefresh: () {
        FilesRepo.forget();
        return _load();
      },
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: EdgeInsets.fromLTRB(20, _inside ? 18 : 14, 20, 40),
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Semantics(
                      header: true,
                      child: Text(
                        widget.folder?.name ?? s.files,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: DeckText.headline(d),
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      listing == null ? ' ' : s.itemsCount(total),
                      style: DeckText.small(d).copyWith(fontSize: 14),
                    ),
                  ],
                ),
              ),
              if (!_inside) upload,
            ],
          ),
          if (total > 7 || _query.isNotEmpty) ...[
            const SizedBox(height: 18),
            DeckSearch(
              controller: _search,
              hint: s.searchFolder,
              onChanged: (v) => setState(() => _query = v),
            ),
          ],
          const SizedBox(height: 18),
          if (listing == null)
            _failed
                ? DeckEmpty(
                    icon: Iconsax.info_circle_outline,
                    title: s.couldNotLoad,
                    top: 72,
                  )
                : const Padding(
                    padding: EdgeInsets.only(top: 96),
                    child: DeckLoading(),
                  )
          else if (total == 0)
            DeckEmpty(
              icon: Iconsax.folder_open_outline,
              title: s.emptyFolder,
              top: 72,
            )
          else if (folders.isEmpty && files.isEmpty)
            DeckEmpty(
              icon: Iconsax.search_normal_1_outline,
              title: s.noMatches,
              top: 48,
            )
          else ...[
            if (folders.isNotEmpty)
              GridView.builder(
                shrinkWrap: true,
                padding: EdgeInsets.zero,
                physics: const NeverScrollableScrollPhysics(),
                // Tall enough for the two lines of text at any text size.
                gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                  crossAxisCount: 2,
                  mainAxisSpacing: 10,
                  crossAxisSpacing: 10,
                  mainAxisExtent:
                      80 + MediaQuery.textScalerOf(context).scale(38),
                ),
                itemCount: folders.length,
                itemBuilder: (_, i) => _FolderTile(folder: folders[i]),
              ),
            if (folders.isNotEmpty && files.isNotEmpty)
              const SizedBox(height: 18),
            if (files.isNotEmpty)
              Tray(
                padding: const EdgeInsets.symmetric(vertical: 6),
                child: Column(
                  children: [
                    for (var i = 0; i < files.length; i++) ...[
                      if (i > 0)
                        Padding(
                          padding: const EdgeInsets.only(left: 72),
                          child: Container(height: 1, color: d.sunk),
                        ),
                      _FileRow(
                        file: files[i],
                        onTap: () => openFile(context, files[i]),
                        onMore: () => _more(files[i]),
                      ),
                    ],
                  ],
                ),
              ),
          ],
        ],
      ),
    );

    if (!_inside) return SafeArea(bottom: false, child: list);
    return DeckPage(
      body: SafeArea(
        bottom: false,
        child: Column(
          children: [
            DeckHead(actions: [upload]),
            Expanded(child: list),
          ],
        ),
      ),
    );
  }
}

class _FolderTile extends StatelessWidget {
  const _FolderTile({required this.folder});

  final Bucket folder;

  @override
  Widget build(BuildContext context) {
    final d = Deck.of(context);
    final hue = HueTile.of(folder.$id, d.isDark);
    return Tap(
      onTap: () => Navigator.of(
        context,
      ).push(deckRoute(builder: (_) => FilesPage(folder: folder))),
      child: Tray(
        radius: 20,
        padding: const EdgeInsets.fromLTRB(16, 14, 14, 14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            HueTile(hue: hue, icon: Iconsax.folder_2_bold, size: 40),
            const Spacer(),
            Text(
              folder.name,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: DeckText.strong(d).copyWith(fontSize: 15),
            ),
            const SizedBox(height: 1),
            Text(
              Cells.bytes(folder.size),
              style: DeckText.small(d).copyWith(fontSize: 12),
            ),
          ],
        ),
      ),
    );
  }
}

class _FileRow extends StatelessWidget {
  const _FileRow({
    required this.file,
    required this.onTap,
    required this.onMore,
  });

  final ElvenFile file;
  final VoidCallback onTap;
  final VoidCallback onMore;

  @override
  Widget build(BuildContext context) {
    final d = Deck.of(context);
    final s = S.of(context);
    return Tap(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(14, 10, 4, 10),
        child: Row(
          children: [
            FileGlyph(file: file),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    file.name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: DeckText.strong(d).copyWith(fontSize: 15),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    '${Cells.bytes(file.size)} · '
                    '${Core.instance.formatDate(file.$createdAt.toLocal(), dateOnly: true)}',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: DeckText.small(d).copyWith(fontSize: 12.5),
                  ),
                ],
              ),
            ),
            Semantics(
              button: true,
              label: s.details,
              child: Tap(
                onTap: onMore,
                child: Padding(
                  padding: const EdgeInsets.all(12),
                  child: Icon(Iconsax.more_outline, size: 20, color: d.muted),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
