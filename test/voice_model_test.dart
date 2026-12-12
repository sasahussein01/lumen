import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:lumen/data/bundled_voice.dart';
import 'package:lumen/data/voice_model.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('the published model has a url and a hash to check it against', () {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    final VoiceModel vm = VoiceModel.instance;
    expect(vm.configured, isTrue);
    expect(VoiceModel.archiveUrl, startsWith('https://'));
    expect(VoiceModel.archiveSha256.length, 64);
    expect(VoiceModel.expectedBytes, greaterThan(1000000));
    expect(vm.ready, isFalse);
    expect(vm.describe(), isNotEmpty);
    expect(vm.diagnostics(), contains('url'));
  });

  test('the wav the engine writes is a real 16-bit mono file', () {
    final Float32List samples = Float32List.fromList(<double>[
      0,
      0.5,
      -0.5,
      1.0,
    ]);
    final Uint8List wav = BundledVoice.debugWav(samples, 22050);
    final ByteData header = ByteData.view(wav.buffer);
    expect(String.fromCharCodes(wav.sublist(0, 4)), 'RIFF');
    expect(String.fromCharCodes(wav.sublist(8, 12)), 'WAVE');
    expect(header.getUint16(22, Endian.little), 1);
    expect(header.getUint32(24, Endian.little), 22050);
    expect(header.getUint16(34, Endian.little), 16);
    expect(wav.length, 44 + samples.length * 2);
    expect(BundledVoice.peakOf(samples), 1.0);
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
