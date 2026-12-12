import 'dart:async';

import 'package:flutter/material.dart';

import '../../core/app_settings.dart';
import '../../core/l10n.dart';
import '../../core/theme.dart';
import '../../data/voice.dart';
import '../../data/voice_model.dart';

/// The model download: one row that explains itself, a real progress bar, and
/// a delete for when he wants the space back. Nothing here asks him to install
/// anything on the phone.
class VoiceModelSheet extends StatefulWidget {
  const VoiceModelSheet({super.key});

  static Future<void> show(BuildContext context) {
    return showModalBottomSheet<void>(
      context: context,
      backgroundColor: Colors.transparent,
      isScrollControlled: true,
      builder: (BuildContext context) => const VoiceModelSheet(),
    );
  }

  @override
  State<VoiceModelSheet> createState() => _VoiceModelSheetState();
}

class _VoiceModelSheetState extends State<VoiceModelSheet> {
  Timer? _poll;
  bool _busy = false;
  int _bytes = 0;

  @override
  void initState() {
    super.initState();
    _refresh();
  }

  Future<void> _refresh() async {
    final int size = await VoiceModel.instance.sizeOnDisk();
    if (!mounted) return;
    setState(() => _bytes = size);
  }

  Future<void> _start() async {
    setState(() => _busy = true);
    _poll = Timer.periodic(const Duration(milliseconds: 250), (Timer _) {
      if (mounted) setState(() {});
    });
    final bool ok = await VoiceModel.instance.download();
    if (ok) await Voice.instance.reload();
    _poll?.cancel();
    if (!mounted) return;
    setState(() => _busy = false);
    await _refresh();
  }

  @override
  void dispose() {
    _poll?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final L10n l = L10nScope.of(context);
    final bool dark = Theme.of(context).brightness == Brightness.dark;
    final Color ink = dark ? Palette.text : Palette.textLight;
    final Color dim = dark ? Palette.textDim : Palette.textDimLight;
    final Color accent = accentColorOf(AccentChoice.sand, dark: dark);
    final VoiceModel vm = VoiceModel.instance;
    final bool ready = vm.ready;

    return Material(
      type: MaterialType.transparency,
      child: Container(
        decoration: BoxDecoration(
          color: dark ? const Color(0xFF171614) : const Color(0xFFF7F6F2),
          borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
        ),
        child: SafeArea(
          top: false,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 12, 20, 22),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                Center(
                  child: Container(
                    width: 38,
                    height: 4,
                    decoration: BoxDecoration(
                      color: dim.withValues(alpha: 0.35),
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                Text(
                  l.voiceModelTitle,
                  textAlign: TextAlign.center,
                  style: appText(
                    size: 16,
                    weight: FontWeight.w700,
                    color: ink,
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  ready ? l.voiceModelReadyBody : l.voiceModelBody,
                  textAlign: TextAlign.center,
                  style: appText(size: 13, color: dim, height: 1.6),
                ),
                const SizedBox(height: 18),
                if (vm.downloading || _busy) ...<Widget>[
                  ClipRRect(
                    borderRadius: BorderRadius.circular(999),
                    child: LinearProgressIndicator(
                      value: vm.progress == 0 ? null : vm.progress,
                      minHeight: 8,
                      backgroundColor: dim.withValues(alpha: 0.18),
                      valueColor: AlwaysStoppedAnimation<Color>(accent),
                    ),
                  ),
                  const SizedBox(height: 10),
                  Text(
                    l.voiceModelProgress((vm.progress * 100).round()),
                    textAlign: TextAlign.center,
                    style: appText(
                      size: 12.5,
                      weight: FontWeight.w600,
                      color: ink,
                    ),
                  ),
                ] else if (ready) ...<Widget>[
                  Row(
                    children: <Widget>[
                      Icon(
                        Icons.check_circle_rounded,
                        size: 18,
                        color: dark
                            ? const Color(0xFF9BB783)
                            : const Color(0xFF5C7A4A),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          l.voiceModelSize(
                            VoiceModel.megabytes(_bytes),
                          ),
                          style: appText(size: 13, color: dim),
                        ),
                      ),
                      TextButton(
                        onPressed: () async {
                          await VoiceModel.instance.delete();
                          await Voice.instance.reload();
                          await _refresh();
                          if (mounted) setState(() {});
                        },
                        child: Text(
                          l.voiceModelDelete,
                          style: appText(
                            size: 13,
                            weight: FontWeight.w600,
                            color: const Color(0xFFB4482F),
                          ),
                        ),
                      ),
                    ],
                  ),
                ] else ...<Widget>[
                  if (vm.error != null)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 12),
                      child: Text(
                        vm.error!,
                        textAlign: TextAlign.center,
                        style: appText(
                          size: 12.5,
                          color: const Color(0xFFB4482F),
                          height: 1.5,
                        ),
                      ),
                    ),
                  GestureDetector(
                    onTap: vm.configured ? _start : null,
                    child: Container(
                      height: 50,
                      decoration: BoxDecoration(
                        color: vm.configured
                            ? accent
                            : dim.withValues(alpha: 0.2),
                        borderRadius: BorderRadius.circular(999),
                      ),
                      child: Center(
                        child: Text(
                          vm.configured
                              ? l.voiceModelDownload
                              : l.voiceModelNotAvailable,
                          style: appText(
                            size: 14.5,
                            weight: FontWeight.w700,
                            color: vm.configured
                                ? (dark
                                      ? const Color(0xFF17150F)
                                      : Colors.white)
                                : ink,
                          ),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),
                  Text(
                    l.voiceModelNote,
                    textAlign: TextAlign.center,
                    style: appText(size: 11.5, color: dim, height: 1.5),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}
