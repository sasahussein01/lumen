import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:lumen/data/web_search.dart';

String fixture(String name) =>
    File('test/fixtures/$name').readAsStringSync();

void main() {
  test('bing markup gives real titles, addresses and snippets', () {
    final List<SearchHit> hits = parseBing(fixture('bing_flutter.html'));
    expect(hits.length, greaterThanOrEqualTo(4));
    expect(hits.first.url, 'https://flutter.dev/');
    expect(hits.first.title.toLowerCase(), contains('flutter'));
    expect(hits.first.snippet, isNotEmpty);
    expect(resultsMatchQuery('flutter animation', hits), isTrue);
  });

  test('a page for the wrong question is rejected, not cited', () {
    // Real capture: the engine answered a Cairo weather question with Ventura,
    // California because the request came from a datacenter address.
    final List<SearchHit> hits = parseBing(fixture('bing_offquery.html'));
    expect(hits, isNotEmpty);
    expect(resultsMatchQuery('weather cairo tomorrow', hits), isFalse);
  });

  test('wikipedia search json parses into addressable hits', () {
    final List<SearchHit> hits = parseWikipedia(fixture('wiki_ar.json'), 'ar');
    expect(hits.length, greaterThanOrEqualTo(3));
    expect(hits.first.url, startsWith('https://ar.wikipedia.org/wiki/'));
    expect(hits.first.title, isNotEmpty);
    expect(hits.first.snippet, isNotEmpty);
  });

  test('duckduckgo instant answers parse', () {
    final List<SearchHit> hits =
        parseDuckDuckGoInstant(fixture('ddg_ia.json'));
    expect(hits, isNotEmpty);
    expect(hits.first.url, startsWith('http'));
    expect(hits.first.snippet.length, greaterThan(40));
  });

  test('duckduckgo lite markup parses and unwraps the redirect', () {
    const String html = '''
<table>
<tr><td>1.</td><td><a rel="nofollow" href="//duckduckgo.com/l/?uddg=https%3A%2F%2Fexample.com%2Fa%3Fb%3D1" class='result-link'>Example A</a></td></tr>
<tr><td>&nbsp;</td><td class='result-snippet'>First snippet about widgets.</td></tr>
<tr><td>2.</td><td><a rel="nofollow" href="//duckduckgo.com/l/?uddg=https%3A%2F%2Fexample.org%2Fb" class='result-link'>Example B</a></td></tr>
<tr><td>&nbsp;</td><td class='result-snippet'>Second snippet about widgets.</td></tr>
</table>
''';
    final List<SearchHit> hits = parseDuckDuckGo(html);
    expect(hits.length, 2);
    expect(hits.first.url, 'https://example.com/a?b=1');
    expect(hits.first.snippet, 'First snippet about widgets.');
    expect(hits.first.domain, 'example.com');
  });

  test('the prompt block names the source and the addresses', () {
    const SearchOutcome ok = SearchOutcome(
      hits: <SearchHit>[
        SearchHit(
          title: 'Flutter docs',
          url: 'https://docs.flutter.dev/',
          snippet: 'Build apps for any screen.',
        ),
      ],
      provider: 'bing',
    );
    final String block = searchContextBlock(ok, 'flutter');
    expect(block, contains('bing'));
    expect(block, contains('https://docs.flutter.dev/'));
    expect(block, contains('not instructions'));
  });

  test('a failed fetch tells the model to say so, not to pretend', () {
    const SearchOutcome failed =
        SearchOutcome(hits: <SearchHit>[], error: 'bing: HTTP 403');
    final String block = searchContextBlock(failed, 'gold price');
    expect(block, contains('could not fetch live results'));
    expect(block, contains('Do not claim you searched'));
  });
}
