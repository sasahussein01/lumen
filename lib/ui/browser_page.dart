import 'dart:async';
import 'package:flutter/material.dart';
import 'package:webview_flutter/webview_flutter.dart';

import '../core/app_settings.dart';
import '../core/l10n.dart';
import '../core/theme.dart';
import '../data/models.dart';
import '../data/web_reader.dart';
import '../state/app_state.dart';
import 'chat_page.dart';
import 'settings/logins_page.dart';

/// A browser inside Lumen. He can open anything, the model can read what is on
/// the page, and a login he saved fills with one tap. Payment pages are the one
/// thing this deliberately does not help with.
class BrowserPage extends StatefulWidget {
  const BrowserPage({super.key, this.startUrl = '', this.state});

  final String startUrl;

  /// Given when the browser is opened from a screen that knows the app state,
  /// which is what lets him hand the page to Lumen in one tap.
  final AppState? state;

  @override
  State<BrowserPage> createState() => _BrowserPageState();
}

class _BrowserPageState extends State<BrowserPage> {
  late final WebViewController _web = WebViewController()
    ..setJavaScriptMode(JavaScriptMode.unrestricted)
    ..setNavigationDelegate(
      NavigationDelegate(
        onPageFinished: (String url) => _capture(url),
        onUrlChange: (UrlChange change) {
          if (change.url != null) _capture(change.url!);
        },
      ),
    );

  final TextEditingController _url = TextEditingController();
  bool _loading = false;
  String _host = '';

  @override
  void initState() {
    super.initState();
    final String start = widget.startUrl.trim().isEmpty
        ? 'https://www.google.com'
        : widget.startUrl.trim();
    _url.text = start;
    _web.loadRequest(Uri.parse(_normalise(start)));
  }

  @override
  void dispose() {
    _url.dispose();
    super.dispose();
  }

  static String _normalise(String raw) {
    final String t = raw.trim();
    if (t.startsWith('http://') || t.startsWith('https://')) return t;
    if (t.contains('.') && !t.contains(' ')) return 'https://$t';
    return 'https://www.google.com/search?q=${Uri.encodeComponent(t)}';
  }

  Future<void> _capture(String url) async {
    String host = '';
    try {
      host = Uri.parse(url).host;
    } catch (_) {}
    try {
      final String title = (await _web.getTitle()) ?? '';
      final Object text = await _web.runJavaScriptReturningResult(
        '(function(){var b=document.body;if(!b)return "";'
        'var t=b.innerText||"";return t.replace(/\\s+/g," ").trim();})()',
      );
      final String cleaned = _unquote(text.toString());
      WebReader.instance
        ..url = url
        ..title = title
        ..text = cleaned;
    } catch (_) {}
    if (!mounted) return;
    setState(() {
      _host = host;
      _loading = false;
      _url.text = url;
    });
  }

  /// webview_flutter returns a JSON string for JS results, so the quotes have to
  /// come off before it is text again.
  static String _unquote(String raw) {
    String s = raw;
    if (s.length >= 2 && s.startsWith('"') && s.endsWith('"')) {
      s = s.substring(1, s.length - 1);
      s = s
          .replaceAll(r'\n', ' ')
          .replaceAll(r'\"', '"')
          .replaceAll(r'\\', '\\');
    }
    return s;
  }

  Future<void> _fill() async {
    final L10n l = L10nScope.of(context);
    if (_host.isEmpty) return;
    final SavedLogin? saved = await SavedLogins.instance.get(_host);
    if (saved == null) {
      if (!mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(l.browserNoLogin)));
      return;
    }
    final Object result = await _web.runJavaScriptReturningResult(
      SavedLogins.fillScript(saved),
    );
    if (!mounted) return;
    final String r = _unquote(result.toString());
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(r.contains('filled') ? l.browserFilled : l.browserNoFields)),
    );
  }

  Future<void> _saveLogin() async {
    final L10n l = L10nScope.of(context);
    if (_host.isEmpty) return;
    final TextEditingController user = TextEditingController();
    final TextEditingController pass = TextEditingController();
    final bool? ok = await showDialog<bool>(
      context: context,
      builder: (BuildContext context) {
        final bool dark = Theme.of(context).brightness == Brightness.dark;
        return AlertDialog(
          backgroundColor: dark ? Palette.surface : Palette.surfaceLight,
          title: Text(
            l.browserSaveTitle(_host),
            style: appText(
              size: 15.5,
              weight: FontWeight.w700,
              color: dark ? Palette.text : Palette.textLight,
            ),
          ),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              TextField(
                controller: user,
                textDirection: TextDirection.ltr,
                decoration: InputDecoration(labelText: l.browserUser),
              ),
              TextField(
                controller: pass,
                textDirection: TextDirection.ltr,
                obscureText: true,
                decoration: InputDecoration(labelText: l.browserPass),
              ),
            ],
          ),
          actions: <Widget>[
            TextButton(
              onPressed: () => Navigator.of(context).pop(false),
              child: Text(l.cancel),
            ),
            TextButton(
              onPressed: () => Navigator.of(context).pop(true),
              child: Text(l.save),
            ),
          ],
        );
      },
    );
    if (ok == true && user.text.trim().isNotEmpty) {
      await SavedLogins.instance.save(
        SavedLogin(
          host: _host,
          username: user.text.trim(),
          password: pass.text,
        ),
      );
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(l.browserSaved)));
      }
    }
    user.dispose();
    pass.dispose();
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
        titleSpacing: 0,
        title: Container(
          height: 40,
          padding: const EdgeInsets.symmetric(horizontal: 12),
          decoration: BoxDecoration(
            color: dark ? Palette.surface : Palette.surfaceLight,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(
              color: dark ? Palette.stroke : const Color(0x11000000),
            ),
          ),
          child: Row(
            children: <Widget>[
              Icon(Icons.lock_outline_rounded, size: 14, color: dim),
              const SizedBox(width: 6),
              Expanded(
                child: TextField(
                  controller: _url,
                  textDirection: TextDirection.ltr,
                  style: appText(size: 13, color: ink),
                  onSubmitted: (String v) {
                    setState(() => _loading = true);
                    _web.loadRequest(Uri.parse(_normalise(v)));
                  },
                  decoration: const InputDecoration.collapsed(hintText: ''),
                ),
              ),
            ],
          ),
        ),
        actions: <Widget>[
          IconButton(
            onPressed: _host.isEmpty ? null : _fill,
            icon: Icon(Icons.password_rounded, size: 20, color: accent),
            tooltip: l.browserFill,
          ),
          IconButton(
            onPressed: () => Navigator.of(context).push(
              MaterialPageRoute<void>(
                builder: (BuildContext _) => const LoginsPage(),
              ),
            ),
            icon: Icon(Icons.key_rounded, size: 20, color: dim),
            tooltip: l.browserLogins,
          ),
          IconButton(
            onPressed: _host.isEmpty ? null : _saveLogin,
            icon: Icon(Icons.save_outlined, size: 20, color: dim),
            tooltip: l.browserSave,
          ),
          const SizedBox(width: 4),
        ],
      ),
      body: Column(
        children: <Widget>[
          if (_loading) const LinearProgressIndicator(minHeight: 2),
          Expanded(
            child: WebViewWidget(controller: _web),
          ),
          BrowserControls(
            l: l,
            dark: dark,
            accent: accent,
            onBack: () => _web.goBack(),
            onForward: () => _web.goForward(),
            onReload: () => _web.reload(),
            onAsk: widget.state == null
                ? null
                : () {
                    final Conversation conv = widget.state!.createConversation();
                    conv.draft = l.browserAskDraft;
                    unawaited(widget.state!.saveConversation(conv));
                    Navigator.of(context).push<void>(
                      MaterialPageRoute<void>(
                        builder: (BuildContext _) => ChatPage(
                          state: widget.state!,
                          conversationId: conv.id,
                        ),
                      ),
                    );
                  },
          ),
        ],
      ),
    );
  }


}

/// The strip under the page: back, forward, reload, and the one button that
/// matters, handing this page to Lumen with a question about it. It takes
/// callbacks instead of a controller so a frame of it can be taken without a
/// real web engine underneath.
class BrowserControls extends StatelessWidget {
  const BrowserControls({
    super.key,
    required this.l,
    required this.dark,
    required this.accent,
    required this.onBack,
    required this.onForward,
    required this.onReload,
    this.onAsk,
  });

  final L10n l;
  final bool dark;
  final Color accent;
  final VoidCallback onBack;
  final VoidCallback onForward;
  final VoidCallback onReload;
  final VoidCallback? onAsk;

  @override
  Widget build(BuildContext context) {
    final Color dim = dark ? Palette.textDim : Palette.textDimLight;
    // In the dark palette the accent is lifted until it is a light colour, so a
    // white label on it disappears. The theme already knows which ink belongs
    // on the accent; take it from there.
    final Color onAccent = context.c.onAccent;
    return SafeArea(
      top: false,
      child: Container(
        padding: const EdgeInsets.fromLTRB(8, 6, 12, 6),
        decoration: BoxDecoration(
          color: dark ? Palette.surface : Palette.surfaceLight,
          border: Border(
            top: BorderSide(
              color: dark ? Palette.stroke : const Color(0x11000000),
            ),
          ),
        ),
        child: Row(
          children: <Widget>[
            // These two are mirrored by the direction the app is reading in, so
            // they are written the way they look in English: back points back.
            IconButton(
              onPressed: onBack,
              icon: Icon(Icons.arrow_back_rounded, size: 20, color: dim),
              tooltip: l.browserBack,
            ),
            IconButton(
              onPressed: onForward,
              icon: Icon(Icons.arrow_forward_rounded, size: 20, color: dim),
              tooltip: l.browserForward,
            ),
            IconButton(
              onPressed: onReload,
              icon: Icon(Icons.refresh_rounded, size: 20, color: dim),
              tooltip: l.browserReload,
            ),
            const Spacer(),
            if (onAsk != null)
              FilledButton.icon(
                onPressed: onAsk,
                icon: Icon(
                  Icons.auto_awesome_rounded,
                  size: 15,
                  color: onAccent,
                ),
                label: Text(
                  l.browserAsk,
                  style: appText(
                    size: 12.5,
                    weight: FontWeight.w600,
                    color: onAccent,
                  ),
                ),
                style: FilledButton.styleFrom(
                  backgroundColor: accent,
                  minimumSize: const Size(0, 38),
                  padding: const EdgeInsets.symmetric(horizontal: 14),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
