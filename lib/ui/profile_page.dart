import 'dart:io';

import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:liquid_glass_widgets/liquid_glass_widgets.dart';

import '../core/app_settings.dart';
import '../core/l10n.dart';
import '../core/theme.dart';
import '../state/app_state.dart';
import 'settings/settings_page.dart';
import 'widgets/common.dart';
import 'widgets/glass_text_button.dart';

class ProfilePage extends StatefulWidget {
  const ProfilePage({super.key, required this.state});

  final AppState state;

  @override
  State<ProfilePage> createState() => _ProfilePageState();
}

class _ProfilePageState extends State<ProfilePage> {
  late final TextEditingController _name = TextEditingController(
    text: widget.state.settings.userName,
  );
  late final TextEditingController _bio = TextEditingController(
    text: widget.state.settings.userBio,
  );

  @override
  void dispose() {
    _name.dispose();
    _bio.dispose();
    super.dispose();
  }

  Future<void> _pickAvatar() async {
    final ImagePicker picker = ImagePicker();
    final XFile? file = await picker.pickImage(
      source: ImageSource.gallery,
      imageQuality: 90,
    );
    if (file == null) return;
    final String path = await widget.state.repo.importMedia(
      File(file.path),
      'avatar.jpg',
    );
    await widget.state.updateSettings(
      widget.state.settings.copyWith(avatarPath: path),
    );
  }

  @override
  Widget build(BuildContext context) {
    final L10n l = L10nScope.of(context);
    final ColorScheme scheme = Theme.of(context).colorScheme;
    final Color accent = accentColorOf(
      widget.state.settings.accent,
      dark: Theme.of(context).brightness == Brightness.dark,
    );
    final AppSettings s = widget.state.settings;

    return AnimatedBuilder(
      animation: widget.state,
      builder: (BuildContext context, Widget? child) {
        return SettingsScaffold(
          title: l.profile,
          accent: accent,
          children: <Widget>[
            const SizedBox(height: 6),
            Center(
              child: GestureDetector(
                onTap: _pickAvatar,
                child: Stack(
                  alignment: Alignment.bottomRight,
                  children: <Widget>[
                    AvatarCircle(settings: s, accent: accent, size: 96),
                    Container(
                      padding: const EdgeInsets.all(6),
                      decoration: BoxDecoration(
                        color: accent,
                        shape: BoxShape.circle,
                      ),
                      child: const Icon(
                        Icons.photo_camera_rounded,
                        size: 15,
                        color: Colors.white,
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 10),
            Center(
              child: Text(
                l.changePhoto,
                style: appText(
                  size: 12.5,
                  color: scheme.onSurface.withValues(alpha: 0.5),
                ),
              ),
            ),
            const SizedBox(height: 24),
            Padding(
              padding: const EdgeInsetsDirectional.only(start: 4, bottom: 6),
              child: Text(
                l.profileName,
                style: appText(
                  size: 12,
                  weight: FontWeight.w600,
                  color: scheme.onSurface.withValues(alpha: 0.55),
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 18),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: <Widget>[
                  GlassTextField(
                    controller: _name,
                    placeholder: l.profileName,
                    surfaceStyle: GlassSurfaceStyle.solid,
                  ),
                  const SizedBox(height: 16),
                  Padding(
                    padding: const EdgeInsetsDirectional.only(
                      start: 4,
                      bottom: 6,
                    ),
                    child: Text(
                      l.profileBio,
                      style: appText(
                        size: 12,
                        weight: FontWeight.w600,
                        color: scheme.onSurface.withValues(alpha: 0.55),
                      ),
                    ),
                  ),
                  GlassTextField(
                    controller: _bio,
                    placeholder: l.profileBio,
                    surfaceStyle: GlassSurfaceStyle.solid,
                  ),
                  const SizedBox(height: 22),
                  GlassTextButton(
                    icon: const Icon(Icons.check_rounded),
                    label: l.save,
                    prominent: true,
                    tintColor: accent,
                    onTap: () async {
                      await widget.state.updateSettings(
                        s.copyWith(
                          userName: _name.text.trim(),
                          userBio: _bio.text.trim(),
                        ),
                      );
                      if (context.mounted) Navigator.of(context).pop();
                    },
                  ),
                ],
              ),
            ),
          ],
        );
      },
    );
  }
}
