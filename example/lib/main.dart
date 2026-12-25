import 'dart:math' show max;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:wobbo/wobbo.dart';

import 'owo_home.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Stickers.load();
  runApp(const Gallery());
}

class Gallery extends StatelessWidget {
  const Gallery({super.key});
  @override
  Widget build(BuildContext context) => MaterialApp(
    title: 'Wobbo',
    debugShowCheckedModeBanner: false,
    theme: ThemeData(colorSchemeSeed: const Color(0xFF12A366), scaffoldBackgroundColor: const Color(0xFFFCFCFD)),
    builder: (_, child) => LookAtPointer(child: child!),
    home: const GalleryPage(),
  );
}

class GalleryPage extends StatefulWidget {
  const GalleryPage({super.key});
  @override
  State<GalleryPage> createState() => _GalleryPageState();
}

class _GalleryPageState extends State<GalleryPage> {
  String mood = Mood.calm;
  int money = 284500, coins = 18;
  bool hidden = false, wrong = false, open = false;
  final password = TextEditingController(), faces = GlobalKey(), year = GlobalKey(), jar = GlobalKey();

  @override
  void dispose() {
    password.dispose();
    super.dispose();
  }

  void logIn() => setState(() {
    open = password.text == 'jollof24';
    wrong = !open;
  });

  void tour() => showTour(
    context,
    guide: 'finn',
    steps: [
      const TourStep('Hello, I am Finn', body: 'Let me show you round. It takes a moment.'),
      TourStep('Give them a feeling', body: 'Tap a word, and everyone feels it.', target: faces),
      TourStep('Tell a story', body: 'A whole year, in a few loud pages.', target: year, mood: Mood.surprised),
      TourStep('Save up', body: 'Coins fall in, and the jar is pleased about it.', target: jar),
      const TourStep('That is all', body: 'Now go and tap everything.'),
    ],
  );

  void ask() => showStickerDialog<bool>(
    context,
    sticker: 'panda',
    title: 'Save before you go?',
    body: 'You have changed three things since this morning.',
    choices: const [StickerChoice('Not now', false), StickerChoice('Save', true, main: true)],
  );

  @override
  Widget build(BuildContext context) {
    final cast = Stickers.names.where((n) => !n.endsWith('_face') && !n.endsWith('_body') && Stickers.find(n)!.moods.contains(Mood.happy)).take(36).toList();
    final side = max(20.0, (MediaQuery.sizeOf(context).width - 720) / 2);
    return Scaffold(
      body: SafeArea(
        // Not a ListView: the tour can only walk to what is there.
        child: SingleChildScrollView(
          padding: EdgeInsets.fromLTRB(side, 12, side, 40),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const Text('Wobbo', style: TextStyle(fontSize: 34, fontWeight: FontWeight.w800, letterSpacing: -.8)),
              const SizedBox(height: 16),
              _Part('Tour', [const Text('A sticker that walks people through your app.'), const SizedBox(height: 12), _Button('Show me round', tour)]),
              _Part('Dialog', [const Text('For the things people should not miss.'), const SizedBox(height: 12), _Button('Tell me something', ask)]),
              const _Part('3D buttons', [Buttons()]),
              const _Part('Letters', [Hello()]),
              const _Part('Letters.words and Reveal', [Curtain()]),
              const _Part('Following a number', [Charge()]),
              _Part('Empty page', [
                const SizedBox(
                  height: 300,
                  child: StickerEmpty(sticker: 'nap', title: 'Nothing to do', body: 'New tasks turn up here.'),
                ),
              ]),
              _Part('Characters', [
                Wrap(
                  spacing: 14,
                  runSpacing: 16,
                  children: [for (final n in cast) Sticker(n, size: 68, mood: mood, onTap: () {})],
                ),
                const SizedBox(height: 16),
                Wrap(
                  key: faces,
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    for (final m in const [Mood.calm, Mood.happy, Mood.sad, Mood.angry, Mood.surprised, Mood.sleepy, Mood.asleep, Mood.wink, Mood.laugh])
                      ChoiceChip(label: Text(m), selected: m == mood, showCheckmark: false, onSelected: (_) => setState(() => mood = m)),
                  ],
                ),
              ]),
              _Part('Moves and taps', [
                const Text('These move by themselves. Tap one: some answer in their own way.'),
                const SizedBox(height: 14),
                Wrap(
                  spacing: 14,
                  runSpacing: 18,
                  children: Enter.all(const [Sticker('salon', size: 160), Sticker('nap', size: 160), Sticker('dj', size: 160), Sticker('barista', size: 160)], from: From.small),
                ),
              ]),
              _Part('Recap', [
                const Text('A year, a month or a match, told in a few loud pages.'),
                const SizedBox(height: 12),
                Builder(
                  key: year,
                  builder: (button) => _Button('Your year', () => showRecap(button, pages: _year)),
                ),
              ]),
              _Part('YearGraph and DayGraph', [
                SizedBox(
                  height: 560,
                  child: YearGraph(values: _days, sticker: 'fox'),
                ),
                const SizedBox(height: 28),
                DayGraph(values: _days, color: const Color(0xFF12A366), onDay: (_, _) {}),
              ]),
              _Part('RollingMoney', [
                RollingMoney(
                  money,
                  hidden: hidden,
                  style: const TextStyle(fontSize: 40, fontWeight: FontWeight.w800),
                ),
                Wrap(
                  spacing: 8,
                  children: [
                    _Button('Add 15,000', () => setState(() => money += 15000)),
                    _Button('Spend 3,500', () => setState(() => money -= 3500)),
                    _Button(hidden ? 'Show' : 'Hide', () => setState(() => hidden = !hidden)),
                  ],
                ),
              ]),
              _Part('PeekingPassword', [
                PeekingPassword(
                  controller: password,
                  unlocked: open,
                  errorText: wrong ? 'That is not it. Try jollof24' : null,
                  onChanged: (_) => setState(() => wrong = open = false),
                  onSubmitted: (_) => logIn(),
                ),
                const SizedBox(height: 10),
                _Button('Log in', logIn),
              ]),
              _Part('FlipCard', [
                const Center(
                  child: FlipCard(front: _Side('Front'), back: _Side('Back', dark: true)),
                ),
              ]),
              _Part('CoinJar', [
                Center(
                  child: CoinJar(key: jar, coins: coins, icon: 'plane', height: 260, onCoinLanded: HapticFeedback.selectionClick),
                ),
                Wrap(
                  spacing: 8,
                  children: [_Button('Add 6 coins', () => setState(() => coins = (coins + 6).clamp(0, CoinJar.capacity))), _Button('Empty', () => setState(() => coins = 0))],
                ),
              ]),
              _Part('LiquidBanner and BouncySheet', [
                Wrap(
                  spacing: 8,
                  children: [
                    _Button('Notify me', () => showLiquidBanner(context, const LiquidBanner(title: 'Mei sent you \$150', body: 'Spend it well', sticker: 'mei', time: 'Now'))),
                    _Button('Open a sheet', () => showBouncySheet<void>(context, builder: (_) => const _Hello())),
                  ],
                ),
              ]),
              _Part('All together', [_Button('Open the Owo home', () => Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => const OwoHome())))]),
            ],
          ),
        ),
      ),
    );
  }
}

final _days = [for (var i = 0; i < 340; i++) (i * i + i ~/ 9) % 7 < 2 ? 0 : (i * 7) % 4 + 1];

const _year = [
  RecapPage(Color(0xFFFF7A3D), title: 'You walked', number: 1284, suffix: ' km', sticker: 'finn', rain: 'sun', caption: 'That is London to Rome, nearly'),
  RecapPage(
    Color(0xFF7A4BEB),
    title: 'Your people',
    caption: 'Mei got the most messages',
    bars: [
      RecapBar('Diego', 412, sticker: 'diego'),
      RecapBar('Mei', 980, sticker: 'mei'),
      RecapBar('Anika', 265, sticker: 'anika'),
    ],
  ),
  RecapPage(Color(0xFFFF6FAE), title: 'You ate', number: 96, suffix: ' tacos', sticker: 'taco', rain: 'taco', caption: 'No regrets'),
  RecapPage(Color(0xFF12A366), title: 'And you saved', number: 2450, prefix: r'$', sticker: 'penguin', rain: 'coin', caption: 'Drinks are on you'),
];

class Charge extends StatefulWidget {
  const Charge({super.key});
  @override
  State<Charge> createState() => _ChargeState();
}

class _ChargeState extends State<Charge> {
  double _charge = 60;

  @override
  Widget build(BuildContext context) => Column(
    children: [
      Sticker('battery', size: 130, inputs: {'charge': _charge}),
      Slider(value: _charge, max: 100, label: 'Charge', onChanged: (v) => setState(() => _charge = v)),
    ],
  );
}

class _Part extends StatelessWidget {
  const _Part(this.title, this.children);
  final String title;
  final List<Widget> children;
  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 36),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(title, style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w700)),
        const SizedBox(height: 14),
        ...children,
      ],
    ),
  );
}

class _Button extends StatelessWidget {
  const _Button(this.label, this.onTap);
  final String label;
  final VoidCallback onTap;
  @override
  Widget build(BuildContext context) => Bouncy(
    child: FilledButton(
      onPressed: onTap,
      style: FilledButton.styleFrom(backgroundColor: const Color(0xFF111113), minimumSize: const Size(0, 46)),
      child: Text(label),
    ),
  );
}

class _Side extends StatelessWidget {
  const _Side(this.label, {this.dark = false});
  final String label;
  final bool dark;
  @override
  Widget build(BuildContext context) => Container(
    width: 300,
    height: 180,
    padding: const EdgeInsets.all(20),
    decoration: BoxDecoration(borderRadius: BorderRadius.circular(26), color: dark ? const Color(0xFF111113) : const Color(0xFF6A3BD9)),
    child: Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      crossAxisAlignment: CrossAxisAlignment.end,
      children: [
        Text(
          label,
          style: const TextStyle(color: Colors.white, fontSize: 22, fontWeight: FontWeight.w700),
        ),
        Sticker(dark ? 'terminal' : 'party', size: 90),
      ],
    ),
  );
}

class _Hello extends StatelessWidget {
  const _Hello();
  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(24, 16, 24, 24),
    child: Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        const Sticker('elephant', size: 150),
        const SizedBox(height: 16),
        const Text('Throw me away', style: TextStyle(fontSize: 24, fontWeight: FontWeight.w800)),
        const SizedBox(height: 20),
        _Button('Close', () => Navigator.of(context).pop()),
      ],
    ),
  );
}

class Buttons extends StatefulWidget {
  const Buttons({super.key});
  @override
  State<Buttons> createState() => _ButtonsState();
}

class _ButtonsState extends State<Buttons> {
  bool _on = true, _fine = false;
  String _said = 'Tap them, hold them, slide them.';
  void _say(String s) => setState(() => _said = s);

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      Text(_said),
      const SizedBox(height: 44),
      StickerButton('Get started', sticker: 'whale', onTap: () => _say('Off we go')),
      const SizedBox(height: 56),
      ReachButton('Hold to pay', sticker: 'ape', color: const Color(0xFFFFC91F), onDone: () => _say('Paid')),
      const SizedBox(height: 56),
      StickerButton('Send it', sticker: 'rocket', crossing: Crossing.shoot, color: const Color(0xFF4B3FD6), onTap: () => _say('Sent')),
      const SizedBox(height: 28),
      StickerButton('Hang on', sticker: 'panda', perch: Perch.bottom, color: const Color(0xFF19B37A), onTap: () => _say('Hanging')),
      const SizedBox(height: 130),
      HoldButton('Launch', note: 'Hold', sticker: 'moon_rocket', color: const Color(0xFF7A5BF0), onRelease: (c) => _say('Launched at ${(c * 100).round()}%')),
      const SizedBox(height: 48),
      SlideButton('Slide to send', sticker: 'shiba', color: const Color(0xFFFF9838), onDone: () => _say('Slid all the way')),
      const SizedBox(height: 48),
      WorkButton(
        'Confirm',
        done: 'Done',
        failed: 'Try again',
        sticker: 'robot',
        color: const Color(0xFF231B4D),
        onTap: () async {
          await Future<void>.delayed(const Duration(seconds: 2));
          return _fine = !_fine;
        },
      ),
      const SizedBox(height: 48),
      Row(
        mainAxisAlignment: MainAxisAlignment.spaceEvenly,
        children: [
          StickerSwitch(label: 'Alerts', sticker: 'bear', value: _on, onChanged: (v) => setState(() => _on = v)),
          const StickerCoin(
            label: 'Toss',
            sticker: 'cat',
            back: Text('1', style: TextStyle(fontSize: 54, fontWeight: FontWeight.w800)),
          ),
        ],
      ),
    ],
  );
}

class Hello extends StatefulWidget {
  const Hello({super.key});
  @override
  State<Hello> createState() => _HelloState();
}

class _HelloState extends State<Hello> {
  static const _lines = ['Words can arrive as if someone says them.', 'Tap me again, I have more.', 'That was all. Really.'];
  int _at = 0;

  @override
  Widget build(BuildContext context) => Row(
    spacing: 12,
    children: [
      Sticker('mei', size: 72, onTap: () => setState(() => _at++)),
      Expanded(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          spacing: 10,
          children: [
            Letters(_lines[_at % _lines.length], style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w600)),
            const TypingDots(),
          ],
        ),
      ),
    ],
  );
}

class Curtain extends StatefulWidget {
  const Curtain({super.key});
  @override
  State<Curtain> createState() => _CurtainState();
}

class _CurtainState extends State<Curtain> {
  bool _open = false;

  @override
  Widget build(BuildContext context) => GestureDetector(
    onTap: () => setState(() => _open = !_open),
    child: ClipRRect(
      borderRadius: BorderRadius.circular(26),
      child: SizedBox(
        height: 180,
        child: Stack(
          fit: StackFit.expand,
          children: [
            const ColoredBox(
              color: Color(0xFFF1F1F4),
              child: Center(child: Text('Tap to open')),
            ),
            Reveal(
              show: _open,
              child: ColoredBox(
                color: const Color(0xFF6A3BD9),
                child: Center(
                  child: Letters.words(
                    'Somebody is home.',
                    show: _open,
                    delay: const Duration(milliseconds: 250),
                    style: const TextStyle(fontSize: 30, fontWeight: FontWeight.w800, color: Colors.white),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    ),
  );
}
