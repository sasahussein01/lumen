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
import 'package:lumen/ui/home_page.dart';

/// Records real frames of the "+" sheet opening so the motion can be watched
/// instead of described. Writes PNGs to /tmp/lumen-clip and is not a golden.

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

void main() {
  setUpAll(_loadFonts);

  testWidgets('sheet opening frames', (WidgetTester tester) async {
    final Directory temp = Directory.systemTemp.createTempSync('lumen_clip');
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
    state.conversations.add(
      Conversation(
        title: 'خطة',
        messages: <ChatMessage>[
          ChatMessage(role: Role.user, text: 'ابعتلي خطة'),
        ],
      ),
    );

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
        builder: (BuildContext context, Widget? child) =>
            L10nScope(l10n: const L10n(true), child: child!),
        home: HomePage(state: state),
      ),
    );
    await tester.pump(const Duration(milliseconds: 900));

    // Open the sheet, then sample the real animation.
    final Finder plus = find.byIcon(Icons.add_rounded);
    await tester.tap(plus.first, warnIfMissed: false);
    final Directory out = Directory('/tmp/lumen-clip')
      ..createSync(recursive: true);
    for (int i = 0; i < 8; i++) {
      await tester.pump(const Duration(milliseconds: 30));
      final RenderView view = tester.binding.renderViews.first;
      final OffsetLayer layer = view.debugLayer! as OffsetLayer;
      await tester.runAsync(() async {
        final ui.Image image = await layer.toImage(
          const Rect.fromLTWH(0, 0, 720, 1560),
          pixelRatio: 1,
        );
        final ByteData? png = await image.toByteData(
          format: ui.ImageByteFormat.png,
        );
        if (png != null) {
          File('${out.path}/f_$i.png')
              .writeAsBytesSync(png.buffer.asUint8List());
        }
      });
    }
    // ignore: avoid_print
    print('CLIP_DONE ${out.path}');
  });
}
