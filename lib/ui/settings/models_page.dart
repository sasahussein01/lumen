import 'package:flutter/material.dart';
import 'package:liquid_glass_widgets/liquid_glass_widgets.dart';

import '../../core/l10n.dart';
import '../../core/theme.dart';
import '../../data/models.dart';
import '../../state/app_state.dart';
import '../widgets/common.dart';
import '../widgets/glass_text_button.dart';
import 'settings_page.dart';

class ModelsPage extends StatelessWidget {
  const ModelsPage({super.key, required this.state});

  final AppState state;

  @override
  Widget build(BuildContext context) {
    final L10n l = L10nScope.of(context);
    final ColorScheme scheme = Theme.of(context).colorScheme;
    return AnimatedBuilder(
      animation: state,
      builder: (BuildContext context, Widget? child) {
        final Color accent = accentColorOf(
          state.settings.accent,
          dark: Theme.of(context).brightness == Brightness.dark,
        );
        return SettingsScaffold(
          title: l.models,
          accent: accent,
          actions: <Widget>[
            GlassIconButton(
              icon: const Icon(Icons.add_rounded, size: 20),
              onPressed: () => Navigator.of(context).push<void>(
                GlassPageRoute(
                  builder: (BuildContext context) =>
                      ProviderEditPage(state: state),
                ),
              ),
              buttonSize: GlassButtonSize.small,
              semanticLabel: l.addProvider,
            ),
          ],
          children: <Widget>[
            SectionLabel(text: l.providers),
            if (state.providers.isEmpty)
              Padding(
                padding: const EdgeInsets.all(16),
                child: Text(
                  l.providersEmpty,
                  style: appText(color: scheme.onSurface),
                ),
              )
            else
              GlassGroupedSection(
                surfaceStyle: GlassSurfaceStyle.solid,
                children: state.providers.map((ProviderConfig provider) {
                  final bool isDefault =
                      provider.id == state.settings.providerId;
                  return GlassListTile(
                    leading: Icon(
                      provider.isFreeAi
                          ? Icons.bolt_rounded
                          : Icons.cloud_outlined,
                      size: 20,
                      color: accent,
                    ),
                    title: Text(
                      provider.name,
                      style: appText(
                        size: 15,
                        weight: FontWeight.w500,
                        color: scheme.onSurface,
                      ),
                    ),
                    subtitle: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        Text(
                          '\u2066${provider.model.isEmpty ? l.selectModel : provider.model}\u2069'
                          '${isDefault ? '  ·  ${l.builtIn}' : ''}',
                          style: appText(
                            size: 12.5,
                            color: scheme.onSurface.withValues(alpha: 0.5),
                          ),
                        ),
                        const SizedBox(height: 3),
                        Text(
                          <String>[
                            provider.isFreeAi
                                ? l.noKeyNeeded
                                : (provider.apiKey.isEmpty
                                      ? l.keyMissing
                                      : l.keySaved),
                            if (provider.models.isNotEmpty)
                              l.modelsCount(provider.models.length),
                          ].join('  ·  '),
                          style: appText(
                            size: 11.5,
                            color: scheme.onSurface.withValues(alpha: 0.34),
                          ),
                        ),
                      ],
                    ),
                    trailing: CupertinoChevron(
                      color: scheme.onSurface.withValues(alpha: 0.3),
                    ),
                    onTap: () => Navigator.of(context).push<void>(
                      GlassPageRoute(
                        builder: (BuildContext context) =>
                            ProviderEditPage(state: state, provider: provider),
                      ),
                    ),
                  );
                }).toList(),
              ),
            const SizedBox(height: 10),
            GlassGroupedSection(
              surfaceStyle: GlassSurfaceStyle.solid,
              children: <Widget>[
                GlassListTile(
                  leading: Icon(Icons.add_rounded, size: 20, color: accent),
                  title: Text(
                    l.addProvider,
                    style: appText(
                      size: 15,
                      weight: FontWeight.w500,
                      color: scheme.onSurface,
                    ),
                  ),
                  subtitle: Text(
                    l.openAiCompatible,
                    style: appText(
                      size: 12.5,
                      color: scheme.onSurface.withValues(alpha: 0.4),
                    ),
                  ),
                  onTap: () => Navigator.of(context).push<void>(
                    GlassPageRoute(
                      builder: (BuildContext context) =>
                          ProviderEditPage(state: state),
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 18),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 6),
              child: Text(
                l.replyLanguageNote,
                style: appText(
                  size: 12.5,
                  color: scheme.onSurface.withValues(alpha: 0.45),
                ),
              ),
            ),
          ],
        );
      },
    );
  }
}

class ProviderEditPage extends StatefulWidget {
  const ProviderEditPage({super.key, required this.state, this.provider});

  final AppState state;
  final ProviderConfig? provider;

  @override
  State<ProviderEditPage> createState() => _ProviderEditPageState();
}

class _ProviderEditPageState extends State<ProviderEditPage> {
  late final TextEditingController _name = TextEditingController(
    text: widget.provider?.name ?? '',
  );
  late final TextEditingController _base = TextEditingController(
    text: widget.provider?.baseUrl ?? 'https://api.openai.com/v1',
  );
  late final TextEditingController _key = TextEditingController(
    text: widget.provider?.apiKey ?? '',
  );
  late final TextEditingController _model = TextEditingController(
    text: widget.provider?.model ?? '',
  );
  List<String> _models = <String>[];
  String? _status;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    _models = List<String>.of(widget.provider?.models ?? const <String>[]);
  }

  @override
  void dispose() {
    _name.dispose();
    _base.dispose();
    _key.dispose();
    _model.dispose();
    super.dispose();
  }

  ProviderConfig get _draft => ProviderConfig(
    id: widget.provider?.id ?? newId(),
    kind: widget.provider?.kind ?? 'openai',
    name: _name.text.trim().isEmpty ? 'Provider' : _name.text.trim(),
    baseUrl: _base.text.trim(),
    apiKey: _key.text.trim(),
    model: _model.text.trim(),
    models: _models,
  );

  Future<void> _fetch() async {
    setState(() {
      _busy = true;
      _status = null;
    });
    try {
      final List<String> models = await widget.state.client.listModels(_draft);
      if (!mounted) return;
      setState(() {
        _models = models;
        _status = models.isEmpty
            ? L10nScope.of(context).testFailed
            : L10nScope.of(context).modelsCount(models.length);
        _busy = false;
        if (_model.text.trim().isEmpty && models.isNotEmpty) {
          _model.text = models.first;
        }
      });
    } catch (e) {
      debugPrint('model list failed: $e');
      if (!mounted) return;
      setState(() {
        _status = L10nScope.of(context).modelsLoadFailed;
        _busy = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final L10n l = L10nScope.of(context);
    final ColorScheme scheme = Theme.of(context).colorScheme;
    final Color accent = accentColorOf(
      widget.state.settings.accent,
      dark: Theme.of(context).brightness == Brightness.dark,
    );
    final bool isFree = widget.provider?.isFreeAi ?? false;

    Widget field(
      String label,
      TextEditingController controller, {
      String? hint,
      bool obscure = false,
      int lines = 1,
    }) {
      return Padding(
        padding: const EdgeInsets.only(bottom: 14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Padding(
              padding: const EdgeInsets.only(left: 4, bottom: 6),
              child: Text(
                label,
                style: appText(
                  size: 12,
                  weight: FontWeight.w600,
                  color: scheme.onSurface.withValues(alpha: 0.55),
                ),
              ),
            ),
            GlassTextField(
              controller: controller,
              placeholder: hint,
              maxLines: lines,
              obscureText: obscure,
              surfaceStyle: GlassSurfaceStyle.solid,
            ),
          ],
        ),
      );
    }

    // The scaffold does not pad its children, so the page does: fields that
    // run to the screen edge read as clipped rather than deliberate.
    return SettingsScaffold(
      title: widget.provider == null ? l.addProvider : l.editProvider,
      accent: accent,
      children: <Widget>[
        Padding(
          padding: const EdgeInsets.fromLTRB(18, 10, 18, 0),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              field(l.providerName, _name, hint: 'Provider'),
              if (!isFree) ...<Widget>[
                field(l.baseUrl, _base, hint: 'https://api.openai.com/v1'),
                field(l.apiKey, _key, hint: l.apiKeyHint, obscure: true),
              ],
              field(l.model, _model, hint: 'gpt-4o-mini'),
              Row(
                children: <Widget>[
                  Expanded(
                    child: GlassTextButton(
                      icon: const Icon(Icons.download_rounded),
                      label: l.fetchModels,
                      onTap: _busy ? () {} : _fetch,
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: GlassTextButton(
                      icon: const Icon(Icons.check_rounded),
                      label: l.save,
                      prominent: true,
                      tintColor: accent,
                      onTap: () async {
                        final ProviderConfig draft = _draft;
                        await widget.state.upsertProvider(draft);
                        await widget.state.updateSettings(
                          widget.state.settings.copyWith(
                            providerId: draft.id,
                            model: draft.model,
                          ),
                        );
                        if (context.mounted) Navigator.of(context).pop();
                      },
                    ),
                  ),
                ],
              ),
              if (_status != null)
                Padding(
                  padding: const EdgeInsets.only(top: 14),
                  child: Text(
                    _status!,
                    style: appText(
                      size: 12.5,
                      color: scheme.onSurface.withValues(alpha: 0.6),
                    ),
                  ),
                ),
              if (_models.isNotEmpty) ...<Widget>[
                const SizedBox(height: 18),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: _models.take(24).map((String m) {
                    return GlassTextButton(
                      icon: const Icon(Icons.memory_rounded),
                      label: m,
                      mini: true,
                      onTap: () => setState(() => _model.text = m),
                    );
                  }).toList(),
                ),
              ],
              if (widget.provider != null && !isFree) ...<Widget>[
                const SizedBox(height: 26),
                Align(
                  alignment: AlignmentDirectional.centerStart,
                  child: GlassTextButton(
                    icon: Icon(
                      Icons.delete_outline_rounded,
                      color: scheme.error,
                    ),
                    label: l.delete,
                    foreground: scheme.error,
                    onTap: () async {
                      await widget.state.removeProvider(widget.provider!.id);
                      if (context.mounted) Navigator.of(context).pop();
                    },
                  ),
                ),
              ],
            ],
          ),
        ),
      ],
    );
  }
}
