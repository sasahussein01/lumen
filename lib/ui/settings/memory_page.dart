import 'package:flutter/material.dart';

import '../../core/app_settings.dart';
import '../../core/l10n.dart';
import '../../core/theme.dart';
import '../../data/memory_store.dart';

/// What Lumen remembers about him. Every line is his to read and to delete;
/// nothing here is hidden from him, because a friend who keeps notes about you
/// should be able to show you the notes.
class MemoryPage extends StatefulWidget {
  const MemoryPage({super.key});

  @override
  State<MemoryPage> createState() => _MemoryPageState();
}

class _MemoryPageState extends State<MemoryPage> {
  final TextEditingController _controller = TextEditingController();

  @override
  void initState() {
    super.initState();
    MemoryStore.instance.load().then((_) {
      if (mounted) setState(() {});
    });
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Future<void> _add() async {
    final String text = _controller.text.trim();
    if (text.isEmpty) return;
    await MemoryStore.instance.add(text);
    _controller.clear();
    if (mounted) setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final L10n l = L10nScope.of(context);
    final bool dark = Theme.of(context).brightness == Brightness.dark;
    final Color ink = dark ? Palette.text : Palette.textLight;
    final Color dim = dark ? Palette.textDim : Palette.textDimLight;
    final Color accent = accentColorOf(AccentChoice.sand, dark: dark);
    final List<MemoryNote> notes = MemoryStore.instance.notes;

    return Scaffold(
      backgroundColor: dark ? Palette.bg : const Color(0xFFF4F3EE),
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        title: Text(
          l.memoryTitle,
          style: appText(size: 17, weight: FontWeight.w700, color: ink),
        ),
      ),
      body: SafeArea(
        top: false,
        child: Column(
          children: <Widget>[
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
              child: Text(
                l.memoryBody,
                style: appText(size: 12.5, color: dim, height: 1.55),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
              child: Row(
                children: <Widget>[
                  Expanded(
                    child: TextField(
                      controller: _controller,
                      style: appText(size: 14, color: ink),
                      onSubmitted: (String _) => _add(),
                      decoration: InputDecoration(
                        hintText: l.memoryAddHint,
                        hintStyle: appText(size: 14, color: dim),
                        filled: true,
                        fillColor:
                            dark ? Palette.surface : Palette.surfaceLight,
                        contentPadding: const EdgeInsets.symmetric(
                          horizontal: 14,
                          vertical: 12,
                        ),
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(14),
                          borderSide: BorderSide.none,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  GestureDetector(
                    onTap: _add,
                    child: Container(
                      width: 46,
                      height: 46,
                      decoration: BoxDecoration(
                        color: accent,
                        shape: BoxShape.circle,
                      ),
                      child: const Icon(
                        Icons.add_rounded,
                        color: Colors.white,
                        size: 20,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            Expanded(
              child: notes.isEmpty
                  ? Center(
                      child: Text(
                        l.memoryEmpty,
                        style: appText(size: 13, color: dim),
                      ),
                    )
                  : ListView.separated(
                      padding: const EdgeInsets.fromLTRB(16, 4, 16, 20),
                      itemCount: notes.length,
                      separatorBuilder: (_, _) => const SizedBox(height: 8),
                      itemBuilder: (BuildContext context, int i) {
                        final MemoryNote n = notes[i];
                        return Container(
                          padding: const EdgeInsets.fromLTRB(14, 12, 6, 12),
                          decoration: BoxDecoration(
                            color:
                                dark ? Palette.surface : Palette.surfaceLight,
                            borderRadius: BorderRadius.circular(16),
                            border: Border.all(
                              color: dark
                                  ? Palette.stroke
                                  : const Color(0x11000000),
                            ),
                          ),
                          child: Row(
                            children: <Widget>[
                              Expanded(
                                child: Text(
                                  n.text,
                                  style: appText(
                                    size: 14,
                                    color: ink,
                                    height: 1.5,
                                  ),
                                ),
                              ),
                              IconButton(
                                onPressed: () async {
                                  await MemoryStore.instance.remove(n.id);
                                  if (mounted) setState(() {});
                                },
                                icon: Icon(
                                  Icons.close_rounded,
                                  size: 16,
                                  color: dim,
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
