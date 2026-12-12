import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:lumen/data/web_agent.dart';

void main() {
  test('a page map becomes numbered elements the model can point at', () {
    final String raw = jsonEncode(<String, dynamic>{
      'u': 'https://example.com/login',
      'ti': 'Sign in',
      't': 'Welcome back. Sign in to continue.',
      'els': <Map<String, dynamic>>[
        <String, dynamic>{
          'k': 'text',
          'l': '',
          'n': 'email',
          'h': '',
          'f': false,
        },
        <String, dynamic>{
          'k': 'password',
          'l': '',
          'n': 'passwd',
          'h': '',
          'f': false,
        },
        <String, dynamic>{
          'k': 'button',
          'l': 'Sign in',
          'n': '',
          'h': '',
          'f': false,
        },
      ],
    });
    final PageMap page = WebAgent.parseMap(raw);
    expect(page.blocked, isFalse);
    expect(page.elements.length, 3);
    final String described = page.describe();
    expect(described, contains('1. [text]'));
    expect(described, contains('(name: email)'));
    expect(described, contains('3. [button] "Sign in"'));
    expect(described, contains('Welcome back'));
  });

  test('a card field stops the run before anything is typed', () {
    final String raw = jsonEncode(<String, dynamic>{
      'u': 'https://shop.example/pay',
      'ti': 'Checkout',
      't': 'Enter your card',
      'els': <Map<String, dynamic>>[
        <String, dynamic>{
          'k': 'text',
          'l': 'Card number',
          'n': 'cc-number',
          'h': '',
          'f': false,
        },
      ],
    });
    final PageMap page = WebAgent.parseMap(raw);
    expect(page.blocked, isTrue);
    expect(page.stop, contains('دفع'));
    expect(page.describe(), contains('STOP:'));
  });

  test('a captcha or a phone code is a stop too', () {
    final PageMap captcha = WebAgent.parseMap(
      jsonEncode(<String, dynamic>{
        'u': 'https://x.example',
        'ti': '',
        't': 'Please verify you are human',
        'els': <Map<String, dynamic>>[],
      }),
    );
    expect(captcha.blocked, isTrue);
    expect(captcha.stop, contains('كابتشا'));

    final PageMap code = WebAgent.parseMap(
      jsonEncode(<String, dynamic>{
        'u': 'https://x.example',
        'ti': '',
        't': 'We sent a code to your phone',
        'els': <Map<String, dynamic>>[],
      }),
    );
    expect(code.blocked, isTrue);
    expect(code.stop, contains('كود'));
  });

  test('an ordinary page is never blocked', () {
    final PageMap page = WebAgent.parseMap(
      jsonEncode(<String, dynamic>{
        'u': 'https://example.com',
        'ti': 'Example',
        't': 'A normal article about cats.',
        'els': <Map<String, dynamic>>[],
      }),
    );
    expect(page.blocked, isFalse);
    expect(page.stop, isEmpty);
  });

  test('a page that answers with plain text still reads', () {
    final PageMap page = WebAgent.parseMap('just some text');
    expect(page.text, 'just some text');
    expect(page.elements, isEmpty);
  });

  test('a page with nothing to read or press is a pause, not a dead end', () {
    final PageMap empty = WebAgent.parseMap(
      jsonEncode(<String, dynamic>{
        'u': 'https://canvas.example',
        'ti': '',
        't': '',
        'els': <Map<String, dynamic>>[],
      }),
    );
    expect(empty.unreadable, isTrue);
    final PageMap words = WebAgent.parseMap(
      jsonEncode(<String, dynamic>{
        'u': 'https://example.com',
        'ti': 'Article',
        't': 'A long enough page of text that it can be read without elements '
            'at all, which is normal for a plain article page.',
        'els': <Map<String, dynamic>>[],
      }),
    );
    expect(words.unreadable, isFalse);
  });

  test('a bare address gets a scheme, a phrase becomes a search', () {
    expect(WebAgent.normalise('example.com'), 'https://example.com');
    expect(WebAgent.normalise('https://a.b/c'), 'https://a.b/c');
    expect(
      WebAgent.normalise('quran api'),
      startsWith('https://www.google.com/search?q=quran'),
    );
  });
}
