part of 'messenger_shell.dart';

bool _isGifMessage(LoomVisibleMessage message) {
  final media = message.content.attachment;
  return message.readable &&
      media != null &&
      (media['loopVideo'] == true ||
          media['animated'] == true ||
          media['mime'] == 'image/gif' ||
          (media['name'] is String &&
              (media['name'] as String).toLowerCase().endsWith('.gif')));
}

// Files outlive the HTTP cache. The key index is separate for each account.
class _SavedGifs {
  const _SavedGifs(this.identity);
  final String identity;
  static const _vault = FlutterSecureStorage();
  static Future<void> _tail = Future.value();
  static const limit = 8 * 1024 * 1024;
  String get _index => 'loom.gifs.v1.$identity';
  Future<Map<String, dynamic>> entries() async {
    if (LoomAppLock.instance.locked) return {};
    final raw = await _vault.read(key: _index);
    return raw == null || LoomAppLock.instance.locked
        ? {}
        : jsonDecode(raw) as Map<String, dynamic>;
  }

  Future<File> _file(String id) async {
    if (!RegExp(r'^[a-f0-9]{64}$').hasMatch(id)) throw const FormatException();
    final root = await getApplicationSupportDirectory();
    return File('${root.path}/saved-gifs/$id.bin');
  }

  Future<Uint8List?> load(String id) async {
    final entry = (await entries())[id];
    if (entry == null) return null;
    final file = await _file(id);
    if (await file.length() > limit + 1024) return null;
    final clear = await LoomEncryptedMedia.decrypt(
      await file.readAsBytes(),
      entry['key'] as String,
      entry['size'] as int,
    );
    if (LoomAppLock.instance.locked) {
      clear.fillRange(0, clear.length, 0);
      return null;
    }
    return clear;
  }

  Future<void> remove(String id) =>
      _tail = _tail.catchError((Object _) {}).then((_) async {
        final index = await entries();
        if (index.remove(id) == null) return;
        await _vault.write(key: _index, value: jsonEncode(index));
        await _delete(id);
      });
  Future<void> _delete(String id) async {
    try {
      await (await _file(id)).delete();
    } on FileSystemException {
      return;
    }
  }

  Future<void> save(Uint8List bytes) async {
    if (bytes.length > limit ||
        bytes.length < 10 ||
        (!['GIF87a', 'GIF89a'].contains(String.fromCharCodes(bytes.take(6))) &&
            !isSilentVideo(bytes))) {
      throw const FormatException();
    }
    final copy = Uint8List.fromList(bytes);
    try {
      await (_tail = _tail.catchError((Object _) {}).then((_) async {
        if (LoomAppLock.instance.locked) return;
        final hash = await Sha256().hash(<int>[
          ...utf8.encode(identity),
          ...copy,
        ]);
        final id = hash.bytes
            .map((b) => b.toRadixString(16).padLeft(2, '0'))
            .join();
        final index = await entries();
        if (LoomAppLock.instance.locked) return;
        final entry = index.remove(id);
        if (entry != null && await (await _file(id)).exists()) {
          index[id] = entry;
        } else {
          final encrypted = await LoomEncryptedMedia.encrypt(copy);
          if (LoomAppLock.instance.locked) return;
          final file = await _file(id);
          await file.parent.create(recursive: true);
          await file.writeAsBytes(encrypted.bytes, flush: true);
          index[id] = {'key': encrypted.key, 'size': copy.length};
        }
        final expired = <String>[];
        while (index.length > 24 ||
            index.values.fold<int>(
                  0,
                  (sum, item) => sum + (item['size'] as int),
                ) >
                64 * 1024 * 1024) {
          expired.add(index.keys.first);
          index.remove(expired.last);
        }
        await _vault.write(key: _index, value: jsonEncode(index));
        for (final old in expired) {
          await _delete(old);
        }
      }));
    } finally {
      copy.fillRange(0, copy.length, 0);
    }
  }
}

Future<XFile?> _pickGifFile(BuildContext context) async {
  if (Platform.isAndroid) {
    final choice = await showModalBottomSheet<String>(
      context: context,
      useSafeArea: true,
      builder: (sheet) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: const Icon(LoomIcons.photo_library_outlined),
              title: Text(
                tr(context, 'Choose from gallery', 'انتخاب از گالری'),
              ),
              onTap: () => Navigator.pop(sheet, 'gallery'),
            ),
            ListTile(
              leading: const Icon(LoomIcons.insert_drive_file_outlined),
              title: Text(tr(context, 'Choose GIF file', 'انتخاب فایل گیف')),
              onTap: () => Navigator.pop(sheet, 'file'),
            ),
          ],
        ),
      ),
    );
    if (choice == null || LoomAppLock.instance.locked) return null;
    if (choice == 'gallery') {
      return ImagePicker().pickImage(
        source: ImageSource.gallery,
        requestFullMetadata: false,
      );
    }
  }
  return openFile(
    acceptedTypeGroups: const [
      XTypeGroup(
        label: 'GIF',
        extensions: ['gif'],
        mimeTypes: ['image/gif'],
        uniformTypeIdentifiers: ['com.compuserve.gif'],
      ),
    ],
  );
}

Future<File?> _chooseGif(
  BuildContext context,
  _SavedGifs store, {
  String? selection,
}) async {
  var ids = <String>[];
  try {
    if (selection == null) {
      ids = (await store.entries()).keys.toList().reversed.toList();
    }
  } catch (_) {}
  if (!context.mounted || LoomAppLock.instance.locked) return null;
  final pick =
      selection ??
      await showModalBottomSheet<String>(
        context: context,
        isScrollControlled: true,
        backgroundColor: Colors.transparent,
        useSafeArea: true,
        builder: (sheet) => StatefulBuilder(
          builder: (context, refresh) => SafeArea(
            child: Padding(
              padding: const EdgeInsets.all(8),
              child: LoomGlassSurface(
                radius: 30,
                liveBackdrop: true,
                padding: const EdgeInsets.all(12),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            tr(context, 'Saved GIFs', 'گیف‌های ذخیره‌شده'),
                            style: Theme.of(context).textTheme.titleMedium,
                          ),
                        ),
                        TextButton.icon(
                          onPressed: () => Navigator.pop(sheet, 'import'),
                          icon: const Icon(LoomIcons.add_rounded),
                          label: Text(tr(context, 'Import', 'افزودن')),
                        ),
                      ],
                    ),
                    if (ids.isEmpty)
                      Padding(
                        padding: const EdgeInsets.all(16),
                        child: Text(
                          tr(
                            context,
                            'Send a GIF or tap its bookmark to keep it here.',
                            'گیف بفرست یا نشان ذخیره روی گیف رو بزن تا اینجا بمونه.',
                          ),
                        ),
                      )
                    else
                      Flexible(
                        child: ConstrainedBox(
                          constraints: BoxConstraints(
                            maxHeight: MediaQuery.sizeOf(context).height * .52,
                          ),
                          child: GridView.builder(
                            shrinkWrap: true,
                            itemCount: ids.length,
                            gridDelegate:
                                const SliverGridDelegateWithMaxCrossAxisExtent(
                                  maxCrossAxisExtent: 160,
                                  crossAxisSpacing: 5,
                                  mainAxisSpacing: 5,
                                ),
                            itemBuilder: (_, i) {
                              final id = ids[i];
                              return ClipRRect(
                                key: ValueKey(id),
                                borderRadius: BorderRadius.circular(14),
                                child: Stack(
                                  fit: StackFit.expand,
                                  children: [
                                    GestureDetector(
                                      behavior: HitTestBehavior.opaque,
                                      onTap: () => Navigator.pop(sheet, id),
                                      child: FutureBuilder<Uint8List?>(
                                        future: store.load(id),
                                        builder: (_, snapshot) =>
                                            snapshot.hasData
                                            ? TickerMode(
                                                enabled:
                                                    !LoomAccessibility.fromContext(
                                                      context,
                                                    ).reduceMotion,
                                                child:
                                                    isSilentVideo(
                                                      snapshot.data!,
                                                    )
                                                    ? const Center(
                                                        child: Icon(
                                                          LoomIcons
                                                              .gif_box_outlined,
                                                        ),
                                                      )
                                                    : Image.memory(
                                                        snapshot.data!,
                                                        fit: BoxFit.cover,
                                                        cacheWidth: 220,
                                                        errorBuilder:
                                                            (
                                                              _,
                                                              _,
                                                              _,
                                                            ) => const Icon(
                                                              LoomIcons
                                                                  .broken_image_outlined,
                                                            ),
                                                      ),
                                              )
                                            : const Icon(
                                                LoomIcons.movie_outlined,
                                              ),
                                      ),
                                    ),
                                    PositionedDirectional(
                                      top: 0,
                                      end: 0,
                                      child: IconButton.filledTonal(
                                        tooltip: tr(
                                          context,
                                          'Remove GIF',
                                          'حذف گیف',
                                        ),
                                        icon: const Icon(
                                          LoomIcons.delete_outline,
                                          size: 18,
                                        ),
                                        onPressed: () async {
                                          try {
                                            await store.remove(id);
                                            if (context.mounted) {
                                              refresh(() => ids.remove(id));
                                            }
                                          } catch (_) {
                                            if (context.mounted) {
                                              _showComingSoon(
                                                context,
                                                tr(
                                                  context,
                                                  'Could not remove GIF',
                                                  'حذف گیف ممکن نشد',
                                                ),
                                              );
                                            }
                                          }
                                        },
                                      ),
                                    ),
                                  ],
                                ),
                              );
                            },
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            ),
          ),
        ),
      );
  if (pick == null || LoomAppLock.instance.locked) return null;
  if (pick == 'import') {
    if (!context.mounted) return null;
    final x = await _pickGifFile(context);
    if (x == null) return null;
    if (await x.length() > 128 * 1024 * 1024) {
      throw const FormatException('GIF too large');
    }
    final temp = await getTemporaryDirectory();
    final dir = await Directory(
      '${temp.path}/loom_media_keyboard',
    ).create(recursive: true);
    final file = File(
      '${dir.path}/${DateTime.now().microsecondsSinceEpoch}.gif',
    );
    try {
      await x.saveTo(file.path);
      final meta = await LoomMediaPreparation.dimensions(file, 'image');
      if (meta['animated'] != true) {
        throw const FormatException('Choose a GIF file');
      }
      return file;
    } catch (_) {
      if (await file.exists()) await file.delete();
      rethrow;
    }
  }
  final bytes = await store.load(pick);
  if (bytes == null) throw StateError("Missing GIF");
  try {
    final temp = await getTemporaryDirectory();
    await Directory('${temp.path}/loom_media_keyboard').create(recursive: true);
    return await File(
      '${temp.path}/loom_media_keyboard/loom-${DateTime.now().microsecondsSinceEpoch}.${isSilentVideo(bytes) ? 'mp4' : 'gif'}',
    ).writeAsBytes(bytes);
  } finally {
    bytes.fillRange(0, bytes.length, 0);
  }
}

class _ExpressionsPanel extends StatefulWidget {
  const _ExpressionsPanel({
    super.key,
    required this.identity,
    required this.gif,
    required this.switchTab,
    required this.insert,
    required this.selectGif,
  });
  final String? identity;
  final bool gif;
  final ValueChanged<bool> switchTab;
  final ValueChanged<String> insert, selectGif;
  @override
  State<_ExpressionsPanel> createState() => _ExpressionsPanelState();
}

class _ExpressionsPanelState extends State<_ExpressionsPanel> {
  static const groups = [
    '😂 🥲 ❤️ 😍 😊 😁 👍 😌 😭 🥹 🫠 🤣 😎 😘 🥰 🔥',
    '😀 😃 😄 😆 😅 🤣 😂 🙂 🙃 🫠 😉 😊 😇 🥰 😍 🤩 😘 😋 😛 🤪 🤔 🥳 🙄 😴 😬 😮 😭 😡 🫡 🫣 🤯 🤫 😐 😳 😔 😢 🥺 😏 😈 🤗',
    '👍 👎 👏 🙌 🤝 🙏 👌 ✌️ 🫶 👋 💪 🫂 🤷 👀 🧠 🫀',
    '❤️ 🧡 💛 💚 💙 💜 🖤 🤍 🤎 🩷 🩵 🩶 💔 ❤️‍🔥 💕 💞 💓 💘 💖 💝',
    '🐶 🐱 🐭 🐰 🦊 🐻 🐼 🐨 🐯 🦁 🐸 🐵 🐥 🦋 🪴 🌷 🌹 🌻 🌙 ☀️ ⭐️ 🌈',
    '🍏 🍎 🍐 🍊 🍉 🍓 🥑 🍒 🍕 🍟 🍔 🌮 🍿 🍰 ☕️ 🍫 🥐 🍪 🍦 🍩',
    '⚽️ 🏀 🎾 🏓 🎮 🎲 🎸 🎹 🎤 🎧 🏆 🎉 🎁 🎈 🎊 🥇 🚀 ✈️ 🏠 🏖️',
  ];
  int category = 0;
  late final store = widget.identity == null
      ? null
      : _SavedGifs(widget.identity!);
  late final entries = store?.entries();
  final images = <String, Future<Uint8List?>>{};
  @override
  Widget build(BuildContext context) {
    final symbols = groups[category].split(' ');
    return SafeArea(
      top: false,
      child: SizedBox(
        height: math.min(
          325.0,
          math.max(
            156.0,
            (MediaQuery.sizeOf(context).height -
                    MediaQuery.viewInsetsOf(context).bottom) *
                .38,
          ),
        ),
        child: LoomGlassSurface(
          liveBackdrop: true,
          radius: 24,
          child: Column(
            children: [
              Expanded(
                child: widget.gif
                    ? FutureBuilder<Map<String, dynamic>>(
                        future: entries,
                        builder: (context, state) {
                          final ids =
                              state.data?.keys.toList().reversed.toList() ??
                              <String>[];
                          if (ids.isEmpty) {
                            return Center(
                              child: SingleChildScrollView(
                                child: Column(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Icon(
                                      LoomIcons.gif_box_outlined,
                                      size: 38,
                                      color: context.loom.primary,
                                    ),
                                    const SizedBox(height: 8),
                                    Text(
                                      tr(
                                        context,
                                        'Saved GIFs',
                                        'گیف‌های ذخیره‌شده',
                                      ),
                                      style: Theme.of(
                                        context,
                                      ).textTheme.titleMedium,
                                    ),
                                    Padding(
                                      padding: const EdgeInsets.fromLTRB(
                                        18,
                                        4,
                                        18,
                                        8,
                                      ),
                                      child: Text(
                                        tr(
                                          context,
                                          'Import a GIF or bookmark one in a chat.',
                                          'یک گیف اضافه کن یا گیف دریافتی را در گفتگو ذخیره کن.',
                                        ),
                                        textAlign: TextAlign.center,
                                        style: Theme.of(
                                          context,
                                        ).textTheme.bodySmall,
                                      ),
                                    ),
                                    Tooltip(
                                      message: tr(
                                        context,
                                        'Import GIF',
                                        'افزودن گیف',
                                      ),
                                      child: FilledButton.tonalIcon(
                                        onPressed: store == null
                                            ? null
                                            : () => widget.selectGif('import'),
                                        icon: const Icon(LoomIcons.add_rounded),
                                        label: Text(
                                          tr(
                                            context,
                                            'Choose GIF',
                                            'انتخاب گیف',
                                          ),
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            );
                          }
                          return GridView.builder(
                            padding: const EdgeInsets.all(6),
                            gridDelegate:
                                const SliverGridDelegateWithMaxCrossAxisExtent(
                                  maxCrossAxisExtent: 140,
                                  mainAxisSpacing: 3,
                                  crossAxisSpacing: 3,
                                ),
                            itemCount: ids.length + 1,
                            itemBuilder: (_, index) {
                              if (index == 0) {
                                return Material(
                                  color: context.loom.primaryContainer,
                                  borderRadius: BorderRadius.circular(16),
                                  child: IconButton(
                                    onPressed: store == null
                                        ? null
                                        : () => widget.selectGif('import'),
                                    tooltip: tr(
                                      context,
                                      'Import GIF',
                                      'افزودن گیف',
                                    ),
                                    icon: const Icon(
                                      LoomIcons.add_rounded,
                                      size: 30,
                                    ),
                                  ),
                                );
                              }
                              final id = ids[index - 1];
                              return GestureDetector(
                                behavior: HitTestBehavior.opaque,
                                onTap: () => widget.selectGif(id),
                                child: ClipRRect(
                                  borderRadius: BorderRadius.circular(10),
                                  child: FutureBuilder<Uint8List?>(
                                    future: images.putIfAbsent(
                                      id,
                                      () => store!.load(id),
                                    ),
                                    builder: (_, frame) => frame.data == null
                                        ? const Center(
                                            child: Icon(
                                              LoomIcons.movie_outlined,
                                            ),
                                          )
                                        : isSilentVideo(frame.data!)
                                        ? const Center(
                                            child: Icon(
                                              LoomIcons.gif_box_outlined,
                                            ),
                                          )
                                        : Image.memory(
                                            frame.data!,
                                            fit: BoxFit.cover,
                                            cacheWidth: 200,
                                            errorBuilder: (_, _, _) =>
                                                const Icon(
                                                  LoomIcons
                                                      .broken_image_outlined,
                                                ),
                                          ),
                                  ),
                                ),
                              );
                            },
                          );
                        },
                      )
                    : Column(
                        children: [
                          SizedBox(
                            height: 44,
                            child: ListView.builder(
                              scrollDirection: Axis.horizontal,
                              itemCount: groups.length,
                              itemBuilder: (_, i) => Material(
                                color: i == category
                                    ? context.loom.primary.withValues(
                                        alpha: .21,
                                      )
                                    : Colors.transparent,
                                shape: const CircleBorder(),
                                child: InkWell(
                                  customBorder: const CircleBorder(),
                                  onTap: () => setState(() => category = i),
                                  child: SizedBox(
                                    width: 48,
                                    child: Center(
                                      child: Text(
                                        groups[i].split(' ').first,
                                        style: const TextStyle(fontSize: 21),
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          ),
                          Expanded(
                            child: GridView.builder(
                              key: ValueKey(category),
                              padding: const EdgeInsets.all(6),
                              gridDelegate:
                                  const SliverGridDelegateWithMaxCrossAxisExtent(
                                    maxCrossAxisExtent: 48,
                                  ),
                              itemCount: symbols.length,
                              itemBuilder: (_, i) => InkWell(
                                onTap: () => widget.insert(symbols[i]),
                                child: Center(
                                  child: Text(
                                    symbols[i],
                                    style: const TextStyle(fontSize: 27),
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
              ),
              Padding(
                padding: const EdgeInsets.only(bottom: 4),
                child: LoomGlassSurface(
                  radius: 30,
                  padding: const EdgeInsets.symmetric(horizontal: 6),
                  liveBackdrop: true,
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      for (final gif in [false, true])
                        TextButton(
                          style: TextButton.styleFrom(
                            shape: const StadiumBorder(),
                            minimumSize: const Size(74, 36),
                            foregroundColor: gif == widget.gif
                                ? context.loom.onPrimary
                                : context.loom.textSecondary,
                            backgroundColor: gif == widget.gif
                                ? context.loom.primary
                                : Colors.transparent,
                          ),
                          onPressed: () => widget.switchTab(gif),
                          child: Text(
                            gif
                                ? tr(context, 'GIFs', 'گیف')
                                : tr(context, 'Emoji', 'ایموجی'),
                          ),
                        ),
                      if (!widget.gif)
                        IconButton(
                          tooltip: tr(context, 'Backspace', 'پاک کردن'),
                          onPressed: () => widget.insert(''),
                          icon: const Icon(LoomIcons.arrow_back_rounded),
                        ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
