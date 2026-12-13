import 'package:shared_preferences/shared_preferences.dart';

/// Where he stopped in the Quran: the surah, the ayah inside it, and when he
/// was last there. One mark, kept on the phone, so opening the Quran offers to
/// pick up instead of starting at the top of the list again.
class QuranMark {
  const QuranMark({required this.surah, required this.ayah, required this.at});

  final int surah;
  final int ayah;
  final DateTime at;
}

class QuranProgress {
  QuranProgress._();

  static final QuranProgress instance = QuranProgress._();

  static const String _surah = 'lumen.quran.mark.surah';
  static const String _ayah = 'lumen.quran.mark.ayah';
  static const String _at = 'lumen.quran.mark.at';

  Future<QuranMark?> load() async {
    try {
      final SharedPreferences p = await SharedPreferences.getInstance();
      final int? surah = p.getInt(_surah);
      final int? ayah = p.getInt(_ayah);
      if (surah == null || ayah == null) return null;
      if (surah < 1 || surah > 114 || ayah < 1) return null;
      return QuranMark(
        surah: surah,
        ayah: ayah,
        at: DateTime.tryParse(p.getString(_at) ?? '') ?? DateTime.now(),
      );
    } catch (_) {
      // No storage yet: the list still works, there is just nothing to resume.
      return null;
    }
  }

  Future<void> save(int surah, int ayah) async {
    if (surah < 1 || surah > 114 || ayah < 1) return;
    try {
      final SharedPreferences p = await SharedPreferences.getInstance();
      await p.setInt(_surah, surah);
      await p.setInt(_ayah, ayah);
      await p.setString(_at, DateTime.now().toIso8601String());
    } catch (_) {}
  }
}
