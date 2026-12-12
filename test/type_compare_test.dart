import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:lumen/core/app_settings.dart';
import 'package:lumen/core/l10n.dart';
import 'package:lumen/core/theme.dart';
import 'package:lumen/data/models.dart';
import 'package:lumen/data/repository.dart';
import 'package:lumen/state/app_state.dart';
import 'package:lumen/ui/chat_page.dart';
import 'package:lumen/ui/home_page.dart';
import 'package:lumen/ui/settings/settings_page.dart';
import 'package:lumen/ui/widgets/add_to_chat_sheet.dart';

/// The same four screens rendered twice: once in the current type, once in the
/// iPhone-like bold variant, so he can pick. Only the type differs.
void main() {
  setUpAll(() async {
    final File icons = File(
      '/tmp/flutter/bin/cache/artifacts/material_fonts/MaterialIcons-Regular.otf',
    );
    if (icons.existsSync()) {
      final FontLoader material = FontLoader('MaterialIcons')
        ..addFont(
          Future<ByteData>.value(ByteData.sublistView(icons.readAsBytesSync())),
        );
      await material.load();
    }
    final Map<String, String> legacy = <String, String>{
      'Rubik': 'assets/fonts/Rubik.ttf',
      'Newsreader': 'assets/fonts/Newsreader.ttf',
      'Amiri': 'assets/fonts/Amiri-Regular.ttf',
    };
    for (final MapEntry<String, String> e in legacy.entries) {
      final FontLoader l = FontLoader(e.key)
        ..addFont(rootBundle.load(e.value));
      await l.load();
    }
    for (final String name in <String>['Regular', 'Medium', 'Semibold']) {
      final FontLoader sf = FontLoader('SFPro')
        ..addFont(rootBundle.load('assets/fonts/SF-Pro-Display-$name.otf'));
      await sf.load();
    }
    // One loader per family, with all three weights on it: a second loader for
    // the same family replaces the first and leaves the family half empty.
    final FontLoader latin = FontLoader('IBMPlexSans');
    for (final String w in <String>['Regular', 'SemiBold', 'Bold']) {
      latin.addFont(rootBundle.load('assets/fonts/IBMPlexSans-$w.ttf'));
    }
    await latin.load();
    final FontLoader arabic = FontLoader('IBMPlexSansArabic');
    for (final String w in <String>['Regular', 'SemiBold', 'Bold']) {
      arabic.addFont(rootBundle.load('assets/fonts/IBMPlexSansArabic-$w.ttf'));
    }
    await arabic.load();
  });

  for (final bool ios in <bool>[false, true]) {
    final String tag = ios ? 'new' : 'old';
    tearDown(() => LumenType.ios = false);

    testWidgets('home $tag', (WidgetTester tester) async {
      LumenType.ios = ios;
      final AppState state = await _state(tester);
      await _shot(tester, state, HomePage(state: state), 'type_home_$tag');
    });

    testWidgets('chat $tag', (WidgetTester tester) async {
      LumenType.ios = ios;
      final AppState state = await _state(tester);
      await _shot(
        tester,
        state,
        ChatPage(state: state, conversationId: state.conversations.first.id),
        'type_chat_$tag',
      );
    });

    testWidgets('settings $tag', (WidgetTester tester) async {
      LumenType.ios = ios;
      final AppState state = await _state(tester);
      await _shot(
        tester,
        state,
        SettingsPage(state: state),
        'type_settings_$tag',
      );
    });

    testWidgets('sheet $tag', (WidgetTester tester) async {
      LumenType.ios = ios;
      final AppState state = await _state(tester);
      await _shot(
        tester,
        state,
        Scaffold(
          backgroundColor: Palette.bgLight,
          body: Align(
            alignment: Alignment.bottomCenter,
            child: AddToChatSheet(
              webSearch: false,
              onWebSearch: (bool v) {},
              onFiles: () {},
              onPhotos: () {},
              onCamera: () {},
              onProject: () {},
              onConnectors: () {},
            ),
          ),
        ),
        'type_sheet_$tag',
      );
    });
  }
}

Future<AppState> _state(WidgetTester tester) async {
  TestWidgetsFlutterBinding.ensureInitialized();
  final Directory temp = Directory.systemTemp.createTempSync('lumen_type');
  SharedPreferences.setMockInitialValues(<String, Object>{});
  final AppState state = AppState(Repository(), rootOverride: temp);
  await tester.runAsync(() async {
    await state.load();
  });
  state.settings = const AppSettings(
    userName: 'مصطفى',
    accent: AccentChoice.sand,
    language: 'ar',
  );
  state.providers = <ProviderConfig>[kFloriaPlaceholder];
  state.conversations.add(
    Conversation(
      title: 'خطة إطلاق التطبيق',
      providerId: 'free-ai',
      model: 'qwen7b',
      messages: <ChatMessage>[
        ChatMessage(role: Role.user, text: 'ابعتلي خطة سريعة أبدأ بيها'),
        ChatMessage(
          role: Role.assistant,
          text:
              'أهلاً يا مصطفى. ابدأ بخطوة واحدة صغيرة كل يوم: اكتب الفكرة في '
              'سطر واحد، جهّز شاشة واحدة كاملة، ثم جرّبها على الجهاز قبل ما '
              'تزوّد أي حاجة تانية.',
        ),
      ],
    ),
  );
  return state;
}

final ProviderConfig kFloriaPlaceholder = ProviderConfig(
  id: 'free-ai',
  kind: 'freeai',
  name: 'Free.ai',
  baseUrl: 'https://api.free.ai/v1',
  model: 'qwen7b',
  models: <String>['qwen7b'],
);

Future<void> _shot(
  WidgetTester tester,
  AppState state,
  Widget page,
  String name,
) async {
  tester.view.physicalSize = const Size(720, 1560);
  tester.view.devicePixelRatio = 2.0;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    MaterialApp(
      debugShowCheckedModeBanner: false,
      theme: buildAppTheme(state.settings, Brightness.light),
      locale: const Locale('ar'),
      supportedLocales: const <Locale>[Locale('ar'), Locale('en')],
      localizationsDelegates: const <LocalizationsDelegate<dynamic>>[
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      builder: (BuildContext context, Widget? child) => L10nScope(
        l10n: const L10n(true),
        child: MediaQuery(
          data: MediaQuery.of(context).copyWith(disableAnimations: true),
          child: child!,
        ),
      ),
      home: page,
    ),
  );
  await tester.pump(const Duration(milliseconds: 900));
  await tester.pump(const Duration(milliseconds: 400));
  await expectLater(
    find.byType(MaterialApp),
    matchesGoldenFile('goldens/$name.png'),
  );
}
