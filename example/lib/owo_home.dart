import 'package:flutter/material.dart';
import 'package:wobbo/wobbo.dart';

class OwoHome extends StatefulWidget {
  const OwoHome({super.key});
  @override
  State<OwoHome> createState() => _OwoHomeState();
}

class _OwoHomeState extends State<OwoHome> {
  int balance = 284500;
  bool hidden = false;
  final card = FlipCardController(), you = StickerController();
  final entries = <(String, String, String, int)>[('foodie', 'Mama Put', 'Food', -3500), ('imani', 'Ife', 'Sent you money', 20000), ('bus', 'Danfo to Yaba', 'Transport', -900)];

  @override
  void dispose() {
    card.dispose();
    super.dispose();
  }

  void add(String sticker, String name, String what, int amount) => setState(() {
    balance += amount;
    entries.insert(0, (sticker, name, what, amount));
  });

  void receive() {
    add('baba', 'Baba', 'Sent you money', 15000);
    you.cheer();
    showLiquidBanner(context, const LiquidBanner(title: 'Baba sent you ₦15,000', body: 'Welcome, Tomiwa. Spend it well', sticker: 'baba', time: 'Now'));
  }

  void pay() => showBouncySheet<void>(
    context,
    builder: (context) => Padding(
      padding: const EdgeInsets.fromLTRB(24, 20, 24, 24),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Sticker('terminal', size: 170, mood: Mood.happy),
          const SizedBox(height: 20),
          const Text('Pay Mama Put ₦3,500?', style: TextStyle(fontSize: 24, fontWeight: FontWeight.w800)),
          const SizedBox(height: 20),
          _Pill('Pay', dark: true, () {
            Navigator.of(context).pop();
            add('foodie', 'Mama Put', 'Food', -3500);
          }),
        ],
      ),
    ),
  );

  @override
  Widget build(BuildContext context) => Scaffold(
    body: SafeArea(
      child: ListView(
        padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 8),
        children: [
          GestureDetector(
            onTap: () => setState(() => hidden = !hidden),
            child: Align(
              alignment: Alignment.centerLeft,
              child: RollingMoney(
                balance,
                symbol: '₦',
                hidden: hidden,
                style: const TextStyle(fontSize: 36, fontWeight: FontWeight.w800, letterSpacing: -.5),
              ),
            ),
          ),
          const Text(
            'Available balance',
            style: TextStyle(fontSize: 16, color: Color(0xFF8A8A91), fontWeight: FontWeight.w500),
          ),
          SizedBox(
            height: 292,
            child: Stack(
              clipBehavior: Clip.none,
              children: [
                Positioned(right: 16, top: 8, child: Sticker('leila', size: 112, controller: you)),
                Positioned(
                  left: 0,
                  right: 0,
                  bottom: 14,
                  child: FlipCard(controller: card, front: const _Card(), back: const _Card(back: true)),
                ),
              ],
            ),
          ),
          Wrap(spacing: 8, runSpacing: 8, children: [_Pill('Pay', pay, dark: true), _Pill('Receive', receive), _Pill('Details', card.flip)]),
          const SizedBox(height: 22),
          const Text('Activity', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700)),
          for (final (sticker, name, what, amount) in entries)
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: Sticker(sticker, size: 42),
              title: Text(name, style: const TextStyle(fontWeight: FontWeight.w600)),
              subtitle: Text(what),
              trailing: Text(
                '${amount < 0 ? '−' : '+'}${RollingMoney(amount.abs(), symbol: '₦').text}',
                style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600, color: amount < 0 ? null : const Color(0xFF12A366)),
              ),
            ),
        ],
      ),
    ),
  );
}

class _Card extends StatelessWidget {
  const _Card({this.back = false});
  final bool back;
  @override
  Widget build(BuildContext context) => Container(
    height: 210,
    padding: const EdgeInsets.all(22),
    decoration: BoxDecoration(
      borderRadius: BorderRadius.circular(30),
      gradient: const LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: [Color(0xFF16A765), Color(0xFF0B6B40)]),
    ),
    child: DefaultTextStyle.merge(
      style: const TextStyle(color: Colors.white, fontSize: 17, fontWeight: FontWeight.w600),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            back ? 'Sample card. Not real money.' : 'Owo',
            style: TextStyle(fontSize: back ? 14 : 24, fontWeight: FontWeight.w800),
          ),
          const Spacer(),
          Text(back ? '0000 0000 0000 4821' : '••••  ••••  ••••  4821'),
          const SizedBox(height: 14),
          Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [const Text('Tomiwa'), Text(back ? 'CVV 000' : '12/29')]),
        ],
      ),
    ),
  );
}

class _Pill extends StatelessWidget {
  const _Pill(this.label, this.onTap, {this.dark = false});
  final String label;
  final VoidCallback onTap;
  final bool dark;
  @override
  Widget build(BuildContext context) => Bouncy(
    onTap: onTap,
    child: Container(
      height: 46,
      padding: const EdgeInsets.symmetric(horizontal: 22),
      decoration: BoxDecoration(color: dark ? const Color(0xFF111113) : const Color(0xFFF1F1F4), borderRadius: BorderRadius.circular(23)),
      child: Center(
        widthFactor: 1,
        child: Text(
          label,
          style: TextStyle(color: dark ? Colors.white : null, fontSize: 16, fontWeight: FontWeight.w600),
        ),
      ),
    ),
  );
}
