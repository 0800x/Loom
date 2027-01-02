import 'dart:io';

import 'package:file_selector/file_selector.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:loom_design/loom_design.dart';

import '../../../app/loom_strings.dart';

const _documents = MethodChannel('loom/documents');

typedef LoomDocument = ({File file, bool owned});

Future<LoomDocument?> pickLoomDocument(BuildContext context, int limit) async {
  if (!Platform.isAndroid) {
    final selected = await openFile();
    return selected == null ? null : (file: File(selected.path), owned: false);
  }
  final choice = await Navigator.push<String>(
    context,
    MaterialPageRoute(builder: (_) => LoomDocumentPicker(limit: limit)),
  );
  if (choice == null) return null;
  if (choice.startsWith('/')) return (file: File(choice), owned: false);
  if (choice != 'import' && choice != 'browse') return null;
  final path = await _documents.invokeMethod<String>(choice, limit);
  return path == null ? null : (file: File(path), owned: true);
}

class LoomDocumentPicker extends StatefulWidget {
  const LoomDocumentPicker({super.key, required this.limit});
  final int limit;

  @override
  State<LoomDocumentPicker> createState() => _LoomDocumentPickerState();
}

class _LoomDocumentPickerState extends State<LoomDocumentPicker> {
  String? root;
  String? current;
  String query = '';
  bool shared = false;
  bool loading = true;
  int generation = 0;
  List<FileSystemEntity> entries = [];

  @override
  void initState() {
    super.initState();
    _documents.setMethodCallHandler((_) => _refreshShare());
    _start();
  }

  @override
  void dispose() {
    generation++;
    _documents.setMethodCallHandler(null);
    super.dispose();
  }

  Future<void> _refreshShare() async {
    try {
      final ready = await _documents.invokeMethod<bool>('available');
      if (mounted) setState(() => shared = ready == true);
    } on PlatformException {
      if (mounted) setState(() => shared = false);
    }
  }

  Future<void> _start() async {
    await _refreshShare();
    try {
      root = await _documents.invokeMethod<String>('root');
      if (mounted && root != null) await _list(root!);
    } finally {
      if (mounted && current == null) setState(() => loading = false);
    }
  }

  String _name(FileSystemEntity entry) => entry.path.split('/').last;

  Future<void> _list(String path) async {
    final ticket = ++generation;
    setState(() {
      current = path;
      loading = true;
      query = '';
      entries = [];
    });
    final items = <FileSystemEntity>[];
    try {
      await for (final entry in Directory(path).list(followLinks: false)) {
        if (ticket != generation) return;
        if (entry is! File && entry is! Directory) continue;
        final name = _name(entry);
        if (name.startsWith('.') || (path == root && name == 'Android')) {
          continue;
        }
        items.add(entry);
      }
    } on FileSystemException {
      // Scoped storage may expose only a subset of shared files.
    }
    if (!mounted || ticket != generation) return;
    items.sort((a, b) {
      if ((a is Directory) != (b is Directory)) return a is Directory ? -1 : 1;
      return _name(a).toLowerCase().compareTo(_name(b).toLowerCase());
    });
    setState(() {
      loading = false;
      entries = items;
    });
  }

  Future<void> _open(FileSystemEntity item) async {
    if (item is Directory) return _list(item.path);
    final ticket = generation;
    var tooLarge = false;
    try {
      final file = File(item.path);
      final size = await file.length();
      tooLarge = size > widget.limit;
      if (size > 0 &&
          !tooLarge &&
          await file.resolveSymbolicLinks() == file.path) {
        final handle = await file.open();
        await handle.close();
        if (mounted &&
            ticket == generation &&
            ModalRoute.of(context)!.isCurrent) {
          Navigator.pop(context, file.path);
        }
        return;
      }
    } on FileSystemException {
      // The file may have moved or become inaccessible.
    }
    if (!mounted || ticket != generation) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          tooLarge
              ? tr(
                  context,
                  'File exceeds the node limit',
                  'حجم فایل بیشتر از سقف نود است',
                )
              : tr(
                  context,
                  'Cannot read this file',
                  'خواندن این فایل ممکن نیست',
                ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final files = entries
        .where((e) => _name(e).toLowerCase().contains(query))
        .toList();
    final nested = current != null && current != root;
    return PopScope<String>(
      canPop: !nested,
      onPopInvokedWithResult: (popped, _) {
        if (!popped && nested) _list(Directory(current!).parent.path);
      },
      child: Scaffold(
        appBar: AppBar(
          title: Text(
            nested ? current!.split('/').last : tr(context, 'Files', 'فایل‌ها'),
          ),
        ),
        body: SafeArea(
          child: Column(
            children: [
              if (shared)
                ListTile(
                  leading: const Icon(LoomIcons.attachment),
                  title: Text(tr(context, 'Shared file', 'فایل اشتراکی')),
                  onTap: () => Navigator.pop(context, 'import'),
                  trailing: IconButton(
                    icon: const Icon(LoomIcons.close),
                    tooltip: tr(context, 'Discard', 'حذف'),
                    onPressed: () async {
                      await _documents.invokeMethod<void>('discard');
                      await _refreshShare();
                    },
                  ),
                ),
              ListTile(
                leading: const Icon(LoomIcons.folder_open),
                title: Text(
                  tr(context, 'Android file picker', 'فایل‌منیجر اندروید'),
                ),
                subtitle: Text(
                  tr(
                    context,
                    'For other files, share to Loom from another app.',
                    'برای فایل‌های دیگر از برنامهٔ مبدأ اشتراک‌گذاری با لوم را بزنید.',
                  ),
                ),
                onTap: () => Navigator.pop(context, 'browse'),
              ),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: TextField(
                  key: ValueKey(current),
                  decoration: InputDecoration(
                    prefixIcon: const Icon(LoomIcons.search_rounded),
                    hintText: tr(
                      context,
                      'Search this folder',
                      'جستجو در این پوشه',
                    ),
                  ),
                  onChanged: (value) =>
                      setState(() => query = value.toLowerCase()),
                ),
              ),
              Expanded(
                child: loading
                    ? const Center(child: CircularProgressIndicator())
                    : files.isEmpty
                    ? Center(
                        child: Text(
                          tr(
                            context,
                            'No visible files',
                            'فایل قابل‌نمایشی نیست',
                          ),
                        ),
                      )
                    : ListView.builder(
                        itemCount: files.length,
                        itemBuilder: (_, index) {
                          final item = files[index];
                          return ListTile(
                            leading: Icon(
                              item is Directory
                                  ? LoomIcons.folder_outlined
                                  : LoomIcons.insert_drive_file_outlined,
                            ),
                            title: Text(
                              _name(item),
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                            ),
                            onTap: () => _open(item),
                          );
                        },
                      ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
