import 'package:flutter/material.dart';

import '../../core/app_settings.dart';
import '../../core/l10n.dart';
import '../../core/theme.dart';

/// What the agent can do, as examples he can tap instead of wondering what to
/// ask. Tapping one puts the words in the chat and sends them.
class CapabilitiesPage extends StatelessWidget {
  const CapabilitiesPage({super.key, required this.onPick});

  final void Function(String text) onPick;

  @override
  Widget build(BuildContext context) {
    final L10n l = L10nScope.of(context);
    final bool dark = Theme.of(context).brightness == Brightness.dark;
    final Color ink = dark ? Palette.text : Palette.textLight;
    final Color dim = dark ? Palette.textDim : Palette.textDimLight;
    final Color accent = accentColorOf(AccentChoice.sand, dark: dark);

    final List<(String, String, IconData)> items = <(String, String, IconData)>[
      (l.capFindApiTitle, l.capFindApi, Icons.api_rounded),
      (l.capKeyTitle, l.capKey, Icons.vpn_key_outlined),
      (l.capSignupTitle, l.capSignup, Icons.person_add_alt_1_outlined),
      (l.capSiteTitle, l.capSite, Icons.travel_explore_rounded),
      (l.capCompareTitle, l.capCompare, Icons.compare_arrows_rounded),
      (l.capFillTitle, l.capFill, Icons.password_rounded),
    ];

    return Scaffold(
      backgroundColor: dark ? Palette.bg : const Color(0xFFF4F3EE),
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        title: Text(
          l.capTitle,
          style: appText(size: 17, weight: FontWeight.w700, color: ink),
        ),
      ),
      body: SafeArea(
        top: false,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 4, 16, 28),
          children: <Widget>[
            Text(
              l.capBody,
              style: appText(size: 12.5, color: dim, height: 1.55),
            ),
            const SizedBox(height: 14),
            for (final (String title, String ask, IconData icon) in items)
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: Material(
                  color: dark ? Palette.surface : Palette.surfaceLight,
                  borderRadius: BorderRadius.circular(16),
                  child: InkWell(
                    borderRadius: BorderRadius.circular(16),
                    onTap: () {
                      Navigator.of(context).pop();
                      onPick(ask);
                    },
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(14, 12, 12, 12),
                      child: Row(
                        children: <Widget>[
                          Container(
                            width: 34,
                            height: 34,
                            decoration: BoxDecoration(
                              color: accent.withValues(alpha: 0.10),
                              borderRadius: BorderRadius.circular(10),
                            ),
                            child: Icon(icon, size: 17, color: accent),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: <Widget>[
                                Text(
                                  title,
                                  style: appText(
                                    size: 13.5,
                                    weight: FontWeight.w600,
                                    color: ink,
                                  ),
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  ask,
                                  style: appText(
                                    size: 11.5,
                                    color: dim,
                                    height: 1.4,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          Icon(
                            Icons.chevron_left_rounded,
                            size: 18,
                            color: dim,
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
