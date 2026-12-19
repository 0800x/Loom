import 'package:loom_design/loom_design.dart';
import 'package:flutter/material.dart';

import '../../../app/loom_strings.dart';
import '../../nodes/application/node_directory_controller.dart';
import '../application/onboarding_controller.dart';
import 'onboarding_chrome.dart';
import 'onboarding_errors.dart';
import 'username_validation.dart';

class IdentityCreationScreen extends StatefulWidget {
  const IdentityCreationScreen({super.key});
  @override
  State<IdentityCreationScreen> createState() => _IdentityCreationScreenState();
}

class _IdentityCreationScreenState extends State<IdentityCreationScreen> {
  final _form = GlobalKey<FormState>();
  final username = TextEditingController();
  final displayName = TextEditingController();
  final password = TextEditingController();
  int stage = 0;
  bool obscure = true;
  void _back() {
    FocusScope.of(context).unfocus();
    if (stage > 0 && !submitting) setState(() => stage--);
  }

  bool submitting = false;

  @override
  void dispose() {
    username.dispose();
    displayName.dispose();
    password.dispose();
    super.dispose();
  }

  Future<void> _continue() async {
    if (submitting || !(_form.currentState?.validate() ?? false)) {
      return;
    }
    FocusScope.of(context).unfocus();
    if (stage < 2) {
      setState(() => stage++);
      return;
    }
    setState(() => submitting = true);
    try {
      final ok = await LoomOnboardingScope.of(context).createIdentity(
        username: username.text,
        displayName: displayName.text,
        password: password.text,
      );
      if (mounted && ok) {
        await Navigator.pushNamed(context, '/recovery');
      }
    } finally {
      if (mounted) {
        setState(() => submitting = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final controller = LoomOnboardingScope.of(context);
    final node = LoomNodeDirectoryScope.of(context).selectedNode;
    final busy =
        submitting ||
        controller.status == LoomOnboardingStatus.creatingIdentity;
    final name = displayName.text.trim();
    final reduce = LoomAccessibility.fromContext(context).reduceMotion;
    final motion = reduce ? Duration.zero : LoomMotion.component;
    return PopScope(
      canPop: stage == 0 && !busy,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop && !busy && stage > 0) _back();
      },
      child: LoomOnboardingShell(
        step: 2,
        canPop: !busy,
        title: switch (stage) {
          0 => tr(context, 'What’s your name?', 'اسمت چیه؟'),
          1 => tr(context, 'Welcome, $name', 'خوش اومدی، $name'),
          _ => tr(context, 'Protect your account', 'برای حسابت رمز بذار'),
        },
        subtitle: switch (stage) {
          0 => tr(
            context,
            'This is what friends see in chats.',
            'دوستات توی چت این اسم رو می‌بینن.',
          ),
          1 => tr(
            context,
            'Pick a username so friends can find you.',
            'یه نام کاربری انتخاب کن تا دوستات پیدات کنن.',
          ),
          _ => tr(
            context,
            'Next, save your recovery kit.',
            'قدم بعدی، ذخیرهٔ عبارت بازیابیه.',
          ),
        },
        error: controller.errorMessage == null
            ? null
            : loomOnboardingErrorText(context, controller.errorMessage!),
        ctaLabel: tr(context, 'Continue', 'ادامه'),
        onCta: busy ? null : _continue,
        ctaBusy: busy,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (MediaQuery.viewInsetsOf(context).bottom == 0) ...[
              Center(
                child: AnimatedSwitcher(
                  duration: motion,
                  transitionBuilder: (child, anim) =>
                      ScaleTransition(scale: anim, child: child),
                  child: CircleAvatar(
                    key: ValueKey(stage),
                    radius: 32,
                    backgroundColor: context.loom.primaryContainer,
                    child: Icon(
                      switch (stage) {
                        0 => LoomIcons.person_outline_rounded,
                        1 => LoomIcons.hub_outlined,
                        _ => LoomIcons.lock_outline_rounded,
                      },
                      size: 29,
                      color: context.loom.primaryStrong,
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 18),
            ],
            Row(
              children: [
                for (var i = 0; i < 3; i++)
                  Expanded(
                    child: AnimatedContainer(
                      duration: motion,
                      height: 4,
                      margin: const EdgeInsets.symmetric(horizontal: 3),
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(4),
                        color: i <= stage
                            ? context.loom.primary
                            : context.loom.border,
                      ),
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 22),
            TweenAnimationBuilder<double>(
              key: ValueKey(stage),
              tween: Tween(begin: reduce ? 1 : 0, end: 1),
              duration: motion,
              curve: Curves.easeOutCubic,
              builder: (context, t, child) => Opacity(
                opacity: t,
                child: Transform.translate(
                  offset: Offset(0, 12 * (1 - t)),
                  child: child,
                ),
              ),
              child: Form(
                key: _form,
                autovalidateMode: AutovalidateMode.onUserInteraction,
                child: AutofillGroup(
                  child: Column(
                    children: [
                      if (stage == 0)
                        TextFormField(
                          controller: displayName,
                          onFieldSubmitted: (_) => _continue(),
                          enabled: !busy,
                          maxLength: 80,
                          textCapitalization: TextCapitalization.words,
                          textInputAction: TextInputAction.next,
                          autofillHints: const [AutofillHints.nickname],
                          validator: (value) =>
                              value == null || value.trim().isEmpty
                              ? tr(
                                  context,
                                  'Enter the name people will see.',
                                  'نامی که دیگران می‌بینند را وارد کنید.',
                                )
                              : null,
                          decoration: InputDecoration(
                            labelText: tr(context, 'Your name', 'نام شما'),
                            prefixIcon: const Icon(
                              LoomIcons.person_outline_rounded,
                            ),
                          ),
                        ),
                      if (stage == 1) ...[
                        TextFormField(
                          controller: username,
                          onFieldSubmitted: (_) => _continue(),
                          enabled: !busy,
                          maxLength: 32,
                          textDirection: TextDirection.ltr,
                          textInputAction: TextInputAction.next,
                          autocorrect: false,
                          enableSuggestions: false,
                          autofillHints: const [AutofillHints.newUsername],
                          validator: (value) {
                            final issue = inspectLoomUsername(value ?? '');
                            return switch (issue) {
                              LoomUsernameIssue.none => null,
                              LoomUsernameIssue.empty => tr(
                                context,
                                'Enter a username.',
                                'نام کاربری را وارد کنید.',
                              ),
                              LoomUsernameIssue.tooShort => tr(
                                context,
                                'Use at least 3 characters: English letters, numbers, _ . or -.',
                                'حداقل ۳ نویسه: حرف یا عدد انگلیسی، _ . یا -.',
                              ),
                              LoomUsernameIssue.tooLong => tr(
                                context,
                                'Usernames can be up to 32 characters.',
                                'نام کاربری حداکثر ۳۲ نویسه دارد.',
                              ),
                              LoomUsernameIssue.badStart => tr(
                                context,
                                'Start with a lowercase English letter, number, or _.',
                                'با حرف کوچک انگلیسی، عدد یا _ شروع کنید.',
                              ),
                              LoomUsernameIssue.badCharacters => tr(
                                context,
                                'Use only English letters, numbers, _ . or -.',
                                'فقط حرف یا عدد انگلیسی، _ . یا - استفاده کنید.',
                              ),
                            };
                          },
                          decoration: InputDecoration(
                            labelText: tr(context, 'Username', 'نام کاربری'),
                            prefixText: '@',
                            suffixIcon:
                                ValueListenableBuilder<TextEditingValue>(
                                  valueListenable: username,
                                  builder: (context, value, _) {
                                    if (inspectLoomUsername(value.text) !=
                                        LoomUsernameIssue.none) {
                                      return const SizedBox.shrink();
                                    }
                                    return ExcludeSemantics(
                                      child: Icon(
                                        LoomIcons.check_rounded,
                                        color: context.loom.connectivity,
                                      ),
                                    );
                                  },
                                ),
                          ),
                        ),
                        ValueListenableBuilder<TextEditingValue>(
                          valueListenable: username,
                          builder: (context, value, _) => Align(
                            alignment: AlignmentDirectional.centerStart,
                            child: Text(
                              '@${value.text.isEmpty ? 'username' : value.text}:${node?.domain ?? '…'}',
                              textDirection: TextDirection.ltr,
                              style: Theme.of(context).textTheme.bodySmall,
                            ),
                          ),
                        ),
                      ],
                      if (stage == 2)
                        TextFormField(
                          controller: password,
                          enabled: !busy,
                          obscureText: obscure,
                          textDirection: TextDirection.ltr,
                          textInputAction: TextInputAction.done,
                          autocorrect: false,
                          enableSuggestions: false,
                          autofillHints: const [AutofillHints.newPassword],
                          onFieldSubmitted: (_) => _continue(),
                          validator: (value) =>
                              value == null ||
                                  value.length < 12 ||
                                  value.length > 256
                              ? tr(
                                  context,
                                  'Use a password with 12–256 characters.',
                                  'گذرواژه باید ۱۲ تا ۲۵۶ نویسه داشته باشد.',
                                )
                              : null,
                          decoration: InputDecoration(
                            labelText: tr(context, 'Password', 'گذرواژه'),
                            helperText: tr(
                              context,
                              'At least 12 characters. You’ll use this to sign in.',
                              'حداقل ۱۲ نویسه؛ برای ورود به حساب استفاده می‌شود.',
                            ),
                            suffixIcon: IconButton(
                              onPressed: () =>
                                  setState(() => obscure = !obscure),
                              tooltip: obscure
                                  ? tr(
                                      context,
                                      'Show password',
                                      'نمایش گذرواژه',
                                    )
                                  : tr(
                                      context,
                                      'Hide password',
                                      'پنهان کردن گذرواژه',
                                    ),
                              icon: Icon(
                                obscure
                                    ? LoomIcons.visibility_outlined
                                    : LoomIcons.visibility_off_outlined,
                              ),
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
              ),
            ),
            if (stage > 0)
              Align(
                alignment: AlignmentDirectional.centerStart,
                child: TextButton.icon(
                  onPressed: busy ? null : _back,
                  icon: const LoomDirectionalIcon(LoomIcons.arrow_back_rounded),
                  label: Text(
                    stage == 1
                        ? tr(context, 'Edit name', 'ویرایش نام')
                        : tr(context, 'Edit username', 'ویرایش نام کاربری'),
                  ),
                ),
              ),
            const SizedBox(height: LoomSpacing.md),
            Text(
              tr(
                context,
                'Your account will be hosted by ${node?.name ?? '…'}.',
                'حساب شما روی ${node?.name ?? '…'} میزبانی می‌شود.',
              ),
              style: Theme.of(context).textTheme.bodySmall,
            ),
          ],
        ),
      ),
    );
  }
}
