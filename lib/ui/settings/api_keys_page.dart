import 'package:flutter/material.dart';

import '../../core/app_settings.dart';
import '../../core/l10n.dart';
import '../../core/theme.dart';
import '../../data/api_keys.dart';
import '../../state/app_state.dart';

/// The keys the agent picked up while working on a site. He sees the site, what
/// it is for, and the last four characters; never the key itself, and he can
/// delete any of them. A Gemini-shaped key can be plugged into Lumen in a tap.
class ApiKeysPage extends StatefulWidget {
  const ApiKeysPage({super.key, required this.state});

  final AppState state;

  @override
  State<ApiKeysPage> createState() => _ApiKeysPageState();
}

class _ApiKeysPageState extends State<ApiKeysPage> {
  List<ApiKeyEntry> _keys = <ApiKeyEntry>[];
  bool _loading = true;
  String? _used;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final List<ApiKeyEntry> list = await ApiKeys.instance.list();
    if (!mounted) return;
    setState(() {
      _keys = list;
      _loading = false;
    });
  }

  Future<void> _use(ApiKeyEntry entry) async {
    await widget.state.useApiKeyForGemini(entry.key);
    if (!mounted) return;
    setState(() => _used = entry.host);
  }

  /// Pasting his own key, for the day the build stops carrying one.
  Future<void> _add() async {
    final TextEditingController field = TextEditingController();
    final String? saved = await showDialog<String>(
      context: context,
      builder: (BuildContext context) {
        final bool dark = Theme.of(context).brightness == Brightness.dark;
        return AlertDialog(
          backgroundColor: dark ? Palette.surface : Palette.surfaceLight,
          title: Text(
            L10nScope.of(context).apiKeysAddTitle,
            style: appText(
              size: 15.5,
              weight: FontWeight.w700,
              color: dark ? Palette.text : Palette.textLight,
            ),
          ),
          content: TextField(
            controller: field,
            textDirection: TextDirection.ltr,
            obscureText: true,
            autofocus: true,
            decoration: InputDecoration(
              labelText: L10nScope.of(context).apiKeysField,
            ),
          ),
          actions: <Widget>[
            TextButton(
              onPressed: () => Navigator.of(context).pop(),
              child: Text(L10nScope.of(context).cancel),
            ),
            TextButton(
              onPressed: () =>
                  Navigator.of(context).pop(field.text.trim()),
              child: Text(L10nScope.of(context).save),
            ),
          ],
        );
      },
    );
    field.dispose();
    if (saved == null || saved.isEmpty) return;
    final String host = saved.startsWith('AIza') ? 'aistudio.google.com' : 'other';
    await ApiKeys.instance.save(
      host: host,
      key: saved,
      label: saved.startsWith('AIza') ? 'Gemini' : '',
    );
    await _load();
  }

  Future<void> _delete(ApiKeyEntry entry) async {
    await ApiKeys.instance.remove(entry.host);
    await _load();
  }

  @override
  Widget build(BuildContext context) {
    final L10n l = L10nScope.of(context);
    final bool dark = Theme.of(context).brightness == Brightness.dark;
    final Color ink = dark ? Palette.text : Palette.textLight;
    final Color dim = dark ? Palette.textDim : Palette.textDimLight;
    final Color accent = accentColorOf(AccentChoice.sand, dark: dark);

    return Scaffold(
      backgroundColor: dark ? Palette.bg : const Color(0xFFF4F3EE),
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        title: Text(
          l.apiKeysTitle,
          style: appText(size: 17, weight: FontWeight.w700, color: ink),
        ),
        actions: <Widget>[
          IconButton(
            onPressed: _add,
            tooltip: l.apiKeysAdd,
            icon: Icon(Icons.add_rounded, size: 22, color: accent),
          ),
        ],
      ),
      body: SafeArea(
        top: false,
        child: Column(
          children: <Widget>[
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 4, 16, 12),
              child: Text(
                l.apiKeysBody,
                style: appText(size: 12.5, color: dim, height: 1.55),
              ),
            ),
            if (_loading)
              Padding(
                padding: const EdgeInsets.only(top: 24),
                child: SizedBox(
                  width: 18,
                  height: 18,
                  child: CircularProgressIndicator(
                    strokeWidth: 2,
                    color: accent,
                  ),
                ),
              )
            else if (_keys.isEmpty)
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 24, 16, 0),
                child: Text(
                  l.apiKeysEmpty,
                  style: appText(size: 13, color: dim, height: 1.5),
                ),
              )
            else
              Expanded(
                child: ListView.separated(
                  padding: const EdgeInsets.fromLTRB(12, 0, 12, 24),
                  itemCount: _keys.length,
                  separatorBuilder: (BuildContext context, int i) =>
                      const SizedBox(height: 8),
                  itemBuilder: (BuildContext context, int i) {
                    final ApiKeyEntry one = _keys[i];
                    final bool used = _used == one.host;
                    return Container(
                      padding: const EdgeInsets.fromLTRB(14, 12, 8, 12),
                      decoration: BoxDecoration(
                        color: dark ? Palette.surface : Palette.surfaceLight,
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(
                          color: dark ? Palette.stroke : const Color(0x11000000),
                        ),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: <Widget>[
                          Row(
                            children: <Widget>[
                              Container(
                                width: 34,
                                height: 34,
                                decoration: BoxDecoration(
                                  color: accent.withValues(alpha: 0.10),
                                  borderRadius: BorderRadius.circular(10),
                                ),
                                child: Icon(
                                  Icons.vpn_key_outlined,
                                  size: 17,
                                  color: accent,
                                ),
                              ),
                              const SizedBox(width: 10),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment:
                                      CrossAxisAlignment.start,
                                  children: <Widget>[
                                    Text(
                                      one.host,
                                      textDirection: TextDirection.ltr,
                                      style: appText(
                                        size: 13.5,
                                        weight: FontWeight.w600,
                                        color: ink,
                                      ),
                                    ),
                                    Text(
                                      one.label.isEmpty
                                          ? one.masked
                                          : '${one.label} · ${one.masked}',
                                      textDirection: TextDirection.ltr,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: appText(size: 11.5, color: dim),
                                    ),
                                  ],
                                ),
                              ),
                              IconButton(
                                onPressed: () => _delete(one),
                                tooltip: l.apiKeysDelete,
                                icon: Icon(
                                  Icons.close_rounded,
                                  size: 18,
                                  color: dim,
                                ),
                              ),
                            ],
                          ),
                          if (one.looksLikeGemini)
                            Padding(
                              padding: const EdgeInsets.only(top: 6, right: 6),
                              child: Align(
                                alignment: AlignmentDirectional.centerStart,
                                child: TextButton.icon(
                                  onPressed: used ? null : () => _use(one),
                                  icon: Icon(
                                    used
                                        ? Icons.check_rounded
                                        : Icons.bolt_rounded,
                                    size: 15,
                                    color: accent,
                                  ),
                                  label: Text(
                                    used ? l.apiKeysInUse : l.apiKeysUse,
                                    style: appText(
                                      size: 12,
                                      weight: FontWeight.w600,
                                      color: accent,
                                    ),
                                  ),
                                  style: TextButton.styleFrom(
                                    minimumSize: const Size(0, 30),
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 8,
                                    ),
                                    tapTargetSize:
                                        MaterialTapTargetSize.shrinkWrap,
                                  ),
                                ),
                              ),
                            ),
                        ],
                      ),
                    );
                  },
                ),
              ),
          ],
        ),
      ),
    );
  }
}
