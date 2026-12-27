part of 'messenger_shell.dart';

/// Independent clipped backdrops let the wallpaper breathe between controls.
class _ConversationHeader extends StatelessWidget {
  const _ConversationHeader({
    required this.name,
    required this.searching,
    required this.onCloseSearch,
    required this.onQuery,
    required this.saved,
    required this.avatar,
    required this.onProfile,
    required this.onSearch,
    required this.onMenu,
    this.profileOriginKey,
    this.menuOriginKey,
    this.onBack,
    required this.canCall,
    this.status,
    this.online = false,
    this.conversation,
    this.archived = false,
  });
  final String name;
  final bool searching;
  final VoidCallback onCloseSearch;
  final ValueChanged<String> onQuery;
  final bool saved, online, canCall;
  final String? status;
  final Widget avatar;
  final VoidCallback? onBack, onProfile, onSearch;
  final Key? profileOriginKey, menuOriginKey;
  final ValueChanged<String> onMenu;
  final models.LoomConversation? conversation;
  final bool archived;

  Widget _glass(Widget child, {bool live = true}) => LoomGlassSurface(
    blur: live,
    shadow: false,
    liveBackdrop: live,
    radius: 32,
    child: ConstrainedBox(
      constraints: const BoxConstraints(minHeight: 52),
      child: Center(widthFactor: 1, child: child),
    ),
  );

  @override
  Widget build(BuildContext context) => TweenAnimationBuilder<double>(
    tween: Tween(begin: 0, end: searching ? 1 : 0),
    duration: LoomAccessibility.fromContext(context).reduceMotion
        ? Duration.zero
        : const Duration(milliseconds: 280),
    curve: Curves.easeInOutCubic,
    builder: (context, t, _) {
      Widget edge(Widget child) => t == 1
          ? const SizedBox.shrink()
          : ClipRect(
              child: Align(
                widthFactor: 1 - t,
                child: IgnorePointer(
                  ignoring: searching,
                  child: Opacity(opacity: 1 - t, child: child),
                ),
              ),
            );
      return Row(
        children: [
          if (onBack != null)
            edge(
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  _glass(
                    SizedBox.square(
                      dimension: 52,
                      child: LoomPressable(
                        child: IconButton(
                          onPressed: onBack,
                          tooltip: MaterialLocalizations.of(
                            context,
                          ).backButtonTooltip,
                          icon: const LoomDirectionalIcon(
                            LoomIcons.arrow_back_rounded,
                          ),
                          constraints: const BoxConstraints.tightFor(
                            width: 52,
                            height: 52,
                          ),
                          padding: EdgeInsets.zero,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 6),
                ],
              ),
            ),
          Expanded(
            child: _glass(
              InkWell(
                key: profileOriginKey,
                onTap: searching ? null : onProfile,
                borderRadius: BorderRadius.circular(32),
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 5,
                  ),
                  child: Row(
                    children: [
                      if (saved)
                        Container(
                          width: 36,
                          height: 36,
                          decoration: BoxDecoration(
                            color: context.loom.primary,
                            shape: BoxShape.circle,
                          ),
                          child: Icon(
                            LoomIcons.bookmark_border_rounded,
                            color: context.loom.onPrimary,
                            size: 24,
                          ),
                        )
                      else
                        avatar,
                      const SizedBox(width: 8),
                      Expanded(
                        child: searching && t >= .36
                            ? Opacity(
                                opacity: ((t - .36) / .64)
                                    .clamp(0, 1)
                                    .toDouble(),
                                child: TextField(
                                  key: ValueKey(
                                    'message-search-${conversation?.id ?? "preview"}',
                                  ),
                                  autofocus: true,
                                  textInputAction: TextInputAction.search,
                                  onChanged: onQuery,
                                  decoration: InputDecoration(
                                    isCollapsed: true,
                                    filled: false,
                                    border: InputBorder.none,
                                    enabledBorder: InputBorder.none,
                                    focusedBorder: InputBorder.none,
                                    hintText: tr(
                                      context,
                                      'Search loaded messages',
                                      'جستجو در پیام‌ها',
                                    ),
                                  ),
                                ),
                              )
                            : Opacity(
                                opacity: (1 - t / .36).clamp(0, 1).toDouble(),
                                child: Column(
                                  mainAxisSize: MainAxisSize.min,
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      name,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: Theme.of(context)
                                          .textTheme
                                          .titleSmall
                                          ?.copyWith(
                                            fontWeight: FontWeight.w700,
                                          ),
                                    ),
                                    if (!saved && status != null)
                                      Text(
                                        status!,
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: Theme.of(context)
                                            .textTheme
                                            .labelSmall
                                            ?.copyWith(
                                              color: online
                                                  ? context.loom.primary
                                                  : context.loom.textSecondary,
                                            ),
                                      ),
                                  ],
                                ),
                              ),
                      ),
                      if (t > .36)
                        ClipRect(
                          child: Align(
                            widthFactor: (t - .36) / .64,
                            child: IconButton(
                              tooltip: MaterialLocalizations.of(
                                context,
                              ).closeButtonLabel,
                              onPressed: onCloseSearch,
                              constraints: const BoxConstraints.tightFor(
                                width: 42,
                                height: 36,
                              ),
                              padding: EdgeInsets.zero,
                              icon: const Icon(LoomIcons.close_rounded),
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
              ),
              live: true,
            ),
          ),
          edge(
            Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                const SizedBox(width: 6),
                _glass(
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      IconButton(
                        onPressed: canCall ? () => onMenu("call") : onSearch,
                        tooltip: canCall
                            ? tr(context, 'Audio call', 'تماس صوتی')
                            : tr(context, 'Search messages', 'جستجوی پیام‌ها'),
                        icon: canCall
                            ? const Icon(
                                LoomIcons.call_outlined,
                                key: ValueKey("header-audio-call"),
                              )
                            : const Icon(
                                LoomIcons.search_rounded,
                                key: ValueKey("header-search"),
                              ),
                        constraints: const BoxConstraints(
                          minWidth: 44,
                          minHeight: 52,
                        ),
                      ),
                      _LoomMenuButton(
                        label: tr(context, 'Conversation menu', 'منوی گفتگو'),
                        anchorKey: menuOriginKey,
                        heading: name,
                        onSelected: onMenu,
                        // Intentionally slim: everything else lives in the chat
                        // settings screen so the menu stays glanceable.
                        items: [
                          if (conversation != null)
                            ..._conversationManagementItems(
                              context,
                              conversation!,
                              archived,
                            ).where((entry) => entry.$1 == 'mute'),
                          if (canCall &&
                              conversation?.kind ==
                                  models.LoomConversationKind.group)
                            (
                              'call',
                              LoomIcons.call_outlined,
                              tr(context, 'Group call', 'تماس گروهی'),
                            )
                          else if (canCall) ...[
                            (
                              'call',
                              LoomIcons.call_outlined,
                              tr(context, 'Audio call', 'تماس صوتی'),
                            ),
                            (
                              'video-call',
                              LoomIcons.videocam_outlined,
                              tr(context, 'Video call', 'تماس تصویری'),
                            ),
                          ],
                          (
                            'search',
                            LoomIcons.search_rounded,
                            tr(context, 'Search messages', 'جستجوی پیام‌ها'),
                          ),
                          (
                            'wallpaper',
                            LoomIcons.wallpaper_rounded,
                            tr(context, 'Change wallpaper', 'تغییر پس‌زمینه'),
                          ),
                          (
                            'settings',
                            LoomIcons.settings_outlined,
                            tr(context, 'Chat settings', 'تنظیمات گفتگو'),
                          ),
                          (
                            'details',
                            conversation?.kind ==
                                    models.LoomConversationKind.group
                                ? LoomIcons.groups_outlined
                                : LoomIcons.info_outline_rounded,
                            conversation?.kind ==
                                    models.LoomConversationKind.group
                                ? tr(context, 'Group info', 'اطلاعات گروه')
                                : tr(
                                    context,
                                    'Conversation details',
                                    'جزئیات گفتگو',
                                  ),
                          ),
                          if (conversation != null)
                            ..._conversationManagementItems(
                              context,
                              conversation!,
                              archived,
                            ).where(
                              (entry) =>
                                  entry.$1 == 'clear' || entry.$1 == 'delete',
                            ),
                        ],
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ],
      );
    },
  );
}

class _LoomMenuButton extends StatefulWidget {
  const _LoomMenuButton({
    required this.label,
    this.anchorKey,
    required this.heading,
    required this.items,
    required this.onSelected,
  });
  final String label, heading;
  final Key? anchorKey;
  final List<(String, IconData, String)> items;
  final ValueChanged<String> onSelected;
  @override
  State<_LoomMenuButton> createState() => _LoomMenuButtonState();
}

class _LoomMenuButtonState extends State<_LoomMenuButton>
    with SingleTickerProviderStateMixin {
  final _controller = MenuController();
  final _anchorFocus = FocusNode();
  final _firstFocus = FocusNode();

  /// Drives the staggered row entrance; one clock for the whole menu.
  late final AnimationController _reveal = AnimationController(vsync: this);

  @override
  void dispose() {
    _reveal.dispose();
    _anchorFocus.dispose();
    _firstFocus.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final label = widget.label, heading = widget.heading, items = widget.items;
    final onSelected = widget.onSelected;
    final viewport = MediaQuery.sizeOf(context);
    final insets = MediaQuery.paddingOf(context);
    final maxWidth = (viewport.width - insets.horizontal - 24).clamp(
      160.0,
      274.0,
    );
    final view = View.of(context);
    final keyboard = math.max(
      MediaQuery.viewInsetsOf(context).bottom,
      view.viewInsets.bottom / view.devicePixelRatio,
    );
    final maxHeight = (viewport.height - insets.vertical - keyboard - 24).clamp(
      96.0,
      640.0,
    );
    return MenuAnchor(
      controller: _controller,
      childFocusNode: _anchorFocus,
      onOpen: () {
        _reveal
          ..duration = LoomAccessibility.fromContext(context).reduceMotion
              ? Duration.zero
              : LoomMotion.base
          ..forward(from: 0);
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted && _controller.isOpen) _firstFocus.requestFocus();
        });
      },
      onClose: () {
        if (mounted) _anchorFocus.requestFocus();
      },
      useRootOverlay: true,
      consumeOutsideTap: true,
      menuChildren: [
        LoomGlassSurface(
          strength: LoomGlassStrength.strong,
          radius: 26,
          padding: const EdgeInsets.all(6),
          liveBackdrop: true,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (heading.isNotEmpty)
                LoomMenuStagger(
                  index: 0,
                  animation: _reveal,
                  child: Padding(
                    padding: const EdgeInsets.all(12),
                    child: Text(
                      heading,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: Theme.of(context).textTheme.labelMedium,
                    ),
                  ),
                ),
              for (final (index, item) in items.indexed)
                LoomMenuStagger(
                  index: heading.isNotEmpty ? index + 1 : index,
                  animation: _reveal,
                  child: LoomPressable(
                    child: MenuItemButton(
                      focusNode: index == 0 ? _firstFocus : null,
                      onPressed: () => onSelected(item.$1),
                      style: const ButtonStyle(
                        minimumSize: WidgetStatePropertyAll(
                          Size(0, LoomSizing.minTouch),
                        ),
                      ),
                      leadingIcon: Icon(
                        item.$2,
                        size: 21,
                        color: item.$1 == 'delete'
                            ? context.loom.critical
                            : context.loom.textPrimary,
                      ),
                      child: Text(
                        item.$3,
                        softWrap: true,
                        style: TextStyle(
                          color: item.$1 == 'delete'
                              ? context.loom.critical
                              : context.loom.textPrimary,
                        ),
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ),
      ],
      style: MenuStyle(
        backgroundColor: const WidgetStatePropertyAll(Colors.transparent),
        surfaceTintColor: const WidgetStatePropertyAll(Colors.transparent),
        elevation: const WidgetStatePropertyAll(0.0),
        minimumSize: WidgetStatePropertyAll(
          Size(maxWidth < 220 ? maxWidth : 220, 0),
        ),
        maximumSize: WidgetStatePropertyAll(Size(maxWidth, maxHeight)),
        shape: WidgetStatePropertyAll(
          RoundedRectangleBorder(borderRadius: BorderRadius.circular(26)),
        ),
      ),
      builder: (context, controller, _) => IconButton(
        key: widget.anchorKey,
        tooltip: label,
        focusNode: _anchorFocus,
        icon: AnimatedRotation(
          turns: controller.isOpen ? .125 : 0,
          duration: _motionDuration(context, 160),
          curve: LoomMotion.emphasized,
          child: const Icon(LoomIcons.more_vert_rounded),
        ),
        onPressed: () =>
            controller.isOpen ? controller.close() : controller.open(),
      ),
    );
  }
}
