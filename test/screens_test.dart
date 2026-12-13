import 'dart:async';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:lottie/lottie.dart';

import 'package:lumen/core/app_settings.dart';
import 'package:lumen/core/build_info.dart';
import 'package:lumen/core/l10n.dart';
import 'package:lumen/core/theme.dart';
import 'package:lumen/data/link_preview.dart';
import 'package:lumen/data/github_device.dart';
import 'package:lumen/data/models.dart';
import 'package:lumen/data/voice.dart';
import 'package:lumen/data/quran_progress.dart';
import 'package:lumen/data/web_image.dart';
import 'package:lumen/data/auth.dart';
import 'package:lumen/ui/auth/auth_gate.dart';
import 'package:lumen/ui/auth/auth_page.dart';
import 'package:lumen/ui/auth/account_page.dart';
import 'package:lumen/data/repository.dart';
import 'package:lumen/state/app_state.dart';
import 'package:lumen/ui/chat_page.dart';
import 'package:lumen/ui/widgets/summary_sheet.dart';
import 'package:lumen/ui/voice_call_page.dart';
import 'package:lumen/ui/settings/sounds_page.dart';
import 'package:lumen/ui/onboarding.dart';
import 'package:lumen/ui/widgets/app_shell.dart';
import 'package:lumen/ui/widgets/composer.dart';
import 'package:lumen/ui/widgets/file_icons.dart';
import 'package:lumen/ui/widgets/lumen_avatar.dart';
import 'package:lumen/ui/widgets/lumen_motion.dart';
import 'package:lumen/ui/widgets/motion.dart';
import 'package:lumen/ui/widgets/steps.dart';
import 'package:lumen/ui/browser_page.dart';
import 'package:lumen/ui/home_page.dart';
import 'package:lumen/ui/settings/reminders_page.dart';
import 'package:lumen/data/reminders.dart';
import 'package:lumen/data/stats.dart';
import 'package:lumen/ui/widgets/home_composer.dart';
import 'package:lumen/ui/widgets/app_drawer.dart';
import 'package:lumen/ui/profile_page.dart';
import 'package:lumen/ui/settings/models_page.dart';
import 'package:lumen/ui/settings/device_sheet.dart';
import 'package:lumen/ui/settings/linked_accounts.dart';
import 'package:lumen/ui/settings/settings_page.dart';
import 'package:lumen/ui/settings/voice_picker_sheet.dart';
import 'package:lumen/ui/settings/terminal_sheet.dart';
import 'package:lumen/data/agent_task.dart';
import 'package:lumen/data/api_keys.dart';
import 'package:lumen/ui/settings/api_keys_page.dart';
import 'package:lumen/ui/settings/capabilities_page.dart';
import 'package:lumen/ui/settings/logins_page.dart';
import 'package:lumen/ui/widgets/agent_card.dart';
import 'package:lumen/ui/settings/memory_page.dart';
import 'package:lumen/data/quran_text.dart';
import 'package:lumen/data/weather.dart';
import 'package:lumen/data/web_reader.dart';
import 'package:lumen/ui/quran_page.dart';
import 'package:lumen/ui/quran_reader_page.dart';
import 'package:lumen/data/prayer_times.dart';
import 'package:lumen/data/memory_store.dart';
import 'package:lumen/data/terminal_bridge.dart';
import 'package:lumen/ui/settings/settings_subpages.dart';
import 'package:lumen/ui/workspace_page.dart';
import 'package:lumen/ui/search_page.dart';
import 'package:lumen/ui/settings/licenses_page.dart';
import 'package:lumen/ui/settings/stats_page.dart';
import 'package:lumen/ui/lock_page.dart';
import 'package:lumen/ui/archive_page.dart';
import 'package:lumen/ui/starred_page.dart';
import 'package:lumen/data/app_lock.dart';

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
  for (final String family in <String>['IBMPlexSansArabic', 'IBMPlexSans']) {
    final FontLoader loader = FontLoader(family);
    for (final String weight in <String>['Regular', 'SemiBold', 'Bold']) {
      loader.addFont(rootBundle.load('assets/fonts/$family-$weight.ttf'));
    }
    await loader.load();
  }
  final FontLoader mono = FontLoader('JetBrainsMono')
    ..addFont(rootBundle.load('assets/fonts/JetBrainsMono.ttf'));
  await mono.load();
}

Future<AppState> _state(WidgetTester tester) async {
  TestWidgetsFlutterBinding.ensureInitialized();
  final Directory temp = Directory.systemTemp.createTempSync('lumen_test');
  SharedPreferences.setMockInitialValues(<String, Object>{});
  final AppState state = AppState(Repository(), rootOverride: temp);
  await tester.runAsync(() async {
    await state.load();
    await state.repo.writeWorkspaceFile('notes.md', '# notes');
    await state.repo.writeWorkspaceFile('plan.dart', 'void main() {}');
    // Fix fixture order on filesystems where the writes have distinct mtimes.
    File(
      '${temp.path}/workspace/notes.md',
    ).setLastModifiedSync(DateTime.utc(2024, 1, 2));
    File(
      '${temp.path}/workspace/plan.dart',
    ).setLastModifiedSync(DateTime.utc(2024, 1, 1));
  });
  state.bumpWorkspace();
  state.settings = const AppSettings(
    userName: 'مصطفى',
    accent: AccentChoice.sand,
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
      ChatMessage(
        role: Role.assistant,
        text: kSampleReply,
        steps: <ToolStep>[
          ToolStep(action: 'Write', target: 'car_game.html', millis: 5060),
          ToolStep(action: 'Write', target: 'style.css', millis: 1240),
        ],
      ),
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
  // Fixed timestamps: the drawer prints a time or a date per row, and a golden
  // that changes with the clock is not a golden.
  chat.updatedAt = DateTime(2026, 12, 12, 21, 40);
  chat2.updatedAt = DateTime(2026, 12, 11, 18, 5);
  chat3.updatedAt = DateTime(2026, 12, 9, 9, 15);
  state.conversations.addAll(<Conversation>[chat, chat2, chat3]);
  state.activeId = chat.id;

  return state;
}

Widget _host(
  AppState state,
  Widget page, {
  double textScale = 1.0,
  bool light = false,
  bool still = false,
}) {
  final AppSettings s = state.settings;
  return MaterialApp(
    debugShowCheckedModeBanner: false,
    theme: buildAppTheme(s, light ? Brightness.light : Brightness.dark),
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
        data: MediaQuery.of(context).copyWith(
          textScaler: TextScaler.linear(textScale),
          disableAnimations: still,
        ),
        child: child ?? const SizedBox.shrink(),
      ),
    ),
    home: page,
  );
}

Future<void> _shoot(
  WidgetTester tester,
  AppState state,
  Widget page,
  String name, {
  Size logical = const Size(360, 780),
  double textScale = 1.0,
  double scroll = 0,
  bool light = false,
}) async {
  tester.view.physicalSize = logical * 2;
  tester.view.devicePixelRatio = 2.0;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    _host(state, page, textScale: textScale, light: light),
  );
  // Asset images decode on a real async path; give them a slice of real time
  // before the frame is captured, otherwise they render as empty boxes.
  await tester.runAsync(() async {
    for (final String path in kFileIconAssets.values) {
      final ByteData data = await rootBundle.load(path);
      await precacheImage(
        MemoryImage(data.buffer.asUint8List()),
        tester.element(find.byType(MaterialApp)),
      );
    }
    await Future<void>.delayed(const Duration(milliseconds: 60));
  });
  await tester.pump(const Duration(milliseconds: 900));
  await tester.pump(const Duration(milliseconds: 600));
  if (scroll != 0) {
    await tester.drag(
      find.byType(Scrollable).first,
      Offset(0, -scroll),
      warnIfMissed: false,
    );
    await tester.pumpAndSettle();
    // A drag that starts on a row leaves an ink highlight fading; give it
    // room to finish so the frame is the same on every run.
    await tester.pump(const Duration(milliseconds: 400));
    await tester.pump(const Duration(milliseconds: 400));
  }
  await expectLater(
    find.byType(MaterialApp),
    matchesGoldenFile('goldens/$name.png'),
  );
}

Future<void> _shootLight(
  WidgetTester tester,
  AppState state,
  Widget page,
  String name, {
  bool pushed = false,
  bool dark = false,
}) async {
  tester.view.physicalSize = const Size(720, 1560);
  tester.view.devicePixelRatio = 2.0;
  addTearDown(tester.view.reset);
  final AppSettings s = state.settings.copyWith(
    themeMode: dark ? ThemeMode.dark : ThemeMode.light,
  );
  final GlobalKey<NavigatorState> nav = GlobalKey<NavigatorState>();
  await tester.pumpWidget(
    MaterialApp(
      navigatorKey: nav,
      debugShowCheckedModeBanner: false,
      theme: buildAppTheme(s, dark ? Brightness.dark : Brightness.light),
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
      home: pushed
          ? Scaffold(
              backgroundColor: dark
                  ? const Color(0xFF141311)
                  : const Color(0xFFF4F3EE),
            )
          : page,
    ),
  );
  if (pushed) {
    unawaited(
      nav.currentState!.push(
        MaterialPageRoute<void>(builder: (BuildContext _) => page),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
  }
  await tester.runAsync(() async {
    for (final String path in kFileIconAssets.values) {
      final ByteData data = await rootBundle.load(path);
      await precacheImage(
        MemoryImage(data.buffer.asUint8List()),
        tester.element(find.byType(MaterialApp)),
      );
    }
    final ByteData g = await rootBundle.load('assets/brand/google-g.png');
    await precacheImage(
      MemoryImage(g.buffer.asUint8List()),
      tester.element(find.byType(MaterialApp)),
    );
    await Future<void>.delayed(const Duration(milliseconds: 80));
  });
  await tester.pump(const Duration(milliseconds: 800));
  await expectLater(
    find.byType(MaterialApp),
    matchesGoldenFile('goldens/$name.png'),
  );
}

/// Frames of the home screen at the reference's own shape: 360x800 logical,
/// captured at 2x, so they line up with the Claude screenshot he sent.
Future<void> _shootHome(
  WidgetTester tester,
  AppState state,
  String name, {
  bool light = true,
  bool arabic = true,
}) async {
  tester.view.physicalSize = const Size(720, 1600);
  tester.view.devicePixelRatio = 2.0;
  addTearDown(tester.view.reset);
  final AppSettings s = state.settings.copyWith(
    themeMode: light ? ThemeMode.light : ThemeMode.dark,
  );
  await tester.pumpWidget(
    MaterialApp(
      debugShowCheckedModeBanner: false,
      theme: buildAppTheme(s, light ? Brightness.light : Brightness.dark),
      locale: Locale(arabic ? 'ar' : 'en'),
      supportedLocales: const <Locale>[Locale('ar'), Locale('en')],
      localizationsDelegates: const <LocalizationsDelegate<dynamic>>[
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      builder: (BuildContext context, Widget? child) => L10nScope(
        l10n: L10n(arabic),
        child: child ?? const SizedBox.shrink(),
      ),
      home: HomePage(state: state),
    ),
  );
  await tester.runAsync(() async {
    final ByteData mark = await rootBundle.load('assets/brand/app-mark.png');
    await precacheImage(
      MemoryImage(mark.buffer.asUint8List()),
      tester.element(find.byType(MaterialApp)),
    );
    await Future<void>.delayed(const Duration(milliseconds: 80));
  });
  await tester.pump(const Duration(milliseconds: 800));
  await expectLater(
    find.byType(MaterialApp),
    matchesGoldenFile('goldens/$name.png'),
  );
}

/// One state of the home screen, at the reference's shape (360x800 logical,
/// captured at 2x).
Future<void> _homeState(
  WidgetTester tester,
  AppState state,
  String name, {
  bool light = true,
  bool arabic = true,
  String? text,
  bool focused = false,
  double keyboard = 0,
  bool streaming = false,
  bool listening = false,
  int? drawerMs,
  int settleMs = 900,
  Size physical = const Size(720, 1600),
}) async {
  tester.view.physicalSize = physical;
  tester.view.devicePixelRatio = 2.0;
  addTearDown(tester.view.reset);
  state.streaming = streaming;
  final AppSettings s = state.settings.copyWith(
    themeMode: light ? ThemeMode.light : ThemeMode.dark,
  );
  await tester.pumpWidget(
    MaterialApp(
      debugShowCheckedModeBanner: false,
      theme: buildAppTheme(s, light ? Brightness.light : Brightness.dark),
      locale: Locale(arabic ? 'ar' : 'en'),
      supportedLocales: const <Locale>[Locale('ar'), Locale('en')],
      localizationsDelegates: const <LocalizationsDelegate<dynamic>>[
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      builder: (BuildContext context, Widget? child) => L10nScope(
        l10n: L10n(arabic),
        child: child ?? const SizedBox.shrink(),
      ),
      home: HomePage(state: state),
    ),
  );
  await tester.runAsync(() async {
    final ByteData mark = await rootBundle.load('assets/brand/app-mark.png');
    await precacheImage(
      MemoryImage(mark.buffer.asUint8List()),
      tester.element(find.byType(MaterialApp)),
    );
    await Future<void>.delayed(const Duration(milliseconds: 80));
  });
  await tester.pump(Duration(milliseconds: settleMs));
  if (listening) {
    tester.state<HomePageState>(find.byType(HomePage)).debugSetListening(true);
    await tester.pump(const Duration(milliseconds: 240));
  }
  if (text != null) {
    await tester.enterText(find.byType(TextField), text);
    await tester.pump(const Duration(milliseconds: 220));
  }
  if (keyboard > 0) {
    tester.view.viewInsets = FakeViewPadding(bottom: keyboard * 2);
    await tester.pump(const Duration(milliseconds: 60));
  }
  if (focused) {
    await tester.tap(find.byType(TextField));
    await tester.pump(const Duration(milliseconds: 300));
  } else {
    FocusManager.instance.primaryFocus?.unfocus();
    await tester.pump(const Duration(milliseconds: 320));
  }
  if (drawerMs != null) {
    await tester.tap(find.byIcon(Icons.menu_rounded));
    // One frame to start the drawer's clock, then the frame we want: a single
    // pump would capture the panel before it has moved.
    await tester.pump();
    await tester.pump(Duration(milliseconds: drawerMs));
  }
  await expectLater(
    find.byType(MaterialApp),
    matchesGoldenFile('goldens/$name.png'),
  );
}

Future<void> _pumpChatLight(
  WidgetTester tester,
  AppState state,
  Conversation conv,
) async {
  tester.view.physicalSize = const Size(720, 1560);
  tester.view.devicePixelRatio = 2.0;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    _host(
      state,
      ChatPage(state: state, conversationId: conv.id),
      light: true,
      still: true,
    ),
  );
  await tester.runAsync(() async {
    final ByteData data = await rootBundle.load('assets/brand/app-mark.png');
    await precacheImage(
      MemoryImage(data.buffer.asUint8List()),
      tester.element(find.byType(MaterialApp)),
    );
    await Future<void>.delayed(const Duration(milliseconds: 60));
  });
  await tester.pump(const Duration(milliseconds: 900));
}

void main() {
  setUpAll(() async {
    await _loadFonts();
    for (final String name in <String>[
      'recording',
      'thinking',
      'sent',
      'success',
      'failed',
      'empty_chat',
      'empty_search',
    ]) {
      await AssetLottie('assets/lottie/$name.json').load();
    }
  });
  _motionTests();

  testWidgets('home', (WidgetTester tester) async {
    final AppState state = await _state(tester);
    await _shoot(tester, state, HomePage(state: state), '01_home');
  });

  testWidgets('chat', (WidgetTester tester) async {
    final AppState state = await _state(tester);
    await _shoot(
      tester,
      state,
      ChatPage(state: state, conversationId: state.conversations.first.id),
      '02_chat',
    );
  });

  testWidgets('a reply with work in it', (WidgetTester tester) async {
    final AppState state = await _state(tester);
    final Conversation conv = state.conversations.first;
    // The card and the line above it have to agree on the day, so both come
    // from one date: tomorrow at nine. Written out by hand they drifted, the
    // card showing a fixed date while the reply said "tomorrow".
    final DateTime now = DateTime.now();
    final DateTime tomorrow = DateTime(now.year, now.month, now.day + 1, 9);
    final String spoken = ReminderService.describe(tomorrow);
    conv.messages.add(
      ChatMessage(role: Role.user, text: 'فكرني بكرة الصبح الساعة ٩ أتصل بأمك'),
    );
    conv.messages.add(
      ChatMessage(
        role: Role.assistant,
        text:
            'تمام يا مصطفى، هفكّرك بكرة ٩ الصبح. حطيت التذكير على تليفونك، '
            'وهيبعتلك تاني لو مردتش عليّا.',
        steps: <ToolStep>[
          ToolStep(
            action: 'reminder_set',
            target: '',
            millis: 640,
            ok: true,
            detail: 'تم: هفكّرك "اتصل بأمك" $spoken (رقم التذكير 1).',
          ),
        ],
      ),
    );
    await _shoot(
      tester,
      state,
      ChatPage(state: state, conversationId: conv.id),
      '128_reply_steps_light',
      light: true,
    );
  });

  testWidgets('a reply that came as a voice note', (WidgetTester tester) async {
    final AppState state = await _state(tester);
    final Directory dir = Directory.systemTemp.createTempSync('lumen_voice');
    final File note = File('${dir.path}/reply_1.m4a')
      ..writeAsBytesSync(List<int>.filled(4096, 7));
    final Conversation conv = state.conversations.first;
    conv.messages.add(ChatMessage(role: Role.user, text: 'اسمعني صوتك'));
    conv.messages.add(
      ChatMessage(
        role: Role.assistant,
        text: 'أهلاً يا مصطفى، ده صوتي وأنا بكلّمك. قولي عايز نتكلم في إيه؟',
        attachments: <Attachment>[
          Attachment(path: note.path, name: 'reply_1.m4a', isImage: false),
        ],
      ),
    );
    await _shoot(
      tester,
      state,
      ChatPage(state: state, conversationId: conv.id),
      '129_voice_reply_light',
      light: true,
    );
  });

  testWidgets('a step that is still running shows a live timer', (
    WidgetTester tester,
  ) async {
    final AppState state = await _state(tester);
    final Conversation conv = state.conversations.first;
    conv.messages.add(ChatMessage(role: Role.user, text: 'شوف الجيميل'));
    final ChatMessage reply = ChatMessage(
      role: Role.assistant,
      text: 'ببص في الإيميلات دلوقتي',
    );
    reply.running = RunningStep(
      action: 'gmail_search',
      target: 'inbox',
      startedAt: DateTime.now().subtract(const Duration(seconds: 4)),
    );
    conv.messages.add(reply);
    await _shoot(
      tester,
      state,
      ChatPage(state: state, conversationId: conv.id),
      'look_live_step',
      light: true,
    );
  });

  testWidgets('the slash popup sits above the composer', (
    WidgetTester tester,
  ) async {
    final AppState state = await _state(tester);
    final TextEditingController controller = TextEditingController(text: '/');
    addTearDown(controller.dispose);
    await _shoot(
      tester,
      state,
      Scaffold(
        body: Align(
          alignment: Alignment.bottomCenter,
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: HomeComposer(
              controller: controller,
              modelName: 'deepseek-r1',
              onSend: () {},
              onStop: () {},
              onAttach: () {},
              onPickModel: () {},
              onVoice: () {},
              onDictate: () {},
              effort: 2,
              onCycleEffort: () {},
            ),
          ),
        ),
      ),
      'look_slash',
      light: true,
    );
  });

  testWidgets('the voice picker lists the four Egyptian voices', (
    WidgetTester tester,
  ) async {
    final AppState state = await _state(tester);
    await _shoot(
      tester,
      state,
      const Scaffold(body: SizedBox.expand(child: VoicePickerSheet())),
      'look_voice_picker',
      light: true,
    );
    await _shootLight(
      tester,
      state,
      const Scaffold(body: SizedBox.expand(child: VoicePickerSheet())),
      'look_voice_picker_dark',
      dark: true,
    );
  });

  testWidgets('the drawer moves one way, at a steady speed', (
    WidgetTester tester,
  ) async {
    final AppState state = await _state(tester);
    final ValueNotifier<bool> open = ValueNotifier<bool>(false);
    addTearDown(open.dispose);
    tester.view.physicalSize = const Size(720, 1560);
    tester.view.devicePixelRatio = 2.0;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      _host(
        state,
        ValueListenableBuilder<bool>(
          valueListenable: open,
          builder: (BuildContext context, bool v, Widget? _) => Stack(
            children: <Widget>[
              const ColoredBox(
                color: Color(0xFFF4F3EE),
                child: SizedBox.expand(),
              ),
              AppDrawerOverlay(
                open: v,
                accent: const Color(0xFFC15F3C),
                state: state,
                onClose: () {},
                onNewChat: () {},
                onOpenChat: (Conversation c) {},
              ),
            ],
          ),
        ),
        light: true,
      ),
    );
    await tester.pump(const Duration(milliseconds: 40));
    final Finder panel = find.byKey(const ValueKey<String>('drawer-panel'));
    final double screen =
        tester.view.physicalSize.width / tester.view.devicePixelRatio;

    Future<List<double>> trace(bool to) async {
      open.value = to;
      await tester.pump();
      final List<double> xs = <double>[];
      xs.add(tester.getTopLeft(panel).dx);
      for (int i = 0; i < 8; i++) {
        await tester.pump(const Duration(milliseconds: 45));
        xs.add(tester.getTopLeft(panel).dx);
      }
      return xs;
    }

    final List<double> opening = await trace(true);
    // Off screen at the first frame, then straight in from the right edge.
    expect(opening.first, greaterThanOrEqualTo(screen - 1));
    for (int i = 1; i < opening.length; i++) {
      expect(
        opening[i],
        lessThanOrEqualTo(opening[i - 1] + 0.01),
        reason: 'opening must never move back out: $opening',
      );
    }
    expect(opening.last, lessThan(screen));

    final List<double> closing = await trace(false);
    for (int i = 1; i < closing.length; i++) {
      expect(
        closing[i],
        greaterThanOrEqualTo(closing[i - 1] - 0.01),
        reason: 'closing must never come back in: $closing',
      );
    }
    expect(closing.last, greaterThanOrEqualTo(screen - 1));
  });

  testWidgets('the voice picker lists the four Egyptian voices', (
    WidgetTester tester,
  ) async {
    final AppState state = await _state(tester);
    await _shoot(
      tester,
      state,
      const Scaffold(body: SizedBox.expand(child: VoicePickerSheet())),
      'look_voice_picker',
      light: true,
    );
    await _shootLight(
      tester,
      state,
      const Scaffold(body: SizedBox.expand(child: VoicePickerSheet())),
      'look_voice_picker_dark',
      dark: true,
    );
  });

  testWidgets('the drawer in the light', (WidgetTester tester) async {
    final AppState state = await _state(tester);
    await _shoot(
      tester,
      state,
      Stack(
        children: <Widget>[
          const ColoredBox(color: Color(0xFFF4F3EE), child: SizedBox.expand()),
          AppDrawerOverlay(
            open: true,
            accent: const Color(0xFFC15F3C),
            state: state,
            onClose: () {},
            onNewChat: () {},
            onOpenChat: (Conversation c) {},
          ),
        ],
      ),
      'look_drawer_light',
      light: true,
    );
  });

  testWidgets('the terminal row shows the line to paste', (
    WidgetTester tester,
  ) async {
    final AppState state = await _state(tester);
    await tester.runAsync(() async {
      await TerminalBridge.instance.start();
      TerminalBridge.instance.debugUseToken('0f1e2d3c4b5a69788796a5b4c3d2e1f0');
    });
    addTearDown(() => TerminalBridge.instance.stop());
    await _shoot(
      tester,
      state,
      Scaffold(
        body: SizedBox.expand(
          child: TerminalSheet(
            settings: state.settings,
            onSettings: (AppSettings next) {},
          ),
        ),
      ),
      'look_terminal',
      light: true,
    );
  });

  testWidgets('the home card with the next prayer', (
    WidgetTester tester,
  ) async {
    final AppState state = await _state(tester);
    // A fixed clock, so the frame is the same on every run.
    final DateTime clock = DateTime(2026, 12, 12, 14, 2);
    PrayerTimes.instance.debugSet(<PrayerTime>[
      PrayerTime('fajr', 'الفجر', DateTime(2026, 12, 12, 5, 12)),
      PrayerTime('dhuhr', 'الظهر', DateTime(2026, 12, 12, 11, 48)),
      PrayerTime('asr', 'العصر', DateTime(2026, 12, 12, 15, 6)),
      PrayerTime('maghrib', 'المغرب', DateTime(2026, 12, 12, 17, 52)),
      PrayerTime('isha', 'العشاء', DateTime(2026, 12, 12, 19, 20)),
    ], clock: clock);

    await _shoot(
      tester,
      state,
      HomePage(state: state),
      'look_home_prayer',
      light: true,
    );
    PrayerTimes.instance.debugClear();
  });

  testWidgets('the home line with the sky and today', (
    WidgetTester tester,
  ) async {
    final AppState state = await _state(tester);
    Weather.instance.debugSet(temp: 19, weatherCode: 1);
    await _shoot(
      tester,
      state,
      HomePage(state: state),
      'look_home_today',
      light: true,
    );
    Weather.instance.debugSet(temp: null, weatherCode: null);
  });

  testWidgets('a task on a site, in the chat', (WidgetTester tester) async {
    final AppState state = await _state(tester);
    final Conversation conv = Conversation(
      title: 'مفتاح API',
      messages: <ChatMessage>[
        ChatMessage(role: Role.user, text: 'روح على موقع و جيب لي مفتاح API'),
        ChatMessage(
          role: Role.assistant,
          text:
              'جبت المفتاح و خزنته، و الحساب اتعمل على aistudio.google.com. '
              'تقدر تشوفه في مفاتيح API.',
          steps: <ToolStep>[
            ToolStep(
              action: 'web_open',
              target: 'aistudio.google.com',
              millis: 2140,
            ),
            ToolStep(
              action: 'web_map',
              target: 'aistudio.google.com',
              millis: 380,
            ),
            ToolStep(
              action: 'web_click',
              target: 'aistudio.google.com',
              millis: 2650,
            ),
            ToolStep(
              action: 'web_signup',
              target: 'aistudio.google.com',
              millis: 210,
            ),
            ToolStep(
              action: 'web_type',
              target: 'aistudio.google.com',
              millis: 320,
            ),
            ToolStep(
              action: 'web_fill_password',
              target: 'aistudio.google.com',
              millis: 300,
            ),
            ToolStep(
              action: 'web_submit',
              target: 'aistudio.google.com',
              millis: 3400,
            ),
            ToolStep(
              action: 'web_capture_key',
              target: 'aistudio.google.com',
              millis: 260,
            ),
          ],
        ),
      ],
    );
    state.conversations.add(conv);
    state.activeId = conv.id;
    await _shoot(
      tester,
      state,
      ChatPage(state: state, conversationId: conv.id),
      'look_agent_chat',
      light: true,
    );
  });

  testWidgets('a task that stopped when the app closed', (
    WidgetTester tester,
  ) async {
    final AppState state = await _state(tester);
    AgentTasks.instance.debugSet(
      AgentTask(
        conversationId: 'conv-x',
        site: 'aistudio.google.com',
        steps: 9,
        at: DateTime.now().subtract(const Duration(minutes: 20)),
      ),
    );
    await _shootLight(
      tester,
      state,
      Scaffold(
        backgroundColor: const Color(0xFFF4F3EE),
        body: Column(
          mainAxisAlignment: MainAxisAlignment.end,
          children: <Widget>[
            const SizedBox(height: 12),
            ResumeTaskStrip(conversationId: 'conv-x', onResume: (String _) {}),
            const SizedBox(height: 12),
          ],
        ),
      ),
      'look_resume',
    );
    AgentTasks.instance.debugSet(null);
  });

  testWidgets('the quran list', (WidgetTester tester) async {
    final AppState state = await _state(tester);
    await _shootLight(
      tester,
      state,
      const QuranPage(),
      'look_quran',
      pushed: true,
    );
  });

  testWidgets('the quran offers to continue where he stopped', (
    WidgetTester tester,
  ) async {
    final AppState state = await _state(tester);
    // Saved through the same door the reader uses, not by planting keys, so
    // this also proves the save and the card agree.
    await QuranProgress.instance.save(2, 255);
    tester.view.physicalSize = const Size(720, 1560);
    tester.view.devicePixelRatio = 2.0;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      _host(state, const QuranPage(), light: true, still: true),
    );
    // The mark is read from the phone, so the frame waits for it.
    await tester.runAsync(
      () async => Future<void>.delayed(const Duration(milliseconds: 80)),
    );
    await tester.pump(const Duration(milliseconds: 500));
    expect(find.text(const L10n(true).quranContinue), findsOneWidget);
    expect(find.text('سورة البقرة · آية ٢٥٥'), findsOneWidget);
    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile('goldens/look_quran_continue.png'),
    );
    // With no mark there is no card at all.
    SharedPreferences.setMockInitialValues(<String, Object>{});
    SharedPreferences.resetStatic();
    // A fresh page, so the old mark cannot survive in the state.
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pumpWidget(
      _host(state, const QuranPage(), light: true, still: true),
    );
    await tester.runAsync(
      () async => Future<void>.delayed(const Duration(milliseconds: 80)),
    );
    await tester.pump(const Duration(milliseconds: 500));
    expect(find.text(const L10n(true).quranContinue), findsNothing);
  });

  testWidgets('the summary sheet says when it could not summarise', (
    WidgetTester tester,
  ) async {
    final AppState state = await _state(tester);
    final Conversation conv = state.conversations.first;
    await _shootLight(
      tester,
      state,
      Scaffold(
        body: SummarySheet(state: state, conv: conv),
      ),
      'look_summary_sheet',
      pushed: true,
    );
    // There is no network in a test, so this is the honest failure path: the
    // sheet says it could not summarise and offers to try again instead of
    // sitting on a spinner for ever.
    expect(find.text(const L10n(true).tryAgain), findsOneWidget);
    expect(find.text(const L10n(true).summaryTitle), findsOneWidget);
    // Never the raw exception: no HTTP code and no English plumbing in his face.
    expect(find.textContaining('HTTP'), findsNothing);
  });

  testWidgets('the voice call screen in its four states', (
    WidgetTester tester,
  ) async {
    final AppState state = await _state(tester);
    final Conversation conv = state.conversations.first;
    // One fixed moment for the light inside the glass, so a still frame is
    // the same every run.
    debugOrbTime = 1.35;
    addTearDown(() => debugOrbTime = null);
    Future<void> shoot(
      String phase,
      String name, {
      bool dark = true,
      double level = 0.4,
    }) async {
      await _shootLight(
        tester,
        state,
        VoiceCallPage(
          state: state,
          conversationId: conv.id,
          debugPhase: phase,
          debugHeard: 'عايز أعرف مواعيد الصلاة النهاردة',
          debugLevel: level,
        ),
        name,
        pushed: true,
        dark: dark,
      );
    }

    await shoot('listening', 'call_listening_dark');
    await shoot('thinking', 'call_thinking_dark');
    await shoot('speaking', 'call_speaking_dark');
    await shoot('blocked', 'call_stopped_dark');
    await shoot('listening', 'call_listening_light', dark: false);
    await shoot('speaking', 'call_speaking_light', dark: false);
    // The same circle at three loudnesses, so the pulse can be seen to follow
    // the sound rather than a timer.
    await shoot('listening', 'call_pulse_quiet', level: 0.10);
    await shoot('listening', 'call_pulse_mid', level: 0.55);
    await shoot('listening', 'call_pulse_loud', level: 1.0);
    expect(find.text(const L10n(true).callListening), findsWidgets);
  });

  testWidgets('the sounds page, light and dark', (WidgetTester tester) async {
    final AppState state = await _state(tester);
    await _shootLight(
      tester,
      state,
      const SoundsPage(),
      'look_sounds',
      pushed: true,
    );
    await _shootLight(
      tester,
      state,
      const SoundsPage(),
      'look_sounds_dark',
      pushed: true,
      dark: true,
    );
    expect(find.text(const L10n(true).soundReminder), findsOneWidget);
    expect(find.text(const L10n(true).soundAdhan), findsOneWidget);
    expect(find.text(const L10n(true).soundReply), findsOneWidget);
  });

  testWidgets('what it remembers', (WidgetTester tester) async {
    final AppState state = await _state(tester);
    await MemoryStore.instance.add('بيشتغل على تطبيق Lumen');
    await MemoryStore.instance.add('مش بيحب الردود الطويلة');
    await _shootLight(
      tester,
      state,
      const MemoryPage(),
      'look_memory',
      pushed: true,
    );
  });

  testWidgets('the agent working on a page', (WidgetTester tester) async {
    final AppState state = await _state(tester);
    await _shootLight(
      tester,
      state,
      Scaffold(
        backgroundColor: const Color(0xFFF4F3EE),
        body: Column(
          mainAxisAlignment: MainAxisAlignment.end,
          children: <Widget>[
            AgentCard(
              step: 'بضغط على Sign up',
              onCancel: () {},
              stillPreview: Container(
                color: const Color(0xFFF7F6F1),
                alignment: Alignment.topCenter,
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: <Widget>[
                    Text(
                      'aistudio.google.com',
                      textDirection: TextDirection.ltr,
                      style: appText(size: 12, color: const Color(0xFF8A8578)),
                    ),
                    const SizedBox(height: 14),
                    Text(
                      'Create an API key',
                      textDirection: TextDirection.ltr,
                      style: appText(
                        size: 15,
                        weight: FontWeight.w700,
                        color: const Color(0xFF22201D),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            AgentCard(
              step: 'مستني منك: الموقع طالب كابتشا',
              paused: true,
              onCancel: () {},
              stillPreview: Container(color: const Color(0xFFF7F6F1)),
            ),
          ],
        ),
      ),
      'look_agent',
    );
  });

  testWidgets('what it can do', (WidgetTester tester) async {
    final AppState state = await _state(tester);
    await _shootLight(
      tester,
      state,
      CapabilitiesPage(onPick: (String _) {}),
      'look_capabilities',
      pushed: true,
    );
  });

  testWidgets('the keys it picked up', (WidgetTester tester) async {
    final AppState state = await _state(tester);
    ApiKeys.instance.debugSet(<ApiKeyEntry>[
      const ApiKeyEntry(
        host: 'aistudio.google.com',
        label: 'Gemini',
        key: 'AIzaSyB1234567890abcdefghijklmnopqrstu',
      ),
      const ApiKeyEntry(
        host: 'api.quran.com',
        label: 'Quran',
        key: 'qrn_1234567890abcdef1234567890abcdef',
      ),
    ]);
    await _shootLight(
      tester,
      state,
      ApiKeysPage(state: state),
      'look_apikeys',
      pushed: true,
    );
    await _shootLight(
      tester,
      state,
      ApiKeysPage(state: state),
      'look_apikeys_dark',
      pushed: true,
      dark: true,
    );
    ApiKeys.instance.debugSet(<ApiKeyEntry>[]);
  });

  testWidgets('the logins it holds', (WidgetTester tester) async {
    final AppState state = await _state(tester);
    SavedLogins.instance.debugSet(<SavedLogin>[
      SavedLogin(host: 'github.com', username: 'sasahussein01', password: 'x'),
      SavedLogin(
        host: 'mail.google.com',
        username: 'mostafa@gmail.com',
        password: 'x',
      ),
      SavedLogin(host: 'x.com', username: '@mostafa', password: 'x'),
    ]);
    await _shootLight(
      tester,
      state,
      const LoginsPage(),
      'look_logins',
      pushed: true,
    );
    await _shootLight(
      tester,
      state,
      const LoginsPage(),
      'look_logins_dark',
      pushed: true,
      dark: true,
    );
    SavedLogins.instance.debugSet(<SavedLogin>[]);
  });

  testWidgets('the home screen in the dark', (WidgetTester tester) async {
    final AppState state = await _state(tester);
    Weather.instance.debugSet(temp: 19, weatherCode: 1);
    await _shoot(
      tester,
      state,
      HomePage(state: state),
      'look_home_dark_now',
      light: false,
    );
    Weather.instance.debugSet(temp: null, weatherCode: null);
  });

  testWidgets('a task on a site in the dark', (WidgetTester tester) async {
    final AppState state = await _state(tester);
    final Conversation conv = Conversation(
      title: 'مفتاح API',
      messages: <ChatMessage>[
        ChatMessage(role: Role.user, text: 'روح على موقع و جيب لي مفتاح API'),
        ChatMessage(
          role: Role.assistant,
          text: 'جبت المفتاح و خزنته، تقدر تشوفه في مفاتيح API.',
          steps: <ToolStep>[
            ToolStep(action: 'web_find', target: '', millis: 1240),
            ToolStep(
              action: 'web_open',
              target: 'aistudio.google.com',
              millis: 2140,
            ),
            ToolStep(
              action: 'web_capture_key',
              target: 'aistudio.google.com',
              millis: 260,
            ),
          ],
        ),
      ],
    );
    state.conversations.add(conv);
    state.activeId = conv.id;
    await _shoot(
      tester,
      state,
      ChatPage(state: state, conversationId: conv.id),
      'look_agent_chat_dark',
      light: false,
    );
  });

  testWidgets('a surah he can read in the dark', (WidgetTester tester) async {
    final AppState state = await _state(tester);
    QuranText.instance.debugSet(<int, List<Ayah>>{
      112: <Ayah>[
        Ayah(
          numberInSurah: 1,
          globalNumber: 6222,
          text: 'قُلْ هُوَ ٱللَّهُ أَحَدٌ',
        ),
        Ayah(numberInSurah: 2, globalNumber: 6223, text: 'ٱللَّهُ ٱلصَّمَدُ'),
        Ayah(
          numberInSurah: 3,
          globalNumber: 6224,
          text: 'لَمْ يَلِدْ وَلَمْ يُولَدْ',
        ),
        Ayah(
          numberInSurah: 4,
          globalNumber: 6225,
          text: 'وَلَمْ يَكُن لَّهُۥ كُفُوًا أَحَدٌ',
        ),
      ],
    });
    await _shootLight(
      tester,
      state,
      const QuranReaderPage(number: 112, name: 'الإخلاص'),
      'look_surah_dark',
      pushed: true,
      dark: true,
    );
  });

  testWidgets('the settings rows it gained tonight', (
    WidgetTester tester,
  ) async {
    final AppState state = await _state(tester);
    await _shoot(
      tester,
      state,
      SettingsPage(state: state),
      'look_settings_new',
      light: true,
      scroll: 1080,
    );
  });

  testWidgets('every row in settings opens something', (
    WidgetTester tester,
  ) async {
    // The workspace row used to push an empty page: a chevron that looked live
    // and went nowhere. It opens the workspace now, and this keeps it that way.
    final AppState state = await _state(tester);
    await tester.pumpWidget(
      _host(state, SettingsPage(state: state), light: true),
    );
    await tester.pumpAndSettle();
    final Finder row = find.text(const L10n(true).workspace);
    await tester.scrollUntilVisible(
      row,
      300,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.tap(row);
    await tester.pumpAndSettle();
    expect(find.byType(WorkspacePage), findsOneWidget);
  });

  testWidgets('the quick command sheet', (WidgetTester tester) async {
    final AppState state = await _state(tester);
    tester.view.physicalSize = const Size(720, 1560);
    tester.view.devicePixelRatio = 2.0;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      _host(state, SettingsPage(state: state), light: true),
    );
    await tester.pumpAndSettle();
    final Finder row = find.text(const L10n(true).quickCommands);
    await tester.scrollUntilVisible(
      row,
      300,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.pumpAndSettle();
    await tester.tap(
      find.ancestor(of: row, matching: find.byType(AppRow)),
      warnIfMissed: false,
    );
    await tester.pumpAndSettle();
    // The sheet is the thing being looked at: it has to actually be up.
    expect(find.text(const L10n(true).quickCommandsHint), findsOneWidget);
    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile('goldens/look_commands_sheet.png'),
    );
  });

  testWidgets('the strip under the browser page', (WidgetTester tester) async {
    final AppState state = await _state(tester);
    Widget frame({required bool dark}) {
      final Color accent = accentColorOf(state.settings.accent, dark: dark);
      return Scaffold(
        backgroundColor: dark ? Palette.bg : const Color(0xFFF4F3EE),
        body: Column(
          children: <Widget>[
            Expanded(
              child: Container(
                color: dark ? const Color(0xFF1B1A18) : Colors.white,
                alignment: Alignment.center,
                child: Text(
                  'صفحة الويب',
                  style: appText(
                    size: 15,
                    color: dark ? Palette.textDim : Palette.textDimLight,
                  ),
                ),
              ),
            ),
            BrowserControls(
              l: const L10n(true),
              dark: dark,
              accent: accent,
              onBack: () {},
              onForward: () {},
              onReload: () {},
              onAsk: () {},
            ),
          ],
        ),
      );
    }

    await _shoot(
      tester,
      state,
      frame(dark: false),
      'look_browser_controls',
      light: true,
    );
    await _shoot(
      tester,
      state,
      frame(dark: true),
      'look_browser_controls_dark',
    );
  });

  testWidgets('a surah he can read', (WidgetTester tester) async {
    final AppState state = await _state(tester);
    QuranText.instance.debugSet(<int, List<Ayah>>{
      1: <Ayah>[
        Ayah(
          numberInSurah: 1,
          globalNumber: 1,
          text: 'بِسْمِ ٱللَّهِ ٱلرَّحْمَٰنِ ٱلرَّحِيمِ',
        ),
        Ayah(
          numberInSurah: 2,
          globalNumber: 2,
          text: 'ٱلْحَمْدُ لِلَّهِ رَبِّ ٱلْعَٰلَمِينَ',
        ),
        Ayah(
          numberInSurah: 3,
          globalNumber: 3,
          text: 'ٱلرَّحْمَٰنِ ٱلرَّحِيمِ',
        ),
        Ayah(
          numberInSurah: 4,
          globalNumber: 4,
          text: 'مَٰلِكِ يَوْمِ ٱلدِّينِ',
        ),
        Ayah(
          numberInSurah: 5,
          globalNumber: 5,
          text: 'إِيَّاكَ نَعْبُدُ وَإِيَّاكَ نَسْتَعِينُ',
        ),
        Ayah(
          numberInSurah: 6,
          globalNumber: 6,
          text: 'ٱهْدِنَا ٱلصِّرَٰطَ ٱلْمُسْتَقِيمَ',
        ),
        Ayah(
          numberInSurah: 7,
          globalNumber: 7,
          text: 'صِرَٰطَ ٱلَّذِينَ أَنْعَمْتَ عَلَيْهِمْ',
        ),
      ],
    });
    await _shootLight(
      tester,
      state,
      const QuranReaderPage(number: 1, name: 'الفاتحة'),
      'look_surah',
      pushed: true,
    );
  });

  testWidgets('the quran list in the dark', (WidgetTester tester) async {
    final AppState state = await _state(tester);
    await _shootLight(
      tester,
      state,
      const QuranPage(),
      'look_quran_dark',
      pushed: true,
      dark: true,
    );
  });

  testWidgets('what it remembers in the dark', (WidgetTester tester) async {
    final AppState state = await _state(tester);
    await MemoryStore.instance.add('بيشتغل على تطبيق Lumen');
    await MemoryStore.instance.add('مش بيحب الردود الطويلة');
    await _shootLight(
      tester,
      state,
      const MemoryPage(),
      'look_memory_dark',
      pushed: true,
      dark: true,
    );
  });

  testWidgets('what it can do in the dark', (WidgetTester tester) async {
    final AppState state = await _state(tester);
    await _shootLight(
      tester,
      state,
      CapabilitiesPage(onPick: (String _) {}),
      'look_capabilities_dark',
      pushed: true,
      dark: true,
    );
  });

  testWidgets('the drawer in the dark', (WidgetTester tester) async {
    final AppState state = await _state(tester);
    await _shoot(
      tester,
      state,
      Stack(
        children: <Widget>[
          const ColoredBox(color: Color(0xFF141311), child: SizedBox.expand()),
          AppDrawerOverlay(
            open: true,
            accent: const Color(0xFFC15F3C),
            state: state,
            onClose: () {},
            onNewChat: () {},
            onOpenChat: (Conversation c) {},
          ),
        ],
      ),
      'look_drawer_dark',
    );
  });

  testWidgets('settings', (WidgetTester tester) async {
    final AppState state = await _state(tester);
    await _shoot(
      tester,
      state,
      SettingsPage(state: state),
      '03_settings',
      scroll: 210,
    );
  });

  testWidgets('appearance', (WidgetTester tester) async {
    final AppState state = await _state(tester);
    await _shoot(tester, state, AppearancePage(state: state), '04_appearance');
  });

  testWidgets('models', (WidgetTester tester) async {
    final AppState state = await _state(tester);
    await _shoot(tester, state, ModelsPage(state: state), '05_models');
  });

  testWidgets('workspace', (WidgetTester tester) async {
    final AppState state = await _state(tester);
    await _shoot(tester, state, WorkspacePage(state: state), '06_workspace');
  });

  testWidgets('profile', (WidgetTester tester) async {
    final AppState state = await _state(tester);
    await _shoot(tester, state, ProfilePage(state: state), '07_profile');
  });

  testWidgets('onboarding', (WidgetTester tester) async {
    final AppState state = await _state(tester);
    await _shoot(
      tester,
      state,
      OnboardingPage(
        accent: accentColorOf(state.settings.accent),
        onDone: () {},
        onLanguage: (String code) {},
      ),
      '09_onboarding',
    );
  });

  testWidgets('light settings', (WidgetTester tester) async {
    final AppState state = await _state(tester);
    state.settings = state.settings.copyWith(themeMode: ThemeMode.light);
    tester.view.physicalSize = const Size(720, 1560);
    tester.view.devicePixelRatio = 2.0;
    addTearDown(tester.view.reset);
    final AppSettings s = state.settings;
    await tester.pumpWidget(
      MaterialApp(
        debugShowCheckedModeBanner: false,
        theme: buildAppTheme(s, Brightness.light),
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
        home: SettingsPage(state: state),
      ),
    );
    await tester.pump(const Duration(milliseconds: 600));
    await tester.drag(
      find.byType(Scrollable).first,
      const Offset(0, -210),
      warnIfMissed: false,
    );
    await tester.pumpAndSettle();
    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile('goldens/10_settings_light.png'),
    );
  });

  testWidgets('chat light', (WidgetTester tester) async {
    final AppState state = await _state(tester);
    state.settings = state.settings.copyWith(themeMode: ThemeMode.light);
    tester.view.physicalSize = const Size(720, 1560);
    tester.view.devicePixelRatio = 2.0;
    addTearDown(tester.view.reset);
    final AppSettings s = state.settings;
    await tester.pumpWidget(
      MaterialApp(
        debugShowCheckedModeBanner: false,
        theme: buildAppTheme(s, Brightness.light),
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
        home: ChatPage(
          state: state,
          conversationId: state.conversations.first.id,
        ),
      ),
    );
    await tester.runAsync(() async {
      for (final String path in kFileIconAssets.values) {
        final ByteData data = await rootBundle.load(path);
        await precacheImage(
          MemoryImage(data.buffer.asUint8List()),
          tester.element(find.byType(MaterialApp)),
        );
      }
      await Future<void>.delayed(const Duration(milliseconds: 60));
    });
    await tester.pump(const Duration(milliseconds: 900));
    await tester.pump(const Duration(milliseconds: 600));
    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile('goldens/11_chat_light.png'),
    );
  });

  testWidgets('behavior', (WidgetTester tester) async {
    final AppState state = await _state(tester);
    await _shoot(tester, state, BehaviorPage(state: state), '08_behavior');
  });

  testWidgets('home small phone', (WidgetTester tester) async {
    final AppState state = await _state(tester);
    await _shoot(
      tester,
      state,
      HomePage(state: state),
      '12_home_360',
      logical: const Size(360, 720),
    );
  });

  testWidgets('chat small phone', (WidgetTester tester) async {
    final AppState state = await _state(tester);
    await _shoot(
      tester,
      state,
      ChatPage(state: state, conversationId: state.conversations.first.id),
      '13_chat_360',
      logical: const Size(360, 720),
    );
  });

  testWidgets('settings tablet', (WidgetTester tester) async {
    final AppState state = await _state(tester);
    await _shoot(
      tester,
      state,
      SettingsPage(state: state),
      '14_settings_tablet',
      logical: const Size(820, 1180),
    );
  });

  testWidgets('home tablet', (WidgetTester tester) async {
    final AppState state = await _state(tester);
    await _shoot(
      tester,
      state,
      HomePage(state: state),
      '15_home_tablet',
      logical: const Size(820, 1180),
    );
  });

  testWidgets('workspace empty', (WidgetTester tester) async {
    final AppState state = await _state(tester);
    await tester.runAsync(() async {
      for (final File f in state.repo.workspaceFiles().toList()) {
        await state.repo.deleteWorkspaceFile(f.path);
      }
    });
    state.bumpWorkspace();
    await _shoot(
      tester,
      state,
      WorkspacePage(state: state),
      '16_workspace_empty',
    );
  });

  testWidgets('home text scale 1.3', (WidgetTester tester) async {
    final AppState state = await _state(tester);
    await _shoot(
      tester,
      state,
      HomePage(state: state),
      '17_home_text130',
      textScale: 1.3,
    );
  });

  testWidgets('settings text scale 1.3', (WidgetTester tester) async {
    final AppState state = await _state(tester);
    await _shoot(
      tester,
      state,
      SettingsPage(state: state),
      '18_settings_text130',
      textScale: 1.3,
    );
  });

  testWidgets('home landscape', (WidgetTester tester) async {
    final AppState state = await _state(tester);
    await _shoot(
      tester,
      state,
      HomePage(state: state),
      '19_home_landscape',
      logical: const Size(780, 380),
    );
  });

  testWidgets('chat landscape', (WidgetTester tester) async {
    final AppState state = await _state(tester);
    await _shoot(
      tester,
      state,
      ChatPage(state: state, conversationId: state.conversations.first.id),
      '20_chat_landscape',
      logical: const Size(780, 380),
    );
  });

  // ---- tour frames (Arabic), one PNG per screen -------------------------

  testWidgets('tour onboarding 2', (WidgetTester tester) async {
    final AppState state = await _state(tester);
    tester.view.physicalSize = const Size(720, 1560);
    tester.view.devicePixelRatio = 2.0;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      _host(
        state,
        OnboardingPage(
          accent: accentColorOf(state.settings.accent),
          onDone: () {},
          onLanguage: (String code) {},
        ),
      ),
    );
    await tester.pump(const Duration(milliseconds: 500));
    await tester.tap(find.textContaining('التالي').first);
    await tester.pumpAndSettle();
    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile('goldens/30_onboarding2.png'),
    );
  });

  testWidgets('tour onboarding 3', (WidgetTester tester) async {
    final AppState state = await _state(tester);
    tester.view.physicalSize = const Size(720, 1560);
    tester.view.devicePixelRatio = 2.0;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      _host(
        state,
        OnboardingPage(
          accent: accentColorOf(state.settings.accent),
          onDone: () {},
          onLanguage: (String code) {},
        ),
      ),
    );
    await tester.pump(const Duration(milliseconds: 500));
    await tester.tap(find.textContaining('التالي').first);
    await tester.pumpAndSettle();
    await tester.tap(find.textContaining('التالي').first);
    await tester.pumpAndSettle();
    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile('goldens/31_onboarding3.png'),
    );
  });

  testWidgets('tour drawer', (WidgetTester tester) async {
    final AppState state = await _state(tester);
    tester.view.physicalSize = const Size(720, 1560);
    tester.view.devicePixelRatio = 2.0;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      _host(
        state,
        Material(
          type: MaterialType.transparency,
          child: HomePage(state: state),
        ),
      ),
    );
    await tester.pump(const Duration(milliseconds: 600));
    await tester.tap(find.byIcon(Icons.menu_rounded).first);
    await tester.pumpAndSettle();
    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile('goldens/32_drawer.png'),
    );
  });

  testWidgets('tour step sheet', (WidgetTester tester) async {
    final AppState state = await _state(tester);
    tester.view.physicalSize = const Size(720, 1560);
    tester.view.devicePixelRatio = 2.0;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      _host(
        state,
        ChatPage(state: state, conversationId: state.conversations.first.id),
      ),
    );
    await tester.pump(const Duration(milliseconds: 700));
    await tester.runAsync(() async {
      for (final String path in kFileIconAssets.values) {
        final ByteData data = await rootBundle.load(path);
        await precacheImage(
          MemoryImage(data.buffer.asUint8List()),
          tester.element(find.byType(MaterialApp)),
        );
      }
      await Future<void>.delayed(const Duration(milliseconds: 60));
    });
    final BuildContext ctx = tester.element(find.byType(ChatPage));
    showStepDetail(
      ctx,
      step: ToolStep(action: "Write", target: "car_game.html", millis: 5060),
      content: 'void main() {\n  runApp(const Lumen());\n}',
      accent: accentColorOf(state.settings.accent),
    );
    await tester.pumpAndSettle();
    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile('goldens/33_step_sheet.png'),
    );
  });

  testWidgets('tour chat scrolled', (WidgetTester tester) async {
    final AppState state = await _state(tester);
    tester.view.physicalSize = const Size(720, 1560);
    tester.view.devicePixelRatio = 2.0;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      _host(
        state,
        ChatPage(state: state, conversationId: state.conversations.first.id),
      ),
    );
    await tester.pump(const Duration(milliseconds: 700));
    await tester.drag(find.byType(ListView), const Offset(0, 500));
    await tester.pumpAndSettle();
    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile('goldens/34_chat_scrolled.png'),
    );
  });

  testWidgets('tour behavior', (WidgetTester tester) async {
    final AppState state = await _state(tester);
    await _shoot(tester, state, BehaviorPage(state: state), '35_behavior');
  });

  testWidgets('tour prompts', (WidgetTester tester) async {
    final AppState state = await _state(tester);
    await _shoot(tester, state, PromptsPage(state: state), '36_prompts');
  });

  testWidgets('tour attachments', (WidgetTester tester) async {
    final AppState state = await _state(tester);
    await _shoot(
      tester,
      state,
      AttachmentsPage(state: state),
      '37_attachments',
    );
  });

  testWidgets('tour data', (WidgetTester tester) async {
    final AppState state = await _state(tester);
    await _shoot(tester, state, DataPage(state: state), '38_data');
    await _shootLight(
      tester,
      state,
      DataPage(state: state),
      'look_data_dark',
      pushed: true,
      dark: true,
    );
  });

  testWidgets('tour about', (WidgetTester tester) async {
    final AppState state = await _state(tester);
    await _shoot(tester, state, const AboutPage(), '39_about');
  });

  testWidgets('tour home light', (WidgetTester tester) async {
    final AppState state = await _state(tester);
    state.settings = state.settings.copyWith(themeMode: ThemeMode.light);
    tester.view.physicalSize = const Size(720, 1560);
    tester.view.devicePixelRatio = 2.0;
    addTearDown(tester.view.reset);
    final AppSettings s = state.settings;
    await tester.pumpWidget(
      MaterialApp(
        debugShowCheckedModeBanner: false,
        theme: buildAppTheme(s, Brightness.light),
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
        home: HomePage(state: state),
      ),
    );
    await tester.pump(const Duration(milliseconds: 700));
    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile('goldens/40_home_light.png'),
    );
  });

  testWidgets('home claude reference', (WidgetTester tester) async {
    final AppState state = await _state(tester);
    await _shootHome(tester, state, '70_home_claude_ar');
  });

  testWidgets('home claude reference ltr', (WidgetTester tester) async {
    final AppState state = await _state(tester);
    // The reference is Latin and left-to-right: the same screen with a Latin
    // name is what the screenshot shows, one to one.
    state.settings = state.settings.copyWith(userName: 'Mostafa');
    await _shootHome(tester, state, '71_home_claude_en', arabic: false);
  });

  testWidgets('home claude reference dark', (WidgetTester tester) async {
    final AppState state = await _state(tester);
    await _shootHome(tester, state, '72_home_claude_dark', light: false);
  });

  testWidgets('home claude drawer', (WidgetTester tester) async {
    final AppState state = await _state(tester);
    await _shootHome(tester, state, '73_home_claude_drawer_pre');
    await tester.tap(find.byIcon(Icons.menu_rounded));
    await tester.pump(const Duration(milliseconds: 500));
    await tester.pump(const Duration(milliseconds: 500));
    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile('goldens/73_home_claude_drawer.png'),
    );
  });

  testWidgets('tour chat code rtl', (WidgetTester tester) async {
    final AppState state = await _state(tester);
    tester.view.physicalSize = const Size(720, 1560);
    tester.view.devicePixelRatio = 2.0;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      _host(
        state,
        ChatPage(state: state, conversationId: state.conversations.first.id),
      ),
    );
    await tester.runAsync(() async {
      for (final String path in kFileIconAssets.values) {
        final ByteData data = await rootBundle.load(path);
        await precacheImage(
          MemoryImage(data.buffer.asUint8List()),
          tester.element(find.byType(MaterialApp)),
        );
      }
      await Future<void>.delayed(const Duration(milliseconds: 60));
    });
    await tester.pump(const Duration(milliseconds: 900));
    await tester.drag(find.byType(ListView), const Offset(0, 300));
    await tester.pumpAndSettle();
    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile('goldens/42_chat_code.png'),
    );
  });

  testWidgets('tour composer rich', (WidgetTester tester) async {
    LinkPreview.fetchEnabled = false;
    final AppState state = await _state(tester);
    File('assets/brand/app-icon-square.png').copySync('/tmp/demo-thumb.png');
    File('test/goldens/01_home.png').copySync('/tmp/demo-photo.png');
    File('assets/brand/app-mark.png').copySync('/tmp/demo-photo2.png');
    final Uint8List thumbBytes = File('/tmp/demo-thumb.png').readAsBytesSync();
    const String url = 'https://github.com/sasahussein01/lumen';
    LinkPreview.seed(
      url,
      LinkMeta(
        url: url,
        title: 'sasahussein01/lumen',
        host: 'GitHub',
        image: '/tmp/demo-thumb.png',
        github: true,
        imageBytes: thumbBytes,
      ),
    );
    final TextEditingController controller = TextEditingController(
      text: 'بص الريبو ده و قولي رأيك $url',
    );
    addTearDown(controller.dispose);
    tester.view.physicalSize = const Size(720, 1560);
    tester.view.devicePixelRatio = 2.0;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      _host(
        state,
        AppScaffold(
          title: const Text('محادثة جديدة'),
          body: Column(
            children: <Widget>[
              const Spacer(),
              Composer(
                controller: controller,
                accent: accentColorOf(state.settings.accent),
                modelName: 'qwen7b',
                onSend: () {},
                onStop: () {},
                onAttach: () {},
                onPickModel: () {},
                attachments: <Attachment>[
                  Attachment(
                    path: '/tmp/demo-thumb.png',
                    name: 'app-mark.png',
                    isImage: true,
                  ),
                ],
                onRemoveAttachment: (Attachment a) {},
                previews: <String, Uint8List>{
                  '/tmp/demo-thumb.png': thumbBytes,
                },
              ),
            ],
          ),
        ),
      ),
    );
    final BuildContext ctx = tester.element(find.byType(MaterialApp));
    await tester.runAsync(() async {
      for (final String path in <String>[
        '/tmp/demo-photo2.png',
        '/tmp/demo-thumb.png',
      ]) {
        try {
          await precacheImage(
            FileImage(File(path)),
            ctx,
          ).timeout(const Duration(milliseconds: 1500));
        } catch (_) {
          // A decode that does not land in time leaves the tile as it is.
        }
      }
    });
    await tester.pump(const Duration(milliseconds: 900));
    for (int i = 0; i < 3; i++) {
      await tester.runAsync(() async {
        await Future<void>.delayed(const Duration(milliseconds: 250));
      });
      await tester.pump(const Duration(milliseconds: 200));
    }
    await tester.pump(const Duration(milliseconds: 600));
    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile('goldens/41_composer_rich.png'),
    );
  });

  testWidgets('tour thinking', (WidgetTester tester) async {
    final AppState state = await _state(tester);
    final Conversation conv = state.conversations.first;
    conv.messages.add(
      ChatMessage(role: Role.user, text: 'اعملي لعبة عربية بسيطة'),
    );
    final ChatMessage thinking = ChatMessage(
      role: Role.assistant,
      text: '',
      // This golden checks the dots and layout, not elapsed wall time.
      createdAt: DateTime.utc(2100),
      streaming: true,
    );
    conv.messages.add(thinking);
    tester.view.physicalSize = const Size(720, 1560);
    tester.view.devicePixelRatio = 2.0;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      _host(state, ChatPage(state: state, conversationId: conv.id)),
    );
    await tester.runAsync(() async {
      for (final String path in kFileIconAssets.values) {
        final ByteData data = await rootBundle.load(path);
        await precacheImage(
          MemoryImage(data.buffer.asUint8List()),
          tester.element(find.byType(MaterialApp)),
        );
      }
      await Future<void>.delayed(const Duration(milliseconds: 60));
    });
    await tester.pump(const Duration(milliseconds: 900));
    await tester.pump(const Duration(milliseconds: 600));
    await tester.pump(const Duration(seconds: 3));
    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile('goldens/43_thinking.png'),
    );
    thinking.streaming = false;
    thinking.doneAt = thinking.createdAt.add(const Duration(seconds: 12));
    thinking.text = 'تمام، بدأت فيها و خلصت اللعبة.';
    state.bumpWorkspace();
    await tester.pump(const Duration(milliseconds: 900));
    await tester.pump(const Duration(milliseconds: 600));
    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile('goldens/44_thought.png'),
    );
  });

  testWidgets('tour composer states', (WidgetTester tester) async {
    final AppState state = await _state(tester);
    tester.view.physicalSize = const Size(720, 1560);
    tester.view.devicePixelRatio = 2.0;
    addTearDown(tester.view.reset);
    Future<void> shoot(TextEditingController controller, String name) async {
      await tester.pumpWidget(
        _host(
          state,
          AppScaffold(
            title: const Text('محادثة جديدة'),
            body: Column(
              children: <Widget>[
                const Spacer(),
                Composer(
                  key: ValueKey<String>(controller.text),
                  controller: controller,
                  accent: accentColorOf(state.settings.accent),
                  modelName: 'qwen7b',
                  onSend: () {},
                  onStop: () {},
                  onAttach: () {},
                  onPickModel: () {},
                  onVoice: () {},
                  onSearch: () {},
                  onThink: () {},
                  attachments: const <Attachment>[],
                  onRemoveAttachment: (Attachment a) {},
                ),
              ],
            ),
          ),
        ),
      );
      await tester.pump(const Duration(milliseconds: 900));
      await tester.pump(const Duration(milliseconds: 600));
      await expectLater(
        find.byType(MaterialApp),
        matchesGoldenFile('goldens/$name.png'),
      );
    }

    final TextEditingController empty = TextEditingController();
    addTearDown(empty.dispose);
    await shoot(empty, '47_composer_empty');
    final TextEditingController typed = TextEditingController(
      text: 'اعملي لعبة عربية بسيطة',
    );
    addTearDown(typed.dispose);
    await shoot(typed, '48_composer_text');
  });

  // Six frames along the real animation timeline: the widget is built once and
  // the clock is advanced, so these are the frames the animation actually
  // produces, not hand-set states.
  testWidgets('tour avatar filmstrip', (WidgetTester tester) async {
    final AppState state = await _state(tester);
    tester.view.physicalSize = const Size(760, 340);
    tester.view.devicePixelRatio = 2.0;
    addTearDown(tester.view.reset);
    final ChatMessage streaming = ChatMessage(
      role: Role.assistant,
      text: '',
      streaming: true,
    );
    await tester.pumpWidget(
      _host(
        state,
        Scaffold(
          backgroundColor: Palette.bg,
          body: Padding(
            padding: const EdgeInsets.all(18),
            child: Row(
              children: <Widget>[
                LumenAvatar(
                  color: const Color(0xFFF4F0E8),
                  size: 120,
                  working: streaming.streaming,
                ),
                const SizedBox(width: 14),
                Text(
                  'Lumen',
                  style: appText(
                    size: 13,
                    weight: FontWeight.w600,
                    color: const Color(0xFFF4F0E8),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
    int elapsed = 0;
    Future<void> grab(int at, String name) async {
      await tester.pump(Duration(milliseconds: at - elapsed));
      elapsed = at;
      await expectLater(
        find.byType(MaterialApp),
        matchesGoldenFile('goldens/avatar_$name.png'),
      );
    }

    await grab(0, '00');
    await grab(200, '200');
    await grab(430, '430');
    await grab(1000, '1000');
    await grab(1700, '1700');
    // Streaming ends: the stroke erases and the mark comes back.
    streaming.streaming = false;
    await tester.pumpWidget(
      _host(
        state,
        Scaffold(
          backgroundColor: Palette.bg,
          body: Padding(
            padding: const EdgeInsets.all(18),
            child: Row(
              children: <Widget>[
                LumenAvatar(
                  color: const Color(0xFFF4F0E8),
                  size: 120,
                  working: false,
                ),
                const SizedBox(width: 14),
                Text(
                  'Lumen',
                  style: appText(
                    size: 13,
                    weight: FontWeight.w600,
                    color: const Color(0xFFF4F0E8),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
    elapsed = 0;
    await grab(430, 'done430');
  });

  testWidgets('tour search page', (WidgetTester tester) async {
    final AppState state = await _state(tester);
    tester.view.physicalSize = const Size(720, 1560);
    tester.view.devicePixelRatio = 2.0;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(_host(state, ChatSearchPage(state: state)));
    await tester.pump(const Duration(milliseconds: 600));
    await tester.enterText(find.byType(TextField), 'خطة');
    await tester.pump(const Duration(milliseconds: 500));
    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile('goldens/49_search.png'),
    );
  });

  testWidgets('tour search marked', (WidgetTester tester) async {
    final AppState state = await _state(tester);
    tester.view.physicalSize = const Size(720, 1560);
    tester.view.devicePixelRatio = 2.0;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      _host(
        state,
        ChatPage(
          state: state,
          conversationId: state.conversations.first.id,
          highlight: 'خطة',
        ),
      ),
    );
    await tester.pump(const Duration(milliseconds: 900));
    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile('goldens/50_search_marked.png'),
    );
  });

  testWidgets('tour reply sources', (WidgetTester tester) async {
    final AppState state = await _state(tester);
    final Conversation conv = state.conversations.first;
    conv.messages
      ..clear()
      ..add(
        ChatMessage(role: Role.user, text: 'سعر الذهب النهاردة في مصر كام؟'),
      )
      ..add(
        (ChatMessage(
          role: Role.assistant,
          text:
              'جرام عيار 21 النهاردة حوالي **3,250 جنيه**، وعيار 24 حوالي '
              '**3,714 جنيه**. الأسعار بتتغير على مدار اليوم، فالأرقام دي من '
              'آخر تحديث للمواقع اللي تحت.',
          sources: <SourceRef>[
            const SourceRef(
              title: 'سعر الذهب اليوم في مصر',
              url: 'https://market.isagha.com/prices',
            ),
            const SourceRef(
              title: 'Gold price today in Egypt',
              url: 'https://www.gold-price-today.com/egypt/',
            ),
            const SourceRef(
              title: 'أسعار الذهب اليوم في مصر',
              url: 'https://www.masrawy.com/Gold',
            ),
          ],
        ))..doneAt = DateTime.now(),
      );
    tester.view.physicalSize = const Size(720, 1560);
    tester.view.devicePixelRatio = 2.0;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      _host(state, ChatPage(state: state, conversationId: conv.id)),
    );
    await tester.pump(const Duration(milliseconds: 900));
    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile('goldens/51_sources.png'),
    );
  });

  testWidgets('tour chat bar empty', (WidgetTester tester) async {
    final AppState state = await _state(tester);
    final Conversation fresh = state.createConversation();
    tester.view.physicalSize = const Size(720, 1560);
    tester.view.devicePixelRatio = 2.0;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      _host(state, ChatPage(state: state, conversationId: fresh.id)),
    );
    await tester.pump(const Duration(milliseconds: 900));
    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile('goldens/52_chat_bar_empty.png'),
    );
  });

  testWidgets('tour chat bar streaming', (WidgetTester tester) async {
    final AppState state = await _state(tester);
    final Conversation conv = state.conversations.first;
    conv.messages
      ..clear()
      ..add(ChatMessage(role: Role.user, text: 'اعملي لعبة عربية بسيطة'));
    final ChatMessage streaming = ChatMessage(
      role: Role.assistant,
      text:
          'تمام، هعمل لك لعبة بسيطة بالعربية: عربية بتمشي على طريق و '
          'بتجمع نقاط، و التحكم بالسحب على الشاشة. هبدأ بالشاشة الأولى',
      streaming: true,
    );
    conv.messages.add(streaming);
    tester.view.physicalSize = const Size(720, 1560);
    tester.view.devicePixelRatio = 2.0;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      _host(state, ChatPage(state: state, conversationId: conv.id)),
    );
    await tester.pump(const Duration(milliseconds: 900));
    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile('goldens/53_chat_bar_streaming.png'),
    );
  });

  testWidgets('the about page shows which build it is', (
    WidgetTester tester,
  ) async {
    final AppState state = await _state(tester);
    final String before = kBuildStamp;
    kBuildStamp = '987fb9e';
    addTearDown(() => kBuildStamp = before);
    await _shootLight(
      tester,
      state,
      const AboutPage(),
      'look_about',
      pushed: true,
      dark: true,
    );
  });

  testWidgets('tour licenses', (WidgetTester tester) async {
    final AppState state = await _state(tester);
    await _shoot(tester, state, const LicensesPage(), '54_licenses');
    await _shootLight(
      tester,
      state,
      const LicensesPage(),
      'look_licenses_dark',
      pushed: true,
      dark: true,
    );
  });

  testWidgets('tour error panel', (WidgetTester tester) async {
    final AppState state = await _state(tester);
    final Conversation conv = state.conversations.first;
    conv.messages
      ..clear()
      ..add(ChatMessage(role: Role.user, text: 'كمّل الخطة من غير ما تقف'));
    final ChatMessage failed = ChatMessage(
      role: Role.assistant,
      text: '',
      error:
          'SocketException: Connection reset by peer (OS Error: '
          'Connection reset by peer, errno = 104), address = api.free.ai, '
          'port = 443',
    );
    failed.doneAt = DateTime.now();
    conv.messages.add(failed);
    tester.view.physicalSize = const Size(720, 1560);
    tester.view.devicePixelRatio = 2.0;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      _host(state, ChatPage(state: state, conversationId: conv.id)),
    );
    await tester.pump(const Duration(milliseconds: 900));
    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile('goldens/55_error.png'),
    );
  });

  testWidgets('tour workspace files', (WidgetTester tester) async {
    final AppState state = await _state(tester);
    await tester.runAsync(() async {
      await state.repo.writeWorkspaceFile('عقد-الشقة.pdf', 'pdf bytes');
      await state.repo.writeWorkspaceFile('plan.dart', 'void main() {}');
      await state.repo.writeWorkspaceFile('notes.md', '# notes');
    });
    state.bumpWorkspace();
    await _shoot(
      tester,
      state,
      WorkspacePage(state: state),
      '56_workspace_files',
    );
  });

  testWidgets('tour formatted reply', (WidgetTester tester) async {
    final AppState state = await _state(tester);
    const String photo =
        'https://images.unsplash.com/photo-1517336714731-489689fd1ca8?w=800';
    // Fetched over the real network through the app's own image path, with the
    // test harness's stub out of the way, so the frame shows bytes that came
    // off the wire and not a fixture.
    final Uint8List? bytes = await tester.runAsync<Uint8List?>(() async {
      final HttpOverrides? saved = HttpOverrides.current;
      HttpOverrides.global = null;
      try {
        return await WebImages.fetch(photo);
      } finally {
        HttpOverrides.global = saved;
      }
    });
    expect(bytes, isNotNull, reason: 'live image fetch failed');
    WebImages.put(photo, bytes!);
    final Conversation conv = state.conversations.first;
    conv.messages
      ..clear()
      ..add(
        ChatMessage(
          role: Role.user,
          text: 'قارن لي بين Flutter و React Native',
        ),
      );
    conv.messages.add(
      ChatMessage(
        role: Role.assistant,
        text:
            '## المقارنة باختصار\n'
            'الاتنين بيبنوا تطبيقات من كود واحد، والفرق الحقيقي في **الأداء** '
            'و حجم فريق العمل.\n\n'
            '| المعيار | Flutter | React Native |\n'
            '| --- | --- | --- |\n'
            '| اللغة | Dart | JavaScript |\n'
            '| الأداء | قريب من الأصلي | جيد مع جسر |\n'
            '| حجم التطبيق | أكبر شوية | أصغر |\n'
            '| التصميم | ثابت على كل جهاز | بيعتمد على النظام |\n\n'
            '### الخلاصة\n'
            '1. لو التصميم مهم و عايز نفس الشكل على كل جهاز، اختار `Flutter`.\n'
            '2. لو الفريق JavaScript و عندك كود ويب، اختار React Native.\n\n'
            '![جهاز عليه شاشة تطبيق]($photo)\n\n'
            '> الصورة من Unsplash.',
        sources: <SourceRef>[
          const SourceRef(
            title: 'Flutter docs',
            url: 'https://docs.flutter.dev/',
          ),
        ],
      )..doneAt = DateTime.now(),
    );
    tester.view.physicalSize = const Size(720, 1900);
    tester.view.devicePixelRatio = 2.0;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      _host(state, ChatPage(state: state, conversationId: conv.id)),
    );
    // Image decoding needs real time, so the frames are pumped inside
    // runAsync until the picture is actually on screen.
    await tester.runAsync(() async {
      for (int i = 0; i < 8; i++) {
        await Future<void>.delayed(const Duration(milliseconds: 120));
        await tester.pump();
      }
    });
    await tester.pump(const Duration(milliseconds: 900));
    await tester.pump(const Duration(milliseconds: 300));
    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile('goldens/57_formatted_reply.png'),
    );
  });

  testWidgets('tour auth login', (WidgetTester tester) async {
    final AppState state = await _state(tester);
    final AuthService auth = await AuthService.load();
    await _shootLight(tester, state, AuthPage(auth: auth), '64_auth_login');
  });

  testWidgets('tour account page', (WidgetTester tester) async {
    final AppState state = await _state(tester);
    final AuthService auth = await AuthService.load();
    await auth.signUp(
      name: 'مصطفى',
      email: 'mostafa@example.com',
      password: 'lumen12345',
    );
    await _shootLight(tester, state, AccountPage(auth: auth), '65_account');
  });

  // ── The home screen, state by state ───────────────────────────────────
  //
  // One frame for each thing a person meets in the first minute: the screen
  // on open, the field focused with the keys up, a line being written, four
  // lines, recording, a reply streaming, the drawer mid-slide and open, and
  // the dark theme of each. Arabic where he uses it, English for the literal
  // comparison with the reference.

  testWidgets('home state open ar', (WidgetTester tester) async {
    final AppState state = await _state(tester);
    await _homeState(tester, state, '80_home_open_ar');
  });

  testWidgets('home state open en', (WidgetTester tester) async {
    final AppState state = await _state(tester);
    state.settings = state.settings.copyWith(userName: 'Mostafa');
    await _homeState(tester, state, '81_home_open_en', arabic: false);
  });

  testWidgets('home state focus ar', (WidgetTester tester) async {
    final AppState state = await _state(tester);
    await _homeState(
      tester,
      state,
      '82_home_focus_ar',
      focused: true,
      keyboard: 300,
    );
  });

  testWidgets('home state typing ar', (WidgetTester tester) async {
    final AppState state = await _state(tester);
    await _homeState(
      tester,
      state,
      '83_home_typing_ar',
      text: 'عايز أفكار لمشروع صغير أبدأ بيه الأسبوع الجاي',
      focused: true,
      keyboard: 300,
    );
  });

  testWidgets('home state four lines ar', (WidgetTester tester) async {
    final AppState state = await _state(tester);
    await _homeState(
      tester,
      state,
      '84_home_four_lines_ar',
      text:
          'عايز أعمل تطبيق صغير يساعدني أنظم يومي، و يكون فيه تذكيرات بسيطة '
          'و ملاحظات سريعة، و يشتغل على الموبايل من غير إنترنت خالص، و كل '
          'حاجة تتحفظ لوحدها أول ما أكتبها.',
    );
  });

  testWidgets('home state listening ar', (WidgetTester tester) async {
    final AppState state = await _state(tester);
    await _homeState(tester, state, '85_home_listening_ar', listening: true);
  });

  testWidgets('home state replying ar', (WidgetTester tester) async {
    final AppState state = await _state(tester);
    await _homeState(tester, state, '86_home_replying_ar', streaming: true);
  });

  testWidgets('home state drawer mid ar', (WidgetTester tester) async {
    final AppState state = await _state(tester);
    await _homeState(tester, state, '87_home_drawer_mid_ar', drawerMs: 130);
  });

  testWidgets('home state drawer open ar', (WidgetTester tester) async {
    final AppState state = await _state(tester);
    await _homeState(tester, state, '88_home_drawer_open_ar', drawerMs: 560);
  });

  testWidgets('home state dark open ar', (WidgetTester tester) async {
    final AppState state = await _state(tester);
    await _homeState(tester, state, '89_home_dark_open_ar', light: false);
  });

  testWidgets('home state dark typing ar', (WidgetTester tester) async {
    final AppState state = await _state(tester);
    await _homeState(
      tester,
      state,
      '90_home_dark_typing_ar',
      light: false,
      text: 'عايز أفكار لمشروع صغير أبدأ بيه الأسبوع الجاي',
      focused: true,
      keyboard: 300,
    );
  });

  testWidgets('home state dark four lines ar', (WidgetTester tester) async {
    final AppState state = await _state(tester);
    await _homeState(
      tester,
      state,
      '91_home_dark_four_lines_ar',
      light: false,
      text:
          'عايز أعمل تطبيق صغير يساعدني أنظم يومي، و يكون فيه تذكيرات بسيطة '
          'و ملاحظات سريعة، و يشتغل على الموبايل من غير إنترنت خالص.',
    );
  });

  testWidgets('home state entrance ar', (WidgetTester tester) async {
    final AppState state = await _state(tester);
    await _homeState(tester, state, '92_home_entrance_ar', settleMs: 190);
  });

  testWidgets('home state small phone ar', (WidgetTester tester) async {
    final AppState state = await _state(tester);
    await _homeState(
      tester,
      state,
      '93_home_small_phone_ar',
      physical: const Size(720, 1280),
    );
  });

  testWidgets('home composer states strip', (WidgetTester tester) async {
    final AppState state = await _state(tester);
    tester.view.physicalSize = const Size(2745, 540);
    tester.view.devicePixelRatio = 1.5;
    addTearDown(tester.view.reset);
    final AppSettings s = state.settings;
    final TextEditingController empty = TextEditingController();
    final TextEditingController dark = TextEditingController();
    final TextEditingController one = TextEditingController(
      text: 'عايز أفكار لمشروع صغير',
    );
    final TextEditingController four = TextEditingController(
      text:
          'عايز أعمل تطبيق صغير يساعدني أنظم يومي، و يكون فيه تذكيرات بسيطة '
          'و ملاحظات سريعة، و يشتغل على الموبايل من غير إنترنت خالص.',
    );
    addTearDown(empty.dispose);
    addTearDown(dark.dispose);
    addTearDown(one.dispose);
    addTearDown(four.dispose);

    Widget bar(
      TextEditingController controller, {
      bool listening = false,
      bool streaming = false,
    }) => HomeComposer(
      controller: controller,
      modelName: 'qwen7b',
      onSend: () {},
      onStop: () {},
      onAttach: () {},
      onPickModel: () {},
      onVoice: () {},
      onDictate: () {},
      listening: listening,
      streaming: streaming,
    );

    Widget cell(String caption, Widget child, {bool dark = false}) => Padding(
      padding: const EdgeInsets.symmetric(horizontal: 8),
      child: Container(
        width: 280,
        padding: const EdgeInsets.fromLTRB(12, 10, 12, 16),
        decoration: BoxDecoration(
          color: dark ? const Color(0xFF141413) : const Color(0xFFF9F9F7),
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: const Color(0x1A000000)),
        ),
        child: Theme(
          data: buildAppTheme(
            s.copyWith(themeMode: dark ? ThemeMode.dark : ThemeMode.light),
            dark ? Brightness.dark : Brightness.light,
          ),
          child: Material(
            type: MaterialType.transparency,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                Text(
                  caption,
                  style: appText(
                    size: 11,
                    weight: FontWeight.w600,
                    color: dark
                        ? const Color(0xFF9A948A)
                        : const Color(0xFF8A8880),
                  ),
                ),
                const SizedBox(height: 12),
                child,
              ],
            ),
          ),
        ),
      ),
    );

    await tester.pumpWidget(
      MaterialApp(
        debugShowCheckedModeBanner: false,
        theme: buildAppTheme(s, Brightness.light),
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
        home: ColoredBox(
          color: const Color(0xFFE9E7E1),
          child: Align(
            alignment: Alignment.topCenter,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(12, 20, 12, 20),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  cell('فاضي', bar(empty)),
                  cell('بيكتب', bar(one)),
                  cell('٤ سطور', bar(four)),
                  cell('بيسمع', bar(empty, listening: true)),
                  cell('بيرد', bar(empty, streaming: true)),
                  cell('ليلي', bar(dark), dark: true),
                ],
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pump(const Duration(milliseconds: 900));
    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile('goldens/94_home_composer_strip.png'),
    );
  });
}

// Opt-in in-app motion recording using Flutter's own rasterizer; no network or
// microphone is needed. The seven tests drive the production UI states.
const bool _recordMotion = bool.fromEnvironment('RECORD_LUMEN_MOTION');
const Key _motionCanvas = ValueKey<String>('motion-canvas');

Future<void> _motionHost(
  WidgetTester tester,
  AppState state,
  Widget page, {
  bool reduceMotion = false,
}) async {
  tester.view.physicalSize = const Size(540, 1200);
  tester.view.devicePixelRatio = 1.5;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    RepaintBoundary(
      key: _motionCanvas,
      child: MaterialApp(
        debugShowCheckedModeBanner: false,
        theme: buildAppTheme(state.settings, Brightness.light),
        locale: const Locale('ar'),
        supportedLocales: const <Locale>[Locale('ar'), Locale('en')],
        localizationsDelegates: const <LocalizationsDelegate<dynamic>>[
          GlobalMaterialLocalizations.delegate,
          GlobalWidgetsLocalizations.delegate,
          GlobalCupertinoLocalizations.delegate,
        ],
        builder: (context, child) => L10nScope(
          l10n: const L10n(true),
          child: MediaQuery(
            data: MediaQuery.of(
              context,
            ).copyWith(disableAnimations: reduceMotion),
            child: child!,
          ),
        ),
        home: page,
      ),
    ),
  );
  await tester.pump();
}

Future<void> _captureMotion(
  WidgetTester tester,
  String name, {
  int frames = 42,
}) async {
  final Finder motion = find.byWidgetPredicate(
    (widget) => widget is LumenMotion && widget.asset == name,
  );
  expect(motion, findsOneWidget);
  if (!_recordMotion) return;
  final Directory dest = Directory('/tmp/lumen-motion/$name')
    ..createSync(recursive: true);
  for (int i = 0; i < frames; i++) {
    await tester.pump(const Duration(milliseconds: 50));
    final RenderRepaintBoundary boundary = tester.renderObject(
      find.byKey(_motionCanvas),
    );
    await tester.runAsync(() async {
      final ui.Image image = await boundary.toImage(pixelRatio: 1.5);
      final ByteData data = (await image.toByteData(
        format: ui.ImageByteFormat.png,
      ))!;
      File(
        '${dest.path}/${i.toString().padLeft(3, '0')}.png',
      ).writeAsBytesSync(data.buffer.asUint8List());
      image.dispose();
    });
  }
}

void _motionTests() {
  testWidgets('Lottie recording runs in the actual Arabic voice button', (
    tester,
  ) async {
    final AppState state = await _state(tester);
    await _motionHost(tester, state, HomePage(state: state));
    await tester.pump(const Duration(milliseconds: 950));
    tester.state<HomePageState>(find.byType(HomePage)).debugSetListening(true);
    await tester.pump();
    await _captureMotion(tester, 'recording');
  });

  testWidgets('Lottie thinking appears on the Arabic reply and stops with it', (
    tester,
  ) async {
    final AppState state = await _state(tester);
    final Conversation conv = state.conversations.first;
    final ChatMessage reply = ChatMessage(
      role: Role.assistant,
      streaming: true,
    );
    conv.messages
      ..clear()
      ..addAll(<ChatMessage>[
        ChatMessage(role: Role.user, text: 'اقترحلي فكرة لعبة موبايل'),
        reply,
      ]);
    state.streaming = true;
    await _motionHost(
      tester,
      state,
      ChatPage(state: state, conversationId: conv.id),
    );
    await _captureMotion(tester, 'thinking');
    reply
      ..text = 'جرب لعبة عربية صغيرة.'
      ..streaming = false;
    state.streaming = false;
    state.bumpWorkspace();
    await tester.pump();
    expect(find.byType(StreamingDots), findsNothing);
  });

  testWidgets('Lottie send beat plays only on a fresh outgoing bubble', (
    tester,
  ) async {
    final AppState state = await _state(tester);
    final Conversation conv = state.conversations.first;
    conv.messages.clear();
    await _motionHost(
      tester,
      state,
      ChatPage(state: state, conversationId: conv.id),
    );
    await tester.pump(const Duration(milliseconds: 1250));
    conv.messages.add(
      ChatMessage(role: Role.user, text: 'نبدأ بإيه النهارده؟')
        ..showSendMotion = true,
    );
    state.bumpWorkspace();
    await tester.pump();
    await _captureMotion(tester, 'sent', frames: 27);
    await tester.pump(const Duration(milliseconds: 1100));
    expect(
      find.byWidgetPredicate((w) => w is LumenMotion && w.asset == 'sent'),
      findsNothing,
    );
    final Map<String, dynamic> saved = conv.messages.last.toJson();
    expect(ChatMessage.fromJson(saved).showSendMotion, isFalse);
  });

  testWidgets('Lottie success confirms a saved workspace file', (tester) async {
    final AppState state = await _state(tester);
    final Conversation conv = state.conversations.first;
    conv.messages
      ..clear()
      ..add(
        ChatMessage(
          role: Role.assistant,
          text:
              'جرب الكود ده:\n\n```dart\nvoid main() {\n  print("Lumen");\n}\n```',
        ),
      );
    await _motionHost(
      tester,
      state,
      ChatPage(state: state, conversationId: conv.id),
    );
    await tester.pump(const Duration(milliseconds: 500));
    final Finder toast = find.byType(SnackBar);
    await tester.runAsync(() async {
      await tester.tap(find.byIcon(Icons.bookmark_add_outlined).first);
      for (int i = 0; i < 50 && toast.evaluate().isEmpty; i++) {
        await Future<void>.delayed(const Duration(milliseconds: 20));
        await tester.pump();
      }
    });
    expect(toast, findsOneWidget);
    await _captureMotion(tester, 'success');
    expect(
      state.workspaceFiles.any((f) => f.path.contains('snippet-')),
      isTrue,
    );
    await tester.pump(const Duration(seconds: 5));
  });

  testWidgets('Lottie failed reply keeps retry visible', (tester) async {
    final AppState state = await _state(tester);
    final Conversation conv = state.conversations.first;
    conv.messages
      ..clear()
      ..addAll(<ChatMessage>[
        ChatMessage(role: Role.user, text: 'كمّل الخطة من غير ما تقف'),
        ChatMessage(role: Role.assistant, error: 'Connection lost'),
      ]);
    await _motionHost(
      tester,
      state,
      ChatPage(state: state, conversationId: conv.id),
    );
    await _captureMotion(tester, 'failed');
    expect(find.text(const L10n(true).retryLabel), findsOneWidget);
  });

  testWidgets('Lottie empty chat opens with a drawing', (tester) async {
    final AppState state = await _state(tester);
    final Conversation conv = state.conversations.first..messages.clear();
    await _motionHost(
      tester,
      state,
      ChatPage(state: state, conversationId: conv.id),
    );
    await _captureMotion(tester, 'empty_chat');
  });

  testWidgets('Lottie empty search appears only after an unmatched query', (
    tester,
  ) async {
    final AppState state = await _state(tester);
    await _motionHost(tester, state, ChatSearchPage(state: state));
    expect(find.byType(LumenMotion), findsNothing);
    await tester.enterText(find.byType(TextField), 'رحلة للمريخ');
    FocusManager.instance.primaryFocus?.unfocus();
    await tester.pump();
    await _captureMotion(tester, 'empty_search', frames: 59);
  });

  testWidgets('Lottie uses static equivalents with reduced motion', (
    tester,
  ) async {
    final AppState state = await _state(tester);
    await _motionHost(
      tester,
      state,
      HomePage(state: state),
      reduceMotion: true,
    );
    tester.state<HomePageState>(find.byType(HomePage)).debugSetListening(true);
    await tester.pump();
    expect(find.byType(LumenMotion), findsOneWidget);
    expect(find.byType(LottieBuilder), findsNothing);
    expect(find.text(const L10n(true).listeningNow), findsOneWidget);
  });

  Future<void> pumpHomeLight(WidgetTester tester, AppState state) async {
    tester.view.physicalSize = const Size(720, 1560);
    tester.view.devicePixelRatio = 2.0;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      _host(state, HomePage(state: state), light: true, still: true),
    );
    // The mark is an asset image: decode it on the real async path first, so
    // the frame is the same whether or not an earlier test warmed the cache.
    await tester.runAsync(() async {
      final ByteData data = await rootBundle.load('assets/brand/app-mark.png');
      await precacheImage(
        MemoryImage(data.buffer.asUint8List()),
        tester.element(find.byType(MaterialApp)),
      );
      await Future<void>.delayed(const Duration(milliseconds: 60));
    });
    await tester.pump(const Duration(milliseconds: 900));
  }

  Future<void> openDrawer(WidgetTester tester) async {
    await tester.tap(find.byIcon(Icons.menu_rounded));
    await tester.pump(const Duration(milliseconds: 400));
    await tester.pump(const Duration(milliseconds: 400));
  }

  testWidgets('drawer pinned and drafts', (WidgetTester tester) async {
    final AppState state = await _state(tester);
    state.conversations.first.pinned = true;
    state.conversations[1].draft = 'فكر في اسم يبدأ بحرف اللام و سهل النطق';
    await pumpHomeLight(tester, state);
    await openDrawer(tester);
    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile('goldens/95_drawer_pinned.png'),
    );
  });

  testWidgets('drawer search finds a chat', (WidgetTester tester) async {
    final AppState state = await _state(tester);
    await pumpHomeLight(tester, state);
    await openDrawer(tester);
    await tester.enterText(find.byKey(const Key('drawer-search')), 'API');
    // Drop the caret before the frame is taken: a blinking cursor makes the
    // picture differ from run to run.
    FocusManager.instance.primaryFocus?.unfocus();
    await tester.pump(const Duration(milliseconds: 300));
    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile('goldens/96_drawer_search.png'),
    );
  });

  testWidgets('the provider editor, light and dark', (
    WidgetTester tester,
  ) async {
    final AppState state = await _state(tester);
    await _shootLight(
      tester,
      state,
      ProviderEditPage(state: state, provider: kFreeAiProvider),
      'look_provider_edit',
      pushed: true,
    );
    await _shootLight(
      tester,
      state,
      ProviderEditPage(state: state, provider: kFreeAiProvider),
      'look_provider_edit_dark',
      pushed: true,
      dark: true,
    );
  });

  testWidgets('the stats page figures are the real ones', (
    WidgetTester tester,
  ) async {
    final AppState state = await _state(tester);
    final LumenStats stats = LumenStats.of(state.conversations);
    // One dataset behind every figure: three chats, five messages between
    // them, so the longest chat cannot be longer than the total.
    expect(stats.chats, 3);
    expect(stats.messages, 5);
    expect(stats.longestChat, 2);
    expect(stats.messages, greaterThanOrEqualTo(stats.longestChat));
    tester.view.physicalSize = const Size(720, 1560);
    tester.view.devicePixelRatio = 2.0;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(_host(state, StatsPage(state: state)));
    await tester.pump(const Duration(milliseconds: 600));
    // The big figure is Arabic-Indic five (U+0665), not a zero (U+0660): they
    // are easy to confuse in a serif face, so the page is checked for the
    // character it actually renders.
    expect(find.text('\u0665'), findsOneWidget);
    expect(find.text(const L10n(true).statsMessages), findsOneWidget);
    // Exactly one zero on the page, the pinned-chats row, and one active day:
    // both are real figures from the same count, not a second data source.
    expect(stats.pinned, 0);
    expect(find.text('\u0660'), findsOneWidget);
    expect(stats.daysActive, 1);
    expect(find.text('\u0661'), findsOneWidget);
    expect(find.text(const L10n(true).messagesCount(2)), findsOneWidget);
    expect(find.text(const L10n(true).num(3)), findsOneWidget);
  });

  testWidgets('stats page', (WidgetTester tester) async {
    final AppState state = await _state(tester);
    await _shoot(
      tester,
      state,
      StatsPage(state: state),
      '97_stats',
      light: true,
    );
    await _shootLight(
      tester,
      state,
      StatsPage(state: state),
      'look_stats_dark',
      pushed: true,
      dark: true,
    );
  });

  testWidgets('lock page', (WidgetTester tester) async {
    final AppState state = await _state(tester);
    late AppLock lock;
    await tester.runAsync(() async {
      lock = await AppLock.load();
    });
    await _shoot(tester, state, LockPage(lock: lock), '98_lock', light: true);
  });

  testWidgets('find inside a chat', (WidgetTester tester) async {
    final AppState state = await _state(tester);
    final Conversation conv = state.conversations.first;
    await _pumpChatLight(tester, state, conv);
    final AppIconButton menu = tester.widget<AppIconButton>(
      find
          .ancestor(
            of: find.byIcon(Icons.more_horiz_rounded),
            matching: find.byType(AppIconButton),
          )
          .first,
    );
    menu.onPressed?.call();
    await tester.pump(const Duration(milliseconds: 500));
    await tester.pump(const Duration(milliseconds: 500));
    final InkWell findRow = tester.widget<InkWell>(
      find
          .ancestor(
            of: find.text(const L10n(true).findInChat),
            matching: find.byType(InkWell),
          )
          .first,
    );
    findRow.onTap!.call();
    await tester.pump(const Duration(milliseconds: 500));
    await tester.enterText(find.byKey(const Key('chat-find')), 'خطة');
    await tester.pump(const Duration(milliseconds: 300));
    FocusManager.instance.primaryFocus?.unfocus();
    await tester.pump(const Duration(milliseconds: 200));
    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile('goldens/100_chat_find.png'),
    );
  });

  testWidgets('long press a message', (WidgetTester tester) async {
    final AppState state = await _state(tester);
    final Conversation conv = state.conversations.first;
    await _pumpChatLight(tester, state, conv);
    // Tap-free: the message text lives inside a selectable markdown view, so
    // walk up to the detector the page itself put there and fire its callback.
    final Iterable<GestureDetector> presses = tester
        .widgetList<GestureDetector>(find.byType(GestureDetector))
        .where((GestureDetector g) => g.onLongPress != null);
    expect(presses, isNotEmpty);
    presses.first.onLongPress!.call();
    await tester.pump(const Duration(milliseconds: 500));
    await tester.pump(const Duration(milliseconds: 500));
    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile('goldens/101_message_sheet.png'),
    );
  });

  testWidgets('deleting one message asks first and cancelling keeps it', (
    WidgetTester tester,
  ) async {
    final AppState state = await _state(tester);
    final Conversation conv = state.conversations.first;
    final int before = conv.messages.length;
    await _pumpChatLight(tester, state, conv);
    final Iterable<GestureDetector> presses = tester
        .widgetList<GestureDetector>(find.byType(GestureDetector))
        .where((GestureDetector g) => g.onLongPress != null);
    presses.first.onLongPress!.call();
    await tester.pump(const Duration(milliseconds: 500));
    await tester.pump(const Duration(milliseconds: 500));
    final ListTile del = tester.widget<ListTile>(
      find
          .ancestor(
            of: find.text(const L10n(true).deleteMessage),
            matching: find.byType(ListTile),
          )
          .first,
    );
    del.onTap!.call();
    await tester.pump(const Duration(milliseconds: 500));
    // The question comes before anything is removed.
    expect(find.text(const L10n(true).deleteMessageAsk), findsOneWidget);
    expect(state.conversations.first.messages.length, before);
    await tester.tap(find.text(const L10n(true).cancel));
    await tester.pump(const Duration(milliseconds: 400));
    expect(state.conversations.first.messages.length, before);
    // Saying yes is the only thing that removes it.
    presses.first.onLongPress!.call();
    await tester.pump(const Duration(milliseconds: 500));
    await tester.pump(const Duration(milliseconds: 500));
    tester
        .widget<ListTile>(
          find
              .ancestor(
                of: find.text(const L10n(true).deleteMessage),
                matching: find.byType(ListTile),
              )
              .first,
        )
        .onTap!
        .call();
    await tester.pump(const Duration(milliseconds: 500));
    await tester.tap(find.text(const L10n(true).delete));
    await tester.pump(const Duration(milliseconds: 500));
    expect(state.conversations.first.messages.length, before - 1);
  });

  testWidgets('the reply that is talking offers a stop', (
    WidgetTester tester,
  ) async {
    final AppState state = await _state(tester);
    final Conversation conv = state.conversations.first;
    final String said = conv.messages
        .firstWhere((ChatMessage m) => m.role == Role.assistant)
        .text;
    addTearDown(() => Voice.instance.speakingText.value = null);
    Voice.instance.speakingText.value = Voice.speakable(said);
    await _pumpChatLight(tester, state, conv);
    await tester.pump(const Duration(milliseconds: 300));
    // The reply being read aloud shows a stop in place of its play button.
    expect(find.byIcon(Icons.stop_circle_outlined), findsOneWidget);
    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile('goldens/121_speaking_stop_light.png'),
    );
    final int plays = find.byIcon(Icons.volume_up_outlined).evaluate().length;
    Voice.instance.speakingText.value = null;
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.byIcon(Icons.stop_circle_outlined), findsNothing);
    expect(find.byIcon(Icons.volume_up_outlined).evaluate().length, plays + 1);
  });

  testWidgets('copying a reply says it copied', (WidgetTester tester) async {
    final AppState state = await _state(tester);
    final Conversation conv = state.conversations.first;
    await _pumpChatLight(tester, state, conv);
    // The last one is the row under the reply; the earlier one belongs to the
    // code block, which answers with a check of its own.
    await tester.tap(find.byIcon(Icons.content_copy_rounded).last);
    await tester.pump(const Duration(milliseconds: 400));
    expect(find.text(const L10n(true).copied), findsOneWidget);
  });

  testWidgets('a reply cut off at the limit says so and offers to go on', (
    WidgetTester tester,
  ) async {
    final AppState state = await _state(tester);
    final Conversation conv = state.conversations.first;
    final ChatMessage reply = conv.messages.firstWhere(
      (ChatMessage m) => m.role == Role.assistant,
    );
    addTearDown(() => reply.cutOff = false);
    // A finished answer carries no note.
    await _pumpChatLight(tester, state, conv);
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.text(const L10n(true).cutOffNote), findsNothing);
    reply.cutOff = true;
    await _pumpChatLight(tester, state, conv);
    await tester.pump(const Duration(milliseconds: 400));
    expect(find.text(const L10n(true).cutOffNote), findsOneWidget);
    expect(find.text(const L10n(true).continueLabel), findsOneWidget);
    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile('goldens/122_cut_off_light.png'),
    );
  });

  testWidgets('the cut-off note reads in dark too', (
    WidgetTester tester,
  ) async {
    final AppState state = await _state(tester);
    final Conversation conv = state.conversations.first;
    final ChatMessage reply = conv.messages.firstWhere(
      (ChatMessage m) => m.role == Role.assistant,
    );
    addTearDown(() => reply.cutOff = false);
    reply.cutOff = true;
    tester.view.physicalSize = const Size(720, 1560);
    tester.view.devicePixelRatio = 2.0;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      _host(
        state,
        ChatPage(state: state, conversationId: conv.id),
        still: true,
      ),
    );
    await tester.runAsync(() async {
      final ByteData data = await rootBundle.load('assets/brand/app-mark.png');
      await precacheImage(
        MemoryImage(data.buffer.asUint8List()),
        tester.element(find.byType(MaterialApp)),
      );
      await Future<void>.delayed(const Duration(milliseconds: 60));
    });
    await tester.pump(const Duration(milliseconds: 900));
    expect(find.text(const L10n(true).cutOffNote), findsOneWidget);
    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile('goldens/123_cut_off_dark.png'),
    );
  });

  testWidgets('the message sheet in dark', (WidgetTester tester) async {
    final AppState state = await _state(tester);
    final Conversation conv = state.conversations.first;
    tester.view.physicalSize = const Size(720, 1560);
    tester.view.devicePixelRatio = 2.0;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      _host(
        state,
        ChatPage(state: state, conversationId: conv.id),
        still: true,
      ),
    );
    await tester.runAsync(() async {
      final ByteData data = await rootBundle.load('assets/brand/app-mark.png');
      await precacheImage(
        MemoryImage(data.buffer.asUint8List()),
        tester.element(find.byType(MaterialApp)),
      );
      await Future<void>.delayed(const Duration(milliseconds: 60));
    });
    await tester.pump(const Duration(milliseconds: 900));
    final Iterable<GestureDetector> presses = tester
        .widgetList<GestureDetector>(find.byType(GestureDetector))
        .where((GestureDetector g) => g.onLongPress != null);
    presses.first.onLongPress!.call();
    await tester.pump(const Duration(milliseconds: 500));
    await tester.pump(const Duration(milliseconds: 500));
    expect(find.text(const L10n(true).shareLabel), findsOneWidget);
    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile('goldens/124_message_sheet_dark.png'),
    );
  });

  testWidgets('chatbox provider in the field', (WidgetTester tester) async {
    final AppState state = await _state(tester);
    state.providers = <ProviderConfig>[kFlorateProvider, kFreeAiProvider];
    state.settings = state.settings.copyWith(
      providerId: 'florate',
      model: kFlorateProvider.model,
    );
    await _shoot(
      tester,
      state,
      HomePage(state: state),
      '103_provider_home',
      light: true,
    );
  });

  testWidgets('chatbox provider in the chat', (WidgetTester tester) async {
    final AppState state = await _state(tester);
    state.providers = <ProviderConfig>[kFlorateProvider, kFreeAiProvider];
    state.settings = state.settings.copyWith(
      providerId: 'florate',
      model: kFlorateProvider.model,
    );
    await _shoot(
      tester,
      state,
      ModelsPage(state: state),
      '104_provider_models',
      light: true,
    );
  });

  testWidgets('saved messages page', (WidgetTester tester) async {
    final AppState state = await _state(tester);
    final Conversation conv = state.conversations.first;
    conv.messages[1].starred = true;
    await _shoot(
      tester,
      state,
      StarredPage(state: state),
      '105_starred',
      light: true,
    );
  });

  testWidgets('chat at a larger reading size', (WidgetTester tester) async {
    final AppState state = await _state(tester);
    final Conversation conv = state.conversations.first;
    state.settings = state.settings.copyWith(fontScale: 1.25);
    await _shoot(
      tester,
      state,
      ChatPage(state: state, conversationId: conv.id),
      '107_chat_text_size',
      light: true,
      textScale: 1.25,
    );
  });

  Future<void> pumpHome(WidgetTester tester, AppState state, bool light) async {
    tester.view.physicalSize = const Size(720, 1560);
    tester.view.devicePixelRatio = 2.0;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      _host(state, HomePage(state: state), light: light, still: true),
    );
    await tester.runAsync(() async {
      final ByteData data = await rootBundle.load('assets/brand/app-mark.png');
      await precacheImage(
        MemoryImage(data.buffer.asUint8List()),
        tester.element(find.byType(MaterialApp)),
      );
      await Future<void>.delayed(const Duration(milliseconds: 60));
    });
    await tester.pump(const Duration(milliseconds: 900));
  }

  testWidgets('add to chat sheet light', (WidgetTester tester) async {
    final AppState state = await _state(tester);
    await pumpHome(tester, state, true);
    await tester.tap(find.byIcon(Icons.add_rounded));
    await tester.pump(const Duration(milliseconds: 500));
    await tester.pump(const Duration(milliseconds: 500));
    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile('goldens/108_add_sheet_light.png'),
    );
  });

  testWidgets('add to chat sheet dark', (WidgetTester tester) async {
    final AppState state = await _state(tester);
    await pumpHome(tester, state, false);
    await tester.tap(find.byIcon(Icons.add_rounded));
    await tester.pump(const Duration(milliseconds: 500));
    await tester.pump(const Duration(milliseconds: 500));
    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile('goldens/109_add_sheet_dark.png'),
    );
  });

  testWidgets('web search switch in the sheet turns the request on', (
    WidgetTester tester,
  ) async {
    final AppState state = await _state(tester);
    await pumpHome(tester, state, true);
    await tester.tap(find.byIcon(Icons.add_rounded));
    await tester.pump(const Duration(milliseconds: 500));
    await tester.pump(const Duration(milliseconds: 500));
    await tester.tap(find.byType(Switch));
    await tester.pump(const Duration(milliseconds: 300));
    // Close the sheet: the field now says the search is on.
    await tester.tap(find.byIcon(Icons.close_rounded));
    await tester.pump(const Duration(milliseconds: 500));
    await tester.pump(const Duration(milliseconds: 500));
    expect(find.text(const L10n(true).webSearchOn), findsOneWidget);
    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile('goldens/110_search_on_after_sheet.png'),
    );
  });

  testWidgets('model sheet light', (WidgetTester tester) async {
    final AppState state = await _state(tester);
    state.providers = <ProviderConfig>[kFlorateProvider, kFreeAiProvider];
    await pumpHome(tester, state, true);
    await tester.tap(find.text(state.activeProvider.model).first);
    await tester.pump(const Duration(milliseconds: 500));
    await tester.pump(const Duration(milliseconds: 500));
    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile('goldens/111_model_sheet_light.png'),
    );
  });

  testWidgets('model sheet dark', (WidgetTester tester) async {
    final AppState state = await _state(tester);
    state.providers = <ProviderConfig>[kFlorateProvider, kFreeAiProvider];
    await pumpHome(tester, state, false);
    await tester.tap(find.text(state.activeProvider.model).first);
    await tester.pump(const Duration(milliseconds: 500));
    await tester.pump(const Duration(milliseconds: 500));
    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile('goldens/112_model_sheet_dark.png'),
    );
  });

  testWidgets('archive page', (WidgetTester tester) async {
    final AppState state = await _state(tester);
    state.conversations.last.archived = true;
    await _shoot(
      tester,
      state,
      ArchivePage(state: state),
      '102_archive',
      light: true,
    );
  });

  testWidgets('selecting messages for a bulk action', (
    WidgetTester tester,
  ) async {
    final AppState state = await _state(tester);
    // A short chat, so both bubbles are on screen to be picked.
    final Conversation conv = state.conversations.firstWhere(
      (Conversation c) =>
          c.messages.length == 2 && c.messages.last.text.length < 60,
    );
    await _pumpChatLight(tester, state, conv);
    final Iterable<GestureDetector> presses = tester
        .widgetList<GestureDetector>(find.byType(GestureDetector))
        .where((GestureDetector g) => g.onLongPress != null);
    expect(presses, isNotEmpty);
    presses.first.onLongPress!.call();
    await tester.pump(const Duration(milliseconds: 500));
    await tester.pump(const Duration(milliseconds: 500));
    final ListTile select = tester.widget<ListTile>(
      find
          .ancestor(
            of: find.text(const L10n(true).selectMessages),
            matching: find.byType(ListTile),
          )
          .first,
    );
    select.onTap!.call();
    await tester.pump(const Duration(milliseconds: 400));
    // The second bubble joins the selection with a plain tap.
    final Element other = tester.element(find.byType(MessageTile).at(1));
    GestureDetector? tapDetector;
    other.visitAncestorElements((Element e) {
      final Widget w = e.widget;
      if (w is GestureDetector && w.onTap != null) {
        tapDetector = w;
        return false;
      }
      return true;
    });
    tapDetector!.onTap!.call();
    await tester.pump(const Duration(milliseconds: 400));
    expect(find.text(const L10n(true).selectedCount(2)), findsOneWidget);
    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile('goldens/116_selection_light.png'),
    );
  });

  testWidgets('deleting the selected messages', (WidgetTester tester) async {
    final AppState state = await _state(tester);
    final Conversation conv = state.conversations.first;
    final int before = conv.messages.length;
    final String doomed = conv.messages.first.id;
    await tester.runAsync(() async {
      await state.deleteMessages(conv, <String>{doomed});
    });
    expect(conv.messages.length, before - 1);
    expect(conv.messages.any((ChatMessage m) => m.id == doomed), isFalse);
  });

  testWidgets('edit banner over the composer', (WidgetTester tester) async {
    final AppState state = await _state(tester);
    // A chat that holds one message from him, so the only long press on
    // screen is the one that offers the edit row.
    final Conversation conv = state.conversations.firstWhere(
      (Conversation c) =>
          c.messages.length == 1 && c.messages.first.role == Role.user,
    );
    await _pumpChatLight(tester, state, conv);
    final Iterable<GestureDetector> presses = tester
        .widgetList<GestureDetector>(find.byType(GestureDetector))
        .where((GestureDetector g) => g.onLongPress != null);
    expect(presses, isNotEmpty);
    presses.first.onLongPress!.call();
    await tester.pump(const Duration(milliseconds: 500));
    await tester.pump(const Duration(milliseconds: 500));
    final ListTile edit = tester.widget<ListTile>(
      find
          .ancestor(
            of: find.text(const L10n(true).editResend),
            matching: find.byType(ListTile),
          )
          .first,
    );
    edit.onTap!.call();
    await tester.pump(const Duration(milliseconds: 500));
    await tester.pump(const Duration(milliseconds: 400));
    FocusManager.instance.primaryFocus?.unfocus();
    await tester.pump(const Duration(milliseconds: 200));
    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile('goldens/113_edit_banner_light.png'),
    );
  });

  testWidgets('the GitHub device code sheet', (WidgetTester tester) async {
    final AppState state = await _state(tester);
    await _shoot(
      tester,
      state,
      Scaffold(
        backgroundColor: const Color(0xFFF4F3EE),
        body: Align(
          alignment: Alignment.bottomCenter,
          child: DeviceSheet(
            code: const GithubCode(
              deviceCode: 'dc',
              userCode: 'AB12-CD34',
              uri: 'https://github.com/login/device',
              interval: 5,
              expiresIn: 900,
            ),
            l: const L10n(true),
            poll: false,
          ),
        ),
      ),
      '125_github_device_light',
      light: true,
    );
  });

  testWidgets('the linked accounts section', (WidgetTester tester) async {
    final AppState state = await _state(tester);
    await _shoot(
      tester,
      state,
      Scaffold(
        body: SingleChildScrollView(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: AppGroup(
              header: const L10n(true).linkedAccounts,
              children: <Widget>[LinkedAccounts(store: state.links)],
            ),
          ),
        ),
      ),
      '124_linked_accounts_light',
      light: true,
    );
  });

  testWidgets('the reminders row in settings', (WidgetTester tester) async {
    final AppState state = await _state(tester);
    state.reminders
      ..clear()
      ..add(
        Reminder(
          id: 1,
          title: 'Lumen',
          body: 'اتصل بأمك',
          when: DateTime(2026, 12, 13, 9, 0),
        ),
      );
    await _shoot(
      tester,
      state,
      Scaffold(
        body: SingleChildScrollView(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: AppGroup(
              header: const L10n(true).reminders,
              footer: const L10n(true).remindersNote,
              children: <Widget>[
                AppRow(
                  icon: Icons.alarm_rounded,
                  label: const L10n(true).reminders,
                  value: '${state.reminders.length}',
                  showChevron: true,
                  onTap: () {},
                ),
              ],
            ),
          ),
        ),
      ),
      '126_reminders_row_light',
      light: true,
    );
  });

  testWidgets('the reminders page with one waiting', (
    WidgetTester tester,
  ) async {
    final AppState state = await _state(tester);
    SharedPreferences.setMockInitialValues(<String, Object>{
      'lumen.reminders':
          '[{"id":1,"title":"Lumen","body":"اتصل بأمك",'
          '"when":"2026-12-13T09:00:00.000"}]',
    });
    await _shoot(
      tester,
      state,
      RemindersPage(state: state),
      '127_reminders_page_light',
      light: true,
    );
    await _shootLight(
      tester,
      state,
      RemindersPage(state: state),
      'look_reminders_dark',
      pushed: true,
      dark: true,
    );
  });

  testWidgets('the sign-in screen on first run', (WidgetTester tester) async {
    final AppState state = await _state(tester);
    state.authDone = false;
    await _shoot(
      tester,
      state,
      AuthGate(state: state),
      '121_auth_gate_light',
      light: true,
    );
  });

  testWidgets('the sign-in screen in the dark', (WidgetTester tester) async {
    final AppState state = await _state(tester);
    state.authDone = false;
    await _shoot(tester, state, AuthGate(state: state), '122_auth_gate_dark');
  });

  testWidgets('the welcome pages still lead into sign-in', (
    WidgetTester tester,
  ) async {
    final AppState state = await _state(tester);
    state.onboarded = false;
    state.authDone = false;
    await _shoot(
      tester,
      state,
      OnboardingPage(
        accent: accentColorOf(AccentChoice.sand, dark: false),
        onDone: () {},
        onLanguage: (String code) {},
      ),
      '123_welcome_first',
      light: true,
    );
  });

  testWidgets('chat menu sheet light', (WidgetTester tester) async {
    final AppState state = await _state(tester);
    final Conversation conv = state.conversations.first;
    await _pumpChatLight(tester, state, conv);
    final AppIconButton more = tester.widget<AppIconButton>(
      find
          .ancestor(
            of: find.byIcon(Icons.more_horiz_rounded),
            matching: find.byType(AppIconButton),
          )
          .first,
    );
    more.onPressed?.call();
    await tester.pump(const Duration(milliseconds: 500));
    await tester.pump(const Duration(milliseconds: 400));
    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile('goldens/118_chat_menu_light.png'),
    );
  });

  testWidgets('chat menu sheet dark', (WidgetTester tester) async {
    final AppState state = await _state(tester);
    final Conversation conv = state.conversations.first;
    tester.view.physicalSize = const Size(720, 1560);
    tester.view.devicePixelRatio = 2.0;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      _host(
        state,
        ChatPage(state: state, conversationId: conv.id),
        still: true,
      ),
    );
    await tester.runAsync(() async {
      final ByteData data = await rootBundle.load('assets/brand/app-mark.png');
      await precacheImage(
        MemoryImage(data.buffer.asUint8List()),
        tester.element(find.byType(MaterialApp)),
      );
      await Future<void>.delayed(const Duration(milliseconds: 60));
    });
    await tester.pump(const Duration(milliseconds: 900));
    final AppIconButton more = tester.widget<AppIconButton>(
      find
          .ancestor(
            of: find.byIcon(Icons.more_horiz_rounded),
            matching: find.byType(AppIconButton),
          )
          .first,
    );
    more.onPressed?.call();
    await tester.pump(const Duration(milliseconds: 500));
    await tester.pump(const Duration(milliseconds: 400));
    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile('goldens/119_chat_menu_dark.png'),
    );
  });

  testWidgets('a chat hosted inside home offers a way back', (
    WidgetTester tester,
  ) async {
    final AppState state = await _state(tester);
    final Conversation conv = state.conversations.first;
    tester.view.physicalSize = const Size(720, 1560);
    tester.view.devicePixelRatio = 2.0;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      _host(
        state,
        ChatPage(state: state, conversationId: conv.id, onExit: () {}),
        light: true,
        still: true,
      ),
    );
    await tester.runAsync(() async {
      final ByteData data = await rootBundle.load('assets/brand/app-mark.png');
      await precacheImage(
        MemoryImage(data.buffer.asUint8List()),
        tester.element(find.byType(MaterialApp)),
      );
      await Future<void>.delayed(const Duration(milliseconds: 60));
    });
    await tester.pump(const Duration(milliseconds: 900));
    expect(find.byIcon(Icons.arrow_forward_rounded), findsOneWidget);
    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile('goldens/120_chat_inline_back_light.png'),
    );
  });

  testWidgets('forward picker sheet', (WidgetTester tester) async {
    final AppState state = await _state(tester);
    final Conversation conv = state.conversations.first;
    await _pumpChatLight(tester, state, conv);
    final Finder tile = find
        .byWidgetPredicate(
          (Widget w) => w is MessageTile && w.message.text.trim().isNotEmpty,
        )
        .first;
    final GestureDetector press = tester.widget<GestureDetector>(
      find.ancestor(of: tile, matching: find.byType(GestureDetector)).first,
    );
    press.onLongPress!.call();
    await tester.pump(const Duration(milliseconds: 500));
    await tester.pump(const Duration(milliseconds: 500));
    final ListTile forward = tester.widget<ListTile>(
      find
          .ancestor(
            of: find.text(const L10n(true).forwardMessage),
            matching: find.byType(ListTile),
          )
          .first,
    );
    forward.onTap!.call();
    await tester.pump(const Duration(milliseconds: 500));
    await tester.pump(const Duration(milliseconds: 400));
    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile('goldens/114_forward_sheet_light.png'),
    );
  });

  testWidgets('forward picker sheet dark', (WidgetTester tester) async {
    final AppState state = await _state(tester);
    final Conversation conv = state.conversations.first;
    tester.view.physicalSize = const Size(720, 1560);
    tester.view.devicePixelRatio = 2.0;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      _host(
        state,
        ChatPage(state: state, conversationId: conv.id),
        still: true,
      ),
    );
    await tester.runAsync(() async {
      final ByteData data = await rootBundle.load('assets/brand/app-mark.png');
      await precacheImage(
        MemoryImage(data.buffer.asUint8List()),
        tester.element(find.byType(MaterialApp)),
      );
      await Future<void>.delayed(const Duration(milliseconds: 60));
    });
    await tester.pump(const Duration(milliseconds: 900));
    final Finder tile = find
        .byWidgetPredicate(
          (Widget w) => w is MessageTile && w.message.text.trim().isNotEmpty,
        )
        .first;
    final GestureDetector press = tester.widget<GestureDetector>(
      find.ancestor(of: tile, matching: find.byType(GestureDetector)).first,
    );
    press.onLongPress!.call();
    await tester.pump(const Duration(milliseconds: 500));
    await tester.pump(const Duration(milliseconds: 500));
    final ListTile forward = tester.widget<ListTile>(
      find
          .ancestor(
            of: find.text(const L10n(true).forwardMessage),
            matching: find.byType(ListTile),
          )
          .first,
    );
    forward.onTap!.call();
    await tester.pump(const Duration(milliseconds: 500));
    await tester.pump(const Duration(milliseconds: 400));
    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile('goldens/117_forward_sheet_dark.png'),
    );
  });

  testWidgets('a forwarded message lands in the other chat', (
    WidgetTester tester,
  ) async {
    final AppState state = await _state(tester);
    final Conversation source = state.conversations.first;
    final ChatMessage picked = source.messages.firstWhere(
      (ChatMessage m) => m.text.trim().isNotEmpty,
    );
    final Conversation target = state.createConversation(open: false);
    await tester.runAsync(() async {
      await state.forwardMessage(target, picked);
    });
    expect(target.messages.length, 1);
    expect(target.messages.first.text, picked.text);
    expect(target.title, isNotEmpty);
    expect(identical(target.messages.first, picked), isFalse);
    await _pumpChatLight(tester, state, target);
    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile('goldens/115_forwarded_chat_light.png'),
    );
  });

  testWidgets('backup and restore', (WidgetTester tester) async {
    final AppState state = await _state(tester);
    final int before = state.conversations.length;
    final String backup = state.buildBackup();
    expect(backup.contains('lumen.backup'), isTrue);
    final Conversation doomed = state.conversations.first;
    final String id = doomed.id;
    final int messages = doomed.messages.length;
    await tester.runAsync(() async {
      await state.deleteConversation(id);
    });
    expect(state.conversations.length, before - 1);
    int restored = 0;
    await tester.runAsync(() async {
      restored = await state.restoreBackup(backup);
    });
    expect(restored, before);
    final Conversation back = state.conversations.firstWhere(
      (Conversation c) => c.id == id,
    );
    expect(back.messages.length, messages);
    int bad = 0;
    await tester.runAsync(() async {
      bad = await state.restoreBackup('not a backup at all');
    });
    expect(bad, -1);
  });

  testWidgets('composer keeps one shape while replying', (
    WidgetTester tester,
  ) async {
    final AppState state = await _state(tester);
    final Conversation conv = state.conversations.first;
    conv.messages.add(
      ChatMessage(
        role: Role.assistant,
        text: 'بكتب الرد دلوقتي',
        streaming: true,
      ),
    );
    state.streaming = true;
    await _shoot(
      tester,
      state,
      HomePage(state: state),
      '99_home_streaming_composer',
      light: true,
    );
  });
}
