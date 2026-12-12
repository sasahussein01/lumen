import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:lumen/core/app_settings.dart';
import 'package:lumen/core/l10n.dart';
import 'package:lumen/core/theme.dart';
import 'package:lumen/data/models.dart';
import 'package:lumen/data/repository.dart';
import 'package:lumen/state/app_state.dart';
import 'package:lumen/ui/home_page.dart';

Future<void> _fonts() async {
  final FontLoader rubik = FontLoader('Rubik')
    ..addFont(rootBundle.load('assets/fonts/Rubik.ttf'));
  await rubik.load();
  final FontLoader mono = FontLoader('JetBrainsMono')
    ..addFont(rootBundle.load('assets/fonts/JetBrainsMono.ttf'));
  await mono.load();
}

void main() {
  setUpAll(_fonts);

  testWidgets('quick home', (WidgetTester tester) async {
    final Directory temp = Directory.systemTemp.createTempSync('lumen_q');
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
          const MethodChannel('plugins.flutter.io/path_provider'),
          (MethodCall call) async => temp.path,
        );
    SharedPreferences.setMockInitialValues(<String, Object>{});
    final AppState state = AppState(Repository());
    await state.load();
    state.settings = const AppSettings(userName: 'مصطفى', language: 'ar');
    state.providers = <ProviderConfig>[kFreeAiProvider];
    state.conversations.add(
      Conversation(
        title: 'خطة إطلاق التطبيق',
        messages: <ChatMessage>[
          ChatMessage(role: Role.user, text: 'ابعتلي خطة'),
        ],
      ),
    );

    tester.view.physicalSize = const Size(480, 1040);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(
      MaterialApp(
        debugShowCheckedModeBanner: false,
        theme: buildAppTheme(state.settings, Brightness.dark),
        builder: (BuildContext context, Widget? child) => L10nScope(
          l10n: const L10n(true),
          child: child ?? const SizedBox.shrink(),
        ),
        home: HomePage(state: state),
      ),
    );
    await tester.pump(const Duration(milliseconds: 400));
    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile('goldens/quick_home.png'),
    );
  });
}
