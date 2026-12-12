import 'dart:convert';
import 'dart:io';

import 'github_tools.dart';

/// One Gmail call as data, for the same reason as [GhRequest]: it can be
/// checked without a network and executed the same way every time.
class GmRequest {
  const GmRequest(this.method, this.path, {this.body});

  final String method;
  final String path;
  final Map<String, dynamic>? body;
}

/// The Gmail side of the tools, against gmail.modify only: read, search, send,
/// label and archive. Nothing here can change an account or a password.
class GmailTools {
  GmailTools({required this.accessToken});

  final String accessToken;

  static const String base = 'https://gmail.googleapis.com/gmail/v1/users/me';

  static GmRequest listThreads({String? query, int max = 10}) => GmRequest(
    'GET',
    '/threads?maxResults=$max${query == null || query.isEmpty ? '' : '&q=${Uri.encodeQueryComponent(query)}'}',
  );

  static GmRequest getThread(String id) => GmRequest('GET', '/threads/$id');

  static GmRequest getMessage(String id, {String format = 'full'}) =>
      GmRequest('GET', '/messages/$id?format=$format');

  static GmRequest send({
    required String to,
    required String subject,
    required String body,
    String? inReplyTo,
  }) {
    final StringBuffer mime = StringBuffer()
      ..writeln('To: $to')
      ..writeln('Subject: $subject')
      ..writeln('Content-Type: text/plain; charset="UTF-8"')
      ..writeln();
    mime.write(body);
    final String raw = base64Url.encode(utf8.encode(mime.toString()));
    return GmRequest(
      'POST',
      '/messages/send',
      body: <String, dynamic>{
        'raw': raw,
        'threadId': ?inReplyTo,
      },
    );
  }

  static GmRequest modifyLabels({
    required String messageId,
    List<String> add = const <String>[],
    List<String> remove = const <String>[],
  }) => GmRequest(
    'POST',
    '/messages/$messageId/modify',
    body: <String, dynamic>{'addLabelIds': add, 'removeLabelIds': remove},
  );

  static GmRequest archive(String messageId) =>
      modifyLabels(messageId: messageId, remove: <String>['INBOX']);

  static GmRequest listLabels() => GmRequest('GET', '/labels');

  static List<Map<String, dynamic>> get schemas => <Map<String, dynamic>>[
    _fn('gmail_search', 'Search threads in the linked mailbox.', {
      'query': _str('Gmail search query, e.g. from:someone newer_than:7d'),
      'max': <String, dynamic>{'type': 'integer', 'description': 'How many'},
    }, required: <String>['query']),
    _fn('gmail_read_thread', 'Read one thread with its messages.', {
      'id': _str('Thread id from a search'),
    }, required: <String>['id']),
    _fn('gmail_read_message', 'Read one message.', {
      'id': _str('Message id'),
    }, required: <String>['id']),
    _fn('gmail_send', 'Send a plain text mail as the linked account.', {
      'to': _str('Recipient address'),
      'subject': _str('Subject line'),
      'body': _str('Plain text body'),
    }, required: <String>['to', 'subject', 'body']),
    _fn('gmail_label', 'Add or remove labels on a message.', {
      'message_id': _str('Message id'),
      'add': <String, dynamic>{
        'type': 'array',
        'items': <String, dynamic>{'type': 'string'},
      },
      'remove': <String, dynamic>{
        'type': 'array',
        'items': <String, dynamic>{'type': 'string'},
      },
    }, required: <String>['message_id']),
    _fn('gmail_archive', 'Move a message out of the inbox.', {
      'message_id': _str('Message id'),
    }, required: <String>['message_id']),
  ];

  Future<GhResult> run(GmRequest request) async {
    final HttpClient client = HttpClient();
    try {
      final Uri url = Uri.parse('$base${request.path}');
      final HttpClientRequest req = await client.openUrl(request.method, url);
      req.headers
        ..set(HttpHeaders.authorizationHeader, 'Bearer $accessToken')
        ..set(HttpHeaders.acceptHeader, 'application/json');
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
          error: body.length > 200 ? body.substring(0, 200) : body,
        );
      }
      return GhResult(ok: true, status: res.statusCode, data: data);
    } catch (e) {
      return GhResult(ok: false, error: e.toString());
    } finally {
      client.close(force: true);
    }
  }

  Future<String> call(String name, Map<String, dynamic> args) async {
    String s(String key) => (args[key] ?? '').toString();
    switch (name) {
      case 'gmail_search':
        return (await run(
          listThreads(
            query: s('query'),
            max: args['max'] is int ? args['max'] as int : 10,
          ),
        )).text;
      case 'gmail_read_thread':
        return (await run(getThread(s('id')))).text;
      case 'gmail_read_message':
        return (await run(getMessage(s('id')))).text;
      case 'gmail_send':
        return (await run(
          send(to: s('to'), subject: s('subject'), body: s('body')),
        )).text;
      case 'gmail_label':
        return (await run(
          modifyLabels(
            messageId: s('message_id'),
            add: _list(args['add']),
            remove: _list(args['remove']),
          ),
        )).text;
      case 'gmail_archive':
        return (await run(archive(s('message_id')))).text;
      default:
        return 'أداة غير معروفة: $name';
    }
  }

  static List<String> _list(Object? value) {
    if (value is List) {
      return value.map((Object? e) => e.toString()).toList();
    }
    if (value is String && value.trim().isNotEmpty) {
      return <String>[value.trim()];
    }
    return <String>[];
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
