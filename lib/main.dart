import 'package:flutter/material.dart';
import 'package:liquid_glass_widgets/liquid_glass_widgets.dart';

import 'app.dart';
import 'data/reminders.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await LiquidGlassWidgets.initialize();
  // The notification channel and the Cairo zone are set up before the first
  // frame, so a reminder the model sets on the first turn already has
  // somewhere to land. A failure here must never stop the app opening.
  try {
    await ReminderService.instance.init();
  } catch (_) {}
  runApp(
    LiquidGlassWidgets.wrap(
      adaptiveQuality: true,
      respectSystemAccessibility: true,
      brightnessResolver: Theme.maybeBrightnessOf,
      theme: const GlassThemeData.minimal(),
      child: const LumenApp(),
    ),
  );
}
