import 'dart:async';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:wobbo/wobbo.dart';

Future<void> testExecutable(FutureOr<void> Function() testMain) async {
  TestWidgetsFlutterBinding.ensureInitialized();
  await Stickers.load();
  for (final f in const ['/System/Library/Fonts/SFNS.ttf']) {
    try {
      final data = ByteData.sublistView(File(f).readAsBytesSync());
      await (FontLoader('Roboto')..addFont(Future.value(data))).load();
    } catch (_) {}
  }
  await testMain();
}
