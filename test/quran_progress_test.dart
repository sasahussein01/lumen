import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:lumen/data/quran_progress.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('a mark with nothing saved yet is null, not a guess', () async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    expect(await QuranProgress.instance.load(), isNull);
  });

  test('the mark comes back as the surah and ayah it was saved with', () async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    await QuranProgress.instance.save(2, 255);
    final QuranMark? mark = await QuranProgress.instance.load();
    expect(mark, isNotNull);
    expect(mark!.surah, 2);
    expect(mark.ayah, 255);
    // Saving again moves the mark instead of adding a second one.
    await QuranProgress.instance.save(18, 10);
    final QuranMark? again = await QuranProgress.instance.load();
    expect(again!.surah, 18);
    expect(again.ayah, 10);
  });

  test('a mark outside the mushaf is refused', () async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    await QuranProgress.instance.save(0, 3);
    await QuranProgress.instance.save(115, 3);
    await QuranProgress.instance.save(1, 0);
    expect(await QuranProgress.instance.load(), isNull);
  });
}
