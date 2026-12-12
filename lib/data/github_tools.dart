import 'dart:convert';
import 'dart:io';

/// One GitHub call, built as data so it can be checked without a network and
/// executed the same way every time.
class GhRequest {
  const GhRequest(this.method, this.path, {this.body});

  final String method;
  final String path;
  final Map<String, dynamic>? body;
}

class GhResult {
  const GhResult({required this.ok, this.status = 0, this.data, this.error});

  final bool ok;
  final int status;
  final Object? data;
  final String? error;

  String get text {
    if (!ok) return 'فشل: ${error ?? status}';
    final Object? d = data;
    if (d is Map<String, dynamic>) {
      final Object? html = d['html_url'];
      if (html is String) return html;
    }
    return jsonEncode(data);
  }
}

/// The GitHub side of the tools a model can call. Every method here maps to one
/// REST call against api.github.com with the token from the keystore; nothing
/// is simulated.
class GitHubTools {
  GitHubTools({required this.token});

  final String token;

  // ---- request builders: pure, so they can be tested without a network ----

  static GhRequest listRepos({int perPage = 30}) => GhRequest(
    'GET',
    '/user/repos?per_page=$perPage&sort=updated',
  );

  static GhRequest readFile({
    required String owner,
    required String repo,
    required String path,
    String? ref,
  }) => GhRequest(
    'GET',
    '/repos/$owner/$repo/contents/${_enc(path)}${ref == null ? '' : '?ref=$ref'}',
  );

  static GhRequest writeFile({
    required String owner,
    required String repo,
    required String path,
    required String content,
    required String message,
    String? branch,
    String? sha,
  }) => GhRequest(
    'PUT',
    '/repos/$owner/$repo/contents/${_enc(path)}',
    body: <String, dynamic>{
      'message': message,
      'content': base64Encode(utf8.encode(content)),
      'branch': ?branch,
      'sha': ?sha,
    },
  );

  static GhRequest createRepo({
    required String name,
    bool private = true,
    String? description,
  }) => GhRequest(
    'POST',
    '/user/repos',
    body: <String, dynamic>{
      'name': name,
      'private': private,
      'description': ?description,
    },
  );

  static GhRequest createBranch({
    required String owner,
    required String repo,
    required String branch,
    required String fromSha,
  }) => GhRequest(
    'POST',
    '/repos/$owner/$repo/git/refs',
    body: <String, dynamic>{
      'ref': 'refs/heads/$branch',
      'sha': fromSha,
    },
  );

  static GhRequest openPull({
    required String owner,
    required String repo,
    required String title,
    required String head,
    required String base,
    String? body,
  }) => GhRequest(
    'POST',
    '/repos/$owner/$repo/pulls',
    body: <String, dynamic>{
      'title': title,
      'head': head,
      'base': base,
      'body': ?body,
    },
  );

  static GhRequest listBranches({
    required String owner,
    required String repo,
  }) => GhRequest('GET', '/repos/$owner/$repo/branches');

  static GhRequest whoAmI() => GhRequest('GET', '/user');

  static String _enc(String path) =>
      path.split('/').map(Uri.encodeComponent).join('/');

  // ---- execution ----

  Future<GhResult> run(GhRequest request) async {
    final HttpClient client = HttpClient();
    try {
      final Uri url = Uri.parse('https://api.github.com${request.path}');
      final HttpClientRequest req = await client.openUrl(request.method, url);
      req.headers
        ..set(HttpHeaders.authorizationHeader, 'Bearer $token')
        ..set(HttpHeaders.acceptHeader, 'application/vnd.github+json')
        ..set(HttpHeaders.userAgentHeader, 'Lumen');
      if (request.body != null) {
        req.headers.contentType = ContentType.json;
        req.add(utf8.encode(jsonEncode(request.body)));
      }
      final HttpClientResponse res = await req.close();
      final String body = await res.transform(utf8.decoder).join();
      Object? data;
      try {
        data = body.isEmpty ? null : jsonDecode(body);
      } catch (_) {
        data = body;
      }
      if (res.statusCode >= 400) {
        return GhResult(
          ok: false,
          status: res.statusCode,
          error: _trim(body, 200),
        );
      }
      return GhResult(ok: true, status: res.statusCode, data: data);
    } catch (e) {
      return GhResult(ok: false, error: e.toString());
    } finally {
      client.close(force: true);
    }
  }

  static String _trim(String s, int max) =>
      s.length <= max ? s : '${s.substring(0, max)}…';

  /// The tool list handed to a model that supports function calling. Names and
  /// descriptions are deliberately plain, because the model reads them.
  static List<Map<String, dynamic>> get schemas => <Map<String, dynamic>>[
    _fn('github_list_repos', 'List the repositories on the linked account.', {}),
    _fn('github_read_file', 'Read one file from a repository.', {
      'owner': _str('Repository owner'),
      'repo': _str('Repository name'),
      'path': _str('File path inside the repo'),
      'ref': _str('Branch or commit, optional'),
    }, required: <String>['owner', 'repo', 'path']),
    _fn('github_write_file', 'Create or update a file and commit it.', {
      'owner': _str('Repository owner'),
      'repo': _str('Repository name'),
      'path': _str('File path inside the repo'),
      'content': _str('Full file content'),
      'message': _str('Commit message'),
      'branch': _str('Branch, optional'),
      'sha': _str('Current blob sha when updating, optional'),
    }, required: <String>['owner', 'repo', 'path', 'content', 'message']),
    _fn('github_create_repo', 'Create a repository on the linked account.', {
      'name': _str('Repository name'),
      'private': <String, dynamic>{
        'type': 'boolean',
        'description': 'Private repository',
      },
      'description': _str('Short description'),
    }, required: <String>['name']),
    _fn('github_create_branch', 'Create a branch from a commit sha.', {
      'owner': _str('Repository owner'),
      'repo': _str('Repository name'),
      'branch': _str('New branch name'),
      'from_sha': _str('Commit sha to branch from'),
    }, required: <String>['owner', 'repo', 'branch', 'from_sha']),
    _fn('github_open_pull', 'Open a pull request.', {
      'owner': _str('Repository owner'),
      'repo': _str('Repository name'),
      'title': _str('Pull request title'),
      'head': _str('Source branch'),
      'base': _str('Target branch'),
      'body': _str('Description'),
    }, required: <String>['owner', 'repo', 'title', 'head', 'base']),
  ];

  /// Runs one tool call the model asked for and returns the text to feed back.
  Future<String> call(String name, Map<String, dynamic> args) async {
    String s(String key) => (args[key] ?? '').toString();
    switch (name) {
      case 'github_list_repos':
        return (await run(listRepos())).text;
      case 'github_read_file':
        return (await run(
          readFile(
            owner: s('owner'),
            repo: s('repo'),
            path: s('path'),
            ref: args['ref']?.toString(),
          ),
        )).text;
      case 'github_write_file':
        return (await run(
          writeFile(
            owner: s('owner'),
            repo: s('repo'),
            path: s('path'),
            content: s('content'),
            message: s('message').isEmpty ? 'Update ${s('path')}' : s('message'),
            branch: args['branch']?.toString(),
            sha: args['sha']?.toString(),
          ),
        )).text;
      case 'github_create_repo':
        return (await run(
          createRepo(
            name: s('name'),
            private: args['private'] is bool ? args['private'] as bool : true,
            description: args['description']?.toString(),
          ),
        )).text;
      case 'github_create_branch':
        return (await run(
          createBranch(
            owner: s('owner'),
            repo: s('repo'),
            branch: s('branch'),
            fromSha: s('from_sha'),
          ),
        )).text;
      case 'github_open_pull':
        return (await run(
          openPull(
            owner: s('owner'),
            repo: s('repo'),
            title: s('title'),
            head: s('head'),
            base: s('base'),
            body: args['body']?.toString(),
          ),
        )).text;
      default:
        return 'أداة غير معروفة: $name';
    }
  }

  static Map<String, dynamic> _fn(
    String name,
    String description,
    Map<String, dynamic> properties, {
    List<String> required = const <String>[],
  }) => <String, dynamic>{
    'type': 'function',
    'function': <String, dynamic>{
      'name': name,
      'description': description,
      'parameters': <String, dynamic>{
        'type': 'object',
        'properties': properties,
        'required': required,
      },
    },
  };

  static Map<String, dynamic> _str(String description) => <String, dynamic>{
    'type': 'string',
    'description': description,
  };
}
