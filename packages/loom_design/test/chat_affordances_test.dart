import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:loom_design/loom_design.dart';

Widget _host(Widget child, {bool reduceMotion = false, double textScale = 1}) =>
    MaterialApp(
      theme: LoomTheme.light(),
      builder: (context, page) {
        final media = MediaQuery.of(context);
        return MediaQuery(
          data: media.copyWith(
            disableAnimations: reduceMotion,
            textScaler: TextScaler.linear(textScale),
          ),
          child: page!,
        );
      },
      home: Scaffold(body: Center(child: child)),
    );

void main() {
  group('date chip and unread divider', () {
    testWidgets('date chip shows its label as a header', (tester) async {
      await tester.pumpWidget(_host(const LoomStickyDateChip(label: 'Today')));
      expect(find.text('Today'), findsOneWidget);
      expect(find.bySemanticsLabel('Today'), findsOneWidget);
    });

    testWidgets('unread divider renders its label between two rules', (
      tester,
    ) async {
      await tester.pumpWidget(
        _host(const SizedBox(
            width: 300, child: LoomUnreadDivider(label: 'New messages'))),
      );
      expect(find.text('New messages'), findsOneWidget);
      expect(find.byType(Divider), findsNWidgets(2));
    });
  });

  group('scroll-to-bottom badge', () {
    testWidgets('hidden badge does not take taps and reports zero opacity', (
      tester,
    ) async {
      var taps = 0;
      await tester.pumpWidget(
        _host(
          LoomScrollToBottomBadge(
            visible: false,
            onPressed: () => taps++,
            semanticsLabel: 'Jump to latest',
          ),
        ),
      );
      await tester.pumpAndSettle();
      final opacity = tester.widget<AnimatedOpacity>(
        find.byType(AnimatedOpacity),
      );
      expect(opacity.opacity, 0);
      await tester.tap(find.byType(InkWell), warnIfMissed: false);
      expect(taps, 0);
    });

    testWidgets('visible badge fires once and shows the unread count', (
      tester,
    ) async {
      var taps = 0;
      await tester.pumpWidget(
        _host(
          LoomScrollToBottomBadge(
            visible: true,
            unreadCount: 3,
            onPressed: () => taps++,
            semanticsLabel: 'Jump to latest',
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('3'), findsOneWidget);
      expect(find.bySemanticsLabel('Jump to latest, 3'), findsOneWidget);
      await tester.tap(find.byType(InkWell));
      expect(taps, 1);
      expect(tester.getSize(find.byType(InkWell)).width,
          greaterThanOrEqualTo(LoomSizing.minTouch));
    });
  });

  group('failed message shake', () {
    testWidgets('shakes when triggered and returns to rest', (tester) async {
      Widget build(bool shake) => _host(
            LoomShake(
                shake: shake, child: const SizedBox(width: 120, height: 40)),
          );
      await tester.pumpWidget(build(false));
      await tester.pumpWidget(build(true));
      await tester.pump(const Duration(milliseconds: 60));
      final moved = tester.widget<Transform>(
        find.descendant(
          of: find.byType(LoomShake),
          matching: find.byType(Transform),
        ),
      );
      expect(moved.transform.getTranslation().x, isNot(0));
      await tester.pumpAndSettle();
      final rest = tester.widget<Transform>(
        find.descendant(
          of: find.byType(LoomShake),
          matching: find.byType(Transform),
        ),
      );
      expect(rest.transform.getTranslation().x, 0);
    });

    testWidgets('reduce-motion skips the shake entirely', (tester) async {
      Widget build(bool shake) => _host(
            LoomShake(
                shake: shake, child: const SizedBox(width: 120, height: 40)),
            reduceMotion: true,
          );
      await tester.pumpWidget(build(false));
      await tester.pumpWidget(build(true));
      await tester.pump(const Duration(milliseconds: 60));
      final moved = tester.widget<Transform>(
        find.descendant(
          of: find.byType(LoomShake),
          matching: find.byType(Transform),
        ),
      );
      expect(moved.transform.getTranslation().x, 0);
    });
  });

  group('reaction picker', () {
    const reactions = ['👍', '❤️', '😂', '😮'];

    testWidgets('tap selects the reaction under the finger', (tester) async {
      String? picked;
      await tester.pumpWidget(
        _host(
          LoomReactionPicker(
            reactions: reactions,
            onSelected: (emoji) => picked = emoji,
          ),
        ),
      );
      final origin = tester.getTopLeft(find.byType(LoomReactionPicker));
      await tester.tapAt(origin + const Offset(kLoomReactionSlot * 1.5, 20));
      await tester.pump();
      expect(picked, '❤️');
    });

    testWidgets(
        'drag across slots picks the reaction under the finger on release', (
      tester,
    ) async {
      String? picked;
      await tester.pumpWidget(
        _host(
          LoomReactionPicker(
            reactions: reactions,
            onSelected: (emoji) => picked = emoji,
          ),
        ),
      );
      final origin = tester.getTopLeft(find.byType(LoomReactionPicker));
      final start = origin + const Offset(22, 20);
      final end = origin + const Offset(kLoomReactionSlot * 2.5, 20);
      await tester.dragFrom(start, end - start);
      await tester.pump();
      expect(picked, '😂');
    });

    testWidgets('dragging off the row picks nothing', (tester) async {
      String? picked;
      await tester.pumpWidget(
        _host(
          LoomReactionPicker(
            reactions: reactions,
            onSelected: (emoji) => picked = emoji,
          ),
        ),
      );
      final origin = tester.getTopLeft(find.byType(LoomReactionPicker));
      final start = origin + const Offset(22, 20);
      await tester.dragFrom(start, const Offset(-200, 0));
      await tester.pump();
      expect(picked, isNull);
    });
  });

  group('long-press overlay', () {
    testWidgets('choosing an action closes the overlay and calls back', (
      tester,
    ) async {
      var copied = 0;
      await tester.pumpWidget(
        _host(
          Builder(
            builder: (context) => TextButton(
              onPressed: () => showLoomMessageOverlay(
                context,
                preview: const Text('Hello there'),
                reactions: const ['👍', '❤️'],
                onReact: (_) {},
                closeLabel: 'Close',
                actions: [
                  LoomMessageOverlayAction(
                    label: 'Copy',
                    icon: LoomIcons.copy_rounded,
                    onSelected: () => copied++,
                  ),
                ],
              ),
              child: const Text('Open'),
            ),
          ),
        ),
      );
      await tester.tap(find.text('Open'));
      await tester.pumpAndSettle();
      expect(find.byType(LoomReactionPicker), findsOneWidget);
      await tester.tap(find.text('Copy'));
      await tester.pumpAndSettle();
      expect(copied, 1);
      expect(find.byType(LoomReactionPicker), findsNothing);
    });

    testWidgets('choosing a reaction reports it and closes the overlay', (
      tester,
    ) async {
      String? reacted;
      await tester.pumpWidget(
        _host(
          Builder(
            builder: (context) => TextButton(
              onPressed: () => showLoomMessageOverlay(
                context,
                preview: const Text('Hi'),
                reactions: const ['👍', '❤️'],
                onReact: (emoji) => reacted = emoji,
                actions: const [],
                closeLabel: 'Close',
              ),
              child: const Text('Open'),
            ),
          ),
        ),
      );
      await tester.tap(find.text('Open'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('❤️'));
      await tester.pumpAndSettle();
      expect(reacted, '❤️');
      expect(find.byType(LoomReactionPicker), findsNothing);
    });
  });

  group('message info sheet', () {
    testWidgets('shows only the real steps it was given', (tester) async {
      await tester.pumpWidget(
        _host(
          Builder(
            builder: (context) => TextButton(
              onPressed: () => showLoomMessageInfoSheet(
                context,
                title: 'Message info',
                steps: [
                  const LoomRouteStep(
                    label: 'Sent from this device',
                    icon: LoomIcons.schedule_rounded,
                  ),
                  const LoomRouteStep(
                    label: 'Delivered',
                    icon: LoomIcons.done_all_rounded,
                  ),
                ],
              ),
              child: const Text('Info'),
            ),
          ),
        ),
      );
      await tester.tap(find.text('Info'));
      await tester.pumpAndSettle();
      expect(find.text('Message info'), findsOneWidget);
      expect(find.text('Sent from this device'), findsOneWidget);
      expect(find.text('Delivered'), findsOneWidget);
      expect(find.byType(LoomRouteThread), findsOneWidget);
    });

    testWidgets('no known steps shows the empty label, not a fake route', (
      tester,
    ) async {
      await tester.pumpWidget(
        _host(
          Builder(
            builder: (context) => TextButton(
              onPressed: () => showLoomMessageInfoSheet(
                context,
                title: 'Message info',
                steps: const [],
                emptyLabel: 'No delivery details yet',
              ),
              child: const Text('Info'),
            ),
          ),
        ),
      );
      await tester.tap(find.text('Info'));
      await tester.pumpAndSettle();
      expect(find.text('No delivery details yet'), findsOneWidget);
      expect(find.byType(LoomRouteThread), findsNothing);
    });
  });

  group('connectivity row', () {
    testWidgets('offline row states the problem and is a live region', (
      tester,
    ) async {
      await tester.pumpWidget(
        _host(
          const SizedBox(
            width: 320,
            child: LoomConnectivityRow(
              label: 'Waiting for the network',
              online: false,
              detail: 'Messages will send when you are back online',
            ),
          ),
        ),
      );
      expect(find.text('Waiting for the network'), findsOneWidget);
      expect(
        find.text('Messages will send when you are back online'),
        findsOneWidget,
      );
      expect(
        find.bySemanticsLabel(RegExp('Waiting for the network')),
        findsWidgets,
      );
    });
  });

  group('accessibility scale', () {
    testWidgets('overlay and connectivity row fit at 200% text scale on 320dp',
        (
      tester,
    ) async {
      tester.view.physicalSize = const Size(320, 640);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      await tester.pumpWidget(
        _host(
          Builder(
            builder: (context) => Column(
              children: [
                const LoomConnectivityRow(
                  label: 'Waiting for the network',
                  online: false,
                  detail: 'Messages will send when you are back online',
                ),
                TextButton(
                  onPressed: () => showLoomMessageOverlay(
                    context,
                    preview: const Text('A long message preview body'),
                    reactions: const ['👍', '❤️', '😂', '😮', '😢', '🙏'],
                    onReact: (_) {},
                    closeLabel: 'Close',
                    actions: [
                      LoomMessageOverlayAction(
                        label: 'Reply to this message',
                        icon: LoomIcons.reply_rounded,
                        onSelected: () {},
                      ),
                      LoomMessageOverlayAction(
                        label: 'Delete message',
                        icon: LoomIcons.delete_outline_rounded,
                        onSelected: () {},
                        destructive: true,
                      ),
                    ],
                  ),
                  child: const Text('Open'),
                ),
              ],
            ),
          ),
          textScale: 2,
        ),
      );
      expect(tester.takeException(), isNull);
      await tester.tap(find.text('Open'));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    });
  });
}
