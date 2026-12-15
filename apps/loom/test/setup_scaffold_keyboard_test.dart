import 'package:loom_design/loom_design.dart';
import 'package:loom_next/features/onboarding/presentation/onboarding_chrome.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  for (final direction in TextDirection.values) {
    testWidgets(
      'setup keeps subtitle when keyboard leaves room in $direction',
      (tester) async {
        tester.view.physicalSize = const Size(400, 900);
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        await tester.pumpWidget(
          MaterialApp(
            theme: LoomTheme.dark(),
            home: MediaQuery(
              data: const MediaQueryData(
                size: Size(400, 900),
                viewInsets: EdgeInsets.only(bottom: 180),
                disableAnimations: true,
              ),
              child: Directionality(
                textDirection: direction,
                child: LoomOnboardingShell(
                  step: 2,
                  title: 'Create your identity',
                  subtitle: 'Choose a name for your account.',
                  ctaLabel: 'Continue',
                  onCta: () {},
                  child: const TextField(key: ValueKey('setup-form-field')),
                ),
              ),
            ),
          ),
        );

        expect(find.text('Choose a name for your account.'), findsOneWidget);
        expect(find.byKey(const ValueKey('setup-form-field')), findsOneWidget);
        expect(find.text('Continue'), findsOneWidget);
        expect(tester.takeException(), isNull);
      },
    );
  }

  testWidgets('tight keyboard layout hides subtitle but keeps form and CTA', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(360, 720);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      MaterialApp(
        theme: LoomTheme.light(),
        home: MediaQuery(
          data: const MediaQueryData(
            size: Size(360, 720),
            viewInsets: EdgeInsets.only(bottom: 300),
            textScaler: TextScaler.linear(1.6),
            disableAnimations: true,
          ),
          child: Directionality(
            textDirection: TextDirection.rtl,
            child: LoomOnboardingShell(
              step: 2,
              title: 'Create your identity',
              subtitle: 'This detail can move out of the way while typing.',
              ctaLabel: 'Continue',
              onCta: () {},
              child: const TextField(key: ValueKey('setup-form-field')),
            ),
          ),
        ),
      ),
    );

    expect(
      find.text('This detail can move out of the way while typing.'),
      findsNothing,
    );
    await tester.ensureVisible(find.byKey(const ValueKey('setup-form-field')));
    expect(find.byKey(const ValueKey('setup-form-field')), findsOneWidget);
    expect(find.text('Continue'), findsOneWidget);
    expect(tester.getRect(find.text('Continue')).bottom, lessThan(420));
    expect(tester.takeException(), isNull);
  });
}

