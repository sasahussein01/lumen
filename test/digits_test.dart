import 'package:flutter_test/flutter_test.dart';
import 'package:lumen/core/l10n.dart';

void main() {
  test('arabic digits cover every number a page can print', () {
    expect(arabicDigits(1), '١');
    expect(arabicDigits(0), '٠');
    expect(arabicDigits(5), '٥');
    expect(arabicDigits(10), '١٠');
    expect(arabicDigits(112), '١١٢');
    expect(arabicDigits(2026), '٢٠٢٦');
  });

  test('a count reads in the script of the interface', () {
    const L10n ar = L10n(true);
    const L10n en = L10n(false);
    expect(ar.num(2), '٢');
    expect(en.num(2), '2');
    expect(ar.quickCommandsCount(5), '٥ أوامر');
    expect(en.quickCommandsCount(5), '5 commands');
    // The count follows the list, so a sixth command cannot leave it lying.
    expect(ar.quickCommandsCount(6), '٦ أوامر');
  });

  test('text that is not a number comes back untouched', () {
    expect(arabicDigits('الطرفية'), 'الطرفية');
    expect(arabicDigits('85%'), '٨٥%');
    expect(arabicDigits(''), '');
  });

  test('a percentage keeps the sign of its language', () {
    expect(const L10n(true).percent(85), '٨٥٪');
    expect(const L10n(false).percent(85), '85%');
  });

  test('a size is words, not a byte count', () {
    const L10n ar = L10n(true);
    const L10n en = L10n(false);
    expect(ar.size(21), contains('بايت'));
    expect(ar.size(21), contains('٢١'));
    expect(ar.size(2048), contains('كيلو'));
    expect(ar.size(2048), contains('٢٫٠'));
    expect(ar.size(3 * 1024 * 1024), contains('ميجا'));
    expect(en.size(21), contains('B'));
    expect(en.size(2048), contains('2.0 KB'));
  });

  test('a chat count keeps the digits of the language', () {
    expect(const L10n(true).chatsCount(3), '٣ محادثة');
    expect(const L10n(false).chatsCount(3), '3 chats');
  });
}
