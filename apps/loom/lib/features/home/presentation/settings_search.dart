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
    final matches = widget.entries
        .where(
          (entry) =>
              entry.$3 != null &&
              normalize(
                '${entry.$2} ${widget.subtitles[entry.$3] ?? ''} ${entry.$3}',
              ).contains(needle),
        )
        .toList();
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
                            child: Text(
                              tr(
                                context,
                                'No matching settings',
                                'تنظیمی پیدا نشد',
                              ),
                              style: TextStyle(color: p.textSecondary),
                            ),
                          )
                        : ListView(
                            key: ValueKey(needle),
                            keyboardDismissBehavior:
                                ScrollViewKeyboardDismissBehavior.onDrag,
                            padding: const EdgeInsets.fromLTRB(16, 6, 16, 32),
                            children: [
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
