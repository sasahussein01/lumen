import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'terminal_service.dart';

/// The terminal bridge: a small server on the phone's own loopback address that
/// a terminal session connects to. He pastes one line into the terminal, the
/// terminal asks the app for work, runs it, and sends back what came out, so the
/// model can work inside that environment instead of only talking about it.
///
/// Nothing here is reachable from outside the phone: the socket is bound to
/// 127.0.0.1, the link is a single-use code, and stopping the bridge closes the
/// port and drops any job in flight.
class TerminalBridge {
  TerminalBridge._();

  static final TerminalBridge instance = TerminalBridge._();

  static const int port = 47653;
  static const Duration longPoll = Duration(seconds: 25);

  HttpServer? _server;
  String _token = '';
  bool _linked = false;
  String _terminalName = '';
  DateTime? _linkedAt;
  String? _lastCommand;
  String? _lastOutput;
  int? _lastCode;

  final Map<String, Completer<TerminalResult>> _waiting =
      <String, Completer<TerminalResult>>{};
  final List<TerminalJob> _queue = <TerminalJob>[];
  Completer<TerminalJob?>? _waitingForWork;
  int _counter = 0;

  bool get running => _server != null;
  bool get linked => _linked;
  String get token => _token;
  String get terminalName => _terminalName;
  DateTime? get linkedAt => _linkedAt;
  String? get lastCommand => _lastCommand;
  String? get lastOutput => _lastOutput;
  int? get lastCode => _lastCode;

  /// The one line he pastes into a terminal. The code inside it is replaced
  /// every time the bridge is started, so an old line stops working.
  String get pasteLine =>
      'curl -s http://127.0.0.1:$port/link/$_token | sh';

  /// For the screenshot test: a fixed code so the frame does not change with
  /// every run. Never called by the app.
  void debugUseToken(String value) => _token = value;

  static String _newToken() {
    final Random r = Random.secure();
    final List<int> bytes = List<int>.generate(16, (_) => r.nextInt(256));
    return bytes.map((int b) => b.toRadixString(16).padLeft(2, '0')).join();
  }

  /// Starts listening and returns the code to paste. Safe to call again: it
  /// regenerates the code and drops the old one.
  Future<String> start() async {
    await stop();
    _token = _newToken();
    _linked = false;
    _terminalName = '';
    _linkedAt = null;
    final HttpServer server = await HttpServer.bind(
      InternetAddress.loopbackIPv4,
      port,
      shared: false,
    );
    _server = server;
    server.listen(_handle, onError: (Object _) {});
    // Keep the process awake while a terminal is linked, and let the
    // notification's stop button close the socket.
    TerminalServiceHost.onStopFromNotification = stop;
    await TerminalServiceHost.start();
    return _token;
  }

  Future<void> stop() async {
    for (final Completer<TerminalResult> c in _waiting.values) {
      if (!c.isCompleted) {
        c.complete(TerminalResult('', 'الطرفية اتقفلت.', -1));
      }
    }
    _waiting.clear();
    _queue.clear();
    final Completer<TerminalJob?>? w = _waitingForWork;
    _waitingForWork = null;
    if (w != null && !w.isCompleted) w.complete(null);
    final HttpServer? server = _server;
    _server = null;
    _linked = false;
    if (server != null) {
      try {
        await server.close(force: true);
      } catch (_) {}
    }
    await TerminalServiceHost.stop();
  }

  Future<void> _handle(HttpRequest req) async {
    try {
      final String path = req.uri.path;
      if (path.startsWith('/link/')) {
        await _serveScript(req, path.substring('/link/'.length));
        return;
      }
      final String token = req.headers.value('x-lumen-token') ?? '';
      if (token != _token) {
        req.response.statusCode = HttpStatus.unauthorized;
        await req.response.close();
        return;
      }
      if (path == '/next') {
        await _serveNext(req);
        return;
      }
      if (path.startsWith('/result/')) {
        await _takeResult(req, path.substring('/result/'.length));
        return;
      }
      if (path == '/hello') {
        _linked = true;
        _linkedAt = DateTime.now();
        _terminalName = req.headers.value('x-lumen-term') ?? 'terminal';
        req.response.statusCode = HttpStatus.ok;
        await req.response.close();
        return;
      }
      req.response.statusCode = HttpStatus.notFound;
      await req.response.close();
    } catch (_) {
      try {
        req.response.statusCode = HttpStatus.internalServerError;
        await req.response.close();
      } catch (_) {}
    }
  }

  /// The script the terminal runs. It asks for work, runs it, and posts the
  /// output back; every step is plain sh plus curl, which Termux has.
  Future<void> _serveScript(HttpRequest req, String token) async {
    if (token != _token) {
      req.response.statusCode = HttpStatus.forbidden;
      await req.response.close();
      return;
    }
    req.response.headers.contentType = ContentType.text;
    req.response.write(_script(token));
    await req.response.close();
    _linked = true;
    _linkedAt = DateTime.now();
    _terminalName = req.headers.value('user-agent') ?? 'terminal';
  }

  String _script(String token) => '''
#!/bin/sh
# Lumen terminal bridge. Ctrl-C or close this window to disconnect.
B="http://127.0.0.1:$port"
T="$token"
curl -s -m 5 -H "X-Lumen-Token: \$T" -H "X-Lumen-Term: \$TERM" "\$B/hello" >/dev/null 2>&1
echo "Lumen linked. Leave this window open."
while :; do
  R=\$(curl -s -m 30 -H "X-Lumen-Token: \$T" "\$B/next")
  [ -z "\$R" ] && continue
  ID=\$(printf '%s' "\$R" | sed -n '1p')
  B64=\$(printf '%s' "\$R" | sed -n '2p')
  [ -z "\$ID" ] && continue
  CMD=\$(printf '%s' "\$B64" | base64 -d 2>/dev/null)
  [ -z "\$CMD" ] && continue
  OUT=\$(cd "\$HOME" 2>/dev/null; sh -c "\$CMD" 2>&1)
  CODE=\$?
  PAYLOAD=\$(printf '%s' "\$OUT" | base64 | tr -d '\\n')
  curl -s -m 10 -X POST -H "X-Lumen-Token: \$T" \\
    --data "\$CODE|\$PAYLOAD" "\$B/result/\$ID" >/dev/null 2>&1
done
''';

  /// The terminal asks for work; the request is held open until there is
  /// something to run, so the loop is idle rather than busy.
  Future<void> _serveNext(HttpRequest req) async {
    if (_queue.isEmpty) {
      _waitingForWork = Completer<TerminalJob?>();
      final TerminalJob? job = await _waitingForWork!.future.timeout(
        longPoll,
        onTimeout: () => null,
      );
      _waitingForWork = null;
      if (job == null) {
        req.response.statusCode = HttpStatus.noContent;
        await req.response.close();
        return;
      }
      await _writeJob(req, job);
      return;
    }
    final TerminalJob job = _queue.removeAt(0);
    await _writeJob(req, job);
  }

  Future<void> _writeJob(HttpRequest req, TerminalJob job) async {
    req.response.headers.contentType = ContentType.text;
    req.response.write('${job.id}\n${base64.encode(utf8.encode(job.command))}');
    await req.response.close();
  }

  Future<void> _takeResult(HttpRequest req, String id) async {
    final String body = await utf8.decoder.bind(req).join();
    final int bar = body.indexOf('|');
    final int code = bar > 0 ? int.tryParse(body.substring(0, bar)) ?? 0 : 0;
    String out = '';
    if (bar > 0) {
      try {
        out = utf8.decode(base64.decode(body.substring(bar + 1)));
      } catch (_) {
        out = '';
      }
    }
    _lastOutput = out;
    _lastCode = code;
    final Completer<TerminalResult>? c = _waiting.remove(id);
    if (c != null && !c.isCompleted) {
      c.complete(TerminalResult(out, null, code));
    }
    req.response.statusCode = HttpStatus.ok;
    await req.response.close();
  }

  /// Runs one command in the linked terminal and waits for what came back.
  Future<TerminalResult> run(String command, {Duration timeout = const Duration(seconds: 45)}) async {
    if (!_linked || _server == null) {
      return TerminalResult('', 'مفيش طرفية مربوطة دلوقتي.', -1);
    }
    _counter += 1;
    final String id = '${DateTime.now().millisecondsSinceEpoch}-$_counter';
    _lastCommand = command;
    final TerminalJob job = TerminalJob(id, command);
    final Completer<TerminalResult> c = Completer<TerminalResult>();
    _waiting[id] = c;
    final Completer<TerminalJob?>? waiting = _waitingForWork;
    if (waiting != null && !waiting.isCompleted) {
      _waitingForWork = null;
      waiting.complete(job);
    } else {
      _queue.add(job);
    }
    try {
      return await c.future.timeout(timeout);
    } on TimeoutException {
      _waiting.remove(id);
      return TerminalResult('', 'الطرفية مردتش في الوقت.', -1);
    }
  }
}

class TerminalJob {
  TerminalJob(this.id, this.command);

  final String id;
  final String command;
}

class TerminalResult {
  TerminalResult(this.output, this.error, this.code);

  final String output;
  final String? error;
  final int code;

  bool get ok => error == null && code == 0;

  /// What the model is told. Kept short: a wall of output is noise, and the
  /// whole of it is in the step he can open.
  String get forModel {
    if (error != null) return 'فشل: $error';
    final String text = output.trim();
    final String clipped = text.length > 1500
        ? '${text.substring(0, 1500)}\n…(الباقي اتقص)'
        : text;
    return 'الخروج: $code\n$clipped';
  }
}
