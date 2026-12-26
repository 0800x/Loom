import 'package:flutter/material.dart';
import 'package:loom_models/loom_models.dart';
import 'package:loom_crypto_bridge/loom_crypto_bridge.dart';
import 'package:loom_design/loom_design.dart';

import '../../../app/loom_strings.dart';
import '../../messaging/application/messaging_session_controller.dart';

class GlobalSearchScreen extends StatefulWidget {
  const GlobalSearchScreen({super.key, required this.messaging});

  final LoomMessagingSessionController messaging;

  @override
  State<GlobalSearchScreen> createState() => _GlobalSearchScreenState();
}

class _GlobalSearchScreenState extends State<GlobalSearchScreen> {
  final TextEditingController _query = TextEditingController();
  String _value = '';

  @override
  void dispose() {
    _query.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final locked = LoomAppLock.instance.locked;
    final enabled = widget.messaging.searchEnabled;
    final results = locked || !enabled || _value.trim().isEmpty
        ? <({LoomMessageRecord record, String body})>[]
        : widget.messaging.searchLocalMessages(_value);
    final localizations = MaterialLocalizations.of(context);

    return Scaffold(
      appBar: AppBar(
        title: Text(tr(context, 'Search messages', 'جستجوی پیام‌ها')),
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
            child: TextField(
              controller: _query,
              autofocus: true,
              textInputAction: TextInputAction.search,
              onChanged: (value) => setState(() => _value = value),
              decoration: InputDecoration(
                prefixIcon: const Icon(LoomIcons.search_rounded),
                hintText: tr(
                  context,
                  'Search messages on this device',
                  'جستجو در پیام‌های این دستگاه',
                ),
                suffixIcon: IconButton(
                  tooltip: tr(context, 'Clear search', 'پاک کردن جستجو'),
                  onPressed: () {
                    _query.clear();
                    setState(() => _value = '');
                  },
                  icon: const Icon(LoomIcons.close),
                ),
                border: const OutlineInputBorder(),
              ),
            ),
          ),
          if (locked)
            Padding(
              padding: const EdgeInsets.all(24),
              child: Text(
                tr(
                  context,
                  'Unlock Loom to search local messages.',
                  'برای جستجوی پیام‌های محلی، Loom را باز کنید.',
                ),
              ),
            )
          else if (!enabled)
            Padding(
              padding: const EdgeInsets.all(24),
              child: Text(
                tr(
                  context,
                  'Enable local message search in Privacy settings.',
                  'جستجوی محلی پیام‌ها را در تنظیمات حریم خصوصی فعال کنید.',
                ),
              ),
            )
          else if (_value.trim().isEmpty)
            Padding(
              padding: const EdgeInsets.all(24),
              child: Text(
                tr(
                  context,
                  'Search decrypted messages stored on this device.',
                  'جستجو در پیام‌های رمزگشایی‌شدهٔ ذخیره‌شده روی این دستگاه.',
                ),
              ),
            )
          else if (results.isEmpty)
            Expanded(
              child: Center(
                child: Text(
                  tr(context, 'No matching messages', 'پیامی پیدا نشد'),
                ),
              ),
            )
          else
            Expanded(
              child: ListView.separated(
                keyboardDismissBehavior:
                    ScrollViewKeyboardDismissBehavior.onDrag,
                itemCount: results.length,
                separatorBuilder: (_, __) => const Divider(height: 1),
                itemBuilder: (context, index) {
                  final hit = results[index];
                  final record = hit.record;
                  final when = record.createdAt.toLocal();
                  return ListTile(
                    // Pops with the conversation ID so the shell can open the
                    // thread the hit belongs to.
                    onTap: () => Navigator.pop(context, record.conversationId),
                    title: Text(
                      hit.body,
                      maxLines: 3,
                      overflow: TextOverflow.ellipsis,
                    ),
                    subtitle: Text(
                      '${record.senderAddress} · '
                      '${localizations.formatCompactDate(when)} '
                      '${localizations.formatTimeOfDay(TimeOfDay.fromDateTime(when))}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    leading: const Icon(LoomIcons.chat_bubble_outline_rounded),
                  );
                },
              ),
            ),
        ],
      ),
    );
  }
}
