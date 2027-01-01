part of 'messenger_shell.dart';

const _speechFiles = <String, (String, String)>{
  'asr.wasm': (
    'https://raw.githubusercontent.com/dkaraush/tinyasr/ded454fb883c967cbb970a866170ada4b7f85fc9/web/tinyasr.wasm',
    'feaf674f85b66ff80243397f3c10f103d5eef92ffae277490601ea45af2eb0e7',
  ),
  'silero_vad.onnx.gz': (
    'https://huggingface.co/TelegramMessenger/TinyASR/resolve/72d3693c9cebc8e41cdcf687e4d3c7f7dab0c92e/models/silero_vad.onnx.gz',
    '4f4fd094f7d05a852d037c5c190c91fd2c0b87047f4f788da63ad7322e7fbc13',
  ),
  'en-fa.tzf.gz': (
    'https://huggingface.co/TelegramMessenger/TinyASR/resolve/72d3693c9cebc8e41cdcf687e4d3c7f7dab0c92e/models/en-fa.tzf.gz',
    '026ec5da9f9eede7619f2c18e1fe2766a389dd6368f998572d2edc7cb9e36411',
  ),
};

// Enable the extra PCM feed only after the user installs the local model.
final _liveSpeechLanguage = ValueNotifier<String?>(null);

bool _repairSpeechPack = false;

String _speechFailure(BuildContext context, Object? stage) => switch (stage) {
  'pack' => tr(
    context,
    'Check or reinstall speech pack',
    'بستهٔ گفتار را دوباره نصب کنید',
  ),
  'decode' => tr(
    context,
    'Cannot decode audio · Retry',
    'خواندن صدا ممکن نشد · تلاش دوباره',
  ),
  'timeout' => tr(
    context,
    'Timed out · Retry',
    'زمان تبدیل تمام شد · تلاش دوباره',
  ),
  'document' || 'origin' || 'bootstrap' => tr(
    context,
    'Android WebView could not start local transcription · Retry',
    'تشخیص گفتار محلی در WebView شروع نشد · تلاش دوباره',
  ),
  'renderer' || 'webview' || 'model' || 'script' => tr(
    context,
    'Check Android WebView · Retry',
    'WebView اندروید را بررسی کنید · تلاش دوباره',
  ),
  _ => tr(
    context,
    'Transcription failed · Retry',
    'تبدیل انجام نشد · تلاش دوباره',
  ),
};

void _restoreLiveLanguage(Directory dir) {
  try {
    final preference = File('${dir.path}/live.lang');
    final lang = preference.existsSync() ? preference.readAsStringSync() : '';
    _liveSpeechLanguage.value =
        (lang == 'fa' || lang == 'en') &&
            _speechFiles.keys.every(
              (name) => File('${dir.path}/$name').existsSync(),
            )
        ? lang
        : null;
  } on FileSystemException {
    _liveSpeechLanguage.value = null;
  }
}

Future<String?> _showTinyAsr(
  BuildContext context, [
  Uint8List? clip,
  bool inline = false,
]) => showModalBottomSheet<String>(
  context: context,
  useSafeArea: true,
  isScrollControlled: true,
  builder: (_) => _SpeechPanel(
    clip,
    inline,
    LoomMessagingSessionScope.maybeOf(
      context,
    )?.onboarding.nodes.selectedEndpoint,
  ),
);

class _SpeechButton extends StatelessWidget {
  const _SpeechButton(this.clip);
  final Uint8List clip;

  @override
  Widget build(BuildContext context) => IconButton.filledTonal(
    tooltip: tr(context, 'Transcribe', 'تبدیل به متن'),
    icon: const Text(
      '→A',
      textDirection: TextDirection.ltr,
      style: TextStyle(fontWeight: FontWeight.w700),
    ),
    onPressed: () => _showTinyAsr(context, clip),
  );
}

class _SpeechPanel extends StatefulWidget {
  const _SpeechPanel(this.clip, this.inline, this.node);
  final bool inline;
  final Uri? node;
  final Uint8List? clip;
  @override
  State<_SpeechPanel> createState() => _SpeechPanelState();
}

class _SpeechPanelState extends State<_SpeechPanel>
    with WidgetsBindingObserver {
  static const _channel = MethodChannel('loom/tinyasr');
  Directory? _dir;
  HttpClient? _client;
  AudioRecorder? _mic;
  Timer? _timer;
  bool _installed = false;
  bool _busy = false;
  bool _recording = false;
  bool _closed = false;
  String _lang = _liveSpeechLanguage.value ?? 'fa';
  bool _useOrigin = false;
  String _text = '';
  String _status = '';

  bool get _active => mounted && !_closed && !LoomAppLock.instance.locked;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    LoomAppLock.instance.addListener(_locked);
    unawaited(
      _run(() async {
        final support = await getApplicationSupportDirectory();
        final dir = Directory('${support.path}/tinyasr-v1');
        _dir = dir;
        _restoreLiveLanguage(dir);
        _lang = _liveSpeechLanguage.value ?? _lang;
        _installed =
            !_repairSpeechPack &&
            _speechFiles.keys.every(
              (name) => File('${dir.path}/$name').existsSync(),
            );
        if (_installed && widget.clip != null && _active) await _recognize();
      }),
    );
  }

  Future<void> _saveLanguage(String? lang) async {
    final preference = File('${_dir!.path}/live.lang');
    await preference.writeAsString(lang ?? '', flush: true);
    _liveSpeechLanguage.value = lang;
  }

  void _locked() {
    if (LoomAppLock.instance.locked) {
      _close();
      if (mounted && ModalRoute.of(context)?.isCurrent == true) {
        Navigator.pop(context);
      }
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.paused && _mic != null) _stop();
  }

  void _close() {
    if (_closed) return;
    _closed = true;
    _timer?.cancel();
    _client?.close(force: true);
    unawaited(_mic?.dispose());
    _mic = null;
    unawaited(_cancelEngine());
  }

  Future<void> _cancelEngine() async {
    try {
      await _channel.invokeMethod<void>('cancel');
    } catch (_) {}
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    LoomAppLock.instance.removeListener(_locked);
    _close();
    super.dispose();
  }

  Future<void> _run(Future<void> Function() task) async {
    if (_busy || !_active) return;
    setState(() {
      _busy = true;
      _status = _text = '';
    });
    try {
      await task();
    } on PlatformException catch (error) {
      if (mounted && _active) {
        if (error.details == 'pack') {
          _repairSpeechPack = true;
          _installed = false;
        }
        _status = _speechFailure(context, error.details);
      }
    } catch (_) {
      if (mounted && _active) {
        _status = tr(
          context,
          'Speech unavailable. Check the pack, microphone and Android WebView.',
          'تبدیل گفتار ممکن نشد. بسته، میکروفون و WebView را بررسی کنید.',
        );
      }
    } finally {
      _timer?.cancel();
      if (_active) {
        await _cancelEngine();
        final mic = _mic;
        _mic = null;
        try {
          await mic?.dispose();
        } catch (_) {}
      }
      if (_active) {
        setState(() {
          _busy = _recording = false;
        });
      }
    }
  }

  Future<void> _install() async {
    final dir = await _dir!.create(recursive: true);
    if (!_active) return;
    final client = HttpClient()
      ..connectionTimeout = const Duration(seconds: 20)
      ..autoUncompress = false;
    _client = client;
    try {
      for (final item in _speechFiles.entries) {
        if (!_active) return;
        setState(() => _status = item.key);
        final home = widget.node;
        final local = !_useOrigin && home != null && home.scheme == 'https';
        final request = await client
            .getUrl(
              local
                  ? home.resolve('/web/speech/${item.key}')
                  : Uri.parse(item.value.$1),
            )
            .timeout(const Duration(seconds: 25));
        if (local) request.followRedirects = false;
        final response = await request.close().timeout(
          const Duration(seconds: 60),
        );
        if (response.statusCode != 200 ||
            response.redirects.any(
              (r) => r.location.hasScheme && !r.location.isScheme('https'),
            )) {
          throw const HttpException('Download failed');
        }
        final data = typed.BytesBuilder(copy: false);
        await for (final chunk in response.timeout(
          const Duration(seconds: 45),
        )) {
          if (!_active) return;
          if (data.length + chunk.length > 40 * 1024 * 1024) {
            throw const FormatException('Pack too large');
          }
          data.add(chunk);
        }
        final bytes = data.takeBytes();
        final hash = await Sha256().hash(bytes);
        final hex = hash.bytes
            .map((n) => n.toRadixString(16).padLeft(2, '0'))
            .join();
        if (hex != item.value.$2) throw const FormatException('Invalid pack');
        if (!_active) return;
        final path = '${dir.path}/${item.key}';
        await File('$path.part').writeAsBytes(bytes, flush: true);
        await File('$path.part').rename(path);
      }
      _repairSpeechPack = false;
      _installed = true;
      await _saveLanguage(_lang);
      _status = '';
    } finally {
      client.close(force: true);
      _client = null;
    }
  }

  Future<void> _stop() async {
    if (!_recording || !_active) return;
    setState(() => _recording = false);
    _timer?.cancel();
    try {
      await _mic?.stop();
    } catch (_) {
      await _mic?.dispose();
    }
  }

  Future<String> _invoke(String command, [Object? data]) async =>
      await _channel
          .invokeMethod<String>(command, data)
          .timeout(const Duration(seconds: 120)) ??
      '';

  Future<void> _recognize() async {
    if ((widget.clip?.length ?? 0) > 24 * 1024 * 1024) {
      _status = tr(
        context,
        'Clip exceeds 24 MB',
        'حجم فایل بیشتر از ۲۴ مگابایت است',
      );
      return;
    }
    _text = await _invoke('open', {'lang': _lang, 'clip': widget.clip});
    if (!_active) return;
    if (widget.clip == null) {
      final mic = AudioRecorder();
      _mic = mic;
      if (!await mic.hasPermission() || !_active) throw StateError('Mic');
      final stream = await mic.startStream(
        const RecordConfig(
          encoder: AudioEncoder.pcm16bits,
          sampleRate: 16000,
          numChannels: 1,
        ),
      );
      if (!_active) return;
      setState(() => _recording = true);
      _timer = Timer(const Duration(minutes: 2), _stop);
      await for (final pcm in stream) {
        if (!_active) return;
        final partial = await _invoke('push', pcm);
        if (!_active) return;
        if (_text != partial) setState(() => _text = partial);
      }
      if (!_active) return;
      _text = await _invoke('finish');
    }
    if (mounted &&
        _active &&
        widget.inline &&
        _text.trim().isNotEmpty &&
        ModalRoute.of(context)?.isCurrent == true) {
      Navigator.pop(context, _text.trim());
      return;
    }
    if (mounted && _active && _text.isEmpty) {
      _status = tr(context, 'No speech detected', 'گفتاری شنیده نشد');
    }
  }

  @override
  Widget build(BuildContext context) {
    if (!_active) return const SizedBox.shrink();
    final live = widget.clip == null;
    return SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    'Telegram TinyASR',
                    style: Theme.of(context).textTheme.titleLarge,
                  ),
                ),
                IconButton(
                  onPressed: () => Navigator.pop(context),
                  icon: const Icon(LoomIcons.close),
                ),
              ],
            ),
            Text(
              tr(
                context,
                'English + Persian · 32.9 MB. Audio stays on this device.',
                'فارسی و انگلیسی · ۳۲٫۹ مگابایت. صدا روی دستگاه می‌ماند.',
              ),
            ),
            if (!_installed && widget.node?.scheme == 'https')
              SwitchListTile.adaptive(
                title: Text(
                  tr(
                    context,
                    'Download from GitHub and Hugging Face instead of Home Node',
                    'دانلود از گیت‌هاب و هاگینگ فیس به‌جای نود',
                  ),
                ),
                value: _useOrigin,
                onChanged: _busy ? null : (v) => setState(() => _useOrigin = v),
              ),
            if (_installed)
              SwitchListTile.adaptive(
                title: Text(
                  tr(
                    context,
                    'Live transcript above voice notes',
                    'نمایش متن زنده بالای ضبط ویس',
                  ),
                ),
                value: _liveSpeechLanguage.value != null,
                onChanged: _busy
                    ? null
                    : (v) => _run(() => _saveLanguage(v ? _lang : null)),
              ),
            if (_installed)
              SegmentedButton<String>(
                segments: const [
                  ButtonSegment(value: 'fa', label: Text('فارسی')),
                  ButtonSegment(value: 'en', label: Text('English')),
                ],
                selected: {_lang},
                onSelectionChanged: _busy
                    ? null
                    : (s) => _run(() async {
                        _lang = s.single;
                        if (_liveSpeechLanguage.value != null) {
                          await _saveLanguage(_lang);
                        }
                        _text = '';
                      }),
              ),
            if (_status.isNotEmpty) Text(_status),
            if (_busy) const LinearProgressIndicator(),
            if (_text.isNotEmpty) SelectableText(_text),
            if (_recording)
              FilledButton(
                onPressed: _stop,
                child: Text(tr(context, 'Stop', 'توقف')),
              ),
            if (!_busy && _dir != null)
              Wrap(
                spacing: 8,
                children: [
                  if (_installed && _text.isNotEmpty && live)
                    FilledButton(
                      onPressed: () => Navigator.pop(context, _text),
                      child: Text(tr(context, 'Insert', 'درج متن')),
                    ),
                  FilledButton(
                    onPressed: () => _run(() async {
                      if (!_installed) {
                        await _install();
                        if (live || !_active) return;
                      }
                      await _recognize();
                    }),
                    child: Text(
                      !_installed
                          ? tr(context, 'Download pack', 'دانلود بسته')
                          : live
                          ? tr(context, 'Dictate', 'دیکته')
                          : tr(context, 'Transcribe', 'تبدیل به متن'),
                    ),
                  ),
                  TextButton(
                    onPressed: () => _run(() async {
                      if (await _dir!.exists()) {
                        await _dir!.delete(recursive: true);
                      }
                      _installed = false;
                      _liveSpeechLanguage.value = null;
                    }),
                    child: Text(tr(context, 'Remove pack', 'حذف بسته')),
                  ),
                ],
              ),
          ],
        ),
      ),
    );
  }
}
