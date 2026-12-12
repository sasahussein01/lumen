import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:liquid_glass_widgets/liquid_glass_widgets.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:lumen/core/app_settings.dart';
import 'package:lumen/core/l10n.dart';
import 'package:lumen/core/theme.dart';
import 'package:lumen/data/models.dart';
import 'package:lumen/data/repository.dart';
import 'package:lumen/state/app_state.dart';
import 'package:lumen/ui/chat_page.dart';
import 'package:lumen/ui/home_page.dart';
import 'package:lumen/ui/profile_page.dart';
import 'package:lumen/ui/settings/models_page.dart';
import 'package:lumen/ui/settings/settings_page.dart';
import 'package:lumen/ui/settings/settings_subpages.dart';
import 'package:lumen/ui/workspace_page.dart';

const String kSampleReply = '''
## خطة سريعة

عشان تبدأ، محتاج **ثلاث حاجات** بس:

1. تحدد الفكرة في سطر واحد
2. تجهز شاشة واحدة كاملة
3. تجربها على الجهاز

```dart
class Lumen extends StatelessWidget {
  const Lumen({super.key});

  @override
  Widget build(BuildContext context) {
    return const GlassScaffold(body: Text('hello'));
  }
}
```

> البساطة أهم من عدد المميزات في البداية.

وبعد كده نكبر الحاجة خطوة خطوة.
''';

Future<void> _loadFonts() async {
  final FontLoader rubik = FontLoader('Rubik')
    ..addFont(rootBundle.load('assets/fonts/Rubik.ttf'));
  await rubik.load();
  final FontLoader mono = FontLoader('JetBrainsMono')
    ..addFont(rootBundle.load('assets/fonts/JetBrainsMono.ttf'));
  await mono.load();
}

Future<AppState> _state() async {
  TestWidgetsFlutterBinding.ensureInitialized();
  final Directory temp = Directory.systemTemp.createTempSync('lumen_test');
  TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockMethodCallHandler(
    const MethodChannel('plugins.flutter.io/path_provider'),
    (MethodCall call) async => temp.path,
  );
  SharedPreferences.setMockInitialValues(<String, Object>{});
  final AppState state = AppState(Repository());
  await state.load();
  state.settings = const AppSettings(
    userName: 'مصطفى',
    accent: AccentChoice.blue,
    language: 'ar',
  );
  state.providers = <ProviderConfig>[kFreeAiProvider];

  final Conversation chat = Conversation(
    title: 'خطة إطلاق التطبيق',
    systemPrompt: 'اتكلم بالمصري و باختصار.',
    providerId: 'free-ai',
    model: 'qwen7b',
    messages: <ChatMessage>[
      ChatMessage(role: Role.user, text: 'ابعتلي خطة سريعة أبدأ بيها'),
      ChatMessage(role: Role.assistant, text: kSampleReply),
    ],
  );
  final Conversation chat2 = Conversation(
    title: 'أفكار أسماء للتطبيق',
    messages: <ChatMessage>[
      ChatMessage(role: Role.user, text: 'اقترح أسماء'),
      ChatMessage(role: Role.assistant, text: 'لومين، نوفا، هالة'),
    ],
  );
  final Conversation chat3 = Conversation(
    title: 'شرح الـ API',
    messages: <ChatMessage>[
      ChatMessage(role: Role.user, text: 'اشرحلي الـ streaming'),
    ],
  );
  state.conversations.addAll(<Conversation>[chat, chat2, chat3]);
  state.activeId = chat.id;

  await state.repo.writeWorkspaceFile('notes.md', '# ملاحظات\n- نقطة أولى\n');
  await state.repo.writeWorkspaceFile('plan.dart', 'void main() {}\n');
  state.bumpWorkspace();
  return state;
}

Widget _host(AppState state, Widget page) {
  final AppSettings s = state.settings;
  return LiquidGlassWidgets.wrap(
    theme: const GlassThemeData.ios27(),
    child: MaterialApp(
      debugShowCheckedModeBanner: false,
      theme: buildAppTheme(s, Brightness.dark),
      locale: const Locale('ar'),
      supportedLocales: const <Locale>[Locale('ar'), Locale('en')],
      localizationsDelegates: const <LocalizationsDelegate<dynamic>>[
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      builder: (BuildContext context, Widget? child) => L10nScope(
        l10n: const L10n(true),
        child: child ?? const SizedBox.shrink(),
      ),
      home: page,
    ),
  );
}

Future<void> _shoot(WidgetTester tester, AppState state, Widget page, String name) async {
  tester.view.physicalSize = const Size(1080, 2340);
  tester.view.devicePixelRatio = 3.0;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(_host(state, page));
  await tester.pump(const Duration(milliseconds: 900));
  await tester.pump(const Duration(milliseconds: 600));
  await expectLater(find.byType(MaterialApp), matchesGoldenFile('goldens/$name.png'));
}

void main() {
  setUpAll(_loadFonts);

  testWidgets('home', (WidgetTester tester) async {
    final AppState state = await _state();
    await _shoot(tester, state, HomePage(state: state), '01_home');
  });

  testWidgets('chat', (WidgetTester tester) async {
    final AppState state = await _state();
    await _shoot(
      tester,
      state,
      ChatPage(state: state, conversationId: state.conversations.first.id),
      '02_chat',
    );
  });

  testWidgets('settings', (WidgetTester tester) async {
    final AppState state = await _state();
    await _shoot(tester, state, SettingsPage(state: state), '03_settings');
  });

  testWidgets('appearance', (WidgetTester tester) async {
    final AppState state = await _state();
    await _shoot(tester, state, AppearancePage(state: state), '04_appearance');
  });

  testWidgets('models', (WidgetTester tester) async {
    final AppState state = await _state();
    await _shoot(tester, state, ModelsPage(state: state), '05_models');
  });

  testWidgets('workspace', (WidgetTester tester) async {
    final AppState state = await _state();
    await _shoot(tester, state, WorkspacePage(state: state), '06_workspace');
  });

  testWidgets('profile', (WidgetTester tester) async {
    final AppState state = await _state();
    await _shoot(tester, state, ProfilePage(state: state), '07_profile');
  });

  testWidgets('behavior', (WidgetTester tester) async {
    final AppState state = await _state();
    await _shoot(tester, state, BehaviorPage(state: state), '08_behavior');
  });
}
