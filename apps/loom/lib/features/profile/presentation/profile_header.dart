import 'dart:async';

import 'package:loom_design/loom_design.dart';
import 'package:flutter/material.dart';

import '../../../app/loom_strings.dart';
import '../application/local_avatar_store.dart';
import 'own_avatar.dart';

/// Pull past the top edge or tap the avatar to expand its photo. A pinned title
/// replaces the large hero when scrolling through account details.
class LoomProfileHeader extends StatefulWidget {
  const LoomProfileHeader({required this.name, this.identityId, super.key});
  final String name;
  final String? identityId;
  @override
  State<LoomProfileHeader> createState() => _LoomProfileHeaderState();
}

class _LoomProfileHeaderState extends State<LoomProfileHeader> {
  LoomLocalAvatarStore? _store;
  bool _viewing = false;
  bool _expanded = false;
  bool _waiting = false;
  final _avatarOriginKey = GlobalKey();
  @override
  void initState() {
    super.initState();
    _bind();
  }

  @override
  void didUpdateWidget(covariant LoomProfileHeader oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.identityId != widget.identityId) {
      _expanded = false;
      _bind();
    }
  }

  void _bind() {
    _store?.removeListener(_changed);
    _store = widget.identityId == null
        ? null
        : LoomLocalAvatarStore.forIdentity(widget.identityId!);
    _store?.addListener(_changed);
    if (_store != null) {
      unawaited(_store!.load());
    }
  }

  void _changed() {
    if (mounted) {
      setState(() {});
    }
  }

  @override
  void dispose() {
    _store?.removeListener(_changed);
    super.dispose();
  }

  Future<void> _viewPhoto() async {
    if (_viewing || !mounted) {
      return;
    }
    _viewing = true;
    try {
      await showLoomSurface<void>(
        context: context,
        origin: LoomOrigin.of(_avatarOriginKey.currentContext),
        identity: ('profile-photo', widget.identityId ?? widget.name),
        fullscreen: true,
        builder: (_) => Scaffold(
          backgroundColor: Colors.black,
          appBar: LoomGlassAppBar(
            backgroundColor: Colors.black,
            foregroundColor: Colors.white,
            title: Text(widget.name),
          ),
          body: Center(
            child: _store?.photo == null
                ? LoomOwnAvatar(
                    name: widget.name,
                    identityId: widget.identityId,
                    size: 260,
                  )
                : InteractiveViewer(
                    minScale: .8,
                    maxScale: 5,
                    child: Image.memory(_store!.photo!, fit: BoxFit.contain),
                  ),
          ),
        ),
      );
    } finally {
      _viewing = false;
    }
  }

  Future<void> _expand() async {
    // Sliver stretch callbacks run during layout. Wait for that frame to finish
    // before changing the header extent; taps also use this safe path.
    if (_expanded || _waiting) return;
    _waiting = true;
    final id = widget.identityId;
    final position = Scrollable.maybeOf(context)?.position;
    do {
      await WidgetsBinding.instance.endOfFrame;
    } while (mounted &&
        position != null &&
        position.outOfRange &&
        position.isScrollingNotifier.value);
    _waiting = false;
    if (mounted && !_expanded && id == widget.identityId) {
      setState(() => _expanded = true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final photo = _store?.photo;

    final compactHeight =
        300.0 +
        (MediaQuery.textScalerOf(context).scale(28) - 28).clamp(0.0, 28.0) * 3;
    return TweenAnimationBuilder<double>(
      key: ValueKey(widget.identityId),
      tween: Tween(begin: 0, end: _expanded ? 1 : 0),
      duration: LoomAccessibility.fromContext(context).reduceMotion
          ? Duration.zero
          : LoomMotion.base,
      curve: Curves.easeInOutCubic,
      builder: (context, t, _) {
        final cover = photo != null;
        return SliverAppBar(
          pinned: true,
          stretch: true,
          expandedHeight:
              compactHeight +
              t *
                  ((MediaQuery.sizeOf(context).height * .72).clamp(
                        compactHeight + 20,
                        720.0,
                      ) -
                      compactHeight),
          stretchTriggerOffset: 90,
          onStretchTrigger: _expand,
          backgroundColor: context.loom.background,
          surfaceTintColor: Colors.transparent,
          title: Builder(
            builder: (context) {
              final bar = context
                  .dependOnInheritedWidgetOfExactType<
                    FlexibleSpaceBarSettings
                  >();
              final alpha = bar == null
                  ? 1.0
                  : (1 - (bar.currentExtent - bar.minExtent) / 72).clamp(
                      0.0,
                      1.0,
                    );
              return Opacity(
                opacity: alpha,
                child: Text(
                  widget.name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              );
            },
          ),
          actions: [
            if (_expanded)
              IconButton(
                tooltip: tr(context, 'Collapse photo', 'جمع کردن عکس'),
                onPressed: () => setState(() => _expanded = false),
                icon: const Icon(LoomIcons.close_fullscreen_rounded),
              ),
          ],
          flexibleSpace: FlexibleSpaceBar(
            stretchModes: const [],
            background: Material(
              color: context.loom.surface,
              child: Stack(
                fit: StackFit.expand,
                children: [
                  if (cover) ...[
                    LayoutBuilder(
                      builder: (context, bounds) {
                        final start = Rect.fromLTWH(
                          (bounds.maxWidth - 132) / 2,
                          bounds.maxHeight - 240,
                          132,
                          132,
                        );
                        final rect = Rect.lerp(
                          start,
                          Offset.zero & bounds.biggest,
                          t,
                        )!;
                        return Stack(
                          children: [
                            Positioned.fromRect(
                              rect: rect,
                              child: ClipRRect(
                                borderRadius: BorderRadius.circular(
                                  66 * (1 - t),
                                ),
                                child: Image.memory(
                                  photo,
                                  fit: BoxFit.cover,
                                  gaplessPlayback: true,
                                ),
                              ),
                            ),
                          ],
                        );
                      },
                    ),
                    DecoratedBox(
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          begin: Alignment.topCenter,
                          end: Alignment.bottomCenter,
                          colors: [
                            context.loom.background.withValues(alpha: .6 * t),
                            Colors.transparent,
                            Colors.black.withValues(alpha: .8 * t),
                          ],
                          stops: const [0, .45, 1],
                        ),
                      ),
                    ),
                  ],
                  SafeArea(
                    bottom: false,
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 24),
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.end,
                        crossAxisAlignment: CrossAxisAlignment.center,
                        children: [
                          Tooltip(
                            message: _expanded
                                ? tr(context, 'View photo', 'نمایش عکس')
                                : tr(
                                    context,
                                    'Expand profile photo',
                                    'گسترش عکس پروفایل',
                                  ),
                            child: InkWell(
                              key: _avatarOriginKey,
                              onTap: _expanded ? _viewPhoto : _expand,
                              customBorder: const CircleBorder(),
                              child: photo == null
                                  ? LoomOwnAvatar(
                                      name: widget.name,
                                      identityId: widget.identityId,
                                      size: 132 + 48 * t,
                                    )
                                  : SizedBox.square(
                                      dimension: 132 - 80 * t,
                                      child: Stack(
                                        alignment: Alignment.center,
                                        children: [
                                          Opacity(
                                            opacity: t,
                                            child: const CircleAvatar(
                                              backgroundColor: Colors.black45,
                                              child: Icon(
                                                LoomIcons.fullscreen_rounded,
                                                color: Colors.white,
                                              ),
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                            ),
                          ),
                          const SizedBox(height: 18),
                          Text(
                            widget.name,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            textAlign: TextAlign.center,
                            style: Theme.of(context).textTheme.headlineSmall
                                ?.copyWith(
                                  fontWeight: FontWeight.w700,
                                  color: cover
                                      ? Color.lerp(
                                          context.loom.textPrimary,
                                          Colors.white,
                                          t,
                                        )
                                      : null,
                                ),
                          ),
                          const SizedBox(height: 8),
                          Text(
                            tr(context, 'Loom profile', 'پروفایل لوم'),
                            style: Theme.of(context).textTheme.bodySmall
                                ?.copyWith(
                                  color: cover
                                      ? Color.lerp(
                                          context.loom.textSecondary,
                                          Colors.white70,
                                          t,
                                        )
                                      : context.loom.textSecondary,
                                ),
                          ),
                          const SizedBox(height: 24),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}
