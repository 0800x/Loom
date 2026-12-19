part of 'messenger_shell.dart';

Future<void> _searchSettings(
  BuildContext context,
  List<(IconData, String, String?)> entries,
  Map<String, String> subtitles,
) async {
  final route = await showSearch<String>(
    context: context,
    delegate: _SettingsSearchDelegate(
      entries,
      subtitles,
      tr(context, 'Search settings', 'جستجوی تنظیمات'),
    ),
  );
  if (!context.mounted || route == null || route.isEmpty) return;
  await Navigator.pushNamed(context, route);
}

class _SettingsSearchDelegate extends SearchDelegate<String> {
  _SettingsSearchDelegate(this.entries, this.subtitles, String label)
    : super(searchFieldLabel: label);

  final Map<String, String> subtitles;
  final List<(IconData, String, String?)> entries;

  @override
  List<Widget> buildActions(BuildContext context) => [
    if (query.isNotEmpty)
      IconButton(
        tooltip: tr(context, 'Clear search', 'پاک کردن جستجو'),
        icon: const Icon(LoomIcons.close_rounded),
        onPressed: () => query = '',
      ),
  ];

  @override
  Widget buildLeading(BuildContext context) => IconButton(
    tooltip: MaterialLocalizations.of(context).backButtonTooltip,
    icon: const Icon(LoomIcons.arrow_back_rounded),
    onPressed: () => close(context, ''),
  );

  @override
  Widget buildResults(BuildContext context) => _results(context);

  @override
  Widget buildSuggestions(BuildContext context) => _results(context);

  Widget _results(BuildContext context) {
    String normalize(String value) => value
        .toLowerCase()
        .replaceAll('ي', 'ی')
        .replaceAll('ك', 'ک')
        .replaceAll(RegExp(r'[\s‌]+'), '');
    final needle = normalize(query);
    final matches = entries
        .where(
          (entry) =>
              entry.$3 != null &&
              normalize(
                '${entry.$2} ${subtitles[entry.$3] ?? ''} ${entry.$3}',
              ).contains(needle),
        )
        .toList(growable: false);
    if (matches.isEmpty) {
      return Center(
        child: Text(tr(context, 'No matching settings', 'تنظیمی پیدا نشد')),
      );
    }
    return ListView.builder(
      keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
      itemCount: matches.length,
      itemBuilder: (context, index) {
        final entry = matches[index];
        return ListTile(
          leading: Icon(entry.$1),
          title: Text(entry.$2),
          subtitle: subtitles[entry.$3] == null
              ? null
              : Text(subtitles[entry.$3]!),
          onTap: () => close(context, entry.$3!),
        );
      },
    );
  }
}
