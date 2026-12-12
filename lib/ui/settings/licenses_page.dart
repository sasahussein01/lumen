import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../core/l10n.dart';
import '../../core/theme.dart';
import 'settings_page.dart';

/// Lumen's own licences page.
///
/// The stock Flutter licence screen is a wall of every transitive package and
/// it is not ours. This page lists what the app actually ships and links the
/// two licence texts that travel with the fonts, so the question "what is in
/// this app and under what licence" has a straight answer inside the app.
class LicensesPage extends StatelessWidget {
  const LicensesPage({super.key});

  static const List<List<String>> _packages = <List<String>>[
    <String>['liquid_glass_widgets', 'MIT'],
    <String>['shared_preferences', 'BSD-3 (Flutter Authors)'],
    <String>['image_picker', 'BSD-3 (Flutter Authors)'],
    <String>['path_provider', 'BSD-3 (Flutter Authors)'],
    <String>['webview_flutter', 'BSD-3 (Flutter Authors)'],
    <String>['url_launcher', 'BSD-3 (Flutter Authors)'],
    <String>['open_filex', 'BSD-3 (crazecoder)'],
    <String>['file_picker', 'MIT (Miguel Ruivo)'],
    <String>['flutter_tts', 'MIT (Daniel Lutton)'],
    <String>['speech_to_text', 'BSD-3 (Corner Software)'],
    <String>['cupertino_icons', 'MIT (Vladimir Kharlampidi)'],
    <String>['lottie', 'MIT'],
  ];

  static const List<List<String>> _fonts = <List<String>>[
    <String>['Rubik', 'SIL Open Font License'],
    <String>['JetBrains Mono', 'SIL Open Font License'],
    <String>['Amiri', 'SIL Open Font License'],
    <String>['Newsreader', 'SIL Open Font License'],
    <String>['SF Pro Display', 'Apple system font'],
  ];

  static const List<List<String>> _animations = <List<String>>[
    <String>['Pulse Typing Dots', 'pulsemotion'],
    <String>['AudioBars', 'Mansi Prajapapti'],
    <String>['Paper Plane Icon Animation', 'Shubham Bhamare'],
    <String>['Checkmark', 'Looply'],
    <String>['Outlined Failed', 'Xiaoshan He'],
    <String>['No Message - Empty State', 'Ram Bharathi'],
    <String>['No Result', 'Michiel Belmonte'],
  ];

  Future<void> _openMotionLicense(BuildContext context) async {
    final String terms = await rootBundle.loadString(
      'assets/lottie/LICENSE.txt',
    );
    if (!context.mounted) return;
    await showLicenseText(context, terms);
  }

  Future<void> showLicenseText(BuildContext context, String terms) =>
      showDialog<void>(
        context: context,
        builder: (BuildContext context) => AlertDialog(
          title: const Text('Lottie Simple License'),
          content: Directionality(
            textDirection: TextDirection.ltr,
            child: SingleChildScrollView(child: SelectableText(terms)),
          ),
          actions: <Widget>[
            TextButton(
              onPressed: () => Navigator.of(context).pop(),
              child: Text(MaterialLocalizations.of(context).closeButtonLabel),
            ),
          ],
        ),
      );

  @override
  Widget build(BuildContext context) {
    final L10n l = L10nScope.of(context);
    final ColorScheme scheme = Theme.of(context).colorScheme;
    return SettingsScaffold(
      title: l.licensesTitle,
      children: <Widget>[
        Padding(
          padding: const EdgeInsets.fromLTRB(18, 0, 18, 0),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Text(
                'Lumen 0.1.0',
                style: appText(
                  size: 20,
                  weight: FontWeight.w600,
                  color: scheme.onSurface,
                ),
              ),
              const SizedBox(height: 6),
              Text(
                l.licensesIntro,
                style: appText(
                  size: 13,
                  color: scheme.onSurface.withValues(alpha: 0.55),
                  height: 1.6,
                ),
              ),
              const SizedBox(height: 22),
              _Section(title: l.licensesPackages, rows: _packages),
              const SizedBox(height: 18),
              _Section(title: l.licensesFonts, rows: _fonts),
              const SizedBox(height: 18),
              _Section(title: 'LOTTIEFILES', rows: _animations),
              TextButton(
                onPressed: () => _openMotionLicense(context),
                child: const Text('Lottie Simple License (FL 9.13.21)'),
              ),
              const SizedBox(height: 18),
              Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(
                    color: scheme.onSurface.withValues(alpha: 0.1),
                  ),
                ),
                child: Text(
                  l.licensesSfNote,
                  style: appText(
                    size: 12.5,
                    color: scheme.onSurface.withValues(alpha: 0.6),
                    height: 1.6,
                  ),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _Section extends StatelessWidget {
  const _Section({required this.title, required this.rows});

  final String title;
  final List<List<String>> rows;

  @override
  Widget build(BuildContext context) {
    final ColorScheme scheme = Theme.of(context).colorScheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Text(
          title,
          style: appText(
            size: 11,
            weight: FontWeight.w600,
            letterSpacing: 1,
            color: scheme.onSurface.withValues(alpha: 0.38),
          ),
        ),
        const SizedBox(height: 10),
        ...rows.map((List<String> row) {
          // A name and its licence read as a pair, so the row is laid out
          // left to right even inside an Arabic page: name on the left, the
          // licence it runs under on the right, with air between them.
          return Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: Directionality(
              textDirection: TextDirection.ltr,
              child: Row(
                children: <Widget>[
                  Expanded(
                    child: Text(
                      row[0],
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: appText(size: 14, color: scheme.onSurface),
                    ),
                  ),
                  const SizedBox(width: 14),
                  Flexible(
                    child: Text(
                      row[1],
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      textAlign: TextAlign.end,
                      style: appText(
                        size: 12,
                        color: scheme.onSurface.withValues(alpha: 0.5),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          );
        }),
      ],
    );
  }
}
