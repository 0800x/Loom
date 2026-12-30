import { releaseChannel } from '../release_metadata.ts';
// Self-hosted public status controller. No third-party requests or historical metrics.
export const nodeStatusScript = String.raw`
const byId = id => document.getElementById(id);
const tr = key => (translations[locale] && translations[locale][key]) || translations.en[key] || key;
const translations = {"en":{"appName":"Loom","eyebrow":"Your home server","welcome":"Welcome to","hero":"Connect your Loom app to this node. Scan the public QR code or copy its connection link to get started.","registeredLabel":"Registered users","connectedLabel":"Connected now","uptimeLabel":"Uptime","registeredHelp":"Accounts on this node","connectedHelp":"Unique users with a live connection","uptimeHelp":"Since this process started","serverTitle":"Server information","domainLabel":"Domain","registrationLabel":"Registration","federationLabel":"Federation","jurisdictionLabel":"Jurisdiction","versionLabel":"Server version","fileLimitLabel":"File limit","encryptedLimitLabel":"Encrypted upload limit","callsLabel":"Voice / video calls","resourcesTitle":"Process resources","rssLabel":"Process memory · RSS","heapLabel":"JavaScript heap used","resourcesHelp":"Values describe the Loom process, not the entire host.","aboutTitle":"About Loom","flutterClient":"Flutter client","nodeServer":"Node.js server","aboutBody":"A messenger with more than one delivery path: Internet, local networks and opportunistic Android Nearby. The project includes a Flutter client, a self-hosted federated Node and a terminal manager.","alphaBody":"Public alpha. Nearby delivery depends on compatible devices and an available route; it cannot guarantee offline connectivity. Voice and video calls use live WebRTC connections.","overviewLink":"Project overview ↗","licenseLink":"GNU GPLv3 ↗","supportTitle":"Support Loom development","donationIntro":"Choose the correct blockchain network. Addresses are from the existing project source.","ercNote":"Ethereum network only. Verify the network before sending.","bepNote":"BNB Smart Chain network only. Verify the network before sending.","sameEvmNote":"ERC-20 and BEP-20 use the same address but are different networks.","copyWallet":"Copy address","operatorSupport":"Support this node","clientsTitle":"Get a client","clientBody":"Available builds and installation instructions are maintained in the project repository.","releaseLink":"Client releases ↗","buildLink":"Source & build instructions ↗","connectTitle":"Connect with the app","copyLink":"Copy connection link","downloadQR":"Download QR","scanNote":"Scan in Loom → Add server → Scan QR.","nodeIdentity":"Node identity","nodeId":"Node ID","fingerprint":"Fingerprint","identityHelp":"The client checks this identity against signed discovery before connecting.","discoveryLink":"Discovery","jsonLink":"Status JSON","projectLink":"Project","skip":"Skip to content","navClients":"Clients ↗","nodeStatus":"Node status","chartTitle":"Connected users · live trend","chartSubtitle":"Samples collected in this browser every 30 seconds; no historical data is invented.","chartDesc":"Live connected users over time","chartWaiting":"Collecting live samples; the trend appears after the next update.","statsAria":"Live node statistics","stackAria":"Implemented technology stack","nodeQrAlt":"QR code containing this node's public URL and identity fingerprint","languageAria":"Select language","statusOperational":"Operational","statusDegraded":"Degraded service","statusUnknown":"Status unavailable","statusStale":"Refresh unavailable","sampleUpdated":"Updated","sampleInterval":"refreshes every 30 seconds","sampleUnavailable":"Live status is currently unavailable.","sampleStale":"Showing the last available sample. Reconnecting…","regOpen":"Open registration","regApproval":"Operator approval","regClosed":"Registration closed","enabled":"Enabled","disabled":"Disabled","voiceEnabled":"Voice enabled","voiceDisabled":"Voice disabled","videoEnabled":"Video enabled","videoDisabled":"Video disabled","beforeEncryption":"before encryption","usersNow":"users online","copySuccess":"Copied!","copyFail":"Copy unavailable. Select and copy the address manually.","dayShort":"d","hourShort":"h","minuteShort":"m","telegramLink":"Telegram ↗","supportOptional":"Donations support development and testing. They are optional and separate from supporting this node's operator.","donateCheckout":"Donate through NOWPayments ↗","copyBepAddress":"Copy USDT BEP-20 donation address","copyErcAddress":"Copy USDT ERC-20 donation address","donationNetworkNote":"The same address is listed on two different networks. Verify the network and destination before sending; do not use TRC-20 or an unlisted network.","webLaunch":"Try Loom in your browser","noInstall":"No installation needed","downloadApp":"Download the app","verifyLeaf":"Before import, compare the SHA-256 fingerprint with the operator over a separate trusted channel.","give":"Donate"},"fa":{"appName":"لوم","eyebrow":"سرور میزبان شما","welcome":"خوش آمدید به","hero":"برای اتصال اپلیکیشن لوم، کد QR را اسکن کنید یا لینک اتصال را کپی کنید.","registeredLabel":"کاربران ثبت‌نام‌شده","connectedLabel":"کاربران آنلاین","uptimeLabel":"زمان فعالیت","registeredHelp":"حساب‌های ثبت‌شده در این نود","connectedHelp":"کاربران یکتا با اتصال فعال","uptimeHelp":"از زمان شروع فرایند سرور","serverTitle":"اطلاعات سرور","domainLabel":"دامنه","registrationLabel":"ثبت‌نام","federationLabel":"فدراسیون","jurisdictionLabel":"حوزه قضایی","versionLabel":"نسخه سرور","fileLimitLabel":"حداکثر حجم فایل","encryptedLimitLabel":"سقف آپلود رمزگذاری‌شده","callsLabel":"تماس صوتی و تصویری","resourcesTitle":"منابع پردازشی","rssLabel":"حافظه فرایند · RSS","heapLabel":"حافظه Heap مصرف‌شده","resourcesHelp":"این مقادیر مربوط به فرایند لوم هستند، نه کل سرور.","aboutTitle":"درباره لوم","flutterClient":"اپلیکیشن Flutter","nodeServer":"سرور Node.js","aboutBody":"پیام‌رسان لوم از چند مسیر انتقال استفاده می‌کند: اینترنت، شبکه محلی و ارتباط نزدیک اندروید در صورت دسترسی. پروژه شامل اپ Flutter، نود مستقل با پشتیبانی از فدراسیون و مدیریت ترمینالی است.","alphaBody":"نسخه فعلی بتاست. انتقال نزدیک به دستگاه سازگار و مسیر ارتباطی فعال نیاز دارد و اتصال آفلاین را تضمین نمی‌کند. تماس‌ها از WebRTC استفاده می‌کنند.","overviewLink":"معرفی پروژه ↗","licenseLink":"مجوز GPLv3 ↗","supportTitle":"حمایت از توسعه لوم","donationIntro":"شبکه بلاک‌چین را درست انتخاب کنید. این آدرس‌ها از سورس فعلی پروژه برداشته شده‌اند.","ercNote":"فقط شبکه اتریوم (ERC-20). پیش از واریز شبکه را بررسی کنید.","bepNote":"فقط شبکه BNB Smart Chain (BEP-20). پیش از واریز شبکه را بررسی کنید.","sameEvmNote":"آدرس ERC-20 و BEP-20 یکسان است، اما شبکه‌های متفاوتی دارند. شبکه را اشتباه انتخاب نکنید.","copyWallet":"کپی آدرس","operatorSupport":"حمایت از این نود","clientsTitle":"دریافت اپلیکیشن","clientBody":"فایل‌های نصب و راهنمای راه‌اندازی در مخزن پروژه قرار دارند.","releaseLink":"نسخه‌های منتشرشده ↗","buildLink":"سورس و راهنمای ساخت ↗","connectTitle":"اتصال با برنامه","copyLink":"کپی لینک اتصال","downloadQR":"دانلود کد QR","scanNote":"در لوم وارد افزودن سرور شوید و کد QR را اسکن کنید.","nodeIdentity":"هویت نود","nodeId":"شناسه نود","fingerprint":"اثر انگشت امنیتی","identityHelp":"اپلیکیشن پیش از اتصال، این هویت را با اطلاعات کشف امضاشده تطبیق می‌دهد.","discoveryLink":"کشف سرور","jsonLink":"وضعیت JSON","projectLink":"پروژه","skip":"رفتن به محتوا","navClients":"اپلیکیشن‌ها ↗","nodeStatus":"وضعیت نود","chartTitle":"نمودار زنده کاربران آنلاین","chartSubtitle":"نمونه‌ها هر ۳۰ ثانیه در همین مرورگر جمع‌آوری می‌شوند؛ داده تاریخی ساختگی نیست.","chartDesc":"تغییرات تعداد کاربران متصل در طول زمان","chartWaiting":"در حال جمع‌آوری داده‌های واقعی؛ نمودار پس از دریافت نمونه بعدی نمایش داده می‌شود.","statsAria":"آمار زنده نود","stackAria":"فناوری‌های استفاده‌شده","nodeQrAlt":"کد QR شامل آدرس عمومی نود و اثر انگشت هویت","languageAria":"انتخاب زبان","statusOperational":"فعال و سالم","statusDegraded":"اختلال در سرویس","statusUnknown":"وضعیت نامشخص","statusStale":"به‌روزرسانی ناموفق","sampleUpdated":"به‌روزرسانی","sampleInterval":"به‌روزرسانی هر ۳۰ ثانیه","sampleUnavailable":"وضعیت زنده در دسترس نیست.","sampleStale":"آخرین داده دریافتی نمایش داده می‌شود؛ تلاش برای اتصال مجدد…","regOpen":"ثبت‌نام آزاد","regApproval":"نیازمند تأیید مدیر","regClosed":"ثبت‌نام بسته","enabled":"فعال","disabled":"غیرفعال","voiceEnabled":"تماس صوتی فعال","voiceDisabled":"تماس صوتی غیرفعال","videoEnabled":"تماس تصویری فعال","videoDisabled":"تماس تصویری غیرفعال","beforeEncryption":"قبل از رمزگذاری","usersNow":"کاربر آنلاین","copySuccess":"کپی شد!","copyFail":"کپی خودکار ممکن نیست؛ آدرس را دستی انتخاب و کپی کنید.","dayShort":"روز","hourShort":"ساعت","minuteShort":"دقیقه","telegramLink":"تلگرام ↗","supportOptional":"حمایت مالی برای توسعه و آزمایش لوم است؛ اختیاری است و با حمایت از اپراتور این نود تفاوت دارد.","donateCheckout":"حمایت با NOWPayments ↗","copyBepAddress":"کپی آدرس حمایت USDT در شبکه BEP-20","copyErcAddress":"کپی آدرس حمایت USDT در شبکه ERC-20","donationNetworkNote":"آدرس یکسان است، اما دو شبکه متفاوت‌اند. پیش از ارسال شبکه و مقصد را بررسی کنید؛ TRC-20 یا شبکهٔ دیگری انتخاب نکنید.","webLaunch":"ورود به لوم وب","noInstall":"بدون نیاز به نصب","downloadApp":"دانلود برنامه","verifyLeaf":"قبل از وارد کردن گواهی، اثرانگشت SHA-256 را از راهی مطمئن و جداگانه با مدیر نود تطبیق دهید.","give":"حمایت مالی"},"zh":{"appName":"Loom","eyebrow":"您的主服务器","welcome":"欢迎来到","hero":"扫描二维码或复制连接链接，将 Loom 客户端连接到此节点。","registeredLabel":"注册用户","connectedLabel":"当前在线","uptimeLabel":"运行时间","registeredHelp":"此节点的账户数量","connectedHelp":"当前保持连接的独立用户","uptimeHelp":"自进程启动以来","serverTitle":"服务器信息","domainLabel":"域名","registrationLabel":"注册","federationLabel":"联邦网络","jurisdictionLabel":"司法辖区","versionLabel":"服务器版本","fileLimitLabel":"文件大小上限","encryptedLimitLabel":"加密上传上限","callsLabel":"语音 / 视频通话","resourcesTitle":"进程资源","rssLabel":"进程内存 · RSS","heapLabel":"JavaScript 堆内存用量","resourcesHelp":"这些数值仅反映 Loom 进程，而非整台主机。","aboutTitle":"关于 Loom","flutterClient":"Flutter 客户端","nodeServer":"Node.js 服务器","aboutBody":"Loom 消息应用支持多种传输路径：互联网、局域网及可用时的 Android 近距离通信。项目包括 Flutter 客户端、可自主托管的联邦节点和终端管理器。","alphaBody":"项目仍处于预览开发阶段。近距离传输需要兼容设备和可用路径，无法保证离线连接。语音和视频通话使用 WebRTC。","overviewLink":"项目概览 ↗","licenseLink":"源码许可 ↗","supportTitle":"支持 Loom 开发","donationIntro":"请选对区块链网络。以下地址来自项目现有源码。","ercNote":"仅限以太坊网络 (ERC-20)。转账前请核对网络。","bepNote":"仅限 BNB Smart Chain (BEP-20) 网络。转账前请核对网络。","sameEvmNote":"ERC-20 和 BEP-20 的地址相同，但网络不同。请勿选错网络。","copyWallet":"复制地址","operatorSupport":"支持此节点","clientsTitle":"获取客户端","clientBody":"安装包和安装说明请查看项目仓库。","releaseLink":"客户端发布版本 ↗","buildLink":"源码与构建说明 ↗","connectTitle":"连接客户端","copyLink":"复制连接链接","downloadQR":"下载二维码","scanNote":"在 Loom 中选择“添加服务器”，然后扫描二维码。","nodeIdentity":"节点身份","nodeId":"节点 ID","fingerprint":"身份指纹","identityHelp":"客户端连接前会根据签名的发现信息验证节点身份。","discoveryLink":"节点发现","jsonLink":"状态 JSON","projectLink":"项目","skip":"跳转到正文","navClients":"客户端 ↗","nodeStatus":"节点状态","chartTitle":"在线用户 · 实时趋势","chartSubtitle":"此浏览器每 30 秒采样一次；不展示虚构的历史数据。","chartDesc":"在线用户随时间变化","chartWaiting":"正在收集实时数据；下一次更新后显示趋势。","statsAria":"节点实时统计","stackAria":"采用的技术栈","nodeQrAlt":"包含节点公开 URL 和身份指纹的二维码","languageAria":"选择语言","statusOperational":"运行正常","statusDegraded":"服务受限","statusUnknown":"状态不可用","statusStale":"刷新失败","sampleUpdated":"已更新","sampleInterval":"每 30 秒刷新","sampleUnavailable":"实时状态暂时不可用。","sampleStale":"显示最后一次获取的数据，正在重新连接…","regOpen":"开放注册","regApproval":"需要管理员批准","regClosed":"注册已关闭","enabled":"已启用","disabled":"已禁用","voiceEnabled":"语音已启用","voiceDisabled":"语音已禁用","videoEnabled":"视频已启用","videoDisabled":"视频已禁用","beforeEncryption":"加密前","usersNow":"用户在线","copySuccess":"已复制！","copyFail":"无法自动复制，请手动选择并复制地址。","dayShort":"天","hourShort":"小时","minuteShort":"分钟","telegramLink":"Telegram ↗","supportOptional":"捐赠用于开发和测试，自愿参与，与支持此节点的运营者不同。","donateCheckout":"通过 NOWPayments 捐赠 ↗","copyBepAddress":"复制 USDT BEP-20 捐赠地址","copyErcAddress":"复制 USDT ERC-20 捐赠地址","donationNetworkNote":"相同地址列在两个不同的网络上。发送前请核对网络和目标地址；不要使用 TRC-20 或未列出的网络。","webLaunch":"打开 Loom 网页版","noInstall":"无需安装","downloadApp":"下载客户端","verifyLeaf":"导入前，请通过独立可信的渠道向管理员核对 SHA-256 指纹。","give":"捐赠"},"ru":{"appName":"Loom","eyebrow":"Ваш домашний сервер","welcome":"Добро пожаловать на","hero":"Чтобы подключить Loom, отсканируйте QR-код или скопируйте ссылку.","registeredLabel":"Зарегистрированные пользователи","connectedLabel":"Сейчас в сети","uptimeLabel":"Время работы","registeredHelp":"Аккаунты на этом узле","connectedHelp":"Уникальные пользователи с активным подключением","uptimeHelp":"С момента запуска процесса","serverTitle":"Информация о сервере","domainLabel":"Домен","registrationLabel":"Регистрация","federationLabel":"Федерация","jurisdictionLabel":"Юрисдикция","versionLabel":"Версия сервера","fileLimitLabel":"Лимит файла","encryptedLimitLabel":"Лимит зашифрованной загрузки","callsLabel":"Голосовые и видеозвонки","resourcesTitle":"Ресурсы процесса","rssLabel":"Память процесса · RSS","heapLabel":"Используемая память JavaScript","resourcesHelp":"Показатели относятся к процессу Loom, а не ко всему серверу.","aboutTitle":"О Loom","flutterClient":"Клиент Flutter","nodeServer":"Сервер Node.js","aboutBody":"Loom использует несколько путей доставки: интернет, локальные сети и Android Nearby при наличии связи. Проект включает Flutter-клиент, федеративный узел и консольный менеджер.","alphaBody":"Проект на стадии beta. Для связи поблизости нужны совместимые устройства и доступный маршрут; офлайн-связь не гарантируется. Звонки работают через WebRTC.","overviewLink":"Обзор проекта ↗","licenseLink":"Лицензия исходного кода ↗","supportTitle":"Поддержать разработку Loom","donationIntro":"Выберите правильную сеть. Адреса взяты из существующего исходного кода проекта.","ercNote":"Только сеть Ethereum (ERC-20). Проверьте сеть перед отправкой.","bepNote":"Только сеть BNB Smart Chain (BEP-20). Проверьте сеть перед отправкой.","sameEvmNote":"Адрес ERC-20 и BEP-20 одинаковый, но сети различаются. Не перепутайте сеть.","copyWallet":"Копировать адрес","operatorSupport":"Поддержать этот узел","clientsTitle":"Скачать клиент","clientBody":"Сборки и инструкции по установке находятся в репозитории проекта.","releaseLink":"Релизы клиента ↗","buildLink":"Исходный код и сборка ↗","connectTitle":"Подключить приложение","copyLink":"Копировать ссылку","downloadQR":"Скачать QR-код","scanNote":"В Loom выберите «Добавить сервер», затем отсканируйте QR-код.","nodeIdentity":"Идентификатор узла","nodeId":"ID узла","fingerprint":"Отпечаток","identityHelp":"Перед подключением клиент сверяет этот идентификатор с подписанными данными обнаружения.","discoveryLink":"Обнаружение","jsonLink":"Статус JSON","projectLink":"Проект","skip":"Перейти к содержимому","navClients":"Клиенты ↗","nodeStatus":"Статус узла","chartTitle":"Подключённые пользователи · график","chartSubtitle":"Данные собираются в браузере каждые 30 секунд; история не выдумывается.","chartDesc":"Число подключённых пользователей во времени","chartWaiting":"Сбор данных; график появится после следующего обновления.","statsAria":"Статистика узла","stackAria":"Используемые технологии","nodeQrAlt":"QR-код с адресом узла и отпечатком идентификатора","languageAria":"Выбор языка","statusOperational":"Работает","statusDegraded":"Сервис работает с ошибками","statusUnknown":"Статус недоступен","statusStale":"Не удалось обновить","sampleUpdated":"Обновлено","sampleInterval":"обновление каждые 30 секунд","sampleUnavailable":"Текущий статус недоступен.","sampleStale":"Показаны последние данные. Переподключение…","regOpen":"Открытая регистрация","regApproval":"Одобрение оператором","regClosed":"Регистрация закрыта","enabled":"Включено","disabled":"Выключено","voiceEnabled":"Голос включён","voiceDisabled":"Голос выключен","videoEnabled":"Видео включено","videoDisabled":"Видео выключено","beforeEncryption":"до шифрования","usersNow":"пользователей онлайн","copySuccess":"Скопировано!","copyFail":"Копирование недоступно. Скопируйте адрес вручную.","dayShort":"дн.","hourShort":"ч","minuteShort":"мин","telegramLink":"Telegram ↗","supportOptional":"Пожертвования помогают разработке и тестированию. Они добровольны и отделены от поддержки оператора этого узла.","donateCheckout":"Поддержать через NOWPayments ↗","copyBepAddress":"Копировать адрес пожертвований USDT BEP-20","copyErcAddress":"Копировать адрес пожертвований USDT ERC-20","donationNetworkNote":"Один адрес указан для двух разных сетей. Перед отправкой проверьте сеть и адрес; не используйте TRC-20 или другую неуказанную сеть.","webLaunch":"Открыть Loom Web","noInstall":"Без установки","downloadApp":"Скачать приложение","verifyLeaf":"Перед импортом сверьте отпечаток SHA-256 с оператором по независимому доверенному каналу.","give":"Поддержать"}};
translations.en.alphaBody=translations.en.alphaBody.replace('Public alpha.', 'Public '+${JSON.stringify(releaseChannel)}+'.');
let locale='en', refreshing=false, lastStatus=null, stale=false;
const history=[];
function set(id, value){const el=byId(id);if(el)el.textContent=value;}
function up(seconds){const d=Math.floor(seconds/86400),h=Math.floor(seconds%86400/3600),m=Math.floor(seconds%3600/60);return d?d+tr('dayShort')+' '+h+tr('hourShort'):h?h+tr('hourShort')+' '+m+tr('minuteShort'):m+tr('minuteShort');}
function sampleStatus(){
 if(stale){set('sample',tr('sampleStale'));return;}
 const sample=byId('sample'); const at=sample && sample.dataset.sampledAt;
 if(!at){set('sample',tr('sampleUnavailable'));return;}
 const date=new Date(at); const time=isNaN(date.valueOf())?at:date.toLocaleTimeString(locale);
 set('sample',tr('sampleUpdated')+' '+time+' · '+tr('sampleInterval'));
}
function updateDynamic(){
 for(const el of document.querySelectorAll('[data-dynamic]')){
  const kind=el.dataset.dynamic, value=el.dataset.value;
  if(kind==='registration'){el.textContent=tr({open:'regOpen',approval:'regApproval',closed:'regClosed'}[value]||'regClosed');}
  if(kind==='federation'){el.textContent=value==='disabled'?tr('disabled'):tr('enabled')+' · '+value;}
  if(kind==='calls'){el.textContent=el.dataset.enabled==='true'?tr(el.dataset.voice==='true'?'voiceEnabled':'voiceDisabled')+' · '+tr(el.dataset.video==='true'?'videoEnabled':'videoDisabled'):tr('disabled');}
  if(kind==='file-limit'){el.textContent=value+' '+tr('beforeEncryption');}
 }
}
function drawChart(){
 const line=byId('live-line'),dot=byId('live-dot'),message=byId('chart-empty');
 if(!line||!dot)return;
 const count=history.length;
 const maximum=Math.max(1,...history.map(p=>p.value));
 set('chart-max',String(maximum));
 const pts=history.map((p,i)=>[38+(count===1?0:i/(count-1)*546),163-p.value/maximum*138]);
 line.setAttribute('points',pts.map(p=>p[0].toFixed(1)+','+p[1].toFixed(1)).join(' '));
 if(pts.length){const p=pts[pts.length-1];dot.setAttribute('cx',String(p[0]));dot.setAttribute('cy',String(p[1]));dot.setAttribute('r','4');}
 else dot.setAttribute('r','0');
 if(message)message.hidden=count>=2;
 set('chart-now', (count?String(history[count-1].value):'—')+' '+tr('usersNow'));
}
function appendSample(value,at){
 if(!Number.isFinite(value)||value<0||!at)return;
 if(history.length && history[history.length-1].at===at)return;
 history.push({value,at});
 if(history.length>30)history.shift();
 drawChart();
}
function updateStatus(){
 if(stale){set('status',tr('statusStale'));const el=byId('status');if(el)el.dataset.state='stale';}
 else {const el=byId('status');const state=(lastStatus && lastStatus.status)||(el&&el.dataset.state)||'unknown';
  set('status',tr(state==='operational'?'statusOperational':state==='degraded'?'statusDegraded':'statusUnknown'));
  if(el)el.dataset.state=state;}
 sampleStatus();drawChart();
}
function applyLanguage(lang){
 locale=Object.prototype.hasOwnProperty.call(translations,lang)?lang:'en';
 document.documentElement.lang=locale;document.documentElement.dir=locale==='fa'?'rtl':'ltr';
 for(const el of document.querySelectorAll('[data-i18n]')){const val=tr(el.dataset.i18n);if(val)el.textContent=val;}
 for(const el of document.querySelectorAll('[data-i18n-aria]'))el.setAttribute('aria-label',tr(el.dataset.i18nAria));
 for(const el of document.querySelectorAll('[data-i18n-alt]'))el.setAttribute('alt',tr(el.dataset.i18nAlt));
 const input=byId('language');if(input)input.value=locale;
 try{localStorage.setItem('loom-language',locale);}catch{}
 updateDynamic();
 if(lastStatus && Number.isFinite(lastStatus.uptimeSeconds))set('uptime',up(lastStatus.uptimeSeconds));
 updateStatus();
}
async function refresh(){
 if(document.hidden||refreshing)return;
 refreshing=true;
 try{
  const response=await fetch('/api/v1/server/status',{cache:'no-store',signal:AbortSignal.timeout(5000)});
  if(!response.ok)throw Error('status unavailable');
  const data=await response.json();
  if(!Number.isFinite(data.usersConnected)||!Number.isFinite(data.uptimeSeconds)||!['operational','degraded'].includes(data.status))throw Error('invalid status');
  lastStatus=data;stale=false;
  set('registered',data.usersRegistered??'—');set('connected',data.usersConnected);set('uptime',up(data.uptimeSeconds));
  if(data.resources){if(Number.isFinite(data.resources.processRssBytes))set('rss',(data.resources.processRssBytes/1048576).toFixed(1)+' MiB');
   if(Number.isFinite(data.resources.processHeapBytes))set('heap',(data.resources.processHeapBytes/1048576).toFixed(1)+' MiB');}
  const el=byId('sample');if(el)el.dataset.sampledAt=data.sampledAt||'';
  appendSample(data.usersConnected,data.sampledAt);
 }catch{stale=true;}
 finally{refreshing=false;updateStatus();}
}
const select=byId('language');
if(select){
 select.addEventListener('change',()=>applyLanguage(select.value));
 let saved='';try{saved=localStorage.getItem('loom-language')||''}catch{}
 applyLanguage(saved||((navigator.language||'en').split('-')[0]));
}
const firstAt=byId('sample')?.dataset.sampledAt, firstValue=Number(byId('connected')?.textContent);
if(firstAt&&Number.isFinite(firstValue))appendSample(firstValue,firstAt);
refresh();
setInterval(refresh,30000);
document.addEventListener('visibilitychange',()=>{if(!document.hidden)refresh();});
for(const button of document.querySelectorAll('[data-copy],[data-wallet-copy]')){
 button.addEventListener('click',async()=>{
  const value=button.dataset.copy??button.dataset.walletCopy;
  const key=button.hasAttribute('data-wallet-copy')?'copyWallet':'copyLink';
  try{await navigator.clipboard.writeText(value);button.textContent=tr('copySuccess');}
  catch{button.textContent=tr('copyFail');}
  setTimeout(()=>{button.textContent=tr(key);},2000);
 });
}
// One low-resolution quad, redrawn only when the hero moves.
(() => {
  const canvas = byId('weave');
  if (!canvas || !canvas.getContext || typeof matchMedia !== 'function' ||
      matchMedia('(prefers-reduced-motion: reduce)').matches ||
      navigator.connection?.saveData || navigator.deviceMemory <= 2) return;
  const gl = canvas.getContext('webgl', { antialias: false, depth: false, powerPreference: 'low-power' });
  if (!gl) return;
  const program = gl.createProgram();
  function attach(type, code) {
    const shader = gl.createShader(type);
    gl.shaderSource(shader, code);
    gl.compileShader(shader);
    gl.attachShader(program, shader);
    gl.deleteShader(shader);
  }
  attach(gl.VERTEX_SHADER, 'attribute vec2 p;void main(){gl_Position=vec4(p,0.,1.);}');
  attach(gl.FRAGMENT_SHADER, [
    'precision mediump float;uniform float offset;',
    'void main(){vec2 p=gl_FragCoord.xy/vec2(720.,340.);',
    'float y=p.y-.25-.20*sin(p.x*6.+offset)-.26*p.x;',
    'float a=(1.-smoothstep(.0,.32,abs(y)))*smoothstep(.05,.5,p.x);',
    'float line=smoothstep(.72,1.,cos(y*155.+sin(p.x*9.)*y*28.));',
    'gl_FragColor=vec4(.38,.91,.94,a*line*.48);}'
  ].join(''));
  gl.linkProgram(program);
  if (!gl.getProgramParameter(program, gl.LINK_STATUS)) return;
  gl.useProgram(program);
  const buffer = gl.createBuffer();
  gl.bindBuffer(gl.ARRAY_BUFFER, buffer);
  gl.bufferData(gl.ARRAY_BUFFER, new Float32Array([-1,-1,3,-1,-1,3]), gl.STATIC_DRAW);
  const p = gl.getAttribLocation(program, 'p');
  gl.enableVertexAttribArray(p);
  gl.vertexAttribPointer(p, 2, gl.FLOAT, false, 0, 0);
  const offset = gl.getUniformLocation(program, 'offset');
  let frame = 0;
  function paint() {
    frame = 0;
    const rect = canvas.getBoundingClientRect();
    if (rect.bottom < 0 || rect.top > innerHeight) return;
    gl.uniform1f(offset, rect.top * .003);
    gl.drawArrays(gl.TRIANGLES, 0, 3);
    canvas.classList.add('live');
  }
  const schedule = () => { if (!frame) frame = requestAnimationFrame(paint); };
  window.addEventListener('scroll', schedule, { passive: true });
  canvas.addEventListener('webglcontextlost', () => {
    window.removeEventListener('scroll', schedule);
    cancelAnimationFrame(frame);
    canvas.classList.remove('live');
  });
  schedule();
})();
`;
