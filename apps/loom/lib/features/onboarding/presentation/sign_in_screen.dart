import 'package:loom_crypto_bridge/loom_crypto_bridge.dart';
import 'package:loom_design/loom_design.dart';
import 'package:loom_protocol/loom_protocol.dart';
import 'package:flutter/material.dart';

import '../../../app/loom_strings.dart';
import '../application/device_link_service.dart';
import '../application/onboarding_controller.dart';
import 'onboarding_chrome.dart';
import 'onboarding_errors.dart';
import 'onboarding_flow.dart';

class LoomSignInScreen extends StatefulWidget {
  const LoomSignInScreen({
    this.localIdentityProbe,
    this.onUseAnotherAccount,
    super.key,
  });

  final Future<bool> Function()? localIdentityProbe;
  final Future<void> Function()? onUseAnotherAccount;

  @override
  State<LoomSignInScreen> createState() => _LoomSignInScreenState();
}

class _LoomSignInScreenState extends State<LoomSignInScreen> {
  final _form = GlobalKey<FormState>();
  final nodeDomain = TextEditingController();
  final username = TextEditingController();
  final password = TextEditingController();
  final LoomPasswordLoginBootstrap _bootstrap = LoomPasswordLoginBootstrap();
  bool obscurePassword = true;
  bool identityCheckStarted = false;
  bool checkingIdentity = true;
  bool identityCheckFailed = false;
  bool hasLocalIdentity = false;
  bool nodePrefilled = false;
  bool submitting = false;
  bool switchingAccount = false;
  String? localError;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final controller = LoomOnboardingScope.of(context);
    if (!nodePrefilled) {
      nodePrefilled = true;
      final selected = controller.nodes.selectedNode;
      if (selected != null && controller.nodes.selectedNodeVerified) {
        nodeDomain.text = selected.domain;
      }
    }
    if (!identityCheckStarted) {
      identityCheckStarted = true;
      _checkIdentity(controller);
    }
  }

  Future<void> _checkIdentity(LoomOnboardingController controller) async {
    setState(() {
      checkingIdentity = true;
      identityCheckFailed = false;
      localError = null;
    });
    try {
      var available =
          controller.pendingIdentity != null ||
          controller.committedIdentity != null;
      if (!available) {
        final probe = widget.localIdentityProbe;
        available = probe != null
            ? await probe()
            : await LoomIdentityCoreV1().readIdentity() != null;
      }
      if (mounted) {
        setState(() {
          hasLocalIdentity = available;
          checkingIdentity = false;
        });
      }
    } catch (_) {
      if (mounted) {
        setState(() {
          checkingIdentity = false;
          identityCheckFailed = true;
          localError = tr(
            context,
            'Could not read this device’s identity. You can try signing in again or use your recovery words.',
            'هویت این دستگاه خوانده نشد. می‌توانید دوباره وارد شوید یا از واژه‌های بازیابی استفاده کنید.',
          );
        });
      }
    }
  }

  Future<void> _chooseNode() async {
    await Navigator.pushNamed(
      context,
      '/nodes',
      arguments: LoomNodeSelectionPurpose.signIn,
    );
    if (!mounted) {
      return;
    }
    final nodes = LoomOnboardingScope.of(context).nodes;
    if (nodes.selectedNodeVerified && nodes.selectedNode != null) {
      setState(() => nodeDomain.text = nodes.selectedNode!.domain);
    }
  }

  @override
  void dispose() {
    nodeDomain.dispose();
    username.dispose();
    password.dispose();
    super.dispose();
  }

  Future<void> _useAnotherAccount() async {
    final action = widget.onUseAnotherAccount;
    if (action == null || submitting || switchingAccount) return;
    setState(() {
      switchingAccount = true;
      localError = null;
    });
    try {
      await action();
    } catch (_) {
      if (mounted) {
        setState(() {
          localError = tr(
            context,
            'Could not open a separate account space. Your current account was not changed.',
            'فضای حساب جداگانه باز نشد. حساب فعلی شما تغییر نکرد.',
          );
        });
      }
    } finally {
      if (mounted) setState(() => switchingAccount = false);
    }
  }

  Future<void> _signIn() async {
    if (submitting ||
        switchingAccount ||
        checkingIdentity ||
        identityCheckFailed ||
        !(_form.currentState?.validate() ?? false)) {
      return;
    }
    FocusScope.of(context).unfocus();
    final controller = LoomOnboardingScope.of(context);
    setState(() {
      submitting = true;
      localError = null;
    });
    try {
      if (hasLocalIdentity) {
        final ok = await controller.signIn(
          nodeDomain: nodeDomain.text,
          username: username.text,
          password: password.text,
        );
        if (!mounted || !ok) {
          return;
        }
        Navigator.pushNamedAndRemoveUntil(context, '/messenger', (_) => false);
        return;
      }

      final pending = await _bootstrap.authenticateNewDevice(
        onboarding: controller,
        nodeDomain: nodeDomain.text,
        username: username.text,
        password: password.text,
      );
      if (!mounted) {
        return;
      }
      password.clear();
      Navigator.pushReplacementNamed(
        context,
        '/link-device',
        arguments: pending,
      );
    } catch (error) {
      if (!mounted) {
        return;
      }
      final message = error is LoomProtocolException
          ? error.message
          : error.toString().replaceAll(RegExp(r'[\r\n]+'), ' ');
      setState(() {
        localError = message == 'invalid_credentials'
            ? tr(
                context,
                'The username or password is incorrect.',
                'نام کاربری یا رمز عبور نادرست است.',
              )
            : message;
      });
    } finally {
      if (mounted) {
        setState(() => submitting = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final controller = LoomOnboardingScope.of(context);
    final busy =
        submitting ||
        switchingAccount ||
        controller.status == LoomOnboardingStatus.registering;
    final lockedNode =
        controller.nodes.selectedNodeVerified &&
        controller.nodes.selectedNode != null;

    return LoomOnboardingShell(
      canPop: !busy,
      title: tr(context, 'Welcome back', 'خوش برگشتی'),
      subtitle: checkingIdentity
          ? tr(context, 'Checking this device…', 'در حال بررسی این دستگاه…')
          : hasLocalIdentity
          ? tr(
              context,
              'Enter your password to continue.',
              'برای ادامه گذرواژه را وارد کنید.',
            )
          : tr(
              context,
              'Sign in, then securely link this device or restore your recovery words.',
              'وارد شوید و دستگاه را امن متصل کنید یا از واژه‌های بازیابی استفاده کنید.',
            ),
      error: localError != null
          ? loomOnboardingErrorText(context, localError!)
          : controller.errorMessage == null
          ? null
          : loomOnboardingErrorText(context, controller.errorMessage!),
      ctaLabel: !hasLocalIdentity && !checkingIdentity
          ? tr(context, 'Sign in and link device', 'ورود و اتصال دستگاه')
          : tr(context, 'Sign in', 'ورود'),
      ctaIcon: busy
          ? null
          : (hasLocalIdentity
                ? LoomIcons.arrow_forward_rounded
                : LoomIcons.qr_code_rounded),
      onCta: busy || checkingIdentity || identityCheckFailed ? null : _signIn,
      ctaBusy: busy,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          LoomGlassSurface(
            blur: false,
            radius: LoomRadii.surface,
            strength: LoomGlassStrength.standard,
            padding: const EdgeInsets.all(LoomSpacing.md),
            child: Form(
              key: _form,
              autovalidateMode: AutovalidateMode.onUserInteraction,
              child: AutofillGroup(
                child: Column(
                  children: [
                    Directionality(
                      textDirection: TextDirection.ltr,
                      child: TextFormField(
                        controller: nodeDomain,
                        keyboardType: TextInputType.url,
                        textInputAction: TextInputAction.next,
                        validator: (value) =>
                            value == null || value.trim().isEmpty
                            ? tr(
                                context,
                                'Enter your server address.',
                                'نشانی سرور را وارد کنید.',
                              )
                            : null,
                        enabled: !busy,
                        readOnly: lockedNode,
                        autocorrect: false,
                        enableSuggestions: false,
                        decoration: InputDecoration(
                          labelText: tr(context, 'Home server', 'سرور میزبان'),
                          hintText: '192.168.1.10:7483 or chat.example.org',
                          suffixIcon: lockedNode
                              ? const Icon(LoomIcons.verified_user_outlined)
                              : null,
                        ),
                      ),
                    ),
                    const SizedBox(height: LoomSpacing.sm),
                    Directionality(
                      textDirection: TextDirection.ltr,
                      child: TextFormField(
                        controller: username,
                        textInputAction: TextInputAction.next,
                        autofillHints: const [AutofillHints.username],
                        validator: (value) =>
                            value == null || value.trim().isEmpty
                            ? tr(
                                context,
                                'Enter your username.',
                                'نام کاربری را وارد کنید.',
                              )
                            : null,
                        enabled: !busy,
                        autocorrect: false,
                        enableSuggestions: false,
                        decoration: InputDecoration(
                          labelText: tr(context, 'Username', 'نام کاربری'),
                        ),
                      ),
                    ),
                    const SizedBox(height: LoomSpacing.sm),
                    Directionality(
                      textDirection: TextDirection.ltr,
                      child: TextFormField(
                        controller: password,
                        textInputAction: TextInputAction.done,
                        autofillHints: const [AutofillHints.password],
                        validator: (value) => value == null || value.isEmpty
                            ? tr(
                                context,
                                'Enter your password.',
                                'گذرواژه را وارد کنید.',
                              )
                            : null,
                        enabled: !busy,
                        obscureText: obscurePassword,
                        autocorrect: false,
                        enableSuggestions: false,
                        onFieldSubmitted: busy ? null : (_) => _signIn(),
                        decoration: InputDecoration(
                          labelText: tr(context, 'Password', 'رمز عبور'),
                          suffixIcon: IconButton(
                            tooltip: obscurePassword
                                ? tr(context, 'Show password', 'نمایش گذرواژه')
                                : tr(
                                    context,
                                    'Hide password',
                                    'پنهان کردن گذرواژه',
                                  ),
                            onPressed: () => setState(
                              () => obscurePassword = !obscurePassword,
                            ),
                            icon: Icon(
                              obscurePassword
                                  ? LoomIcons.visibility_rounded
                                  : LoomIcons.visibility_off_rounded,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
          if (identityCheckFailed)
            TextButton.icon(
              onPressed: busy || checkingIdentity
                  ? null
                  : () => _checkIdentity(controller),
              icon: const Icon(LoomIcons.refresh_rounded),
              label: Text(
                tr(context, 'Retry device check', 'بررسی دوبارهٔ دستگاه'),
              ),
            ),
          const SizedBox(height: LoomSpacing.sm),
          OutlinedButton.icon(
            onPressed: busy
                ? null
                : () => Navigator.pushNamed(context, '/restore'),
            icon: const Icon(LoomIcons.key_rounded),
            label: Text(
              tr(
                context,
                'Use recovery words instead',
                'استفاده از واژه‌های بازیابی',
              ),
            ),
          ),
          if (hasLocalIdentity && widget.onUseAnotherAccount != null) ...[
            const SizedBox(height: LoomSpacing.xs),
            TextButton.icon(
              onPressed: busy ? null : _useAnotherAccount,
              icon: const Icon(LoomIcons.person_add_alt_1_rounded),
              label: Text(
                tr(
                  context,
                  'Sign in to another account on this device',
                  'ورود به حساب دیگری در این دستگاه',
                ),
                textAlign: TextAlign.center,
              ),
            ),
          ],
          ...[
            const SizedBox(height: LoomSpacing.xs),
            TextButton(
              onPressed: busy ? null : _chooseNode,
              child: Text(
                tr(
                  context,
                  lockedNode ? 'Change home server' : 'Choose home server',
                  lockedNode ? 'تغییر سرور میزبان' : 'انتخاب سرور میزبان',
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}
