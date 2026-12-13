import 'package:flutter/material.dart';
import 'package:liquid_glass_widgets/liquid_glass_widgets.dart';

import '../../core/l10n.dart';
import '../../core/theme.dart';
import '../../data/models.dart';
import '../../state/app_state.dart';

Future<void> openModelPicker(
  BuildContext context,
  AppState state, {
  Conversation? conversation,
}) {
  return GlassModalSheet.show<void>(
    context: context,
    surfaceStyle: GlassSurfaceStyle.solid,
    builder: (BuildContext sheetContext) =>
        _ModelSheet(state: state, conversation: conversation),
  );
}

class _ModelSheet extends StatefulWidget {
  const _ModelSheet({required this.state, this.conversation});

  final AppState state;
  final Conversation? conversation;

  @override
  State<_ModelSheet> createState() => _ModelSheetState();
}

class _ModelSheetState extends State<_ModelSheet> {
  late String _providerId = widget.conversation?.providerId.isNotEmpty == true
      ? widget.conversation!.providerId
      : widget.state.settings.providerId;
  List<String> _models = <String>[];
  bool _loading = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    final ProviderConfig? provider = widget.state.providerById(_providerId);
    _models = List<String>.of(provider?.models ?? const <String>[]);
    if (_models.isEmpty) _load();
  }

  Future<void> _load() async {
    final ProviderConfig? provider = widget.state.providerById(_providerId);
    if (provider == null) return;
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final List<String> models = await widget.state.client.listModels(
        provider,
      );
      if (!mounted) return;
      setState(() {
        _models = models;
        _loading = false;
      });
      await widget.state.upsertProvider(provider.copyWith(models: models));
    } catch (e) {
      debugPrint('model list failed: $e');
      if (!mounted) return;
      setState(() {
        _error = L10nScope.of(context).modelsLoadFailed;
        _loading = false;
      });
    }
  }

  Future<void> _select(String model) async {
    await widget.state.updateSettings(
      widget.state.settings.copyWith(providerId: _providerId, model: model),
    );
    final Conversation? conv = widget.conversation;
    if (conv != null) {
      conv.providerId = _providerId;
      conv.model = model;
      await widget.state.saveConversation(conv);
    }
    if (mounted) Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final L10n l = L10nScope.of(context);
    final ColorScheme scheme = Theme.of(context).colorScheme;
    final Color accent = accentColorOf(
      widget.state.settings.accent,
      dark: Theme.of(context).brightness == Brightness.dark,
    );
    final String currentModel = widget.conversation?.model.isNotEmpty == true
        ? widget.conversation!.model
        : widget.state.settings.model;

    return SafeArea(
      child: ListView(
        padding: const EdgeInsets.fromLTRB(20, 26, 20, 24),
        shrinkWrap: true,
        children: <Widget>[
          Row(
            children: <Widget>[
              Expanded(
                child: Text(
                  l.selectModel,
                  style: appText(
                    size: 19,
                    weight: FontWeight.w700,
                    color: scheme.onSurface,
                  ),
                ),
              ),
              GlassIconButton(
                icon: const Icon(Icons.refresh_rounded, size: 18),
                onPressed: _loading ? null : _load,
                buttonSize: GlassButtonSize.small,
                semanticLabel: l.fetchModels,
              ),
            ],
          ),
          const SizedBox(height: 14),
          Text(
            l.providers,
            style: appText(
              size: 12,
              weight: FontWeight.w600,
              color: scheme.onSurface.withValues(alpha: 0.45),
            ),
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: widget.state.providers.map((ProviderConfig provider) {
              final bool selected = provider.id == _providerId;
              return GlassButton(
                icon: Icon(
                  provider.isFreeAi ? Icons.bolt_rounded : Icons.cloud_outlined,
                  size: 15,
                  color: selected
                      ? accent
                      : scheme.onSurface.withValues(alpha: 0.6),
                ),
                label: provider.name,
                size: GlassButtonSize.small,
                style: selected
                    ? GlassButtonStyle.prominent
                    : GlassButtonStyle.filled,
                surfaceStyle: GlassSurfaceStyle.solid,
                tintColor: selected ? accent : null,
                onTap: () {
                  setState(() {
                    _providerId = provider.id;
                    _models = List<String>.of(provider.models);
                  });
                  if (_models.isEmpty) _load();
                },
              );
            }).toList(),
          ),
          const SizedBox(height: 18),
          Text(
            l.models,
            style: appText(
              size: 12,
              weight: FontWeight.w600,
              color: scheme.onSurface.withValues(alpha: 0.45),
            ),
          ),
          const SizedBox(height: 6),
          if (_loading)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 18),
              child: Center(
                child: SizedBox(
                  width: 22,
                  height: 22,
                  child: CircularProgressIndicator(
                    strokeWidth: 2.4,
                    color: accent,
                  ),
                ),
              ),
            ),
          if (_error != null)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 10),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Text(
                    _error!,
                    style: appText(
                      size: 12.5,
                      color: scheme.onSurface.withValues(alpha: 0.65),
                    ),
                  ),
                  const SizedBox(height: 8),
                  GlassButton(
                    icon: const Icon(Icons.refresh_rounded, size: 15),
                    label: l.retry,
                    size: GlassButtonSize.mini,
                    surfaceStyle: GlassSurfaceStyle.solid,
                    onTap: _loading ? () {} : _load,
                  ),
                ],
              ),
            ),
          ..._models.map((String model) {
            final bool selected =
                model == currentModel &&
                _providerId == widget.state.settings.providerId;
            return InkWell(
              onTap: () => _select(model),
              borderRadius: BorderRadius.circular(14),
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  vertical: 12,
                  horizontal: 6,
                ),
                child: Row(
                  children: <Widget>[
                    Expanded(
                      child: Text(
                        model,
                        style: appText(
                          size: 15,
                          weight: selected ? FontWeight.w600 : FontWeight.w400,
                          color: scheme.onSurface,
                        ),
                      ),
                    ),
                    if (selected)
                      Icon(Icons.check_rounded, size: 18, color: accent),
                  ],
                ),
              ),
            );
          }),
        ],
      ),
    );
  }
}

Future<void> openPromptSheet(
  BuildContext context,
  AppState state,
  Conversation conversation,
) {
  return GlassModalSheet.show<void>(
    context: context,
    surfaceStyle: GlassSurfaceStyle.solid,
    builder: (BuildContext sheetContext) =>
        _PromptSheet(state: state, conversation: conversation),
  );
}

class _PromptSheet extends StatefulWidget {
  const _PromptSheet({required this.state, required this.conversation});

  final AppState state;
  final Conversation conversation;

  @override
  State<_PromptSheet> createState() => _PromptSheetState();
}

class _PromptSheetState extends State<_PromptSheet> {
  late final TextEditingController _controller = TextEditingController(
    text: widget.conversation.systemPrompt,
  );

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final L10n l = L10nScope.of(context);
    final ColorScheme scheme = Theme.of(context).colorScheme;
    final Color accent = accentColorOf(
      widget.state.settings.accent,
      dark: Theme.of(context).brightness == Brightness.dark,
    );
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 26, 20, 20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            Text(
              l.systemPrompt,
              style: appText(
                size: 19,
                weight: FontWeight.w700,
                color: scheme.onSurface,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              l.systemPromptHint,
              style: appText(
                size: 12.5,
                color: scheme.onSurface.withValues(alpha: 0.5),
              ),
            ),
            const SizedBox(height: 14),
            GlassTextArea(
              controller: _controller,
              minLines: 5,
              maxLines: 9,
              placeholder: l.systemPromptHint,
              surfaceStyle: GlassSurfaceStyle.solid,
            ),
            const SizedBox(height: 16),
            GlassButton(
              icon: Icon(Icons.check_rounded, size: 18, color: scheme.surface),
              label: l.save,
              style: GlassButtonStyle.prominent,
              tintColor: accent,
              onTap: () async {
                widget.conversation.systemPrompt = _controller.text.trim();
                await widget.state.saveConversation(widget.conversation);
                if (context.mounted) Navigator.of(context).pop();
              },
            ),
          ],
        ),
      ),
    );
  }
}
