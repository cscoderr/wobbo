import 'package:flutter/material.dart';

import 'enter.dart';
import 'sticker.dart';

/// Someone to keep an empty page company: no messages yet, nothing found, no
/// connection.
///
/// ```dart
/// StickerEmpty(
///   sticker: 'nap',
///   title: 'Nothing to do',
///   body: 'New tasks turn up here.',
///   action: FilledButton(onPressed: add, child: const Text('Add one')),
/// )
/// ```
///
/// It sits in the middle of the room it gets, and scrolls when that is too
/// little. A [size] under 100 makes the words smaller too, for a panel or a list.
class StickerEmpty extends StatelessWidget {
  const StickerEmpty({super.key, required this.sticker, required this.title, this.body, this.action, this.mood, this.size = 160});
  final String sticker, title;
  final String? body;

  /// Usually a button that ends the emptiness.
  final Widget? action;

  /// How the sticker looks. See [Mood].
  final String? mood;
  final double size;

  @override
  Widget build(BuildContext context) {
    final color = Theme.of(context).colorScheme.onSurface, large = size >= 100;
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(20, 24, 20, 22),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          spacing: 10,
          children: [
            Enter(
              from: From.small,
              child: ExcludeSemantics(
                child: Sticker(sticker, size: size, mood: mood, onTap: () {}),
              ),
            ),
            if (title.isNotEmpty)
              Text(
                title,
                textAlign: TextAlign.center,
                style: TextStyle(color: color, fontSize: large ? 21 : 15.5, height: 1.25, fontWeight: FontWeight.w800, letterSpacing: large ? -.4 : 0),
              ),
            if (body case final body?)
              ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 380),
                child: Text(
                  body,
                  textAlign: TextAlign.center,
                  style: TextStyle(color: color.withValues(alpha: .66), fontSize: large ? 15 : 14, height: 1.4),
                ),
              ),
            if (action case final action?) Padding(padding: const EdgeInsets.only(top: 6), child: action),
          ],
        ),
      ),
    );
  }
}
