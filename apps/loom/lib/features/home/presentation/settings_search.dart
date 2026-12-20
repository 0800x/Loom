part of 'messenger_shell.dart';

Future<void> _searchSettings(
  BuildContext context,
  List<(IconData, String, String?)> entries,
  Map<String, String> subtitles,
) async {
  final route = await Navigator.of(context).push<String>(
    MaterialPageRoute<String>(
      builder: (_) => _SettingsFinder(entries, subtitles),
    ),
  );
  if (!context.mounted || route == null || route.isEmpty) return;
  await Navigator.pushNamed(context, route);
}

class _SettingsFinder extends StatefulWidget {
  const _SettingsFinder(this.entries, this.subtitles);
  final Map<String, String> subtitles;
  final List<(IconData, String, String?)> entries;
  @override
  State<_SettingsFinder> createState() => _SettingsFinderState();
}

class _SettingsFinderState extends State<_SettingsFinder> {
  final field = TextEditingController();
  final focus = FocusNode();
  @override
  void dispose() {
    field.dispose();
    focus.dispose();
    super.dispose();
  }

  String normalize(String value) => value
      .toLowerCase()
      .replaceAll('ي', 'ی')
      .replaceAll('ك', 'ک')
      .replaceAll(RegExp(r'[\s‌]+'), '');
  @override
  Widget build(BuildContext context) {
    final needle = normalize(field.text);
    final words = field.text.trim().split(RegExp(r'\s+')).map(normalize);
    final matches = widget.entries.where((entry) {
      if (entry.$3 == null) return false;
      final haystack = normalize(
        '${entry.$2} ${widget.subtitles[entry.$3] ?? ''} ${entry.$3}',
      );
      return haystack.contains(needle) || words.every(haystack.contains);
    }).toList();
    matches.sort((a, b) {
      final left = normalize(a.$2).startsWith(needle),
          right = normalize(b.$2).startsWith(needle);
      if (left == right) {
        return widget.entries.indexOf(a).compareTo(widget.entries.indexOf(b));
      }
      return left ? -1 : 1;
    });
    final p = context.loom;
    return LoomSettingsBackdrop(
      child: Scaffold(
        backgroundColor: Colors.transparent,
        body: SafeArea(
          child: Align(
            alignment: Alignment.topCenter,
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 620),
              child: Column(
                children: [
                  Padding(
                    padding: const EdgeInsets.fromLTRB(12, 8, 16, 12),
                    child: Row(
                      children: [
                        const LoomGlassSurface(
                          radius: 26,
                          liveBackdrop: true,
                          child: BackButton(),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: LoomGlassSurface(
                            radius: 28,
                            liveBackdrop: true,
                            child: TextField(
                              autofocus: true,
                              controller: field,
                              focusNode: focus,
                              textInputAction: TextInputAction.search,
                              onChanged: (_) => setState(() {}),
                              onSubmitted: (_) {
                                if (matches.length == 1) {
                                  Navigator.of(context).pop(matches.single.$3);
                                }
                              },
                              decoration: InputDecoration(
                                border: InputBorder.none,
                                enabledBorder: InputBorder.none,
                                focusedBorder: InputBorder.none,
                                filled: false,
                                contentPadding: const EdgeInsets.symmetric(
                                  vertical: 14,
                                ),
                                prefixIcon: Icon(
                                  LoomIcons.search_rounded,
                                  color: p.textMuted,
                                ),
                                hintText: tr(
                                  context,
                                  'Search settings',
                                  'جستجوی تنظیمات',
                                ),
                                suffixIcon: field.text.isEmpty
                                    ? null
                                    : IconButton(
                                        tooltip: tr(
                                          context,
                                          'Clear search',
                                          'پاک کردن جستجو',
                                        ),
                                        icon: const Icon(
                                          LoomIcons.close_rounded,
                                        ),
                                        onPressed: () {
                                          field.clear();
                                          focus.requestFocus();
                                          setState(() {});
                                        },
                                      ),
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  Expanded(
                    child: matches.isEmpty
                        ? Center(
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(
                                  LoomIcons.search_rounded,
                                  size: 40,
                                  color: p.textMuted,
                                ),
                                const SizedBox(height: 10),
                                Text(
                                  tr(
                                    context,
                                    'No matching settings',
                                    'تنظیمی پیدا نشد',
                                  ),
                                  style: TextStyle(color: p.textSecondary),
                                ),
                                TextButton(
                                  onPressed: () {
                                    field.clear();
                                    focus.requestFocus();
                                    setState(() {});
                                  },
                                  child: Text(
                                    tr(
                                      context,
                                      'Clear search',
                                      'پاک کردن جستجو',
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          )
                        : ListView(
                            key: ValueKey(needle),
                            keyboardDismissBehavior:
                                ScrollViewKeyboardDismissBehavior.onDrag,
                            padding: const EdgeInsets.fromLTRB(16, 6, 16, 32),
                            children: [
                              if (needle.isEmpty) ...[
                                Text(
                                  tr(context, 'Quick access', 'دسترسی سریع'),
                                  style: Theme.of(context).textTheme.labelLarge
                                      ?.copyWith(color: p.textSecondary),
                                ),
                                const SizedBox(height: 10),
                                Wrap(
                                  spacing: 8,
                                  runSpacing: 6,
                                  children: [
                                    for (final item in matches.where(
                                      (e) => const {
                                        '/settings/appearance',
                                        '/settings/privacy',
                                        '/settings/notifications',
                                        '/settings/accounts',
                                      }.contains(e.$3),
                                    ))
                                      ActionChip(
                                        avatar: Icon(
                                          item.$1,
                                          color: p.primary,
                                          size: 18,
                                        ),
                                        label: Text(item.$2),
                                        onPressed: () =>
                                            Navigator.of(context).pop(item.$3),
                                      ),
                                  ],
                                ),
                                const SizedBox(height: 20),
                              ],
                              Text(
                                needle.isEmpty
                                    ? tr(
                                        context,
                                        'All settings',
                                        'همهٔ تنظیمات',
                                      )
                                    : tr(
                                        context,
                                        '${matches.length} results',
                                        '${matches.length} نتیجه',
                                      ),
                                style: Theme.of(context).textTheme.labelLarge
                                    ?.copyWith(color: p.textSecondary),
                              ),
                              const SizedBox(height: 8),
                              LoomSettingsGroup(
                                children: [
                                  for (final item in matches)
                                    LoomSettingsRow(
                                      icon: item.$1,
                                      title: item.$2,
                                      subtitle: widget.subtitles[item.$3],
                                      showDivider: item != matches.last,
                                      onTap: () =>
                                          Navigator.of(context).pop(item.$3),
                                    ),
                                ],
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
