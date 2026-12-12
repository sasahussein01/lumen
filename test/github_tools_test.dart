import 'package:flutter_test/flutter_test.dart';

import 'package:lumen/data/github_tools.dart';

void main() {
  test('a file read is one GET on the contents endpoint', () {
    final GhRequest r = GitHubTools.readFile(
      owner: 'sasahussein01',
      repo: 'lumen',
      path: 'lib/main.dart',
      ref: 'main',
    );
    expect(r.method, 'GET');
    expect(r.path, '/repos/sasahussein01/lumen/contents/lib/main.dart?ref=main');
    expect(r.body, isNull);
  });

  test('a write sends base64 content and the commit message', () {
    final GhRequest r = GitHubTools.writeFile(
      owner: 'sasahussein01',
      repo: 'lumen',
      path: 'notes/a b.md',
      content: 'hello',
      message: 'add notes',
      branch: 'main',
    );
    expect(r.method, 'PUT');
    expect(r.path, '/repos/sasahussein01/lumen/contents/notes/a%20b.md');
    expect(r.body?['message'], 'add notes');
    expect(r.body?['content'], base64Of('hello'));
    expect(r.body?['branch'], 'main');
  });

  test('a repo is created private by default', () {
    final GhRequest r = GitHubTools.createRepo(name: 'demo');
    expect(r.method, 'POST');
    expect(r.path, '/user/repos');
    expect(r.body?['private'], true);
  });

  test('a pull request carries head and base', () {
    final GhRequest r = GitHubTools.openPull(
      owner: 'o',
      repo: 'r',
      title: 't',
      head: 'feat',
      base: 'main',
    );
    expect(r.path, '/repos/o/r/pulls');
    expect(r.body?['head'], 'feat');
    expect(r.body?['base'], 'main');
  });

  test('the tool list is well formed for a model', () {
    final List<Map<String, dynamic>> schemas = GitHubTools.schemas;
    expect(schemas.length, 6);
    for (final Map<String, dynamic> s in schemas) {
      expect(s['type'], 'function');
      final Map<String, dynamic> fn = s['function'] as Map<String, dynamic>;
      expect(fn['name'], isA<String>());
      expect((fn['name'] as String).startsWith('github_'), isTrue);
      final Map<String, dynamic> params =
          fn['parameters'] as Map<String, dynamic>;
      expect(params['type'], 'object');
      expect(params['properties'], isA<Map<String, dynamic>>());
    }
  });

  test('an unknown tool answers instead of throwing', () async {
    final GitHubTools tools = GitHubTools(token: 'x');
    expect(await tools.call('github_nope', <String, dynamic>{}), contains('غير معروفة'));
  });
}

String base64Of(String s) {
  const String table =
      'ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789+/';
  final List<int> bytes = s.codeUnits;
  final StringBuffer out = StringBuffer();
  for (int i = 0; i < bytes.length; i += 3) {
    final int b0 = bytes[i];
    final int b1 = i + 1 < bytes.length ? bytes[i + 1] : 0;
    final int b2 = i + 2 < bytes.length ? bytes[i + 2] : 0;
    final int n = (b0 << 16) | (b1 << 8) | b2;
    out.write(table[(n >> 18) & 63]);
    out.write(table[(n >> 12) & 63]);
    out.write(i + 1 < bytes.length ? table[(n >> 6) & 63] : '=');
    out.write(i + 2 < bytes.length ? table[n & 63] : '=');
  }
  return out.toString();
}
