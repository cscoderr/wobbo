import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:wobbo/wobbo.dart';
import 'package:wobbo_example/main.dart';
import 'package:wobbo_example/owo_home.dart';

void main() {
  setUpAll(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    await Stickers.load();
  });

  Future<void> phone(WidgetTester t, Widget app) async {
    t.view
      ..physicalSize = const Size(402 * 3, 874 * 3)
      ..devicePixelRatio = 3;
    addTearDown(t.view.reset);
    await t.pumpWidget(app);
    await t.pump(const Duration(milliseconds: 500));
  }

  // Stickers blink for ever, so nothing ever "settles": let time pass instead.
  Future<void> pass(WidgetTester t, int ms) async {
    for (var i = 0; i < ms / 16; i++) {
      await t.pump(const Duration(milliseconds: 16));
    }
  }

  Future<void> tap(WidgetTester t, String label) async {
    await t.tap(find.text(label).last);
    await pass(t, 1500);
  }

  testWidgets('every part of the gallery works', (t) async {
    await phone(t, const Gallery());
    expect(find.byType(Sticker).evaluate().length, greaterThan(15));
    final list = find.byType(Scrollable).first;
    Future<void> reach(String label) async {
      await t.scrollUntilVisible(find.text(label), 200, scrollable: list);
      await Scrollable.ensureVisible(t.element(find.text(label)), alignment: .7);
      await pass(t, 300);
    }

    await tap(t, 'Show me round');
    for (var i = 0; i < 4; i++) {
      await tap(t, 'Next');
    }
    expect(find.text('That is all'), findsOneWidget);
    await tap(t, 'Done');
    expect(find.text('That is all'), findsNothing);
    await reach('Tell me something');
    await tap(t, 'Tell me something');
    await tap(t, 'Save');
    expect(find.text('Save before you go?'), findsNothing);
    await reach('wink');
    await tap(t, 'wink');
    await reach('Your year');
    await tap(t, 'Your year');
    expect(find.text('You walked'), findsOneWidget);
    for (var i = 0; i < 3; i++) {
      await t.tapAt(const Offset(300, 500));
      await pass(t, 1500);
    }
    expect(find.text('And you saved'), findsOneWidget);
    await tap(t, 'Done');
    expect(find.byType(Recap), findsNothing);
    await reach('Add 15,000');
    await tap(t, 'Add 15,000');
    expect(t.widget<RollingMoney>(find.byType(RollingMoney)).value, 299500);
    await reach('Log in');
    await t.enterText(find.byType(EditableText), 'rice');
    await pass(t, 500);
    expect(t.getTopLeft(find.byType(PeekingPassword)).dy, greaterThanOrEqualTo(0), reason: 'the padlock stays in view');
    await tap(t, 'Log in');
    expect(find.textContaining('That is not it'), findsOneWidget);
    await t.enterText(find.byType(EditableText), 'jollof24');
    await tap(t, 'Log in');
    expect(find.textContaining('That is not it'), findsNothing);
    await reach('Add 6 coins');
    await tap(t, 'Add 6 coins');
    await reach('Open a sheet');
    await tap(t, 'Open a sheet');
    expect(find.text('Throw me away'), findsOneWidget);
    expect(t.takeException(), null);
  });

  testWidgets('the Owo home pays and receives', (t) async {
    await phone(t, const MaterialApp(home: OwoHome()));
    int balance() => t.widget<RollingMoney>(find.byType(RollingMoney)).value;
    expect(balance(), 284500);
    await tap(t, 'Receive');
    expect(balance(), 299500);
    expect(find.text('Baba sent you ₦15,000'), findsOneWidget);
    await pass(t, 6000);
    await tap(t, 'Pay');
    expect(find.text('Pay Mama Put ₦3,500?'), findsOneWidget);
    await tap(t, 'Pay');
    expect(balance(), 296000);
    await tap(t, 'Details');
    expect(find.text('CVV 000'), findsOneWidget);
    expect(t.takeException(), null);
  });
}
