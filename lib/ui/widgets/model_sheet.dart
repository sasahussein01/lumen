import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../core/l10n.dart';
import '../../core/theme.dart';
import '../../data/models.dart';
import '../../state/app_state.dart';

/// The model sheet: every model the app can actually reach, what each one is
/// good for, and which one is in use. Picking a row switches the provider and
/// the model for real, and the pill in the field follows.
class ModelSheet extends StatelessWidget {
  const ModelSheet({super.key, required this.state, this.conversation});

  final AppState state;
  final Conversation? conversation;

  static Future<void> show(
    BuildContext context,
    AppState state, {
    Conversation? conversation,
  }) {
    // Reduce Motion: open with no slide when the platform asks for less motion.
    final bool reduce = MediaQuery.disableAnimationsOf(context);
    return showModalBottomSheet<void>(
      context: context,
      backgroundColor: Colors.transparent,
      isScrollControlled: true,
      sheetAnimationStyle: reduce ? AnimationStyle.noAnimation : null,
      builder: (BuildContext context) =>
          ModelSheet(state: state, conversation: conversation),
    );
  }

  static String descriptionFor(String model) {
    switch (model) {
      case 'resp_gpt-6-luna-lab':
        return 'الأقوى في المهام الصعبة و الردود الطويلة';
      case 'gemini-3-flash-lab':
        return 'سريع و خفيف للمهام اليومية';
      case 'gpt-4o-mini-lab':
        return 'أسرع رد و أخف على النت';
      case 'resp_gpt-5.1-chat':
        return 'متوازن للمحادثات الطويلة';
      case 'qwen7b':
        return 'مجاني و سريع، مناسب للسؤال و الجواب';
      case 'qwen-coder':
        return 'الأفضل للكود و الأخطاء البرمجية';
      default:
        return 'موديل من المزوّد الحالي';
    }
  }

  static String? badgeFor(ProviderConfig provider, String model) {
    if (provider.isFlorate) {
      return model == 'resp_gpt-6-luna-lab' ? 'جديد' : null;
    }
    if (provider.isFreeAi) return 'مجاني';
    return null;
  }

  @override
  Widget build(BuildContext context) {
    final L10n l = L10nScope.of(context);
    final bool dark = Theme.of(context).brightness == Brightness.dark;
    final Color card = dark ? Palette.surface : Palette.surfaceLight;
    final Color ink = dark ? Palette.text : Palette.textLight;
    final Color dim = dark ? Palette.textDim : Palette.textDimLight;
    final Color accent = accentColorOf(state.settings.accent, dark: dark);
    final double maxHeight = MediaQuery.sizeOf(context).height * 0.8;
    final String activeProvider = state.activeProvider.id;
    final String activeModel = conversation == null
        ? state.settings.model.isEmpty
              ? state.activeProvider.model
              : state.settings.model
        : (conversation!.model.isEmpty
              ? state.activeProvider.model
              : conversation!.model);

    final List<({ProviderConfig provider, String model})> rows =
        <({ProviderConfig provider, String model})>[];
    for (final ProviderConfig p in state.providers) {
      for (final String m
          in (p.models.isEmpty ? <String>[p.model] : p.models)) {
        if (m.isEmpty) continue;
        rows.add((provider: p, model: m));
      }
    }

    // A Material ancestor, or every Text in here falls back to Flutter's
    // red on yellow debug style.
    return Material(
      type: MaterialType.transparency,
      child: DefaultTextStyle(
        style: appText(
          size: 15,
          color: dark ? Palette.text : Palette.textLight,
        ),
        child: ConstrainedBox(
          constraints: BoxConstraints(maxHeight: maxHeight),
          child: Container(
            decoration: BoxDecoration(
              color: dark ? const Color(0xFF171614) : const Color(0xFFF7F6F2),
              borderRadius: const BorderRadius.vertical(
                top: Radius.circular(28),
              ),
            ),
            child: SafeArea(
              top: false,
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(16, 10, 16, 18),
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
                    const SizedBox(height: 14),
                    Row(
                      children: <Widget>[
                        Expanded(
                          child: Text(
                            l.selectModel,
                            style: appSerif(size: 19, color: ink),
                            textAlign: TextAlign.center,
                          ),
                        ),
                        GestureDetector(
                          onTap: () => Navigator.of(context).pop(),
                          child: Container(
                            width: 32,
                            height: 32,
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              color: dim.withValues(alpha: 0.12),
                            ),
                            child: Icon(
                              Icons.close_rounded,
                              size: 18,
                              color: ink,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 16),
                    Container(
                      decoration: BoxDecoration(
                        color: card,
                        borderRadius: BorderRadius.circular(20),
                      ),
                      clipBehavior: Clip.antiAlias,
                      child: Column(
                        children: <Widget>[
                          for (int i = 0; i < rows.length; i++) ...<Widget>[
                            if (i > 0)
                              Divider(
                                height: 1,
                                indent: 16,
                                endIndent: 16,
                                color: dim.withValues(alpha: 0.12),
                              ),
                            _ModelRow(
                              name: rows[i].model,
                              description: descriptionFor(rows[i].model),
                              badge: badgeFor(rows[i].provider, rows[i].model),
                              selected:
                                  rows[i].provider.id == activeProvider &&
                                  rows[i].model == activeModel,
                              ink: ink,
                              dim: dim,
                              accent: accent,
                              onTap: () async {
                                HapticFeedback.selectionClick();
                                if (conversation != null) {
                                  conversation!.model = rows[i].model;
                                  conversation!.providerId =
                                      rows[i].provider.id;
                                  await state.saveConversation(conversation!);
                                }
                                await state.updateSettings(
                                  state.settings.copyWith(
                                    providerId: rows[i].provider.id,
                                    model: rows[i].model,
                                  ),
                                );
                                if (context.mounted) {
                                  Navigator.of(context).pop();
                                }
                              },
                            ),
                          ],
                        ],
                      ),
                    ),
                    const SizedBox(height: 12),
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 4),
                      child: Text(
                        l.modelSheetNote,
                        style: appText(size: 12.5, color: dim, height: 1.5),
                      ),
                    ),
                    const SizedBox(height: 14),
                    Container(
                      decoration: BoxDecoration(
                        color: card,
                        borderRadius: BorderRadius.circular(20),
                      ),
                      clipBehavior: Clip.antiAlias,
                      child: Column(
                        children: <Widget>[
                          _PlainRow(
                            label: l.effort,
                            value: l.measured(
                              state.settings.temperature.toStringAsFixed(1),
                            ),
                            ink: ink,
                            dim: dim,
                          ),
                          Divider(
                            height: 1,
                            indent: 16,
                            endIndent: 16,
                            color: dim.withValues(alpha: 0.12),
                          ),
                          _PlainRow(
                            label: l.moreModels,
                            ink: ink,
                            dim: dim,
                            showChevron: true,
                            onTap: () {
                              Navigator.of(context).pop();
                              Navigator.of(context).push<void>(
                                MaterialPageRoute<void>(
                                  builder: (BuildContext context) =>
                                      const SizedBox.shrink(),
                                ),
                              );
                            },
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _ModelRow extends StatelessWidget {
  const _ModelRow({
    required this.name,
    required this.description,
    required this.selected,
    required this.ink,
    required this.dim,
    required this.accent,
    required this.onTap,
    this.badge,
  });

  final String name;
  final String description;
  final String? badge;
  final bool selected;
  final Color ink;
  final Color dim;
  final Color accent;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(14, 14, 14, 14),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            SizedBox(
              width: 22,
              child: selected
                  ? Icon(Icons.check_rounded, size: 19, color: accent)
                  : null,
            ),
            const SizedBox(width: 6),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Row(
                    children: <Widget>[
                      Flexible(
                        child: Text(
                          name,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: appText(
                            size: 15.5,
                            weight: FontWeight.w600,
                            color: ink,
                          ),
                        ),
                      ),
                      if (badge != null) ...<Widget>[
                        const SizedBox(width: 8),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 7,
                            vertical: 2,
                          ),
                          decoration: BoxDecoration(
                            color: accent.withValues(alpha: 0.14),
                            borderRadius: BorderRadius.circular(7),
                          ),
                          child: Text(
                            badge!,
                            style: appText(
                              size: 10.5,
                              weight: FontWeight.w600,
                              color: accent,
                            ),
                          ),
                        ),
                      ],
                    ],
                  ),
                  const SizedBox(height: 3),
                  Text(
                    description,
                    style: appText(size: 12.5, color: dim, height: 1.4),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _PlainRow extends StatelessWidget {
  const _PlainRow({
    required this.label,
    required this.ink,
    required this.dim,
    this.value,
    this.onTap,
    this.showChevron = false,
  });

  final String label;
  final Color ink;
  final Color dim;
  final String? value;
  final VoidCallback? onTap;
  final bool showChevron;

  @override
  Widget build(BuildContext context) {
    final bool rtl = Directionality.of(context) == TextDirection.rtl;
    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 15),
        child: Row(
          children: <Widget>[
            if (showChevron)
              Icon(
                rtl ? Icons.chevron_right_rounded : Icons.chevron_left_rounded,
                size: 19,
                color: dim,
              ),
            if (showChevron) const SizedBox(width: 6),
            Expanded(
              child: Text(label, style: appText(size: 15, color: ink)),
            ),
            if (value != null)
              Text(value!, style: appText(size: 13.5, color: dim)),
          ],
        ),
      ),
    );
  }
}
