import 'dart:math' as m;

import 'package:flutter/material.dart';

import 'drawing.dart';
import 'motion.dart';
import 'sticker.dart';

/// A password field guarded by a padlock that covers its eyes while you type,
/// and peeps through its paws when you stop.
///
/// The field itself is Flutter's own [TextField]: the real keyboard, paste,
/// password managers and screen readers all work.
///
/// ```dart
/// PeekingPassword(
///   controller: password,
///   onSubmitted: (_) => logIn(),
///   errorText: wrong ? 'That is not it. Try again' : null,
///   unlocked: loggedIn,
/// )
/// ```
class PeekingPassword extends StatefulWidget {
  const PeekingPassword({
    super.key,
    this.controller,
    this.focusNode,
    this.hintText = 'Password',
    this.showLabel = 'Show password',
    this.hideLabel = 'Hide password',
    this.errorText,
    this.unlocked = false,
    this.lockSize = 200,
    this.fill = const Color(0xFFF1F1F4),
    this.textStyle,
    this.onChanged,
    this.onSubmitted,
    this.textInputAction = TextInputAction.done,
    this.autofillHints = const [AutofillHints.password],
    this.autofocus = false,
    this.enabled = true,
  });

  final TextEditingController? controller;
  final FocusNode? focusNode;
  final String hintText;

  /// What the eye button is called.
  final String showLabel, hideLabel;

  /// Shakes the field and saddens the padlock when it appears.
  final String? errorText;

  /// Springs the shackle open.
  final bool unlocked;
  final double lockSize;
  final Color fill;
  final TextStyle? textStyle;
  final ValueChanged<String>? onChanged, onSubmitted;
  final TextInputAction textInputAction;

  /// Use [AutofillHints.newPassword] when making an account.
  final Iterable<String> autofillHints;
  final bool autofocus, enabled;

  @override
  State<PeekingPassword> createState() => _PeekingPasswordState();
}

class _PeekingPasswordState extends State<PeekingPassword> with SingleTickerProviderStateMixin, ClockMixin {
  late TextEditingController _text = widget.controller ?? TextEditingController();
  late final StickerLife _face = StickerLife(clock);
  late final List<Spring> _paws = [Spring(clock, 0), Spring(clock, 0)];
  late final Spring _lean = Spring(clock, 0, response: .5, damping: .7),
      _rise = Spring(clock, 0, response: .55, damping: .68),
      _shake = Spring(clock, 0, response: .16, damping: .2);
  late final Spring _open = Spring(clock, widget.unlocked ? 1 : 0, response: .4, damping: .45);
  bool _seen = false, _peeking = false;
  int _turn = 0;
  late String _was = _text.text;

  @override
  void initState() {
    super.initState();
    Stickers.load();
    _text.addListener(_typed);
    clock.after(.15, () => _rise.to(1));
    if (_was.isNotEmpty) _cover(1);
  }

  @override
  void didUpdateWidget(PeekingPassword old) {
    super.didUpdateWidget(old);
    if (old.controller != widget.controller) {
      _text.removeListener(_typed);
      if (old.controller == null) _text.dispose();
      _text = widget.controller ?? TextEditingController();
      _was = _text.text;
      _text.addListener(_typed);
    }
    if (widget.unlocked != old.unlocked) {
      _open.to(widget.unlocked ? 1 : 0);
      if (widget.unlocked) {
        _calm();
        _cover(0);
        _face.cheer();
      }
    }
    if (widget.errorText != null && widget.errorText != old.errorText) {
      _calm();
      _cover(0, 0, .24);
      if (!clock.reduceMotion) _shake.kick(150);
    }
  }

  @override
  void dispose() {
    _text.removeListener(_typed);
    if (widget.controller == null) _text.dispose();
    super.dispose();
  }

  void _cover(double a, [double? b, double response = .34]) {
    _paws[0].to(a, response: response, damping: .6);
    _paws[1].to(b ?? a, response: response, damping: .6);
  }

  void _calm() {
    _turn++;
    _peeking = false;
    _lean.to(0, response: .3);
    _face.look(null);
  }

  void _stare() => _face.look(Offset(-120 + _text.text.length * 16, 220));

  void _typed() {
    if (_text.text == _was) return;
    _was = _text.text;
    final empty = _was.isEmpty;
    if (_seen) {
      _cover(empty ? 0 : .95, empty ? 0 : .36);
      return _stare();
    }
    if (_peeking) {
      _calm();
      _cover(1, 1, .2);
      if (!clock.reduceMotion) _face.hop.kick(3);
    } else {
      _cover(empty ? 0 : 1);
    }
    _tempt();
  }

  void _tempt() {
    final mine = ++_turn;
    if (_was.isEmpty || widget.unlocked) return;
    clock.after(.95, () {
      if (mine != _turn) return;
      _peeking = true;
      _cover(1, .42, .7);
      _lean.to(1, response: .8);
      _stare();
      clock.after(1.3, () {
        if (mine != _turn) return;
        _calm();
        _cover(1, 1, .2);
      });
    });
  }

  void _show() {
    setState(() => _seen = !_seen);
    _calm();
    final empty = _was.isEmpty;
    if (_seen) {
      _cover(empty ? 0 : .95, empty ? 0 : .36);
      _lean.to(1, response: .5);
      _stare();
    } else {
      _cover(empty ? 0 : 1);
      _tempt();
    }
  }

  @override
  Widget build(BuildContext context) {
    final style = (widget.textStyle ?? const TextStyle(fontSize: 19, fontWeight: FontWeight.w600)), brand = Theme.of(context).colorScheme.primary;
    return AnimatedBuilder(
      animation: clock,
      builder: (_, child) => Transform.translate(offset: Offset(_shake.x * .5, 0), child: child),
      child: CustomPaint(
        painter: _LockPainter(this),
        foregroundPainter: _PawPainter(this),
        child: Padding(
          padding: EdgeInsets.only(top: _above),
          child: TextField(
            controller: _text,
            focusNode: widget.focusNode,
            obscureText: !_seen,
            obscuringCharacter: '●',
            autocorrect: false,
            enableSuggestions: false,
            autofocus: widget.autofocus,
            scrollPadding: EdgeInsets.fromLTRB(20, _above + 20, 20, 20),
            enabled: widget.enabled,
            keyboardType: TextInputType.visiblePassword,
            textInputAction: widget.textInputAction,
            autofillHints: widget.autofillHints,
            onChanged: widget.onChanged,
            onSubmitted: widget.onSubmitted,
            style: style,
            cursorColor: brand,
            decoration: InputDecoration(
              hintText: widget.hintText,
              errorText: widget.errorText,
              filled: true,
              fillColor: widget.fill,
              contentPadding: const EdgeInsets.symmetric(horizontal: 22, vertical: 18),
              border: OutlineInputBorder(borderRadius: BorderRadius.circular(20), borderSide: BorderSide.none),
              suffixIcon: Padding(
                padding: const EdgeInsetsDirectional.only(end: 8),
                child: IconButton(
                  tooltip: _seen ? widget.hideLabel : widget.showLabel,
                  onPressed: _show,
                  icon: Icon(_seen ? Icons.visibility : Icons.visibility_off_outlined, color: _seen ? brand : null),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  double get _above => widget.lockSize * .96;

  double get _k => widget.lockSize / 300;
  double get _y => _above - widget.lockSize * .36 + (1 - _rise.x) * widget.lockSize * .95 + 6 * _lean.x;
}

class _LockPainter extends CustomPainter {
  _LockPainter(this.s) : super(repaint: Listenable.merge([s.clock, Stickers.changes]));
  final _PeekingPasswordState s;

  @override
  void paint(Canvas c, Size size) {
    final d = Stickers.find('padlock_body');
    if (d == null) return;
    final x = size.width / 2, top = s._above, k = s._k, n = s.widget.lockSize, t = s._open.x;
    c
      ..save()
      ..clipRect(Rect.fromLTRB(-20, -n * .3, size.width + 20, top + 30))
      ..translate(x, top)
      ..rotate(.1 * s._lean.x)
      ..translate(10 * s._lean.x, s._y - top);
    final bow = Path()
      ..moveTo(0, 20 * k)
      ..lineTo(0, -34 * k)
      ..arcToPoint(Offset(-116 * k, -34 * k), radius: Radius.circular(58 * k), clockwise: false)
      ..lineTo(-116 * k, (t > .2 ? -14 : 20) * k);
    c
      ..save()
      ..translate(58 * k, -40 * k - 34 * k * t)
      ..rotate(.34 * t);
    for (final (w, col) in const [(46.0, Color(0xFFE2E2E8)), (42.0, Color(0xFFFFFFFF)), (30.0, Color(0xFF8E97A8))]) {
      c.drawPath(
        bow,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeCap = StrokeCap.round
          ..strokeWidth = w * k
          ..color = col,
      );
    }
    c
      ..restore()
      ..translate(-n / 2, -n / 2);
    s._face.paint(c, Size.square(n), d, mood: s.widget.errorText != null ? Mood.sad : (s.widget.unlocked ? Mood.happy : Mood.calm), border: 4);
    c.restore();
  }

  @override
  bool shouldRepaint(_LockPainter old) => true;
}

class _PawPainter extends CustomPainter {
  _PawPainter(this.s) : super(repaint: Listenable.merge([s.clock, Stickers.changes]));
  final _PeekingPasswordState s;

  @override
  void paint(Canvas c, Size size) {
    final d = Stickers.find('paw');
    final x = size.width / 2, top = s._above, k = s._k, up = unit(s._rise.x);
    if (d == null || up < .05) return;
    for (final (i, side) in const [-1.0, 1.0].indexed) {
      final t = s._paws[i].x, rest = Offset(x + side * 92 * k, top + 2 + 40 * (1 - up)), eye = Offset(x + side * 42 * k + 10 * s._lean.x, s._y + 22 * k);
      final at = Offset.lerp(rest, eye, t)! + Offset(side * 26 * k * m.sin(m.pi * unit(t)), 0), f = 84 * k * up / 300;
      c
        ..save()
        ..translate(at.dx, at.dy)
        ..rotate(side * (.1 - .32 * t))
        ..scale(f)
        ..translate(-150, -150);
      d.paint(c, border: 3 / (84 * k / 300));
      c.restore();
    }
  }

  @override
  bool shouldRepaint(_PawPainter old) => true;

  @override
  bool? hitTest(Offset position) => false;
}
