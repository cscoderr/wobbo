import 'package:test/test.dart';
import 'package:wobbo_cli/src/preview_page.g.dart';

import '../web/build.dart';

void main() {
  test('the preview page was built from what is in web/', () {
    expect(previewSources, sourceHash(), reason: 'Run: dart run web/build.dart');
  });
}
