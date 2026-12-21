part of 'playback_host.dart';

class _DesktopMusicPlayer extends StatelessWidget {
  const _DesktopMusicPlayer({
    required this.playback,
    required this.onQueue,
    required this.onPlaylists,
    required this.onSave,
  });
  final LoomPlaybackController playback;
  final VoidCallback onQueue, onPlaylists, onSave;

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
    animation: playback,
    builder: (context, _) => CallbackShortcuts(
      bindings: {
        const SingleActivator(LogicalKeyboardKey.space): () =>
            unawaited(playback.toggle()),
        const SingleActivator(LogicalKeyboardKey.arrowLeft): () => unawaited(
          playback.seek(playback.position - const Duration(seconds: 5)),
        ),
        const SingleActivator(LogicalKeyboardKey.arrowRight): () => unawaited(
          playback.seek(playback.position + const Duration(seconds: 5)),
        ),
        const SingleActivator(LogicalKeyboardKey.arrowUp): () =>
            unawaited(playback.volume.set(playback.volume.value + 5)),
        const SingleActivator(LogicalKeyboardKey.arrowDown): () =>
            unawaited(playback.volume.set(playback.volume.value - 5)),
      },
      child: Focus(
        autofocus: true,
        child: Scaffold(
          appBar: LoomGlassAppBar(
            title: Text(tr(context, 'Music player', 'پخش‌کنندهٔ موسیقی')),
          ),
          body: LoomSettingsBackdrop(
            child: SafeArea(
              child: LayoutBuilder(
                builder: (context, bounds) {
                  final wide = bounds.maxWidth >= 780;
                  final palette = context.loom;
                  final controls = LoomGlassSurface(
                    radius: 32,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 22,
                      vertical: 20,
                    ),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        RepaintBoundary(
                          child: _Cover(
                            file: playback.artwork,
                            size: math.min(
                              bounds.maxWidth * .52,
                              (bounds.maxHeight * .31)
                                  .clamp(128.0, 300.0)
                                  .toDouble(),
                            ),
                            playing: playback.playing,
                          ),
                        ),
                        const SizedBox(height: 20),
                        Text(
                          playback.title,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          textAlign: TextAlign.center,
                          style: Theme.of(context).textTheme.headlineSmall
                              ?.copyWith(fontWeight: FontWeight.w700),
                        ),
                        if (playback.subtitle.isNotEmpty)
                          Padding(
                            padding: const EdgeInsets.only(top: 4),
                            child: Text(
                              playback.subtitle,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: Theme.of(context).textTheme.bodyMedium
                                  ?.copyWith(color: palette.textSecondary),
                            ),
                          ),
                        const SizedBox(height: 12),
                        ValueListenableBuilder<Duration>(
                          valueListenable: playback.timeline,
                          builder: (context, position, _) => Column(
                            children: [
                              // Drag-buffered seek: one decoder seek per gesture
                              // on release instead of one per slider pixel.
                              _SeekSlider(
                                position: position,
                                duration: playback.duration,
                                enabled: playback.visible && !playback.loading,
                                onSeek: playback.seek,
                              ),
                              Row(
                                mainAxisAlignment:
                                    MainAxisAlignment.spaceBetween,
                                children: [
                                  Text(
                                    mediaTime(position),
                                    textDirection: TextDirection.ltr,
                                  ),
                                  Text(
                                    mediaTime(playback.duration),
                                    textDirection: TextDirection.ltr,
                                  ),
                                ],
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 16),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                          textDirection: TextDirection.ltr,
                          children: [
                            IconButton(
                              tooltip: tr(context, 'Shuffle', 'تصادفی'),
                              isSelected: playback.shuffle,
                              onPressed: playback.toggleShuffle,
                              icon: const Icon(LoomIcons.shuffle_rounded),
                            ),
                            IconButton(
                              tooltip: tr(context, 'Previous', 'قبلی'),
                              onPressed: playback.previous,
                              icon: const Icon(LoomIcons.skip_previous_rounded),
                            ),
                            IconButton.filled(
                              key: const ValueKey('full-player-transport'),
                              tooltip: tr(
                                context,
                                playback.playing ? 'Pause' : 'Play',
                                playback.playing ? 'مکث' : 'پخش',
                              ),
                              onPressed: playback.visible && !playback.loading
                                  ? playback.toggle
                                  : null,
                              iconSize: 36,
                              style: IconButton.styleFrom(
                                minimumSize: const Size.square(62),
                              ),
                              icon: Icon(
                                playback.playing
                                    ? LoomIcons.pause_rounded
                                    : LoomIcons.play_arrow_rounded,
                              ),
                            ),
                            IconButton(
                              tooltip: tr(context, 'Next', 'بعدی'),
                              onPressed: () => playback.next(),
                              icon: const Icon(LoomIcons.skip_next_rounded),
                            ),
                            IconButton(
                              tooltip: tr(context, 'Repeat', 'تکرار'),
                              isSelected: playback.repeat != 0,
                              onPressed: playback.cycleRepeat,
                              icon: Icon(
                                playback.repeat == 2
                                    ? LoomIcons.repeat_one_rounded
                                    : LoomIcons.repeat_rounded,
                              ),
                            ),
                          ],
                        ),
                        _PlaybackVolumeControl(playback: playback),
                        if (playback.error != null)
                          Text(
                            tr(
                              context,
                              'Playback unavailable. Choose another file.',
                              'پخش ممکن نیست؛ فایل دیگری انتخاب کنید.',
                            ),
                          ),
                        Wrap(
                          alignment: WrapAlignment.center,
                          spacing: 8,
                          children: [
                            TextButton.icon(
                              onPressed: onQueue,
                              icon: const Icon(LoomIcons.queue_music_rounded),
                              label: Text(tr(context, 'Queue', 'صف پخش')),
                            ),
                            TextButton.icon(
                              onPressed: onPlaylists,
                              icon: const Icon(LoomIcons.playlist_play_rounded),
                              label: Text(
                                tr(context, 'Playlists', 'پلی‌لیست‌ها'),
                              ),
                            ),
                            TextButton.icon(
                              onPressed: onSave,
                              icon: const Icon(LoomIcons.playlist_add_rounded),
                              label: Text(
                                tr(context, 'Save playlist', 'ذخیره پلی‌لیست'),
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  );
                  final stage = Center(
                    child: SingleChildScrollView(
                      padding: const EdgeInsets.all(16),
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(maxWidth: 520),
                        child: controls,
                      ),
                    ),
                  );
                  if (!wide) return stage;
                  return Row(
                    children: [
                      Expanded(child: stage),
                      SizedBox(
                        width: (bounds.maxWidth * .34)
                            .clamp(300.0, 420.0)
                            .toDouble(),
                        child: Padding(
                          padding: const EdgeInsetsDirectional.fromSTEB(
                            0,
                            16,
                            20,
                            16,
                          ),
                          child: LoomGlassSurface(
                            radius: 28,
                            child: Column(
                              children: [
                                Padding(
                                  padding: const EdgeInsets.fromLTRB(
                                    20,
                                    18,
                                    18,
                                    12,
                                  ),
                                  child: Row(
                                    children: [
                                      Expanded(
                                        child: Text(
                                          tr(context, 'Up next', 'در ادامه'),
                                          style: Theme.of(
                                            context,
                                          ).textTheme.titleLarge,
                                        ),
                                      ),
                                      Text(
                                        '${playback.queue.length}',
                                        style: Theme.of(
                                          context,
                                        ).textTheme.labelLarge,
                                      ),
                                    ],
                                  ),
                                ),
                                Expanded(
                                  child: playback.queue.isEmpty
                                      ? Center(
                                          child: Text(
                                            tr(
                                              context,
                                              'Queue is empty',
                                              'صف پخش خالی است',
                                            ),
                                          ),
                                        )
                                      : ListView.builder(
                                          padding: const EdgeInsets.symmetric(
                                            horizontal: 10,
                                          ),
                                          itemCount: playback.queue.length,
                                          itemBuilder: (context, index) {
                                            final track = playback.queue[index];
                                            final active =
                                                track.id == playback.sourceId;
                                            return Padding(
                                              padding: const EdgeInsets.only(
                                                bottom: 4,
                                              ),
                                              child: Material(
                                                color: active
                                                    ? palette.primary
                                                          .withValues(
                                                            alpha: .13,
                                                          )
                                                    : Colors.transparent,
                                                borderRadius:
                                                    BorderRadius.circular(18),
                                                clipBehavior: Clip.antiAlias,
                                                child: ListTile(
                                                  contentPadding:
                                                      const EdgeInsets.symmetric(
                                                        horizontal: 10,
                                                      ),
                                                  selected: active,
                                                  leading: _Cover(
                                                    file: track.artwork,
                                                    size: 42,
                                                    playing: false,
                                                  ),
                                                  title: Text(
                                                    track.title,
                                                    maxLines: 1,
                                                    overflow:
                                                        TextOverflow.ellipsis,
                                                  ),
                                                  subtitle: Text(
                                                    track.artist,
                                                    maxLines: 1,
                                                    overflow:
                                                        TextOverflow.ellipsis,
                                                  ),
                                                  trailing: active
                                                      ? Icon(
                                                          playback.playing
                                                              ? LoomIcons
                                                                    .pause_rounded
                                                              : LoomIcons
                                                                    .play_arrow_rounded,
                                                          color:
                                                              palette.primary,
                                                        )
                                                      : null,
                                                  onTap: () => active
                                                      ? playback.toggle()
                                                      : playback.playTrack(
                                                          track.id,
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
                        ),
                      ),
                    ],
                  );
                },
              ),
            ),
          ),
        ),
      ),
    ),
  );
}

class LoomMusicPreview extends StatefulWidget {
  const LoomMusicPreview({required this.file, super.key});
  final File file;
  @override
  State<LoomMusicPreview> createState() => _LoomMusicPreviewState();
}

class _LoomMusicPreviewState extends State<LoomMusicPreview> {
  late final _tags = LoomPlaybackController.inspectMusic(widget.file);
  @override
  void dispose() {
    final playback = LoomPlaybackController.voice;
    if (playback.isSource(widget.file)) unawaited(playback.close());
    super.dispose();
  }

  @override
  Widget build(BuildContext context) =>
      FutureBuilder<(String?, String?, Uint8List?)>(
        future: _tags,
        builder: (context, snapshot) => LoomAudioTile(
          file: widget.file,
          title: snapshot.data?.$1 ?? widget.file.uri.pathSegments.last,
          subtitle: snapshot.data?.$2 ?? '',
          artworkBytes: snapshot.data?.$3,
          music: true,
        ),
      );
}

/// Position ticks rebuild the active audio row only. State changes (play/pause,
/// source selection, metadata) still reach every row so controls remain correct.
