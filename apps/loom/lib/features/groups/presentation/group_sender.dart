import 'package:flutter/material.dart';

Color groupSenderColor(BuildContext context, String identity) {
  final hue = identity.runes.fold<int>(
    0,
    (hash, rune) => (31 * hash + rune) % 360,
  );
  return HSLColor.fromAHSL(
    1,
    hue.toDouble(),
    .65,
    Theme.of(context).brightness == Brightness.dark ? .74 : .32,
  ).toColor();
}

class LoomGroupSender extends StatelessWidget {
  const LoomGroupSender({
    super.key,
    required this.label,
    required this.identity,
    required this.continues,
    required this.child,
  });
  final String? label;
  final String identity;
  final bool continues;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final name = label?.trim();
    if (name == null) return child;
    final color = groupSenderColor(context, identity);
    return Row(
      crossAxisAlignment: CrossAxisAlignment.end,
      children: [
        SizedBox(
          width: 38,
          child: continues
              ? null
              : Padding(
                  padding: const EdgeInsetsDirectional.only(end: 6, bottom: 4),
                  child: ExcludeSemantics(
                    child: CircleAvatar(
                      radius: 16,
                      backgroundColor: Color.alphaBlend(
                        color.withAlpha(48),
                        Theme.of(context).colorScheme.surface,
                      ),
                      foregroundColor: color,
                      child: FittedBox(
                        child: Text(
                          name.isEmpty
                              ? '?'
                              : name.characters.first.toUpperCase(),
                          style: const TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
        ),
        Expanded(child: child),
      ],
    );
  }
}
