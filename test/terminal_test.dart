import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:lumen/data/terminal_bridge.dart';

/// The bridge is a real socket on the loopback address, so this test talks to
/// it the way a terminal would: fetch the script, ask for work, run it with a
/// real shell, and post the output back.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    // flutter_test answers every HttpClient request with 400 by default. This
    // test is about a real socket on the loopback address, so it needs the real
    // client back.
    HttpOverrides.global = null;
  });

  test('a terminal links, runs a command and sends the output back', () async {
    final TerminalBridge bridge = TerminalBridge.instance;
    final String token = await bridge.start();
    addTearDown(bridge.stop);
    final HttpClient client = HttpClient();
    addTearDown(() => client.close(force: true));

    // The terminal fetches the one line's script.
    final HttpClientRequest scriptReq = await client.getUrl(
      Uri.parse('http://127.0.0.1:${TerminalBridge.port}/link/$token'),
    );
    final HttpClientResponse scriptRes = await scriptReq.close();
    final String script = await scriptRes.transform(utf8.decoder).join();
    expect(scriptRes.statusCode, 200);
    expect(script, contains(token));
    expect(script, contains('/next'));
    expect(script, contains('/result/'));
    expect(bridge.linked, isTrue);

    // The model asks for a command.
    final Future<TerminalResult> pending = bridge.run('echo lumen-ok');

    // The terminal asks for work.
    final HttpClientRequest nextReq = await client.getUrl(
      Uri.parse('http://127.0.0.1:${TerminalBridge.port}/next'),
    );
    nextReq.headers.set('x-lumen-token', token);
    final String job = await (await nextReq.close()).transform(utf8.decoder).join();
    final List<String> lines = job.split('\n');
    expect(lines.length, greaterThanOrEqualTo(2));
    final String id = lines[0];
    final String command = utf8.decode(base64.decode(lines[1]));
    expect(command, 'echo lumen-ok');

    // It runs it for real, then reports back the way the script does.
    final ProcessResult ran = await Process.run('sh', <String>['-c', command]);
    final String payload = base64.encode(utf8.encode(ran.stdout.toString()));
    final HttpClientRequest postReq = await client.postUrl(
      Uri.parse('http://127.0.0.1:${TerminalBridge.port}/result/$id'),
    );
    postReq.headers.set('x-lumen-token', token);
    postReq.write('${ran.exitCode}|$payload');
    await (await postReq.close()).drain<void>();

    final TerminalResult result = await pending;
    expect(result.error, isNull);
    expect(result.code, 0);
    expect(result.output.trim(), 'lumen-ok');
    expect(result.forModel, contains('lumen-ok'));
  });

  test('a wrong code is refused and nothing runs', () async {
    final TerminalBridge bridge = TerminalBridge.instance;
    await bridge.start();
    addTearDown(bridge.stop);
    final HttpClient client = HttpClient();
    addTearDown(() => client.close(force: true));
    final HttpClientRequest req = await client.getUrl(
      Uri.parse('http://127.0.0.1:${TerminalBridge.port}/link/not-the-code'),
    );
    final HttpClientResponse res = await req.close();
    await res.drain<void>();
    expect(res.statusCode, 403);
    expect(bridge.linked, isFalse);
  });

  test('with nothing linked a run refuses instead of hanging', () async {
    final TerminalBridge bridge = TerminalBridge.instance;
    await bridge.stop();
    final TerminalResult result = await bridge.run('echo hi');
    expect(result.ok, isFalse);
    expect(result.error, isNotNull);
  });
}
