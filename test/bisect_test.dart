import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:lumen/core/app_settings.dart';
import 'package:lumen/core/theme.dart';
import 'package:lumen/data/models.dart';
import 'package:lumen/data/repository.dart';
import 'package:lumen/state/app_state.dart';
import 'package:lumen/ui/home_page.dart';
import 'package:lumen/ui/widgets/common.dart';
import 'package:lumen/ui/widgets/greeting.dart';

void main() {
  testWidgets('bisect', (WidgetTester tester) async {
    tester.view.physicalSize = const Size(720, 1560);
    tester.view.devicePixelRatio = 2.0;
    addTearDown(tester.view.reset);

    // ignore: avoid_print
    print('STEP A');
    await tester.pumpWidget(const MaterialApp(home: Center(child: Text('x'))));
    // ignore: avoid_print
    print('STEP B');

    await tester.pumpWidget(
      const MaterialApp(
        home: Center(child: AppMark(size: 60, accent: Color(0xFFD8C3A5))),
      ),
    );
    // ignore: avoid_print
    print('STEP C');

    await tester.pumpWidget(
      MaterialApp(
        home: Center(
          child: RotatingGreeting(
            phrases: const <String>['one', 'two'],
            color: Colors.white,
            accent: const Color(0xFFD8C3A5),
          ),
        ),
      ),
    );
    await tester.pump(const Duration(milliseconds: 600));
    // ignore: avoid_print
    print('STEP D');

    final Directory temp = Directory.systemTemp.createTempSync('lumen_bisect');
    SharedPreferences.setMockInitialValues(<String, Object>{});
    final AppState state = AppState(Repository(), rootOverride: temp);
    await tester.runAsync(() async {
      await state.load();
    });
    // ignore: avoid_print
    print('STEP E state loaded');
    state.settings = const AppSettings(userName: 'Mostafa', language: 'ar');
    state.providers = <ProviderConfig>[kFreeAiProvider];
    state.conversations.add(
      Conversation(title: 'chat', messages: <ChatMessage>[]),
    );

    await tester.pumpWidget(
      MaterialApp(
        theme: buildAppTheme(state.settings, Brightness.dark),
        home: HomePage(state: state),
      ),
    );
    await tester.pump(const Duration(milliseconds: 800));
    // ignore: avoid_print
    print('STEP F home pumped');
    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile('goldens/bisect_home.png'),
    );
    // ignore: avoid_print
    print('STEP G golden done');
  });
}
