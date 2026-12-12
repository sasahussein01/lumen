import 'package:flutter_test/flutter_test.dart';

import 'package:lumen/data/gmail_tools.dart';
import 'package:lumen/data/tool_protocol.dart';

void main() {
  test('a fenced tool block is read', () {
    const String reply = 'تمام، هجيب آخر الرسايل.\n'
        '```tool\n'
        '{"tool":"gmail_search","args":{"query":"from:bank newer_than:7d"}}\n'
        '```';
    final ToolCall? call = ToolProtocol.parse(reply);
    expect(call, isNotNull);
    expect(call!.name, 'gmail_search');
    expect(call.args['query'], 'from:bank newer_than:7d');
  });

  test('a bare json object is read when the fence is missing', () {
    const String reply =
        'هشوف الريبو {"tool":"github_read_file","args":{"owner":"a","repo":"b",'
        '"path":"README.md"}} و بعدين أرد';
    final ToolCall? call = ToolProtocol.parse(reply);
    expect(call?.name, 'github_read_file');
    expect(call?.args['path'], 'README.md');
  });

  test('a normal answer is not mistaken for a tool call', () {
    expect(ToolProtocol.parse('الخطة هي نبدأ بالخطوة الأولى.'), isNull);
    expect(ToolProtocol.parse('{"name":"x"}'), isNull);
  });

  test('the instruction block lists only linked accounts', () {
    final String gmailOnly = ToolProtocol.instructions(
      gmail: true,
      github: false,
      language: 'العربية',
    );
    expect(gmailOnly, contains('gmail_search'));
    expect(gmailOnly, isNot(contains('github_')));
    // With nothing linked the account tools stay out, but the reminder tools
    // are always there because they need no account at all.
    final String none = ToolProtocol.instructions(
      gmail: false,
      github: false,
      language: '',
    );
    expect(none, isNot(contains('gmail_')));
    expect(none, isNot(contains('github_')));
    expect(none, contains('reminder_set'));
  });

  test('a search request carries the query and the cap', () {
    final GmRequest r = GmailTools.listThreads(query: 'from:a b', max: 5);
    expect(r.method, 'GET');
    expect(r.path, '/threads?maxResults=5&q=from%3Aa+b');
  });

  test('archive is a modify that removes INBOX', () {
    final GmRequest r = GmailTools.archive('m1');
    expect(r.path, '/messages/m1/modify');
    expect(r.body?['removeLabelIds'], <String>['INBOX']);
    expect(r.body?['addLabelIds'], isEmpty);
  });

  test('a send is base64url encoded and addressed', () {
    final GmRequest r = GmailTools.send(
      to: 'a@b.c',
      subject: 'hi',
      body: 'hello',
    );
    expect(r.path, '/messages/send');
    final String raw = r.body?['raw'] as String;
    expect(raw.contains('+'), isFalse);
    expect(raw.contains('/'), isFalse);
  });

  test('every gmail tool is well formed', () {
    expect(GmailTools.schemas.length, 6);
    for (final Map<String, dynamic> s in GmailTools.schemas) {
      final Map<String, dynamic> fn = s['function'] as Map<String, dynamic>;
      expect((fn['name'] as String).startsWith('gmail_'), isTrue);
      expect(fn['parameters'], isA<Map<String, dynamic>>());
    }
  });
}
