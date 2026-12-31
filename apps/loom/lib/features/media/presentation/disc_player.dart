part of 'playback_host.dart';

class _DiscPlayer extends StatelessWidget {
  const _DiscPlayer(this.p, this.queue, this.playlists, this.save);
  final LoomPlaybackController p;
  final VoidCallback queue, playlists, save;

  ThemeData _playerTheme(BuildContext context) {
    final body = Theme.of(context).textTheme.bodyMedium;
    return ThemeData(
      brightness: Brightness.dark,
      useMaterial3: true,
      fontFamily: body?.fontFamily,
      fontFamilyFallback: body?.fontFamilyFallback,
      iconTheme: const IconThemeData(color: Colors.white),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(foregroundColor: Colors.white),
      ),
    );
  }

  @override
  Widget build(BuildContext context) => CallbackShortcuts(
    bindings: {
      const SingleActivator(LogicalKeyboardKey.space): p.toggle,
      const SingleActivator(LogicalKeyboardKey.arrowLeft): () =>
          p.seek(p.position - const Duration(seconds: 5)),
      const SingleActivator(LogicalKeyboardKey.arrowRight): () =>
          p.seek(p.position + const Duration(seconds: 5)),
      const SingleActivator(LogicalKeyboardKey.arrowUp): () =>
          p.volume.set(p.volume.value + 5),
      const SingleActivator(LogicalKeyboardKey.arrowDown): () =>
          p.volume.set(p.volume.value - 5),
    },
    child: Focus(
      autofocus: true,
      child: Theme(
        data: _playerTheme(context),
        child: Scaffold(
          backgroundColor: const Color(0xff05060d),
          body: DecoratedBox(
            decoration: const BoxDecoration(
              gradient: RadialGradient(
                center: Alignment(-.55, -.65),
                radius: 1.28,
                colors: [
                  Color(0xff393563),
                  Color(0xff181932),
                  Color(0xff0c0d19),
                ],
              ),
            ),
            child: SafeArea(
              child: ListenableBuilder(
                listenable: p,
                builder: (context, _) => LayoutBuilder(
                  builder: (context, bounds) {
                    final wide =
                        bounds.maxWidth >= 740 ||
                        (bounds.maxWidth >= 520 && bounds.maxHeight < 490);
                    final short = bounds.maxHeight < 620;
                    final size = math.min(
                      bounds.maxWidth * (wide ? .35 : .72),
                      (bounds.maxHeight - (wide ? 252 : 428))
                          .clamp(68.0, 348.0)
                          .toDouble(),
                    );
                    final tracks = p.queue;
                    final start =
                        tracks.indexWhere((v) => v.id == p.sourceId) + 1;
                    final count = tracks.length - start;
                    final showDisc = bounds.maxHeight >= (wide ? 315 : 448);
                    final detail = Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Row(
                          children: [
                            IconButton(
                              tooltip: tr(context, 'Close', 'بستن'),
                              icon: const Icon(
                                LoomIcons.keyboard_arrow_down_rounded,
                              ),
                              onPressed: () => Navigator.maybePop(context),
                            ),
                            Expanded(
                              child: Text(
                                tr(context, 'Music player', 'پخش موسیقی'),
                                maxLines: 1,
                                textAlign: TextAlign.center,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ),
                            if (!wide || short)
                              IconButton(
                                tooltip: tr(context, 'Volume', 'صدا'),
                                icon: const Icon(LoomIcons.volume_up_rounded),
                                onPressed: () => showModalBottomSheet<void>(
                                  context: context,
                                  useSafeArea: true,
                                  builder: (context) => SafeArea(
                                    child: Padding(
                                      padding: const EdgeInsets.all(18),
                                      child: _PlaybackVolumeControl(
                                        playback: p,
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                            PopupMenuButton<String>(
                              icon: const Icon(LoomIcons.more_vert_rounded),
                              onSelected: (v) {
                                if (v == 'save') save();
                                if (v == 'list') playlists();
                                if (v == 'queue') queue();
                              },
                              itemBuilder: (context) => [
                                PopupMenuItem(
                                  value: 'save',
                                  child: Text(
                                    tr(context, 'Save audio', 'ذخیرهٔ صدا'),
                                  ),
                                ),
                                PopupMenuItem(
                                  value: 'list',
                                  child: Text(
                                    tr(context, 'Playlists', 'پلی‌لیست‌ها'),
                                  ),
                                ),
                                PopupMenuItem(
                                  value: 'queue',
                                  child: Text(tr(context, 'Queue', 'صف پخش')),
                                ),
                              ],
                            ),
                          ],
                        ),
                        Padding(
                          padding: const EdgeInsetsDirectional.only(
                            start: 12,
                            top: 2,
                            bottom: 8,
                          ),
                          child: Row(
                            children: [
                              Expanded(
                                child: AnimatedSwitcher(
                                  duration: _motionDuration(context, 260),
                                  transitionBuilder: (child, a) =>
                                      SlideTransition(
                                        position: Tween<Offset>(
                                          begin: const Offset(0, .22),
                                          end: Offset.zero,
                                        ).animate(a),
                                        child: FadeTransition(
                                          opacity: a,
                                          child: child,
                                        ),
                                      ),
                                  child: SizedBox(
                                    key: ValueKey(p.sourceId),
                                    width: double.infinity,
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          p.title,
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: TextStyle(
                                            fontSize: short ? 22 : 27,
                                            height: 1.2,
                                            letterSpacing: -.8,
                                            fontWeight: FontWeight.w600,
                                          ),
                                        ),
                                        Text(
                                          p.subtitle,
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: const TextStyle(
                                            fontSize: 15,
                                            color: Colors.white70,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                              ),
                              IconButton(
                                tooltip: tr(context, 'Favorites', 'محبوب‌ها'),
                                onPressed: p.toggleLiked,
                                icon: AnimatedSwitcher(
                                  duration: _motionDuration(context, 210),
                                  transitionBuilder: (child, a) =>
                                      ScaleTransition(scale: a, child: child),
                                  child: Text(
                                    p.liked ? '♥' : '♡',
                                    key: ValueKey(p.liked),
                                    style: TextStyle(
                                      fontSize: 29,
                                      color: p.liked
                                          ? const Color(0xffff719d)
                                          : Colors.white,
                                    ),
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                        if (showDisc) _Disc(playback: p, size: size),
                        if (p.error != null)
                          Text(
                            tr(
                              context,
                              'Playback unavailable',
                              'پخش در دسترس نیست',
                            ),
                          ),
                        ValueListenableBuilder<Duration>(
                          valueListenable: p.timeline,
                          builder: (context, time, _) => Directionality(
                            textDirection: TextDirection.ltr,
                            child: Row(
                              children: [
                                Text(
                                  mediaTime(time),
                                  style: const TextStyle(
                                    fontSize: 12,
                                    fontFeatures: [
                                      FontFeature.tabularFigures(),
                                    ],
                                  ),
                                ),
                                Expanded(
                                  child: _SeekSlider(
                                    position: time,
                                    duration: p.duration,
                                    enabled:
                                        p.duration.inMilliseconds > 0 &&
                                        !p.loading,
                                    onSeek: p.seek,
                                  ),
                                ),
                                Text(
                                  mediaTime(p.duration),
                                  style: const TextStyle(
                                    fontSize: 12,
                                    color: Colors.white70,
                                    fontFeatures: [
                                      FontFeature.tabularFigures(),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),

                        Directionality(
                          textDirection: TextDirection.ltr,
                          child: FittedBox(
                            fit: BoxFit.scaleDown,
                            child: Row(
                              children: [
                                IconButton(
                                  tooltip: tr(context, 'Shuffle', 'تصادفی'),
                                  onPressed: p.toggleShuffle,
                                  icon: Icon(
                                    LoomIcons.shuffle_rounded,
                                    color: p.shuffle
                                        ? const Color(0xff80deff)
                                        : Colors.white,
                                  ),
                                ),
                                IconButton(
                                  tooltip: tr(context, 'Previous', 'قبلی'),
                                  onPressed: p.previous,
                                  icon: const Icon(
                                    LoomIcons.skip_previous_rounded,
                                    size: 29,
                                  ),
                                ),
                                Padding(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 10,
                                  ),
                                  child: IconButton.filled(
                                    key: const ValueKey(
                                      'full-player-transport',
                                    ),
                                    tooltip: tr(
                                      context,
                                      p.playing ? 'Pause' : 'Play',
                                      p.playing ? 'مکث' : 'پخش',
                                    ),
                                    onPressed: p.visible && !p.loading
                                        ? p.toggle
                                        : null,
                                    style: IconButton.styleFrom(
                                      backgroundColor: Colors.white,
                                      foregroundColor: Colors.black,
                                      minimumSize: const Size.square(64),
                                    ),
                                    icon: AnimatedSwitcher(
                                      duration: _motionDuration(context, 180),
                                      transitionBuilder: (child, a) =>
                                          ScaleTransition(
                                            scale: a,
                                            child: child,
                                          ),
                                      child: Icon(
                                        p.playing
                                            ? LoomIcons.pause_rounded
                                            : LoomIcons.play_arrow_rounded,
                                        key: ValueKey(p.playing),
                                        size: 32,
                                      ),
                                    ),
                                  ),
                                ),
                                IconButton(
                                  tooltip: tr(context, 'Next', 'بعدی'),
                                  onPressed: p.next,
                                  icon: const Icon(
                                    LoomIcons.skip_next_rounded,
                                    size: 29,
                                  ),
                                ),
                                IconButton(
                                  tooltip: tr(context, 'Repeat', 'تکرار'),
                                  onPressed: p.cycleRepeat,
                                  icon: Icon(
                                    p.repeat == 2
                                        ? LoomIcons.repeat_one_rounded
                                        : LoomIcons.repeat_rounded,
                                    color: p.repeat == 0
                                        ? Colors.white
                                        : const Color(0xff80deff),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ],
                    );
                    final songs = Material(
                      color: Colors.white.withValues(alpha: .06),
                      clipBehavior: Clip.antiAlias,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(26),
                        side: const BorderSide(color: Colors.white12),
                      ),
                      child: Column(
                        children: [
                          if (wide && !short)
                            Padding(
                              padding: const EdgeInsets.fromLTRB(18, 16, 18, 4),
                              child: Align(
                                alignment: AlignmentDirectional.centerStart,
                                child: Text(
                                  tr(context, 'Up next', 'آهنگ‌های بعدی'),
                                  style: const TextStyle(
                                    fontSize: 20,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ),
                            ),
                          Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 10),
                            child: Row(
                              children: [
                                Expanded(
                                  child: TextButton.icon(
                                    onPressed: playlists,
                                    icon: const Icon(
                                      LoomIcons.playlist_play_rounded,
                                    ),
                                    label: Text(
                                      tr(context, 'Playlists', 'پلی‌لیست‌ها'),
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                    ),
                                  ),
                                ),
                                Expanded(
                                  child: TextButton(
                                    onPressed: queue,
                                    child: Text(
                                      "${tr(context, 'Queue', 'صف پخش')} · ${tracks.length}",
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const Divider(height: 1, color: Colors.white12),
                          Expanded(
                            child: ListView.builder(
                              key: ValueKey(p.sourceId),
                              primary: false,
                              padding: const EdgeInsets.only(bottom: 16),
                              itemCount: math.max(count, 1),
                              itemBuilder: (context, i) {
                                if (count == 0) {
                                  return Padding(
                                    padding: const EdgeInsets.all(16),
                                    child: Text(
                                      tr(
                                        context,
                                        'End of queue',
                                        'پایان صف پخش',
                                      ),
                                      textAlign: TextAlign.center,
                                      style: const TextStyle(
                                        color: Colors.white60,
                                      ),
                                    ),
                                  );
                                }
                                final t = tracks[start + i];
                                return TweenAnimationBuilder<double>(
                                  key: ValueKey(t.id),
                                  duration: _motionDuration(
                                    context,
                                    220 + math.min(i, 5) * 32,
                                  ),
                                  tween: Tween(begin: 0.0, end: 1.0),
                                  curve: Curves.easeOutCubic,
                                  builder: (context, v, child) =>
                                      Transform.translate(
                                        offset: Offset(0, 14 * (1 - v)),
                                        child: child,
                                      ),
                                  child: ListTile(
                                    onTap: () => p.playTrack(t.id),
                                    leading: ClipRRect(
                                      borderRadius: BorderRadius.circular(12),
                                      child: _cover(t.artwork, 46),
                                    ),
                                    title: Text(
                                      t.title,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                    ),
                                    subtitle: Text(
                                      t.artist,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: const TextStyle(
                                        color: Colors.white60,
                                      ),
                                    ),
                                    trailing: const Icon(
                                      LoomIcons.play_arrow_rounded,
                                    ),
                                  ),
                                );
                              },
                            ),
                          ),
                          if (wide && !short)
                            Padding(
                              padding: const EdgeInsets.all(12),
                              child: _PlaybackVolumeControl(playback: p),
                            ),
                        ],
                      ),
                    );
                    final face = SingleChildScrollView(
                      primary: false,
                      child: detail,
                    );
                    return Center(
                      child: ConstrainedBox(
                        constraints: BoxConstraints(
                          maxWidth: wide ? 1040 : 500,
                        ),
                        child: Padding(
                          padding: const EdgeInsets.fromLTRB(12, 4, 12, 10),
                          child: wide
                              ? Row(
                                  children: [
                                    Expanded(child: Center(child: face)),
                                    const SizedBox(width: 24),
                                    Expanded(child: songs),
                                  ],
                                )
                              : Column(
                                  children: [
                                    SizedBox(
                                      height: math.min(
                                        math.max(
                                          bounds.maxHeight - 170,
                                          bounds.maxHeight * .58,
                                        ),
                                        (showDisc ? size : 0.0) +
                                            (short ? 244 : 258),
                                      ),
                                      child: face,
                                    ),
                                    const SizedBox(height: 8),
                                    Expanded(child: songs),
                                  ],
                                ),
                        ),
                      ),
                    );
                  },
                ),
              ),
            ),
          ),
        ),
      ),
    ),
  );

  static Widget _cover(File? file, double size) {
    final fallback = ColoredBox(
      color: const Color(0xff33385c),
      child: Center(
        child: Icon(
          LoomIcons.music_note_rounded,
          size: size * .38,
          color: Colors.white70,
        ),
      ),
    );
    return SizedBox.square(
      dimension: size,
      child: file == null
          ? fallback
          : Image.file(
              file,
              cacheWidth: (size * 2).ceil(),
              fit: BoxFit.cover,
              errorBuilder: (_, _, _) => fallback,
            ),
    );
  }
}

class _Disc extends StatelessWidget {
  const _Disc({required this.playback, required this.size});
  final LoomPlaybackController playback;
  final double size;
  @override
  Widget build(BuildContext context) {
    final p = playback;
    void seek(Offset point) {
      final d = point - Offset(size / 2, size / 2);
      if (d.distance < size * .34 || p.duration.inMilliseconds <= 0) return;
      final f = ((d.direction + math.pi / 2) % (math.pi * 2)) / (math.pi * 2);
      unawaited(
        p.seek(Duration(milliseconds: (p.duration.inMilliseconds * f).round())),
      );
    }

    return Semantics(
      label: tr(context, 'Track position', 'موقعیت پخش'),
      excludeSemantics: true,
      value: mediaTime(p.position),
      increasedValue: mediaTime(
        Duration(
          seconds: (p.position.inSeconds + 10)
              .clamp(0, p.duration.inSeconds)
              .toInt(),
        ),
      ),
      decreasedValue: mediaTime(
        Duration(seconds: math.max(0, p.position.inSeconds - 10)),
      ),
      onIncrease: () => p.seek(p.position + const Duration(seconds: 10)),
      onDecrease: () => p.seek(p.position - const Duration(seconds: 10)),
      child: GestureDetector(
        onTapUp: (d) => seek(d.localPosition),
        onHorizontalDragEnd: (d) {
          final v = d.primaryVelocity ?? 0;
          if (v > 160) p.previous();
          if (v < -160) p.next();
        },
        child: SizedBox.square(
          dimension: size,
          child: Stack(
            alignment: Alignment.center,
            children: [
              Container(
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  border: Border.all(color: Colors.white24),
                  gradient: const LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    colors: [
                      Color(0xff373b4d),
                      Color(0xff0a0a13),
                      Color(0xff282d46),
                    ],
                  ),
                  boxShadow: const [
                    BoxShadow(blurRadius: 28, color: Colors.black45),
                  ],
                ),
              ),
              AnimatedScale(
                scale: p.playing ? 1 : .92,
                duration: _motionDuration(context, 320),
                curve: Curves.easeOutCubic,
                child: ClipOval(
                  child: AnimatedSwitcher(
                    duration: _motionDuration(context, 380),
                    transitionBuilder: (child, a) => RotationTransition(
                      turns: Tween<double>(begin: -.045, end: 0).animate(a),
                      child: FadeTransition(opacity: a, child: child),
                    ),
                    child: KeyedSubtree(
                      key: ValueKey((p.sourceId, p.artwork?.path)),
                      child: _SpinningCover(
                        p.playing,
                        _DiscPlayer._cover(p.artwork, size * .745),
                      ),
                    ),
                  ),
                ),
              ),
              RepaintBoundary(
                child: ValueListenableBuilder<Duration>(
                  valueListenable: p.timeline,
                  builder: (context, time, _) => Stack(
                    alignment: Alignment.center,
                    children: [
                      SizedBox.square(
                        dimension: size * .88,
                        child: CircularProgressIndicator(
                          value: p.duration.inMilliseconds == 0
                              ? 0
                              : (time.inMilliseconds /
                                        p.duration.inMilliseconds)
                                    .clamp(0, 1)
                                    .toDouble(),
                          backgroundColor: Colors.white24,
                          color: const Color(0xffc6e8ff),
                          strokeWidth: 2,
                          strokeCap: StrokeCap.round,
                        ),
                      ),
                      Positioned(
                        bottom: 0,
                        child: ColoredBox(
                          color: const Color(0xff161827),
                          child: Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 5),
                            child: Text(
                              mediaTime(time),
                              style: const TextStyle(
                                fontSize: 13,
                                fontFeatures: [FontFeature.tabularFigures()],
                              ),
                            ),
                          ),
                        ),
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

class _SpinningCover extends StatefulWidget {
  const _SpinningCover(this.running, this.child);
  final bool running;
  final Widget child;
  @override
  State<_SpinningCover> createState() => _SpinningCoverState();
}

class _SpinningCoverState extends State<_SpinningCover>
    with SingleTickerProviderStateMixin {
  late final AnimationController spin = AnimationController(
    vsync: this,
    duration: const Duration(seconds: 32),
  );
  void sync() {
    if (widget.running && _motionDuration(context, 1) != Duration.zero) {
      if (!spin.isAnimating) spin.repeat();
    } else {
      spin.stop();
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    sync();
  }

  @override
  void didUpdateWidget(_SpinningCover oldWidget) {
    super.didUpdateWidget(oldWidget);
    sync();
  }

  @override
  void dispose() {
    spin.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => RotationTransition(
    turns: spin,
    child: RepaintBoundary(child: widget.child),
  );
}
