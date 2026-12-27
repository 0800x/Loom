part of 'messenger_shell.dart';

enum _GalleryMediaFilter { all, photos, videos }

class _GalleryItem {
  const _GalleryItem({
    required this.id,
    required this.kind,
    this.asset,
    this.file,
  });
  final String id, kind;
  final AssetEntity? asset;
  final File? file;
  Future<File?> resolve() async {
    if (file != null) return file;
    final source = asset;
    if (source == null) return null;
    // Some providers expose a JPEG still via .file for an animated original.
    if (source.mimeType == 'image/gif' ||
        (source.title ?? '').toLowerCase().endsWith('.gif')) {
      final original = await source.originFile;
      if (original != null) return original;
    }
    return source.file;
  }
}

class _GalleryDraft {
  _GalleryDraft(String text) : caption = TextEditingController(text: text) {
    LoomAppLock.instance.addListener(_locked);
  }
  void _locked() {
    if (LoomAppLock.instance.locked) batch.stop();
  }

  final documents = <String>{};
  final batch = MediaBatchController<_GalleryItem>();
  final TextEditingController caption;
  LoomVisibleMessage? reply;
  bool replyCaptured = false;
  Future<void>? upload;
  bool disposed = false;
  void dispose() {
    if (disposed) return;
    disposed = true;
    LoomAppLock.instance.removeListener(_locked);
    batch.dispose();
    caption.dispose();
  }
}

class _AttachmentGallery extends StatefulWidget {
  const _AttachmentGallery({
    required this.draft,
    required this.authorized,
    required this.send,
    required this.canShareAddress,
  });
  final _GalleryDraft draft;
  final bool Function() authorized;
  final Future<bool> Function(_GalleryItem, String) send;
  final bool canShareAddress;
  @override
  State<_AttachmentGallery> createState() => _AttachmentGalleryState();
}

class _AttachmentGalleryState extends State<_AttachmentGallery>
    with WidgetsBindingObserver {
  bool _handedOff = false;
  final _assets = <AssetEntity>[];
  final _galleryScroll = ScrollController();
  List<AssetPathEntity> _albums = [];
  AssetPathEntity? _album;
  PermissionState? _permission;
  bool _loading = true, _pageLoading = false, _more = true;
  bool _previewing = false;
  bool _multiSelect = false;

  _GalleryMediaFilter _mediaFilter = _GalleryMediaFilter.all;
  _GalleryItem? _previewItem;
  Future<File?>? _previewFile;
  final _edited = <String, File>{};
  int _page = 0, _generation = 0;
  String? _error;
  Timer? _libraryRefresh;
  bool get _mobile => LoomMediaCapabilities.photoLibrary;
  MediaBatchController<_GalleryItem> get batch => widget.draft.batch;
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    if (_mobile) {
      PhotoManager.addChangeCallback(_libraryChanged);
      unawaited(PhotoManager.startChangeNotify());
    }
    batch.addListener(_changed);
    LoomAppLock.instance.addListener(_locked);
    unawaited(_loadLibrary());
  }

  void _changed() {
    if (mounted) setState(() {});
  }

  void _locked() {
    if (LoomAppLock.instance.locked) {
      batch.stop();
      if (mounted) Navigator.pop(context);
    }
  }

  void _libraryChanged(MethodCall _) => _scheduleLibraryRefresh();

  void _scheduleLibraryRefresh() {
    _libraryRefresh?.cancel();
    _libraryRefresh = Timer(const Duration(milliseconds: 250), () {
      if (mounted && !batch.sending) unawaited(_loadLibrary());
    });
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed && _mobile) {
      _scheduleLibraryRefresh();
    }
  }

  Future<void> _loadLibrary() async {
    final generation = ++_generation;
    final previousAlbumId = _album?.id;
    _pageLoading = false;
    if (!_mobile) {
      setState(() => _loading = false);
      return;
    }
    try {
      final permission = await PhotoManager.requestPermissionExtend();
      if (!mounted || generation != _generation) return;
      _permission = permission;
      if (!permission.hasAccess) {
        setState(() {
          // Never keep showing cached thumbnails after photo access is revoked.
          _albums = [];
          _album = null;
          _assets.clear();
          _loading = false;
          _more = false;
        });
        return;
      }
      final albums = await PhotoManager.getAssetPathList(
        type: RequestType.common,
        filterOption: FilterOptionGroup(
          orders: const [
            OrderOption(type: OrderOptionType.updateDate, asc: false),
            OrderOption(type: OrderOptionType.createDate, asc: false),
          ],
        ),
      );
      if (!mounted || generation != _generation) return;
      setState(() {
        _albums = albums;
        _album =
            albums.where((album) => album.id == previousAlbumId).firstOrNull ??
            albums.where((album) => album.isAll).firstOrNull ??
            albums.firstOrNull;
        _assets.clear();
        _page = 0;
        _more = true;
        _loading = false;
        _error = null;
      });
      await _nextPage();
    } catch (_) {
      if (mounted && generation == _generation) {
        setState(() {
          _loading = false;
          _error = 'gallery_unavailable';
        });
      }
    }
  }

  Future<void> _nextPage() async {
    final album = _album;
    final generation = _generation;
    if (album == null || _pageLoading || !_more) return;
    _pageLoading = true;
    try {
      final assets = await album.getAssetListPaged(page: _page, size: 60);
      if (!mounted || generation != _generation) return;
      setState(() {
        final known = _assets.map((asset) => asset.id).toSet();
        _assets.addAll(assets.where((asset) => known.add(asset.id)));
        _page++;
        _more = assets.length == 60;
      });
    } catch (_) {
      if (mounted && generation == _generation) {
        setState(() => _error = 'gallery_unavailable');
      }
    } finally {
      if (generation == _generation) _pageLoading = false;
    }
  }

  void _toggle(_GalleryItem item) {
    if (!batch.toggle(item.id, item) && !batch.sending) _showLimitSnack();
  }

  void _showLimitSnack() {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          tr(context, 'Select up to 10 items', 'حداکثر ۱۰ مورد انتخاب کنید'),
        ),
      ),
    );
  }

  Future<void> _systemPicker() async {
    if (batch.sending) return;

    try {
      final List<XFile> files;
      if (_mobile) {
        files = await ImagePicker().pickMultipleMedia(limit: 10);
      } else {
        files = await openFiles(
          acceptedTypeGroups: const [
            XTypeGroup(
              label: 'Photos & videos',
              extensions: [
                'jpg',
                'jpeg',
                'png',
                'webp',
                'gif',
                'heic',
                'mp4',
                'mov',
                'mkv',
                'avi',
                'm4v',
                '3gp',
                'mpeg',
                'mpg',
                'webm',
              ],
            ),
          ],
        );
      }
      if (!mounted || !widget.authorized()) return;
      for (final file in files) {
        final video = RegExp(
          r'\.(mp4|mov|mkv|webm|m4v|avi|3gp|mpeg|mpg)$',
          caseSensitive: false,
        ).hasMatch(file.path);
        final item = _GalleryItem(
          id: file.path,
          kind: video ? 'video' : 'image',
          file: File(file.path),
        );
        if (!batch.pending.containsKey(item.id)) _toggle(item);
      }
    } catch (_) {
      if (mounted) setState(() => _error = 'picker_unavailable');
    }
  }

  Future<void> _send() async {
    if (batch.sending || batch.pending.isEmpty || !widget.authorized()) return;
    final draft = widget.draft;
    final caption = draft.caption.text;
    final send = widget.send;
    draft.upload = batch
        .send(
          (item, withCaption) => send(item, withCaption ? caption : ''),
          authorized: widget.authorized,
        )
        .then((_) {
          if (!draft.disposed &&
              draft.batch.pending.isEmpty &&
              draft.batch.error == null) {
            draft.caption.clear();
            draft.documents.clear();
            draft.reply = null;
            draft.replyCaptured = false;
          }
        });
    _handedOff = true;
    unawaited(draft.upload!);
    if (mounted) Navigator.pop(context, 'queued');
  }

  Future<void> _previewSelection() async {
    final items = batch.pending.values.toList(growable: false);
    if (items.isEmpty || batch.sending || _previewing) return;
    _previewing = true;
    try {
      final send = await Navigator.push<bool>(
        context,
        MaterialPageRoute(
          builder: (_) => _GallerySelectionPreview(
            items: items,
            caption: widget.draft.caption,
            authorized: widget.authorized,
            onEdit: _replaceItemWithEdit,
          ),
        ),
      );
      if (send == true && mounted && widget.authorized()) await _send();
    } finally {
      _previewing = false;
    }
  }

  void _openPreview(_GalleryItem item) {
    if (batch.sending) return;
    setState(() {
      _previewItem = item;
      _previewFile = item.resolve();
    });
  }

  void _closePreview() {
    if (!mounted) return;
    setState(() {
      _previewItem = null;
      _previewFile = null;
    });
  }

  /// Swaps an edited file into the batch; returns the replacement item.
  Future<_GalleryItem?> _replaceItemWithEdit(_GalleryItem item) async {
    if (batch.sending) return null;
    final source = await item.resolve();
    if (!mounted || source == null) return null;
    final edited = await showLoomImageEditor(context, source: source);
    if (!mounted || edited == null) return null;
    final replacement = _GalleryItem(
      id: item.id,
      kind: item.kind,
      file: edited,
    );
    _edited[item.id] = edited;
    if (batch.pending.containsKey(item.id)) {
      batch.replace(item.id, replacement);
    }
    return replacement;
  }

  /// Swaps the previewed item's backing file with the editor output. Pending
  /// batch payloads are replaced in place so the selection order is kept.
  Future<void> _editPreview(_GalleryItem item) async {
    if (batch.sending) return;
    final replacement = await _replaceItemWithEdit(item);
    if (!mounted || replacement == null) return;
    setState(() {
      _previewItem = replacement;
      _previewFile = replacement.resolve();
    });
  }

  /// Confirm-send from the single preview: an isolated item is sent directly
  /// (pops 'sent'); anything batch-related keeps the handed-off upload flow.
  Future<void> _sendFromPreview(_GalleryItem item) async {
    if (batch.sending || !widget.authorized()) return;
    if (batch.pending.isNotEmpty) {
      if (!batch.pending.containsKey(item.id) && !batch.toggle(item.id, item)) {
        _showLimitSnack();
        return;
      }
      await _send();
      return;
    }
    if (batch.toggle(item.id, item)) await _send();
  }

  void _switchAlbum(AssetPathEntity album) {
    if (!mounted) return;
    ++_generation;
    setState(() {
      _album = album;
      _assets.clear();
      _page = 0;
      _more = true;
      _pageLoading = false;
    });
    unawaited(_nextPage());
  }

  Future<void> _showAlbumPicker() async {
    if (batch.sending || _albums.isEmpty) return;
    final albums = _albums;
    final current = _album;
    await showModalBottomSheet<void>(
      context: context,
      backgroundColor: Colors.transparent,
      isScrollControlled: true,
      builder: (sheetContext) => SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: LoomGlassSurface(
            radius: 24,
            padding: const EdgeInsets.all(6),
            child: ConstrainedBox(
              constraints: BoxConstraints(
                maxHeight: MediaQuery.sizeOf(sheetContext).height * .55,
              ),
              child: ListView.builder(
                shrinkWrap: true,
                itemCount: albums.length,
                itemBuilder: (context, index) {
                  final album = albums[index];
                  return _AlbumTile(
                    album: album,
                    label: album.isAll
                        ? tr(sheetContext, 'Recent', 'اخیر')
                        : album.name,
                    selected: current != null && album.id == current.id,
                    onTap: () {
                      Navigator.pop(sheetContext);
                      _switchAlbum(album);
                    },
                  );
                },
              ),
            ),
          ),
        ),
      ),
    );
  }

  @override
  void dispose() {
    ++_generation;
    _libraryRefresh?.cancel();
    WidgetsBinding.instance.removeObserver(this);
    if (_mobile) PhotoManager.removeChangeCallback(_libraryChanged);
    _galleryScroll.dispose();
    if (!_handedOff) batch.stop(); // the chat owns a handed-off upload
    batch.removeListener(_changed);
    LoomAppLock.instance.removeListener(_locked);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final selected = batch.pending.keys.toList();
    final previewItem = _previewItem;
    return PopScope(
      canPop: !batch.sending && previewItem == null,
      onPopInvokedWithResult: (didPop, _) {
        if (didPop || !mounted) return;
        if (_previewItem != null) {
          _closePreview();
        }
      },
      child: SizedBox.expand(
        child: SafeArea(
          top: false,
          child: previewItem != null
              ? _buildPreviewStage(previewItem)
              : Column(
                  children: [
                    _buildHeader(),
                    if (_permission == PermissionState.limited)
                      TextButton.icon(
                        onPressed: batch.sending
                            ? null
                            : () async {
                                await PhotoManager.presentLimited(
                                  type: RequestType.common,
                                );
                                if (mounted) await _loadLibrary();
                              },
                        icon: const Icon(LoomIcons.photo_library_outlined),
                        label: Text(
                          tr(
                            context,
                            'Manage selected-photo access',
                            'مدیریت دسترسی عکس‌های انتخاب‌شده',
                          ),
                        ),
                      ),
                    if (_error != null || batch.error != null)
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 12),
                        child: Text(
                          tr(
                            context,
                            'Some items are unavailable or were not sent. Your remaining selection is kept.',
                            'بعضی موارد در دسترس نیستند یا ارسال نشدند؛ انتخاب‌های باقی‌مانده حفظ شده‌اند.',
                          ),
                          style: Theme.of(context).textTheme.labelSmall
                              ?.copyWith(color: context.loom.critical),
                        ),
                      ),
                    if (MediaQuery.viewInsetsOf(context).bottom == 0)
                      _buildMediaFilters(),
                    Expanded(
                      child: Stack(
                        fit: StackFit.expand,
                        children: [
                          _buildGrid(selected),
                          if (selected.isEmpty &&
                              MediaQuery.viewInsetsOf(context).bottom == 0)
                            Positioned(
                              left: 0,
                              right: 0,
                              bottom: 0,
                              child: _buildActionRow(),
                            ),
                        ],
                      ),
                    ),
                    if (selected.isNotEmpty) _buildTray(selected),
                    if (batch.sending)
                      Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 16,
                          vertical: 8,
                        ),
                        child: Column(
                          children: [
                            LinearProgressIndicator(
                              value: batch.total == 0
                                  ? null
                                  : batch.completed / batch.total,
                            ),
                            Text('${batch.completed} / ${batch.total}'),
                          ],
                        ),
                      ),
                  ],
                ),
        ),
      ),
    );
  }

  Widget _buildHeader() {
    final p = context.loom;
    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 8, 12, 4),
      child: LoomGlassSurface(
        radius: 28,
        liveBackdrop: true,
        padding: const EdgeInsets.symmetric(horizontal: 2, vertical: 2),
        child: Row(
          children: [
            IconButton(
              tooltip: tr(context, 'Close', 'بستن'),
              onPressed: batch.sending
                  ? null
                  : () => Navigator.pop(context, null),
              icon: const Icon(LoomIcons.close),
            ),
            Expanded(
              child: Center(
                child: _mobile
                    ? _buildAlbumChip(p)
                    : Text(tr(context, 'Attachments', 'پیوست‌ها')),
              ),
            ),
            if (batch.pending.isNotEmpty)
              TextButton.icon(
                onPressed: batch.sending ? null : _previewSelection,
                icon: const Icon(LoomIcons.photo_library_outlined),
                label: Text('${batch.pending.length}'),
              )
            else
              IconButton(
                tooltip: tr(context, 'Multi-select', 'انتخاب چندتایی'),
                onPressed: batch.sending
                    ? null
                    : () => setState(() => _multiSelect = !_multiSelect),
                icon: Icon(
                  LoomIcons.done_all,
                  size: 22,
                  color: _multiSelect ? p.primary : p.textSecondary,
                ),
              ),
          ],
        ),
      ),
    );
  }

  Widget _buildAlbumChip(LoomPalette p) {
    final album = _album;
    final label = album == null
        ? tr(context, 'Gallery', 'گالری')
        : album.isAll
        ? tr(context, 'Recent', 'اخیر')
        : album.name;
    return Padding(
      padding: const EdgeInsetsDirectional.only(end: 4),
      child: Material(
        color: p.primary.withValues(alpha: .10),
        shape: const StadiumBorder(),
        child: InkWell(
          customBorder: const StadiumBorder(),
          onTap: batch.sending || _albums.isEmpty ? null : _showAlbumPicker,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(
                  LoomIcons.photo_library_outlined,
                  size: 15,
                  color: p.primary,
                ),
                const SizedBox(width: 6),
                // Flexible (not a fixed max box): the chip may be squeezed by
                // the header row on narrow screens, and the label must
                // ellipsize instead of pushing the row past its budget.
                Flexible(
                  child: Text(
                    label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w600,
                      color: p.textPrimary,
                    ),
                  ),
                ),
                const SizedBox(width: 2),
                Icon(
                  LoomIcons.keyboard_arrow_down_rounded,
                  size: 15,
                  color: p.textSecondary,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  /// Compact attachment shortcuts preserve space for the media itself.
  Widget _buildActionRow() {
    final tools = _actionTiles();
    return SizedBox(
      height: 78,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
        child: LoomGlassSurface(
          radius: 34,
          liveBackdrop: true,
          child: ClipRRect(
            borderRadius: BorderRadius.circular(34),
            child: ScrollConfiguration(
              behavior: ScrollConfiguration.of(context).copyWith(
                dragDevices: {
                  ...ScrollConfiguration.of(context).dragDevices,
                  ui.PointerDeviceKind.mouse,
                },
              ),
              child: SingleChildScrollView(
                key: const PageStorageKey('attachment-tools'),
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.all(5),
                child: Row(
                  children: [
                    for (final tile in tools) SizedBox(width: 76, child: tile),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildMediaFilters() {
    final p = context.loom;
    final filters = <(_GalleryMediaFilter, String, String)>[
      (_GalleryMediaFilter.all, 'All', 'همه'),
      (_GalleryMediaFilter.photos, 'Photos', 'عکس‌ها'),
      (_GalleryMediaFilter.videos, 'Videos', 'ویدیوها'),
    ];
    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 0, 12, 6),
      child: Row(
        children: [
          for (final (filter, en, fa) in filters)
            Expanded(
              child: Semantics(
                selected: _mediaFilter == filter,
                child: InkWell(
                  borderRadius: BorderRadius.circular(20),
                  onTap: batch.sending
                      ? null
                      : () {
                          setState(() => _mediaFilter = filter);
                          if (_galleryScroll.hasClients) {
                            _galleryScroll.jumpTo(0);
                          }
                        },
                  child: AnimatedContainer(
                    duration:
                        LoomAccessibility.fromContext(context).reduceMotion
                        ? Duration.zero
                        : LoomMotion.fast,
                    alignment: Alignment.center,
                    height: 42,
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(20),
                      color: _mediaFilter == filter
                          ? p.primary.withValues(alpha: .14)
                          : Colors.transparent,
                    ),
                    child: Text(
                      tr(context, en, fa),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                        color: _mediaFilter == filter
                            ? p.primary
                            : p.textSecondary,
                      ),
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }

  List<_GalleryActionTile> _actionTiles() => [
    _GalleryActionTile(
      active: true,
      icon: LoomIcons.photo_library_outlined,
      label: tr(context, 'Gallery', 'گالری'),
      tooltip: tr(context, 'System picker', 'انتخابگر سیستم'),
      enabled: !batch.sending,
      onTap: _systemPicker,
    ),
    _GalleryActionTile(
      icon: LoomIcons.attach_file_rounded,
      label: tr(context, 'File', 'فایل'),
      enabled: !batch.sending,
      onTap: () => Navigator.pop(context, 'file'),
    ),
    _GalleryActionTile(
      icon: LoomIcons.location_on_outlined,
      label: tr(context, 'Location', 'موقعیت'),
      enabled: !batch.sending,
      onTap: () => Navigator.pop(context, 'location'),
    ),
    _GalleryActionTile(
      icon: LoomIcons.music_note_outlined,
      label: tr(context, 'Music', 'موسیقی'),
      enabled: !batch.sending,
      onTap: () => Navigator.pop(context, 'music'),
    ),
    _GalleryActionTile(
      icon: LoomIcons.share_location_outlined,
      label: tr(context, 'Live location', 'موقعیت زنده'),
      enabled: !batch.sending,
      onTap: () => Navigator.pop(context, 'live'),
    ),
    if (_mobile)
      _GalleryActionTile(
        icon: LoomIcons.camera_alt_outlined,
        label: tr(context, 'Camera', 'دوربین'),
        enabled: !batch.sending,
        onTap: () => Navigator.pop(context, 'camera'),
      ),
    _GalleryActionTile(
      icon: LoomIcons.videocam_outlined,
      label: tr(context, 'Video', 'ویدیو'),
      enabled: !batch.sending,
      onTap: () => Navigator.pop(context, 'video'),
    ),
    _GalleryActionTile(
      icon: LoomIcons.gif_box_outlined,
      label: 'GIF',
      enabled: !batch.sending,
      onTap: () => Navigator.pop(context, 'gif'),
    ),
    if (widget.canShareAddress)
      _GalleryActionTile(
        icon: LoomIcons.person_outline,
        label: tr(context, 'My address', 'نشانی من'),
        enabled: !batch.sending,
        onTap: () => Navigator.pop(context, 'contact'),
      ),
    _GalleryActionTile(
      icon: LoomIcons.content_paste,
      label: tr(context, 'Paste text', 'درج متن'),
      enabled: !batch.sending,
      onTap: () => Navigator.pop(context, 'paste'),
    ),
  ];

  Widget _buildGrid(List<String> selected) {
    if (_loading) {
      return const Center(child: CircularProgressIndicator());
    }
    final visibleAssets = _assets
        .where((asset) {
          return switch (_mediaFilter) {
            _GalleryMediaFilter.all => true,
            _GalleryMediaFilter.photos => asset.type == AssetType.image,
            _GalleryMediaFilter.videos => asset.type == AssetType.video,
          };
        })
        .toList(growable: false);
    return LayoutBuilder(
      builder: (context, bounds) {
        final columns = bounds.maxWidth >= 560 ? 4 : 3;
        return NotificationListener<ScrollNotification>(
          onNotification: (notification) {
            if (notification.metrics.extentAfter < 400) {
              unawaited(_nextPage());
            }
            return false;
          },
          child: CustomScrollView(
            controller: _galleryScroll,
            slivers: [
              if (_assets.isEmpty)
                SliverToBoxAdapter(child: _buildEmptyState())
              else if (visibleAssets.isEmpty)
                SliverToBoxAdapter(
                  child: Padding(
                    padding: const EdgeInsets.all(28),
                    child: Center(
                      child: Text(
                        _more
                            ? tr(
                                context,
                                'More media is available below',
                                'برای ادامه، موارد بیشتری بارگیری کنید',
                              )
                            : tr(
                                context,
                                _mediaFilter == _GalleryMediaFilter.photos
                                    ? 'No photos in this album.'
                                    : 'No videos in this album.',
                                _mediaFilter == _GalleryMediaFilter.photos
                                    ? 'در این آلبوم عکسی نیست.'
                                    : 'در این آلبوم ویدیویی نیست.',
                              ),
                        style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                          color: context.loom.textMuted,
                        ),
                      ),
                    ),
                  ),
                ),
              SliverGrid(
                delegate: SliverChildBuilderDelegate((context, index) {
                  final asset = visibleAssets[index];
                  return _GalleryThumb(
                    key: ValueKey(asset.id),
                    asset: asset,
                    file: _edited[asset.id],
                    number: selected.indexOf(asset.id) + 1,
                    multiSelect: _multiSelect || selected.isNotEmpty,
                    enabled: !batch.sending,
                    onTap: () {
                      final item = _GalleryItem(
                        id: asset.id,
                        asset: asset,
                        kind: asset.type == AssetType.video ? 'video' : 'image',
                        file: _edited[asset.id],
                      );
                      _toggle(item);
                    },
                    onLongPress: () => _openPreview(
                      _GalleryItem(
                        id: asset.id,
                        asset: asset,
                        kind: asset.type == AssetType.video ? 'video' : 'image',
                        file: _edited[asset.id],
                      ),
                    ),
                  );
                }, childCount: visibleAssets.length),
                gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                  crossAxisCount: columns,
                  crossAxisSpacing: 4,
                  mainAxisSpacing: 4,
                ),
              ),
              if (_more && !_pageLoading && _assets.isNotEmpty)
                SliverToBoxAdapter(
                  child: TextButton(
                    onPressed: _nextPage,
                    child: Text(tr(context, 'Load more', 'نمایش بیشتر')),
                  ),
                ),
              if (_pageLoading)
                const SliverToBoxAdapter(child: LinearProgressIndicator()),
              if (selected.isEmpty)
                const SliverToBoxAdapter(child: SizedBox(height: 84)),
            ],
          ),
        );
      },
    );
  }

  Widget _buildEmptyState() {
    return Padding(
      padding: const EdgeInsets.all(20),
      child: Column(
        children: [
          Text(
            tr(
              context,
              _permission?.hasAccess == false
                  ? 'Gallery permission is denied.'
                  : 'No photos or videos to show.',
              _permission?.hasAccess == false
                  ? 'مجوز گالری داده نشده است.'
                  : 'عکس یا ویدیویی موجود نیست.',
            ),
          ),
          FilledButton.icon(
            onPressed: batch.sending ? null : _systemPicker,
            icon: const Icon(LoomIcons.photo_library_outlined),
            label: Text(tr(context, 'Choose media', 'انتخاب مدیا')),
          ),
          if (_mobile)
            TextButton(
              onPressed: () async {
                await PhotoManager.openSetting();
                if (mounted) {
                  await _loadLibrary();
                }
              },
              child: Text(
                tr(context, 'Photo access settings', 'تنظیمات دسترسی عکس'),
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildTray(List<String> selected) {
    final entries = batch.pending.entries.toList(growable: false);
    return LoomReveal(
      offset: 6,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(12, 6, 12, 10),
        child: LoomGlassSurface(
          liveBackdrop: true,
          radius: 22,
          padding: const EdgeInsets.all(8),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              SizedBox(
                height: 50,
                child: ListView.builder(
                  scrollDirection: Axis.horizontal,
                  itemCount: entries.length,
                  itemBuilder: (context, index) {
                    final entry = entries[index];
                    return Padding(
                      padding: const EdgeInsetsDirectional.only(end: 6),
                      child: _TrayThumb(
                        key: ValueKey(entry.key),
                        item: entry.value,
                        number: selected.indexOf(entry.key) + 1,
                        enabled: !batch.sending,
                        onRemove: () => batch.remove(entry.key),
                      ),
                    );
                  },
                ),
              ),
              const SizedBox(height: 8),
              Row(
                children: [
                  Expanded(child: _buildCaptionField()),
                  const SizedBox(width: 8),
                  _GallerySendFab(
                    count: selected.length,
                    busy: batch.sending,
                    enabled: !batch.sending && selected.isNotEmpty,
                    onTap: _send,
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildCaptionField() => _CaptionComposer(
    controller: widget.draft.caption,
    dark: false,
    enabled: !batch.sending,
  );

  /// Full-bleed single-asset stage shown in place of the grid. The pop
  /// contract stays intact: confirm-send pops 'sent'/'queued' via the same
  /// send flows, back returns to the grid, and dismissing pops null.
  Widget _buildPreviewStage(_GalleryItem item) {
    final isVideo = item.kind == 'video';
    final reduceMotion = LoomAccessibility.fromContext(context).reduceMotion;
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: 1),
      duration: reduceMotion ? Duration.zero : LoomMotion.fast,
      curve: LoomMotion.standard,
      builder: (context, t, child) => Opacity(opacity: t, child: child),
      child: ColoredBox(
        color: Colors.black,
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(12, 0, 12, 0),
              child: Row(
                children: [
                  IconButton(
                    tooltip: tr(context, 'Back', 'بازگشت'),
                    onPressed: _closePreview,
                    icon: const Icon(
                      LoomIcons.arrow_back_rounded,
                      color: Colors.white,
                    ),
                  ),
                  Expanded(
                    child: Text(
                      widget.draft.documents.contains(item.id)
                          ? tr(context, 'Original file', 'فایل اصلی')
                          : tr(context, 'Preview', 'پیش‌نمایش'),
                      textAlign: TextAlign.center,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: Colors.white,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                  IconButton(
                    onPressed: batch.sending
                        ? null
                        : () => setState(() => batch.toggle(item.id, item)),
                    tooltip: tr(context, 'Select', 'انتخاب'),
                    icon: Icon(
                      batch.pending.containsKey(item.id)
                          ? LoomIcons.check
                          : LoomIcons.add_rounded,
                      color: Colors.white,
                    ),
                  ),
                ],
              ),
            ),
            Expanded(
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 6,
                  vertical: 10,
                ),
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(16),
                  child: Stack(
                    fit: StackFit.expand,
                    children: [
                      FutureBuilder<File?>(
                        future: _previewFile,
                        builder: (context, snapshot) {
                          if (snapshot.connectionState !=
                              ConnectionState.done) {
                            return const Center(
                              child: CircularProgressIndicator(),
                            );
                          }
                          final file = snapshot.data;
                          if (file == null || snapshot.hasError) {
                            return Center(
                              child: Text(
                                tr(
                                  context,
                                  'This item is unavailable.',
                                  'این مورد در دسترس نیست.',
                                ),
                                style: TextStyle(
                                  color: context.loom.textSecondary,
                                ),
                              ),
                            );
                          }
                          if (isVideo) {
                            return Center(
                              child: _LocalVideoPreview(
                                key: ValueKey(file.path),
                                file: file,
                                active: true,
                              ),
                            );
                          }
                          return InteractiveViewer(
                            maxScale: 4,
                            child: Center(
                              child: ClipRRect(
                                borderRadius: BorderRadius.circular(20),
                                child: Image.file(
                                  file,
                                  fit: BoxFit.contain,
                                  cacheWidth: 1080,
                                  errorBuilder: (_, _, _) => Icon(
                                    LoomIcons.broken_image_outlined,
                                    color: context.loom.textSecondary,
                                  ),
                                ),
                              ),
                            ),
                          );
                        },
                      ),
                      if (isVideo && item.asset != null)
                        PositionedDirectional(
                          bottom: 8,
                          end: 8,
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 6,
                              vertical: 2,
                            ),
                            decoration: BoxDecoration(
                              color: Colors.black54,
                              borderRadius: BorderRadius.circular(8),
                            ),
                            child: Text(
                              mediaTime(
                                Duration(seconds: item.asset!.duration),
                              ),
                              textDirection: TextDirection.ltr,
                              style: const TextStyle(
                                color: Colors.white,
                                fontSize: 11,
                              ),
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(12, 8, 12, 12),
              child: Row(
                children: [
                  Expanded(
                    child: _CaptionComposer(
                      controller: widget.draft.caption,
                      dark: true,
                      enabled: !batch.sending,
                    ),
                  ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(12, 0, 12, 10),
              child: Row(
                children: [
                  const Spacer(),
                  if (!isVideo)
                    DecoratedBox(
                      decoration: BoxDecoration(
                        color: Colors.white12,
                        borderRadius: BorderRadius.circular(26),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          IconButton.filledTonal(
                            tooltip: widget.draft.documents.contains(item.id)
                                ? tr(
                                    context,
                                    'Send as photo',
                                    'ارسال به‌صورت عکس',
                                  )
                                : tr(
                                    context,
                                    'Send as original file',
                                    'ارسال فایل با کیفیت اصلی',
                                  ),
                            onPressed: batch.sending
                                ? null
                                : () => setState(() {
                                    final docs = widget.draft.documents;
                                    if (!docs.remove(item.id)) {
                                      docs.add(item.id);
                                    }
                                  }),
                            icon: Icon(
                              LoomIcons.insert_drive_file_outlined,
                              color: widget.draft.documents.contains(item.id)
                                  ? context.loom.primary
                                  : Colors.white,
                            ),
                          ),
                          IconButton.filledTonal(
                            style: IconButton.styleFrom(
                              backgroundColor: context.loom.primary.withValues(
                                alpha: .13,
                              ),
                            ),
                            tooltip: tr(context, 'Edit', 'ویرایش'),
                            onPressed: batch.sending
                                ? null
                                : () => unawaited(_editPreview(item)),
                            icon: const Icon(
                              LoomIcons.edit_outlined,
                              color: Colors.white,
                            ),
                          ),
                        ],
                      ),
                    ),
                  const Spacer(),
                  const SizedBox(width: 8),
                  _GallerySendFab(
                    count:
                        batch.pending.length +
                        (batch.pending.containsKey(item.id) ? 0 : 1),
                    busy: batch.sending,
                    enabled: !batch.sending,
                    onTap: () => unawaited(_sendFromPreview(item)),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Compact horizontal shortcut that keeps more of the gallery visible.
class _GalleryActionTile extends StatelessWidget {
  final bool active;
  const _GalleryActionTile({
    this.active = false,
    required this.icon,
    required this.label,
    required this.enabled,
    this.onTap,
    this.tooltip,
  });
  final IconData icon;
  final String label;
  final bool enabled;
  final VoidCallback? onTap;
  final String? tooltip;
  @override
  Widget build(BuildContext context) {
    final p = context.loom;
    final color = p.textPrimary;
    final tint =
        <IconData, Color>{
          LoomIcons.photo_library_outlined: const Color(0xff7857ce),
          LoomIcons.attach_file_rounded: const Color(0xff3976d4),
          LoomIcons.location_on_outlined: const Color(0xff11845c),
          LoomIcons.music_note_outlined: const Color(0xffc33e76),

          LoomIcons.camera_alt_outlined: const Color(0xffb35422),
          LoomIcons.videocam_outlined: const Color(0xffcc4251),
          LoomIcons.gif_box_outlined: const Color(0xff8e47b8),
          LoomIcons.person_outline: const Color(0xff3262b8),
        }[icon] ??
        p.primary;
    Widget tile = Semantics(
      selected: active,
      button: true,
      child: Material(
        color: Colors.transparent,
        borderRadius: BorderRadius.circular(28),
        child: InkWell(
          onTap: enabled ? onTap : null,
          borderRadius: BorderRadius.circular(28),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              DecoratedBox(
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  gradient: LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    colors: [Color.lerp(tint, Colors.white, .2)!, tint],
                  ),
                  border: active
                      ? Border.all(color: p.textPrimary, width: 1.5)
                      : null,
                ),
                child: Padding(
                  padding: const EdgeInsets.all(6),
                  child: Icon(icon, size: 20, color: Colors.white),
                ),
              ),
              const SizedBox(height: 3),
              Flexible(
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 2),
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text(
                      label,
                      maxLines: 1,
                      style: Theme.of(context).textTheme.labelSmall?.copyWith(
                        color: color,
                        fontWeight: active ? FontWeight.w700 : FontWeight.w500,
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
    if (tooltip != null) {
      tile = Tooltip(message: tooltip!, child: tile);
    }
    return Opacity(opacity: enabled ? 1 : .55, child: tile);
  }
}

/// Visible tiles alone retain a bounded, downsampled thumbnail. No keep-alive
/// or full-resolution gallery byte cache is used.
class _GalleryThumb extends StatefulWidget {
  const _GalleryThumb({
    required this.asset,
    required this.number,
    required this.multiSelect,
    required this.onTap,
    required this.onLongPress,
    required this.enabled,
    this.file,
    super.key,
  });
  final AssetEntity asset;
  final int number;
  final bool multiSelect;
  final VoidCallback onTap;
  final VoidCallback onLongPress;
  final bool enabled;
  final File? file;
  @override
  State<_GalleryThumb> createState() => _GalleryThumbState();
}

class _GalleryThumbState extends State<_GalleryThumb> {
  late final Future<Uint8List?> _thumbnail = widget.asset.thumbnailDataWithSize(
    const ThumbnailSize(256, 256),
    quality: 75,
  );
  @override
  Widget build(BuildContext context) {
    final p = context.loom;
    final selected = widget.number > 0;
    final reduceMotion = LoomAccessibility.fromContext(context).reduceMotion;
    return RepaintBoundary(
      child: ClipRRect(
        borderRadius: BorderRadius.circular(11),
        child: InkWell(
          onTap: widget.enabled
              ? (widget.multiSelect ? widget.onTap : widget.onLongPress)
              : null,
          onLongPress: widget.enabled
              ? (widget.multiSelect ? widget.onLongPress : widget.onTap)
              : null,
          child: Stack(
            fit: StackFit.expand,
            children: [
              ColoredBox(
                color: p.primary.withValues(alpha: .2),
                child: AnimatedScale(
                  scale: selected ? .92 : 1,
                  duration: reduceMotion ? Duration.zero : LoomMotion.fast,
                  child: _buildMedia(p),
                ),
              ),
              PositionedDirectional(
                top: 0,
                end: 0,
                child: Semantics(
                  button: true,
                  selected: selected,
                  label: tr(context, 'Select media', 'انتخاب رسانه'),
                  child: GestureDetector(
                    key: ValueKey('select-${widget.asset.id}'),
                    behavior: HitTestBehavior.opaque,
                    onTap: widget.enabled ? widget.onTap : null,
                    child: Padding(
                      padding: const EdgeInsets.all(10),
                      child: AnimatedContainer(
                        duration: reduceMotion
                            ? Duration.zero
                            : LoomMotion.fast,
                        width: 24,
                        height: 24,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: selected ? p.primary : Colors.black38,
                          border: Border.all(color: Colors.white, width: 2),
                        ),
                        alignment: Alignment.center,
                        child: selected
                            ? Text(
                                '${widget.number}',
                                style: TextStyle(
                                  color: p.onPrimary,
                                  fontSize: 12,
                                  fontWeight: FontWeight.bold,
                                ),
                              )
                            : widget.multiSelect
                            ? null
                            : const SizedBox.shrink(),
                      ),
                    ),
                  ),
                ),
              ),
              if (widget.asset.type == AssetType.video)
                PositionedDirectional(
                  bottom: 4,
                  end: 4,
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 5,
                      vertical: 2,
                    ),
                    decoration: BoxDecoration(
                      color: Colors.black54,
                      borderRadius: BorderRadius.circular(6),
                    ),
                    child: Text(
                      mediaTime(Duration(seconds: widget.asset.duration)),
                      textDirection: TextDirection.ltr,
                      style: const TextStyle(color: Colors.white, fontSize: 11),
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildMedia(LoomPalette p) {
    final file = widget.file;
    if (file != null) {
      return Image.file(
        file,
        fit: BoxFit.cover,
        cacheWidth: 256,
        errorBuilder: (_, _, _) => const Icon(LoomIcons.broken_image_outlined),
      );
    }
    return FutureBuilder<Uint8List?>(
      future: _thumbnail,
      builder: (context, snapshot) {
        if (snapshot.hasError ||
            snapshot.connectionState == ConnectionState.done &&
                snapshot.data == null) {
          return const Icon(LoomIcons.broken_image_outlined);
        }
        return snapshot.data == null
            ? ColoredBox(color: context.loom.surfaceMuted)
            : Image.memory(snapshot.data!, fit: BoxFit.cover, cacheWidth: 256);
      },
    );
  }
}

/// Send action shared by the tray and full-size preview.
class _GallerySendFab extends StatelessWidget {
  const _GallerySendFab({
    required this.count,
    required this.busy,
    required this.enabled,
    required this.onTap,
  });
  final int count;
  final bool busy;
  final bool enabled;
  final VoidCallback onTap;
  @override
  Widget build(BuildContext context) {
    final p = context.loom;
    return SizedBox(
      width: 50,
      height: 50,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          Positioned.fill(
            child: Material(
              color: enabled ? p.primary : p.primary.withValues(alpha: .45),
              shape: const CircleBorder(),
              elevation: enabled ? 3 : 0,
              shadowColor: p.shadow,
              child: InkWell(
                customBorder: const CircleBorder(),
                onTap: enabled && !busy ? onTap : null,
                child: Center(
                  child: busy
                      ? SizedBox(
                          width: 22,
                          height: 22,
                          child: CircularProgressIndicator(
                            strokeWidth: 2.4,
                            color: p.onPrimary,
                          ),
                        )
                      : Icon(
                          LoomIcons.send_rounded,
                          size: 26,
                          color: p.onPrimary,
                        ),
                ),
              ),
            ),
          ),
          if (count > 1)
            PositionedDirectional(
              top: -2,
              end: -2,
              child: Container(
                constraints: const BoxConstraints(minWidth: 18, minHeight: 18),
                padding: const EdgeInsets.symmetric(horizontal: 4),
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: Colors.white,
                  border: Border.all(color: p.primary, width: 1.5),
                ),
                alignment: Alignment.center,
                child: Text(
                  '$count',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    color: p.primary,
                    fontSize: 10,
                    fontWeight: FontWeight.w700,
                    height: 1,
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

/// 46px selected-item chip in the bottom tray; tapping it removes the item.
class _TrayThumb extends StatefulWidget {
  const _TrayThumb({
    required this.item,
    required this.number,
    required this.enabled,
    required this.onRemove,
    super.key,
  });
  final _GalleryItem item;
  final int number;
  final bool enabled;
  final VoidCallback onRemove;
  @override
  State<_TrayThumb> createState() => _TrayThumbState();
}

class _TrayThumbState extends State<_TrayThumb> {
  late final Future<Uint8List?>? _thumb = widget.item.asset
      ?.thumbnailDataWithSize(const ThumbnailSize(128, 128));
  @override
  Widget build(BuildContext context) {
    final p = context.loom;
    return Opacity(
      opacity: widget.enabled ? 1 : .55,
      child: SizedBox(
        width: 46,
        height: 46,
        child: Stack(
          clipBehavior: Clip.none,
          children: [
            Positioned.fill(
              child: ClipRRect(
                borderRadius: BorderRadius.circular(12),
                child: _buildMedia(p),
              ),
            ),
            if (widget.number > 0)
              PositionedDirectional(
                bottom: 2,
                end: 2,
                child: Container(
                  width: 16,
                  height: 16,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: p.primary,
                    border: Border.all(color: Colors.white, width: 1),
                  ),
                  alignment: Alignment.center,
                  child: Text(
                    '${widget.number}',
                    style: TextStyle(
                      color: p.onPrimary,
                      fontSize: 9,
                      fontWeight: FontWeight.bold,
                      height: 1,
                    ),
                  ),
                ),
              ),
            Positioned.fill(
              child: Material(
                color: Colors.transparent,
                child: InkWell(
                  onTap: widget.enabled ? widget.onRemove : null,
                  borderRadius: BorderRadius.circular(12),
                  child: Align(
                    alignment: AlignmentDirectional.topEnd,
                    child: Padding(
                      padding: const EdgeInsets.all(2),
                      child: Container(
                        width: 14,
                        height: 14,
                        decoration: const BoxDecoration(
                          shape: BoxShape.circle,
                          color: Colors.black54,
                        ),
                        alignment: Alignment.center,
                        child: const Icon(
                          LoomIcons.close,
                          size: 10,
                          color: Colors.white,
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildMedia(LoomPalette p) {
    final file = widget.item.file;
    if (file != null) {
      return Image.file(
        file,
        fit: BoxFit.cover,
        cacheWidth: 128,
        errorBuilder: (_, _, _) => ColoredBox(
          color: p.surfaceMuted,
          child: Icon(
            LoomIcons.broken_image_outlined,
            size: 16,
            color: p.textSecondary,
          ),
        ),
      );
    }
    return FutureBuilder<Uint8List?>(
      future: _thumb,
      builder: (context, snapshot) {
        final bytes = snapshot.data;
        if (bytes != null) {
          return Image.memory(
            bytes,
            fit: BoxFit.cover,
            cacheWidth: 128,
            gaplessPlayback: true,
          );
        }
        return ColoredBox(
          color: p.surfaceMuted,
          child: Icon(
            LoomIcons.broken_image_outlined,
            size: 16,
            color: p.textSecondary,
          ),
        );
      },
    );
  }
}

/// One album row inside the album picker bottom sheet.
class _AlbumTile extends StatefulWidget {
  const _AlbumTile({
    required this.album,
    required this.label,
    required this.selected,
    required this.onTap,
  });
  final AssetPathEntity album;
  final String label;
  final bool selected;
  final VoidCallback onTap;
  @override
  State<_AlbumTile> createState() => _AlbumTileState();
}

class _AlbumTileState extends State<_AlbumTile> {
  late final Future<Uint8List?> _thumb = _load();
  late final Future<int> _count = widget.album.assetCountAsync;
  Future<Uint8List?> _load() async {
    try {
      final first = await widget.album.getAssetListPaged(page: 0, size: 1);
      if (first.isEmpty) return null;
      return await first.first.thumbnailDataWithSize(
        const ThumbnailSize(128, 128),
      );
    } catch (_) {
      return null;
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = context.loom;
    return InkWell(
      onTap: widget.onTap,
      borderRadius: BorderRadius.circular(14),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
        child: Row(
          children: [
            ClipRRect(
              borderRadius: BorderRadius.circular(10),
              child: SizedBox(
                width: 44,
                height: 44,
                child: FutureBuilder<Uint8List?>(
                  future: _thumb,
                  builder: (context, snapshot) {
                    final bytes = snapshot.data;
                    if (bytes != null) {
                      return Image.memory(
                        bytes,
                        fit: BoxFit.cover,
                        cacheWidth: 128,
                        gaplessPlayback: true,
                      );
                    }
                    return ColoredBox(
                      color: p.surfaceMuted,
                      child: Icon(
                        LoomIcons.photo_library_outlined,
                        size: 18,
                        color: p.textMuted,
                      ),
                    );
                  },
                ),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                widget.label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: Theme.of(context).textTheme.bodyMedium,
              ),
            ),
            FutureBuilder<int>(
              future: _count,
              builder: (context, snapshot) => Text(
                '${snapshot.data ?? ''}',
                style: TextStyle(fontSize: 12, color: p.textMuted),
              ),
            ),
            const SizedBox(width: 8),
            SizedBox.square(
              dimension: 20,
              child: widget.selected
                  ? Icon(LoomIcons.check_rounded, size: 20, color: p.primary)
                  : null,
            ),
          ],
        ),
      ),
    );
  }
}

/// Bridge the platform-independent batch notifier into the chat widget tree.
class _MediaBatchProgress extends StatefulWidget {
  const _MediaBatchProgress({required this.batch, required this.builder});
  final MediaBatchController<_GalleryItem> batch;
  final WidgetBuilder builder;
  @override
  State<_MediaBatchProgress> createState() => _MediaBatchProgressState();
}

class _MediaBatchProgressState extends State<_MediaBatchProgress> {
  void _changed() {
    if (mounted) setState(() {});
  }

  @override
  void initState() {
    super.initState();
    widget.batch.addListener(_changed);
  }

  @override
  void didUpdateWidget(covariant _MediaBatchProgress oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.batch != widget.batch) {
      oldWidget.batch.removeListener(_changed);
      widget.batch.addListener(_changed);
    }
  }

  @override
  void dispose() {
    widget.batch.removeListener(_changed);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.builder(context);
}

/// A local thumbnail lives in the reversed timeline until publish completes.
class _OutgoingMedia extends StatefulWidget {
  const _OutgoingMedia({
    required this.item,
    required this.caption,
    this.retry,
    super.key,
  });
  final _GalleryItem item;
  final String caption;
  final VoidCallback? retry;
  @override
  State<_OutgoingMedia> createState() => _OutgoingMediaState();
}

class _OutgoingMediaState extends State<_OutgoingMedia> {
  late final thumb = widget.item.file != null && widget.item.kind == 'image'
      ? null
      : widget.item.asset?.thumbnailDataWithSize(const ThumbnailSize(480, 480));
  @override
  Widget build(BuildContext context) {
    final item = widget.item;
    final visual = ['image', 'video', 'video_note'].contains(item.kind);
    final retry = widget.retry;
    final label = retry == null
        ? tr(context, 'Sending…', 'در حال ارسال…')
        : tr(context, 'Tap to retry', 'برای تلاش دوباره بزنید');
    final reduce = LoomAccessibility.fromContext(context).reduceMotion;
    return LoomSendReveal(
      reserveSpace: true,
      animate: !reduce,
      child: Align(
        alignment: AlignmentDirectional.centerEnd,
        child: AnimatedContainer(
          duration: reduce ? Duration.zero : LoomMotion.component,
          margin: const EdgeInsets.only(top: 6),
          width: visual ? 310 : 270,
          clipBehavior: Clip.antiAlias,
          decoration: BoxDecoration(
            color: context.loom.surfaceElevated,
            borderRadius: const BorderRadiusDirectional.only(
              topStart: Radius.circular(20),
              topEnd: Radius.circular(20),
              bottomStart: Radius.circular(20),
              bottomEnd: Radius.circular(6),
            ),
          ),
          child: Material(
            color: Colors.transparent,
            child: InkWell(
              onTap: retry,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  SizedBox(
                    height: visual ? 174 : 58,
                    child: Stack(
                      fit: StackFit.expand,
                      children: [
                        if (thumb != null)
                          FutureBuilder<Uint8List?>(
                            future: thumb,
                            builder: (_, snapshot) => snapshot.data == null
                                ? const SizedBox.shrink()
                                : Image.memory(
                                    snapshot.data!,
                                    fit: BoxFit.cover,
                                  ),
                          )
                        else if (item.kind == 'image' && item.file != null)
                          Image.file(
                            item.file!,
                            fit: BoxFit.cover,
                            cacheWidth: 480,
                            errorBuilder: (_, _, _) => const SizedBox.shrink(),
                          )
                        else
                          Align(
                            alignment: AlignmentDirectional.centerStart,
                            child: Padding(
                              padding: const EdgeInsets.all(14),
                              child: Icon(
                                visual
                                    ? LoomIcons.videocam_outlined
                                    : LoomIcons.attachment,
                              ),
                            ),
                          ),
                        if (!visual)
                          Padding(
                            padding: const EdgeInsetsDirectional.fromSTEB(
                              50,
                              0,
                              64,
                              0,
                            ),
                            child: Align(
                              alignment: AlignmentDirectional.centerStart,
                              child: Text(
                                item.file?.uri.pathSegments.last ?? item.kind,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                          ),
                        if (retry != null)
                          const Align(
                            alignment: Alignment.center,
                            child: CircleAvatar(
                              child: Icon(LoomIcons.refresh_rounded),
                            ),
                          ),
                      ],
                    ),
                  ),
                  if (retry == null && !reduce)
                    LinearProgressIndicator(
                      minHeight: 2,
                      color: context.loom.primary,
                    ),
                  Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 7,
                    ),
                    child: Row(
                      children: [
                        Expanded(
                          child: Text(
                            widget.caption,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                        Text(
                          label,
                          style: Theme.of(context).textTheme.labelSmall
                              ?.copyWith(color: context.loom.primary),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Shared by the gallery, camera, editor, selection preview and audio picker.
class _CaptionComposer extends StatelessWidget {
  const _CaptionComposer({
    required this.controller,
    this.dark = false,
    this.enabled = true,
  });
  final TextEditingController controller;
  final bool dark, enabled;
  @override
  Widget build(BuildContext context) {
    final accent = dark ? Colors.white : context.loom.primary;
    return Container(
      constraints: const BoxConstraints(minHeight: 50),
      alignment: Alignment.center,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: dark ? Colors.white24 : context.loom.border),
        color: dark
            ? const Color(0xff22252b)
            : context.loom.surfaceMuted.withValues(alpha: .76),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          PopupMenuButton<String>(
            enabled: enabled,
            tooltip: tr(context, 'Add emoji', 'افزودن ایموجی'),
            icon: CustomPaint(
              size: const Size.square(23),
              painter: _CaptionSmile(accent),
            ),
            onSelected: (emoji) {
              final text = controller.text;
              final range = controller.selection;
              final start = range.isValid ? range.start : text.length;
              final end = range.isValid ? range.end : text.length;
              final next = text.replaceRange(start, end, emoji);
              if (next.characters.length > 2000) return;
              controller.value = TextEditingValue(
                text: next,
                selection: TextSelection.collapsed(
                  offset: start + emoji.length,
                ),
              );
            },
            itemBuilder: (_) => [
              for (final emoji in ['❤️', '😂', '🔥', '👏', '🥹', '😍'])
                PopupMenuItem(
                  value: emoji,
                  child: Center(
                    child: Text(emoji, style: const TextStyle(fontSize: 24)),
                  ),
                ),
            ],
          ),
          Expanded(
            child: Padding(
              padding: const EdgeInsetsDirectional.only(end: 14),
              child: TextField(
                controller: controller,
                enabled: enabled,
                minLines: 1,
                maxLines: MediaQuery.sizeOf(context).height < 550 ? 2 : 4,
                maxLength: 2000,
                style: TextStyle(
                  color: dark ? Colors.white : context.loom.textPrimary,
                ),
                cursorColor: accent,
                decoration: InputDecoration(
                  counterText: '',
                  hintText: tr(context, 'Add a caption', 'توضیح بنویسید…'),
                  hintStyle: TextStyle(
                    color: dark ? Colors.white60 : context.loom.textSecondary,
                  ),
                  isDense: true,
                  filled: false,
                  contentPadding: const EdgeInsets.symmetric(vertical: 10),
                  border: InputBorder.none,
                  enabledBorder: InputBorder.none,
                  focusedBorder: InputBorder.none,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _MusicLibrary extends StatefulWidget {
  const _MusicLibrary();
  @override
  State<_MusicLibrary> createState() => _MusicLibraryState();
}

class _MusicLibraryState extends State<_MusicLibrary> {
  final tracks = <AssetEntity>[];
  String query = '';
  bool loading = true, denied = false, failed = false, opening = false;
  @override
  void initState() {
    super.initState();
    LoomAppLock.instance.addListener(_locked);
    unawaited(_scan());
  }

  void _locked() {
    if (mounted && LoomAppLock.instance.locked) {
      Navigator.of(context).maybePop();
    }
  }

  @override
  void dispose() {
    LoomAppLock.instance.removeListener(_locked);
    super.dispose();
  }

  Future<void> _scan() async {
    setState(() {
      loading = true;
      denied = false;
      failed = false;
      tracks.clear();
    });
    try {
      final permission = await PhotoManager.requestPermissionExtend(
        requestOption: const PermissionRequestOption(
          androidPermission: AndroidPermission(
            type: RequestType.audio,
            mediaLocation: false,
          ),
        ),
      );
      if (!mounted) return;
      if (!permission.hasAccess) {
        denied = true;
        return;
      }
      final albums = await PhotoManager.getAssetPathList(
        type: RequestType.audio,
        onlyAll: true,
      );
      if (albums.isEmpty) return;
      final seen = <String>{};
      for (int page = 0; mounted && !LoomAppLock.instance.locked; page++) {
        final rows = await albums.first.getAssetListPaged(
          page: page,
          size: 200,
        );
        if (!mounted) return;
        final fresh = rows.where((a) => seen.add(a.id)).toList();
        if (fresh.isEmpty) break;
        setState(
          () => tracks.addAll(
            fresh.where((a) => a.type == AssetType.audio && a.duration > 0),
          ),
        );
        if (rows.length < 200) break;
      }
    } catch (_) {
      failed = true;
    } finally {
      if (mounted) setState(() => loading = false);
    }
  }

  Future<void> _pick(AssetEntity track) async {
    setState(() => opening = true);
    try {
      final file = await track.file;
      if (file == null || !await file.exists()) throw StateError('unavailable');
      if (mounted && !LoomAppLock.instance.locked) {
        Navigator.pop(context, XFile(file.path));
      }
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              tr(context, 'Track unavailable', 'آهنگ در دسترس نیست'),
            ),
          ),
        );
      }
    } finally {
      if (mounted) setState(() => opening = false);
    }
  }

  String _title(AssetEntity track) =>
      track.title?.replaceFirst(RegExp(r'\.[^.]+$'), '') ?? track.id;
  @override
  Widget build(BuildContext context) {
    final matches = tracks
        .where((a) => _title(a).toLowerCase().contains(query))
        .toList();
    return Scaffold(
      appBar: LoomSettingsAppBar(title: Text(tr(context, 'Music', 'موسیقی'))),
      body: LoomSettingsBackdrop(
        child: SafeArea(
          child: Column(
            children: [
              Padding(
                padding: const EdgeInsets.all(14),
                child: LoomGlassSurface(
                  radius: 26,
                  liveBackdrop: true,
                  child: TextField(
                    onChanged: (value) =>
                        setState(() => query = value.trim().toLowerCase()),
                    decoration: InputDecoration(
                      prefixIcon: const Icon(LoomIcons.search_rounded),
                      hintText: tr(
                        context,
                        'Search on this device',
                        'جست‌وجو در آهنگ‌های گوشی',
                      ),
                      filled: false,
                      border: InputBorder.none,
                      enabledBorder: InputBorder.none,
                      focusedBorder: InputBorder.none,
                    ),
                  ),
                ),
              ),
              if (loading || opening) const LinearProgressIndicator(),
              Expanded(
                child: matches.isEmpty && !loading
                    ? Center(
                        child: SingleChildScrollView(
                          padding: const EdgeInsets.all(20),
                          child: Column(
                            children: [
                              Icon(
                                LoomIcons.music_note_outlined,
                                size: 40,
                                color: context.loom.primary,
                              ),
                              const SizedBox(height: 12),
                              Text(
                                denied
                                    ? tr(
                                        context,
                                        'Allow access to music and audio',
                                        'به موسیقی و صدا دسترسی بده',
                                      )
                                    : failed
                                    ? tr(
                                        context,
                                        'Could not read music',
                                        'خواندن موسیقی ممکن نشد',
                                      )
                                    : tr(
                                        context,
                                        'No tracks found',
                                        'آهنگی پیدا نشد',
                                      ),
                                textAlign: TextAlign.center,
                              ),
                              if (denied)
                                TextButton(
                                  onPressed: PhotoManager.openSetting,
                                  child: Text(
                                    tr(context, 'Settings', 'تنظیمات'),
                                  ),
                                ),
                              if (query.isEmpty)
                                TextButton(
                                  onPressed: _scan,
                                  child: Text(
                                    tr(context, 'Scan again', 'جست‌وجوی مجدد'),
                                  ),
                                ),
                            ],
                          ),
                        ),
                      )
                    : ListView.builder(
                        padding: const EdgeInsets.fromLTRB(12, 0, 12, 24),
                        itemCount: matches.length,
                        itemBuilder: (context, index) {
                          final track = matches[index];
                          return Padding(
                            padding: const EdgeInsets.symmetric(vertical: 3),
                            child: LoomGlassSurface(
                              radius: 22,
                              liveBackdrop: true,
                              child: ListTile(
                                contentPadding:
                                    const EdgeInsetsDirectional.fromSTEB(
                                      10,
                                      4,
                                      14,
                                      4,
                                    ),
                                leading: CircleAvatar(
                                  backgroundColor:
                                      context.loom.primaryContainer,
                                  child: Icon(
                                    LoomIcons.music_note_outlined,
                                    color: context.loom.primary,
                                  ),
                                ),
                                title: Text(
                                  _title(track),
                                  maxLines: 2,
                                  overflow: TextOverflow.ellipsis,
                                ),
                                trailing: Text(
                                  mediaTime(Duration(seconds: track.duration)),
                                  textDirection: TextDirection.ltr,
                                ),
                                onTap: opening ? null : () => _pick(track),
                              ),
                            ),
                          );
                        },
                      ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _CaptionSmile extends CustomPainter {
  const _CaptionSmile(this.color);
  final Color color;
  @override
  void paint(Canvas canvas, Size size) {
    final center = size.center(Offset.zero);
    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeWidth = 1.8;
    canvas.drawCircle(center, 10, paint);
    canvas.drawArc(
      Rect.fromCircle(center: center, radius: 5),
      .55,
      math.pi - 1.1,
      false,
      paint,
    );
    paint.style = PaintingStyle.fill;
    for (final x in [-3.4, 3.4]) {
      canvas.drawCircle(center + Offset(x, -2), 1.25, paint);
    }
  }

  @override
  bool shouldRepaint(_CaptionSmile oldDelegate) => oldDelegate.color != color;
}
