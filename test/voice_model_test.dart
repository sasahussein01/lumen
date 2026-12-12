import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:lumen/data/voice_model.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('with no model published it says so instead of failing later', () async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    final VoiceModel vm = VoiceModel.instance;
    expect(vm.configured, isFalse);
    expect(vm.ready, isFalse);
    expect(vm.describe(), isNotEmpty);
    final bool ok = await vm.download();
    expect(ok, isFalse);
    expect(vm.error, isNotNull);
  });

  test('progress and readiness are readable for the settings row', () {
    final VoiceModel vm = VoiceModel.instance;
    vm.debugSet(downloading: true, progress: 0.42, ready: false);
    expect(vm.describe(), contains('42'));
    vm.debugSet(downloading: false, progress: 1, ready: true);
    expect(vm.describe(), isNotEmpty);
    expect(vm.diagnostics(), contains('ready'));
  });

  test('a size is only printed when there is one', () {
    expect(VoiceModel.megabytes(0), isEmpty);
    expect(VoiceModel.megabytes(63 * 1024 * 1024), contains('63'));
  });
}
