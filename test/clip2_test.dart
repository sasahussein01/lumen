import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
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
import 'package:lumen/ui/onboarding.dart';

/// Real frames of the welcome pager and the send beat, so the motion can be
/// watched instead of described. Not goldens.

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
  final FontLoader rubik = FontLoader('Rubik')
    ..addFont(rootBundle.load('assets/fonts/Rubik.ttf'));
  await rubik.load();
  for (final String name in <String>['Regular', 'Medium', 'Semibold']) {
    final FontLoader sf = FontLoader('SFPro')
      ..addFont(rootBundle.load('assets/fonts/SF-Pro-Display-$name.otf'));
    await sf.load();
  }
  final FontLoader serif = FontLoader('Newsreader')
    ..addFont(rootBundle.load('assets/fonts/Newsreader.ttf'));
  final FontLoader amiri = FontLoader('Amiri')
    ..addFont(rootBundle.load('assets/fonts/Amiri-Regular.ttf'));
  final FontLoader mono = FontLoader('JetBrainsMono')
    ..addFont(rootBundle.load('assets/fonts/JetBrainsMono.ttf'));
  await mono.load();
  await serif.load();
  await amiri.load();
}

Widget _wrap(AppState state, Widget home) {
  return MaterialApp(
    debugShowCheckedModeBanner: false,
    theme: buildAppTheme(state.settings, Brightness.light),
    locale: const Locale('ar'),
    supportedLocales: const <Locale>[Locale('ar'), Locale('en')],
    localizationsDelegates: const <LocalizationsDelegate<dynamic>>[
      GlobalMaterialLocalizations.delegate,
      GlobalWidgetsLocalizations.delegate,
      GlobalCupertinoLocalizations.delegate,
    ],
    builder: (BuildContext context, Widget? child) =>
        L10nScope(l10n: const L10n(true), child: child!),
    home: home,
  );
}

Future<void> _shot(WidgetTester tester, Directory out, int i) async {
  final RenderView view = tester.binding.renderViews.first;
  final OffsetLayer layer = view.debugLayer! as OffsetLayer;
  await tester.runAsync(() async {
    final ui.Image image = await layer.toImage(
      const Rect.fromLTWH(0, 0, 720, 1560),
      pixelRatio: 1,
    );
    final ByteData? png = await image.toByteData(format: ui.ImageByteFormat.png);
    if (png != null) {
      File('${out.path}/f_$i.png').writeAsBytesSync(png.buffer.asUint8List());
    }
  });
}

void main() {
  setUpAll(_loadFonts);

  testWidgets('welcome pager frames', (WidgetTester tester) async {
    final Directory temp = Directory.systemTemp.createTempSync('lumen_clip2');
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

    tester.view.physicalSize = const Size(720, 1560);
    tester.view.devicePixelRatio = 2.0;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(
      _wrap(
        state,
        OnboardingPage(
          accent: const Color(0xFFC15F3C),
          onDone: () {},
          onLanguage: (String _) {},
        ),
      ),
    );
    await tester.pump(const Duration(milliseconds: 700));

    final Directory out = Directory('/tmp/lumen-clip2/onb')
      ..createSync(recursive: true);
    int i = 0;
    await _shot(tester, out, i++);
    // The real motion: the primary button's own nextPage animation.
    await tester.tap(find.text('التالي').first, warnIfMissed: false);
    for (int k = 0; k < 18; k++) {
      await tester.pump(const Duration(milliseconds: 24));
      await _shot(tester, out, i++);
    }
    await tester.pump(const Duration(milliseconds: 500));
    await _shot(tester, out, i++);
    // ignore: avoid_print
    print('ONB_DONE ${out.path} $i');
  });

  testWidgets('send beat frames', (WidgetTester tester) async {
    final Directory temp = Directory.systemTemp.createTempSync('lumen_clip3');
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
    final Conversation conv = Conversation(
      title: 'خطة',
      messages: <ChatMessage>[
        ChatMessage(role: Role.user, text: 'عايز خطة مذاكرة أسبوع'),
        ChatMessage(
          role: Role.assistant,
          text: 'أهلاً مصطفى. ابدأ بخطوة واحدة صغيرة كل يوم، واكتب الفكرة في سطر واحد.',
        ),
      ],
    );
    state.conversations.add(conv);
    state.activeId = conv.id;

    tester.view.physicalSize = const Size(720, 1560);
    tester.view.devicePixelRatio = 2.0;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(
      _wrap(state, ChatPage(state: state, conversationId: conv.id)),
    );
    await tester.pump(const Duration(milliseconds: 700));

    final Directory out = Directory('/tmp/lumen-clip2/send')
      ..createSync(recursive: true);
    int i = 0;
    await _shot(tester, out, i++);

    // Exactly what a real send does to the visible list.
    conv.messages.add(
      ChatMessage(role: Role.user, text: 'ابدأ من بكرة الصبح')
        ..showSendMotion = true,
    );
    conv.messages.add(
      ChatMessage(role: Role.assistant, text: '', streaming: true),
    );
    state.streaming = true;
    state.notifyListeners();
    for (int k = 0; k < 14; k++) {
      await tester.pump(const Duration(milliseconds: 30));
      await _shot(tester, out, i++);
    }
    // ignore: avoid_print
    print('SEND_DONE ${out.path} $i');
  });
}
