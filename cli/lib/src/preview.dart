import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'check.dart';
import 'preview_page.g.dart';

/// A page on this computer only, that shows a file and follows it as it is saved.
class Preview {
  Preview._(this._server, this.title, this._read) {
    _server.listen(_answer);
    _watch = Timer.periodic(const Duration(milliseconds: 250), (_) => _look());
  }

  static Future<Preview> start({required String title, required String Function() read, int port = 4040}) async {
    late HttpServer server;
    try {
      server = await HttpServer.bind(InternetAddress.loopbackIPv4, port);
    } on SocketException {
      server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    }
    return Preview._(server, title, read);
  }

  final HttpServer _server;
  final String title;
  final String Function() _read;
  final _open = <HttpResponse>{};
  late final Timer _watch;
  String _sent = '';

  String get address => 'http://localhost:${_server.port}';

  Future<void> stop() async {
    _watch.cancel();
    await _server.close(force: true);
  }

  String _now() {
    String text;
    try {
      text = _read();
    } on FileSystemException {
      return jsonEncode({
        'title': title,
        'text': '',
        'remarks': ['The file is gone.'],
      });
    }
    final (:arts, :remarks) = check(text);
    return jsonEncode({
      'title': title,
      'text': arts.map((a) => a.write(3)).join('\n'),
      'remarks': [for (final r in remarks) 'Line ${r.line}: ${r.problem}'],
    });
  }

  void _look() {
    if (_open.isEmpty) return;
    final now = _now();
    if (now == _sent) return;
    _sent = now;
    for (final r in _open) {
      r.write('data: $now\n\n');
    }
  }

  static final _script = gzip.decode(base64.decode(previewScript));

  Future<void> _answer(HttpRequest request) async {
    final response = request.response, host = request.headers.host;
    // Not for a web page elsewhere that points its own name at this computer.
    if (host != 'localhost' && host != '127.0.0.1') {
      response.statusCode = HttpStatus.forbidden;
      return response.close();
    }
    response.headers.set('cache-control', 'no-store');
    switch (request.uri.path) {
      case '/':
        response
          ..headers.contentType = ContentType.html
          ..write(previewPage);
      case '/preview.js':
        response
          ..headers.contentType = ContentType('text', 'javascript', charset: 'utf-8')
          ..add(_script);
      case '/changes':
        response
          ..bufferOutput = false
          ..headers.contentType = ContentType('text', 'event-stream', charset: 'utf-8')
          ..write('data: ${_now()}\n\n');
        _open.add(response);
        unawaited(response.done.then((_) => _open.remove(response), onError: (_) => _open.remove(response)));
        return;
      default:
        response.statusCode = HttpStatus.notFound;
    }
    return response.close();
  }
}
