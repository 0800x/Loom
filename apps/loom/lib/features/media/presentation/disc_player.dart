part of 'playback_host.dart';

class _DiscPlayer extends StatelessWidget {
  const _DiscPlayer(this.p, this.queue, this.playlists, this.save);
  final LoomPlaybackController p;
  final VoidCallback queue, playlists, save;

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
        data: ThemeData.dark(useMaterial3: true).copyWith(
          iconTheme: const IconThemeData(color: Colors.white),
          textButtonTheme: TextButtonThemeData(
            style: TextButton.styleFrom(foregroundColor: Colors.white),
          ),
        ),
        child: Scaffold(
          backgroundColor: const Color(0xff05060d),
          body: DecoratedBox(
            decoration: const BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [
                  Color(0xff060812),
                  Color(0xff020205),
                  Color(0xff20223f),
                  Color(0xff11162c),
                ],
                stops: [0, .36, .78, 1],
              ),
            ),
            child: SafeArea(
              child: ListenableBuilder(
                listenable: p,
                builder: (context, _) => LayoutBuilder(
                  builder: (context, bounds) {
                    final wide = bounds.maxWidth >= 760;
                    final size = math.min(
                      bounds.maxWidth * (wide ? .39 : .82),
                      (bounds.maxHeight * .39).clamp(130.0, 378.0).toDouble(),
                    );
                    final tracks = p.queue;
                    final next = tracks
                        .skip(tracks.indexWhere((v) => v.id == p.sourceId) + 1)
                        .take(6);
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
                            const Spacer(),
                            if (wide) ...[
                              Text(
                                tr(context, 'Music player', 'پخش موسیقی'),
                                style: const TextStyle(
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                              const Spacer(),
                            ],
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
                            top: 8,
                            bottom: 18,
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
                                          style: const TextStyle(
                                            fontSize: 29,
                                            height: 1.2,
                                            letterSpacing: -.8,
                                            fontWeight: FontWeight.w300,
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
                        _Disc(playback: p, size: size),
                        if (p.error != null)
                          Text(
                            tr(
                              context,
                              'Playback unavailable',
                              'پخش در دسترس نیست',
                            ),
                          ),
                        SizedBox(height: bounds.maxHeight < 610 ? 12 : 28),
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
                    final songs = Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const SizedBox(height: 12),
                        Row(
                          children: [
                            const SizedBox(width: 12),
                            Expanded(
                              child: Text(
                                tr(
                                  context,
                                  wide ? 'Up next' : 'Next Songs',
                                  'آهنگ‌های بعدی',
                                ),
                                style: const TextStyle(fontSize: 19),
                              ),
                            ),
                            TextButton(
                              onPressed: queue,
                              child: Text(
                                '${tr(context, 'Queue', 'صف پخش')} · ${tracks.length}',
                              ),
                            ),
                          ],
                        ),
                        for (final t in next)
                          ListTile(
                            onTap: () => p.playTrack(t.id),
                            leading: ClipRRect(
                              borderRadius: BorderRadius.circular(13),
                              child: _cover(t.artwork, 48),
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
                            ),
                            trailing: const Icon(LoomIcons.play_arrow_rounded),
                          ),
                        TextButton.icon(
                          onPressed: playlists,
                          icon: const Icon(LoomIcons.playlist_play_rounded),
                          label: Text(tr(context, 'Playlists', 'پلی‌لیست‌ها')),
                        ),
                        _PlaybackVolumeControl(playback: p),
                      ],
                    );
                    return SingleChildScrollView(
                      padding: const EdgeInsets.fromLTRB(12, 6, 12, 24),
                      child: Center(
                        child: ConstrainedBox(
                          constraints: BoxConstraints(
                            maxWidth: wide ? 980 : 480,
                          ),
                          child: wide
                              ? Row(
                                  children: [
                                    Expanded(child: detail),
                                    const SizedBox(width: 32),
                                    Expanded(child: songs),
                                  ],
                                )
                              : Column(children: [detail, songs]),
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
                      child: _DiscPlayer._cover(p.artwork, size * .745),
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
