import 'package:flutter/widgets.dart';

class LoomStrings {
  const LoomStrings(this.locale);
  final Locale locale;
  bool get _fa => locale.languageCode == 'fa';

  String get appName => _translate(locale, 'Loom', 'لوم');
  String get tagline => _fa
      ? 'ارتباط خصوصی که همیشه راهی پیدا می‌کند.'
      : 'Private communication that keeps finding a path.';
  String get createIdentity =>
      _translate(locale, 'Create Identity', 'ساخت هویت');
  String get restoreIdentity =>
      _translate(locale, 'Restore Identity', 'بازیابی هویت');
  String get linkDevice =>
      _translate(locale, 'Link Existing Device', 'پیوند دستگاه موجود');
  String get exploreLocal =>
      _translate(locale, 'Explore Local Network', 'کاوش شبکه محلی');
  String get advanced => _translate(locale, 'Advanced', 'پیشرفته');
  String get chats => _translate(locale, 'Chats', 'گفتگوها');
  String get people => _translate(locale, 'People', 'افراد');
  String get calls => _translate(locale, 'Calls', 'تماس‌ها');
  String get settings => _translate(locale, 'Settings', 'تنظیمات');
  String get chooseNode => _fa
      ? 'محل زندگی هویت لوم را انتخاب کنید'
      : 'Choose where your Loom identity lives';
  String get recommended => _translate(locale, 'Recommended', 'پیشنهادی');
  String get nearby => _translate(locale, 'Nearby', 'نزدیک');
  String get iran => _translate(locale, 'Iran', 'ایران');
  String get international => _translate(locale, 'International', 'بین‌المللی');
  String get saved => _translate(locale, 'Saved', 'ذخیره‌شده');
  String get search => _translate(locale, 'Search', 'جستجو');
  String get enterManually => _translate(locale, 'Enter Manually', 'ورود دستی');
  String get scanQr => _translate(locale, 'Scan QR', 'اسکن QR');
  String get discoverLocal =>
      _translate(locale, 'Discover Local Node', 'یافتن Node محلی');
  String get hostNode => _translate(locale, 'Host a Node', 'میزبانی Node');
  String get identity => _translate(locale, 'Identity', 'هویت');
  String get security => _translate(locale, 'Security', 'امنیت');
  String get media => _translate(locale, 'Media', 'رسانه');
  String get files => _translate(locale, 'Files', 'فایل‌ها');
  String get voice => _translate(locale, 'Voice', 'صدا');
  String get links => _translate(locale, 'Links', 'پیوندها');
  String get groups => _translate(locale, 'Groups', 'گروه‌ها');
  String get recovery => _translate(locale, 'Recovery', 'بازیابی');

  static LoomStrings of(BuildContext context) =>
      LoomStrings(Localizations.localeOf(context));
}

String tr(BuildContext context, String en, String fa) =>
    _translate(Localizations.localeOf(context), en, fa);

String _translate(Locale locale, String en, String fa) {
  if (locale.languageCode == 'fa') return fa;
  final index = switch (locale.languageCode) {
    'ar' => 0,
    'ko' => locale.countryCode == 'KP' ? 2 : 1,
    'zh' => 3,
    'ru' => 4,
    _ => -1,
  };
  if (index < 0) return en;
  return _labels[en]?[index] ?? en;
}

const _labels = <String, List<String>>{
  'Chats': ['المحادثات', '채팅', '대화', '聊天', 'Чаты'],
  'People': ['الأشخاص', '사람들', '사람들', '联系人', 'Люди'],
  'Calls': ['المكالمات', '통화', '통화', '通话', 'Звонки'],
  'Settings': ['الإعدادات', '설정', '설정', '设置', 'Настройки'],
  'Language': ['اللغة', '언어', '언어', '语言', 'Язык'],
  'Appearance': ['المظهر', '화면 설정', '화면설정', '外观', 'Оформление'],
  'Privacy': ['الخصوصية', '개인정보', '개인정보', '隐私', 'Конфиденциальность'],
  'Privacy and Security': [
    'الخصوصية والأمان',
    '개인정보 및 보안',
    '개인정보 및 보안',
    '隐私与安全',
    'Конфиденциальность и безопасность',
  ],
  'Data and Storage': [
    'البيانات والتخزين',
    '데이터 및 저장공간',
    '자료 및 기억공간',
    '数据与存储',
    'Данные и память',
  ],
  'Notifications': ['الإشعارات', '알림', '알림', '通知', 'Уведомления'],
  'Contacts': ['جهات الاتصال', '연락처', '련락처', '联系人', 'Контакты'],
  'Devices': ['الأجهزة', '기기', '장치', '设备', 'Устройства'],
  'Search': ['بحث', '검색', '검색', '搜索', 'Поиск'],
  'Groups': ['المجموعات', '그룹', '그루빠', '群组', 'Группы'],
  'New group': ['مجموعة جديدة', '새 그룹', '새 그루빠', '新建群组', 'Новая группа'],
  'Security': ['الأمان', '보안', '보안', '安全', 'Безопасность'],
  'Identity': ['الهوية', '신원', '신원', '身份', 'Идентификация'],
  'Recovery': ['الاسترداد', '복구', '복구', '恢复', 'Восстановление'],
  'Advanced': ['متقدم', '고급', '고급', '高级', 'Дополнительно'],
  'Create Identity': [
    'إنشاء هوية',
    '신원 만들기',
    '신원 만들기',
    '创建身份',
    'Создать профиль',
  ],
  'Restore Identity': [
    'استعادة الهوية',
    '신원 복구',
    '신원 복구',
    '恢复身份',
    'Восстановить профиль',
  ],
  'Send': ['إرسال', '보내기', '보내기', '发送', 'Отправить'],
  'Message': ['رسالة', '메시지', '통보문', '消息', 'Сообщение'],
  'Photo': ['صورة', '사진', '사진', '照片', 'Фото'],
  'Camera': ['الكاميرا', '카메라', '사진기', '相机', 'Камера'],
  'Gallery': ['المعرض', '갤러리', '사진첩', '相册', 'Галерея'],
  'Media': ['الوسائط', '미디어', '다매체', '媒体', 'Медиа'],
  'File': ['ملف', '파일', '파일', '文件', 'Файл'],
  'Files': ['الملفات', '파일', '파일', '文件', 'Файлы'],
  'Music': ['الموسيقى', '음악', '음악', '音乐', 'Музыка'],
  'Location': ['الموقع', '위치', '위치', '位置', 'Геопозиция'],
  'Voice': ['الصوت', '음성', '음성', '语音', 'Голос'],
  'Video': ['فيديو', '동영상', '동화상', '视频', 'Видео'],
  'Links': ['الروابط', '링크', '련결', '链接', 'Ссылки'],
  'Cancel': ['إلغاء', '취소', '취소', '取消', 'Отмена'],
  'Save': ['حفظ', '저장', '보관', '保存', 'Сохранить'],
  'Saved': ['محفوظ', '저장됨', '보관됨', '已保存', 'Сохранённое'],
  'Delete': ['حذف', '삭제', '삭제', '删除', 'Удалить'],
  'Edit': ['تعديل', '편집', '편집', '编辑', 'Изменить'],
  'Copy': ['نسخ', '복사', '복사', '复制', 'Копировать'],
  'Reply': ['رد', '답장', '회답', '回复', 'Ответить'],
  'Forward': ['إعادة توجيه', '전달', '전달', '转发', 'Переслать'],
  'Close': ['إغلاق', '닫기', '닫기', '关闭', 'Закрыть'],
  'Retry': ['إعادة المحاولة', '다시 시도', '다시 시도', '重试', 'Повторить'],
  'Theme': ['السمة', '테마', '주제', '主题', 'Тема'],
  'Light': ['فاتح', '밝게', '밝게', '浅色', 'Светлая'],
  'Dark': ['داكن', '어둡게', '어둡게', '深色', 'Тёмная'],
  'Reset appearance': [
    'إعادة ضبط المظهر',
    '화면 설정 초기화',
    '화면설정 초기화',
    '重置外观',
    'Сбросить оформление',
  ],
  'System default': [
    'إعداد النظام',
    '시스템 기본값',
    '체계 기본값',
    '系统默认',
    'Как в системе',
  ],
  'Partial translation': [
    'ترجمة جزئية',
    '부분 번역',
    '부분 번역',
    '部分翻译',
    'Частичный перевод',
  ],
};
