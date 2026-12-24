import 'package:flutter/material.dart';

import 'bouncy.dart';
import 'drawing.dart';

void drawHand(Canvas c, Color skin, Offset at, Offset inward, Offset along, {double hold = 1, double Function(int finger)? lift}) {
  const long = [.84, 1.0, .96, .76], thick = 13.0;
  final crease = Color.lerp(skin, skin.computeLuminance() < .05 ? Colors.white : const Color(0xFF2A1208), .3)!;
  final line = Paint()
    ..style = PaintingStyle.stroke
    ..strokeCap = StrokeCap.round;
  for (final (i, l) in long.indexed) {
    final a = at + along * (i - 1.5) * (thick - .6), b = a + inward * (14 * l * hold * (1 - .45 * (lift?.call(i) ?? 0))), from = a - inward * (6 * hold);
    for (final (wide, color) in [(thick + 2.4, crease), (thick - .4, skin)]) {
      c.drawLine(
        from,
        b,
        line
          ..strokeWidth = wide
          ..color = color,
      );
    }
  }
}

Color handsOf(String sticker) => Stickers.find(sticker)?.skin ?? const Color(0xFFF2C19A);

class MainButton extends StatelessWidget {
  const MainButton(this.label, this.onPressed, {super.key, this.autofocus = true});
  final String label;
  final VoidCallback onPressed;
  final bool autofocus;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context), color = theme.colorScheme;
    return Bouncy(
      child: TextButton(
        autofocus: autofocus,
        onPressed: onPressed,
        style: TextButton.styleFrom(
          backgroundColor: color.onSurface,
          foregroundColor: color.surface,
          minimumSize: const Size(0, 44),
          padding: const EdgeInsets.symmetric(horizontal: 18),
          textStyle: theme.textTheme.labelLarge?.copyWith(fontWeight: FontWeight.w700),
        ),
        child: Text(label),
      ),
    );
  }
}

class QuietButton extends StatelessWidget {
  const QuietButton(this.label, this.onPressed, {super.key});
  final String label;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) => TextButton(
    onPressed: onPressed,
    style: TextButton.styleFrom(
      foregroundColor: Theme.of(context).colorScheme.onSurface.withValues(alpha: .62),
      minimumSize: const Size(0, 44),
      padding: const EdgeInsets.symmetric(horizontal: 12),
    ),
    child: Text(label),
  );
}
