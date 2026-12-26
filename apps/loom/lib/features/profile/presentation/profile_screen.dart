import 'dart:async';
import 'package:photo_manager/photo_manager.dart' hide LatLng;
import '../../media/application/media_capabilities.dart';

import 'package:loom_design/loom_design.dart';
import 'package:file_selector/file_selector.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../app/loom_strings.dart';
import '../../../dev/preview_data.dart';
import '../../onboarding/application/onboarding_controller.dart';
import '../application/avatar_photo.dart';
import '../application/local_avatar_store.dart';
import 'profile_common.dart';
import 'profile_header.dart';
import 'own_avatar.dart' show loomAvatarColors;

class ProfileScreen extends StatefulWidget {
  const ProfileScreen({required this.preview, super.key});
  final bool preview;
  @override
  State<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends State<ProfileScreen> {
  LoomLocalAvatarStore? _avatar;
  bool _saving = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final id = widget.preview
        ? null
        : LoomOnboardingScope.of(context).committedIdentity?.identityId;
    final next = id == null ? null : LoomLocalAvatarStore.forIdentity(id);
    if (identical(next, _avatar)) {
      return;
    }
    _avatar?.removeListener(_changed);
    _avatar = next;
    _avatar?.addListener(_changed);
    if (_avatar != null) {
      unawaited(_avatar!.load());
    }
  }

  void _changed() {
    if (mounted) {
      setState(() {});
    }
  }

  @override
  void dispose() {
    _avatar?.removeListener(_changed);
    super.dispose();
  }

  Future<void> _save(Future<void> Function(LoomLocalAvatarStore) action) async {
    final avatar = _avatar;
    if (_saving || avatar == null) {
      return;
    }
    setState(() => _saving = true);
    try {
      await action(avatar);
      if (mounted) {
        unawaited(
          LoomOnboardingScope.of(context).synchronizeProfile(force: true),
        );
      }
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              error is AvatarPhotoTooLarge
                  ? tr(
                      context,
                      'Choose a photo under 8 MB and 40 megapixels.',
                      'عکسی کوچک‌تر از ۸ مگابایت و ۴۰ مگاپیکسل انتخاب کنید.',
                    )
                  : tr(
                      context,
                      'Could not save your changes. Try another photo or check free storage.',
                      'تغییرات ذخیره نشد. عکس دیگری انتخاب کنید یا فضای خالی دستگاه را بررسی کنید.',
                    ),
            ),
          ),
        );
      }
    } finally {
      if (mounted) {
        setState(() => _saving = false);
      }
    }
  }

  Future<void> _choosePhoto() => _save((avatar) async {
    final photo = LoomMediaCapabilities.photoLibrary
        ? await showModalBottomSheet<XFile>(
            context: context,
            isScrollControlled: true,
            useSafeArea: true,
            builder: (_) => const _ProfileLibrary(),
          )
        : await openFile(
            acceptedTypeGroups: const [
              XTypeGroup(
                label: 'Photos',
                extensions: ['jpg', 'jpeg', 'png', 'webp'],
                mimeTypes: ['image/jpeg', 'image/png', 'image/webp'],
                uniformTypeIdentifiers: [
                  'public.jpeg',
                  'public.png',
                  'org.webmproject.webp',
                ],
              ),
            ],
          );
    if (photo == null || !mounted || !identical(avatar, _avatar)) {
      return;
    }
    if (await photo.length() > 8 * 1024 * 1024) {
      throw const AvatarPhotoTooLarge();
    }
    final png = await normalizeAvatarPhoto(await photo.readAsBytes());
    if (!mounted || !identical(avatar, _avatar)) {
      return;
    }
    await avatar.setPhoto(png);
  });

  Future<void> _editName(String current) async {
    final value = await showDialog<String>(
      context: context,
      builder: (_) => _DisplayNameDialog(initial: current),
    );
    if (value != null && mounted) {
      await _save((avatar) => avatar.setDisplayName(value));
    }
  }

  Future<void> _copy(String address) async {
    await Clipboard.setData(ClipboardData(text: address));
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(tr(context, 'Address copied', 'نشانی کپی شد'))),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = context.loom;
    final onboarding = widget.preview ? null : LoomOnboardingScope.of(context);
    final receipt = onboarding?.receipt;
    final identity = onboarding?.committedIdentity;
    final name = widget.preview
        ? LoomPreviewData.profile.name
        : _avatar?.displayName?.isNotEmpty == true
        ? _avatar!.displayName!
        : onboarding?.displayName.trim().isNotEmpty == true
        ? onboarding!.displayName
        : onboarding?.username.trim().isNotEmpty == true
        ? onboarding!.username
        : tr(context, 'My profile', 'پروفایل من');
    final address = widget.preview
        ? LoomPreviewData.profile.address
        : receipt?.address;
    final username = widget.preview
        ? LoomPreviewData.profile.username
        : onboarding?.username.isNotEmpty == true
        ? '@${onboarding!.username}'
        : '—';
    final homeNode = widget.preview
        ? LoomPreviewData.profile.homeNode
        : receipt?.homeNode ?? '—';
    final fingerprint = widget.preview
        ? LoomPreviewData.profile.fingerprint
        : identity?.fingerprint ?? '—';
    final canEdit = _avatar != null && !_saving;
    final syncLabel = _avatar?.syncing == true
        ? tr(context, 'Syncing profile…', 'در حال همگام‌سازی پروفایل…')
        : _avatar?.pendingUpload == true
        ? tr(
            context,
            'Saved here · waiting to sync',
            'ذخیره شد · در انتظار همگام‌سازی',
          )
        : _avatar?.revision != null
        ? tr(context, 'Profile synced', 'پروفایل همگام‌شده')
        : tr(context, 'Public profile', 'پروفایل عمومی');
    return Scaffold(
      body: CustomScrollView(
        key: const ValueKey('profile-scroll'),
        physics: const BouncingScrollPhysics(
          parent: AlwaysScrollableScrollPhysics(),
        ),
        slivers: [
          LoomProfileHeader(
            name: name,
            identityId: identity?.identityId,
            quickActions: ProfileActionRow(
              children: [
                ProfileQuickAction(
                  icon: LoomIcons.add_a_photo_outlined,
                  label: tr(
                    context,
                    _avatar?.photo == null ? 'Set photo' : 'New photo',
                    _avatar?.photo == null ? 'انتخاب عکس' : 'عکس جدید',
                  ),
                  enabled: canEdit,
                  onTap: _choosePhoto,
                ),
                ProfileQuickAction(
                  icon: LoomIcons.edit_outlined,
                  label: tr(context, 'Edit', 'ویرایش'),
                  enabled: canEdit,
                  onTap: () => _editName(name),
                ),
                ProfileQuickAction(
                  icon: LoomIcons.qr_code_rounded,
                  label: tr(context, 'My QR', 'کد QR من'),
                  enabled: !widget.preview && receipt != null,
                  onTap: () => Navigator.pushNamed(context, '/profile-qr'),
                ),
              ],
            ),
          ),
          SliverPadding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
            sliver: SliverList.list(
              children: [
                if (widget.preview || identity == null)
                  Padding(
                    padding: const EdgeInsets.fromLTRB(6, 2, 6, 4),
                    child: Text(
                      tr(
                        context,
                        widget.preview
                            ? 'Design preview only · changes stay on this device.'
                            : 'Sign in to personalize your profile.',
                        widget.preview
                            ? 'پیش‌نمایش طراحی · تغییرات روی همین دستگاه می‌مانند.'
                            : 'برای شخصی‌سازی پروفایل وارد حساب شوید.',
                      ),
                      style: Theme.of(context).textTheme.bodySmall?.copyWith(
                        color: context.loom.textSecondary,
                      ),
                    ),
                  ),
                ProfileSection(
                  title: tr(context, 'Account', 'حساب کاربری'),
                  children: [
                    ProfileInfoRow(
                      icon: LoomIcons.person_outline_rounded,
                      label: tr(context, 'Username', 'نام کاربری'),
                      value: username,
                    ),
                    if (address != null)
                      ProfileInfoRow(
                        icon: LoomIcons.link_outlined,
                        label: tr(context, 'Loom address', 'نشانی لوم'),
                        value: address,
                        iconColor: p.primary,
                        trailing: IconButton(
                          tooltip: tr(context, 'Copy address', 'کپی نشانی'),
                          onPressed: () => _copy(address),
                          icon: const Icon(LoomIcons.copy_outlined, size: 20),
                        ),
                        onTap: () => _copy(address),
                      ),
                    ProfileInfoRow(
                      icon: LoomIcons.wifi_tethering_rounded,
                      label: tr(context, 'Home Node', 'سرور حساب'),
                      value: homeNode,
                      showDivider: false,
                    ),
                  ],
                ),
                // Sync state is a single quiet line with a retry action; it
                // never blocks the information above it.
                Padding(
                  padding: const EdgeInsets.fromLTRB(6, 10, 6, 0),
                  child: Row(
                    children: [
                      Icon(
                        _avatar?.syncError != null
                            ? LoomIcons.error_outline_rounded
                            : _avatar?.pendingUpload == true
                            ? LoomIcons.schedule_rounded
                            : LoomIcons.check_circle_rounded,
                        size: 15,
                        color: _avatar?.syncError != null
                            ? p.critical
                            : _avatar?.pendingUpload == true
                            ? p.warning
                            : p.textMuted,
                      ),
                      const SizedBox(width: 6),
                      Expanded(
                        child: Text(
                          syncLabel,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: Theme.of(context).textTheme.labelMedium
                              ?.copyWith(
                                color: _avatar?.syncError != null
                                    ? p.critical
                                    : _avatar?.pendingUpload == true
                                    ? p.warning
                                    : p.textSecondary,
                              ),
                        ),
                      ),
                      if (_avatar?.pendingUpload == true ||
                          _avatar?.syncError != null)
                        TextButton(
                          onPressed: _avatar?.syncing == true
                              ? null
                              : () => unawaited(
                                  onboarding!.synchronizeProfile(force: true),
                                ),
                          child: Text(tr(context, 'Retry', 'تلاش دوباره')),
                        ),
                    ],
                  ),
                ),
                ProfileSection(
                  title: tr(context, 'Photo & avatar', 'عکس و آواتار'),
                  children: [
                    Padding(
                      padding: const EdgeInsets.all(16),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Expanded(
                                child: Text(
                                  tr(
                                    context,
                                    'Your photo, name and avatar color sync with your Home Node and are visible to people who know your Loom address.',
                                    'عکس، نام و رنگ آواتار با سرور شما همگام می‌شوند و افرادی که نشانی لوم شما را دارند آن‌ها را می‌بینند.',
                                  ),
                                  style: Theme.of(context).textTheme.bodySmall
                                      ?.copyWith(color: p.textSecondary),
                                ),
                              ),
                              if (_avatar?.photo != null)
                                TextButton(
                                  onPressed: canEdit
                                      ? () => _save(
                                          (avatar) => avatar.removePhoto(),
                                        )
                                      : null,
                                  child: Text(
                                    tr(
                                      context,
                                      'Use initials',
                                      'نمایش حروف نام',
                                    ),
                                  ),
                                ),
                            ],
                          ),
                          const SizedBox(height: 8),
                          Text(
                            tr(context, 'Initials color', 'رنگ حروف نام'),
                            style: Theme.of(context).textTheme.labelMedium,
                          ),
                          const SizedBox(height: 8),
                          Wrap(
                            spacing: 6,
                            runSpacing: 6,
                            children: [
                              for (var i = 0; i < loomAvatarColors.length; i++)
                                Semantics(
                                  selected: _avatar?.colorIndex == i,
                                  label: _colorLabel(context, i),
                                  child: Tooltip(
                                    message: _colorLabel(context, i),
                                    child: SizedBox.square(
                                      dimension: 44,
                                      child: IconButton(
                                        onPressed: canEdit
                                            ? () => _save(
                                                (avatar) => avatar.setColor(i),
                                              )
                                            : null,
                                        style: IconButton.styleFrom(
                                          backgroundColor: loomAvatarColors[i],
                                          foregroundColor: Colors.white,
                                          disabledBackgroundColor:
                                              loomAvatarColors[i].withValues(
                                                alpha: .4,
                                              ),
                                        ),
                                        icon: Icon(
                                          _avatar?.colorIndex == i
                                              ? LoomIcons.check_rounded
                                              : LoomIcons.circle_outlined,
                                          size: 20,
                                        ),
                                      ),
                                    ),
                                  ),
                                ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                ProfileSection(
                  title: tr(
                    context,
                    'Security & personalization',
                    'امنیت و شخصی‌سازی',
                  ),
                  children: [
                    LoomSettingsRow(
                      icon: LoomIcons.fingerprint_rounded,
                      title: tr(
                        context,
                        'Identity & devices',
                        'هویت و دستگاه‌ها',
                      ),
                      subtitle: tr(
                        context,
                        'Review your identity and signed-in devices',
                        'بررسی هویت و دستگاه‌های واردشده',
                      ),
                      onTap: () => Navigator.pushNamed(context, '/security'),
                    ),
                    LoomSettingsRow(
                      icon: LoomIcons.palette_outlined,
                      title: tr(context, 'Appearance', 'ظاهر'),
                      subtitle: tr(
                        context,
                        'Theme & Liquid Glass',
                        'پوسته و شیشه',
                      ),
                      onTap: () =>
                          Navigator.pushNamed(context, '/settings/appearance'),
                    ),
                    LoomSettingsRow(
                      icon: LoomIcons.notifications_none_rounded,
                      title: tr(context, 'Notifications', 'اعلان‌ها'),
                      onTap: () => Navigator.pushNamed(
                        context,
                        '/settings/notifications',
                      ),
                      showDivider: false,
                    ),
                  ],
                ),
                ProfileSection(
                  title: tr(context, 'Identity details', 'جزئیات هویت'),
                  children: [
                    ProfileIdentityValue(
                      label: tr(
                        context,
                        'Identity fingerprint',
                        'اثر انگشت هویت',
                      ),
                      value: fingerprint,
                      showDivider: false,
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

String _colorLabel(BuildContext context, int index) => tr(
  context,
  const [
    'Ocean',
    'Violet',
    'Jade',
    'Coral',
    'Amber',
    'Slate',
    'Pine',
    'Lagoon',
  ][index],
  const [
    'اقیانوسی',
    'بنفش',
    'یشمی',
    'مرجانی',
    'کهربایی',
    'خاکستری آبی',
    'صنوبری',
    'لاگونی',
  ][index],
);

class _DisplayNameDialog extends StatefulWidget {
  const _DisplayNameDialog({required this.initial});
  final String initial;
  @override
  State<_DisplayNameDialog> createState() => _DisplayNameDialogState();
}

class _DisplayNameDialogState extends State<_DisplayNameDialog> {
  late final _text = TextEditingController(text: widget.initial);
  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  void _submit() {
    final name = _text.text.trim();
    if (name.isNotEmpty &&
        name.length <= 80 &&
        !RegExp(r'[\x00-\x1f\x7f]').hasMatch(name)) {
      Navigator.pop(context, name);
    }
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: Text(tr(context, 'Display name', 'نام نمایشی')),
    content: TextField(
      controller: _text,
      autofocus: true,
      maxLength: 80,
      textCapitalization: TextCapitalization.words,
      textInputAction: TextInputAction.done,
      onSubmitted: (_) => _submit(),
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.pop(context),
        child: Text(tr(context, 'Cancel', 'لغو')),
      ),
      FilledButton(
        onPressed: _submit,
        child: Text(tr(context, 'Save', 'ذخیره')),
      ),
    ],
  );
}

class _ProfileLibrary extends StatefulWidget {
  const _ProfileLibrary();
  @override
  State<_ProfileLibrary> createState() => _ProfileLibraryState();
}

class _ProfileLibraryState extends State<_ProfileLibrary> {
  List<AssetPathEntity> albums = [];
  AssetPathEntity? album;
  final images = <AssetEntity>[];
  bool busy = false, more = true, denied = false, failed = false;
  AssetEntity? preview;
  int page = 0;
  @override
  void initState() {
    super.initState();
    unawaited(load(reset: true));
  }

  Future<void> load({bool reset = false}) async {
    if (busy) return;
    setState(() {
      busy = true;
      failed = false;
    });
    try {
      if (reset) {
        final access = await PhotoManager.requestPermissionExtend();
        if (!mounted) return;
        denied = !access.hasAccess;
        if (denied) {
          images.clear();
          albums = [];
          album = null;
          return;
        }
        albums = await PhotoManager.getAssetPathList(type: RequestType.image);
        if (!mounted) return;
        album = albums.where((a) => a.isAll).firstOrNull ?? albums.firstOrNull;
        page = 0;
        images.clear();
      }
      if (album == null) {
        more = false;
        return;
      }
      final result = await album!.getAssetListPaged(page: page, size: 60);
      if (!mounted) return;
      images.addAll(result);
      page++;
      more = result.length == 60;
    } catch (_) {
      failed = true;
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  Future<void> choose() async {
    if (busy || preview == null) return;
    setState(() => busy = true);
    try {
      final file = await preview!.file;
      if (file == null) throw StateError('unavailable');
      if (mounted) Navigator.pop(context, XFile(file.path));
    } catch (_) {
      if (mounted) {
        setState(() {
          busy = false;
          preview = null;
          failed = true;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final item = preview;
    return FractionallySizedBox(
      heightFactor: .84,
      child: SafeArea(
        child: Column(
          children: [
            Row(
              children: [
                IconButton(
                  onPressed: busy
                      ? null
                      : () {
                          if (item == null) {
                            Navigator.pop(context);
                          } else {
                            setState(() => preview = null);
                          }
                        },
                  icon: Icon(
                    item == null
                        ? LoomIcons.close_rounded
                        : LoomIcons.arrow_back_rounded,
                  ),
                ),
                Expanded(
                  child: item == null && album != null
                      ? DropdownButtonHideUnderline(
                          child: DropdownButton<AssetPathEntity>(
                            value: album,
                            isExpanded: true,
                            items: [
                              for (final a in albums)
                                DropdownMenuItem(
                                  value: a,
                                  child: Text(
                                    a.name,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                ),
                            ],
                            onChanged: busy
                                ? null
                                : (a) {
                                    if (a == null || a == album) return;
                                    album = a;
                                    images.clear();
                                    page = 0;
                                    unawaited(load());
                                  },
                          ),
                        )
                      : Text(tr(context, 'Profile photo', 'عکس پروفایل')),
                ),
                if (item != null)
                  TextButton(
                    onPressed: busy ? null : choose,
                    child: Text(tr(context, 'Use photo', 'انتخاب عکس')),
                  ),
                const SizedBox(width: 12),
              ],
            ),
            if (busy) const LinearProgressIndicator(),
            if (item != null)
              Expanded(
                child: Center(
                  child: Padding(
                    padding: const EdgeInsets.all(24),
                    child: AspectRatio(
                      aspectRatio: 1,
                      child: ClipOval(child: _PhotoThumbnail(item, size: 768)),
                    ),
                  ),
                ),
              )
            else if (denied || failed || (!busy && images.isEmpty))
              Expanded(
                child: Center(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        denied
                            ? tr(
                                context,
                                'Allow photo access',
                                'دسترسی به عکس‌ها را فعال کنید',
                              )
                            : failed
                            ? tr(
                                context,
                                'Could not load photo',
                                'عکس بارگیری نشد',
                              )
                            : tr(context, 'No photos', 'عکسی نیست'),
                      ),
                      if (denied)
                        TextButton(
                          onPressed: () => PhotoManager.openSetting(),
                          child: Text(tr(context, 'Settings', 'تنظیمات')),
                        ),
                      TextButton(
                        onPressed: () => load(reset: true),
                        child: Text(tr(context, 'Retry', 'تلاش دوباره')),
                      ),
                    ],
                  ),
                ),
              )
            else
              Expanded(
                child: GridView.builder(
                  key: ValueKey(album?.id),
                  padding: const EdgeInsets.all(4),
                  gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
                    maxCrossAxisExtent: 160,
                    mainAxisSpacing: 3,
                    crossAxisSpacing: 3,
                  ),
                  itemCount: images.length + (more && !busy ? 1 : 0),
                  itemBuilder: (context, index) {
                    if (index == images.length) {
                      return TextButton(
                        onPressed: load,
                        child: Text(tr(context, 'More', 'بیشتر')),
                      );
                    }
                    final image = images[index];
                    return InkWell(
                      onTap: busy
                          ? null
                          : () => setState(() => preview = image),
                      child: _PhotoThumbnail(image, key: ValueKey(image.id)),
                    );
                  },
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _PhotoThumbnail extends StatefulWidget {
  const _PhotoThumbnail(this.image, {this.size = 256, super.key});
  final AssetEntity image;
  final int size;
  @override
  State<_PhotoThumbnail> createState() => _PhotoThumbnailState();
}

class _PhotoThumbnailState extends State<_PhotoThumbnail> {
  late final Future<Uint8List?> data = widget.image.thumbnailDataWithSize(
    ThumbnailSize(widget.size, widget.size),
  );
  @override
  Widget build(BuildContext context) => FutureBuilder<Uint8List?>(
    future: data,
    builder: (context, snapshot) => snapshot.hasData
        ? Image.memory(snapshot.data!, fit: BoxFit.cover)
        : ColoredBox(
            color: context.loom.primaryContainer,
            child: snapshot.hasError
                ? const Icon(LoomIcons.photo_library_outlined)
                : null,
          ),
  );
}
