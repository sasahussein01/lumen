// Live network check, run by hand: flutter test test/live_search_test.dart
import 'package:flutter_test/flutter_test.dart';
import 'package:lumen/data/web_search.dart';

void main() {
  test('live search returns cited results', () async {
    for (final String q in <String>['flutter animation', 'سعر الذهب في مصر']) {
      final SearchOutcome out = await searchWeb(q);
      // ignore: avoid_print
      print('QUERY $q -> provider=${out.provider} hits=${out.hits.length} '
          'error=${out.error}');
      for (final SearchHit h in out.hits) {
        // ignore: avoid_print
        print('  - ${h.title} | ${h.url}');
      }
    }
  }, timeout: const Timeout(Duration(minutes: 2)));
}
