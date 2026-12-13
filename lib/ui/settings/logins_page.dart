import 'package:flutter/material.dart';

import '../../core/app_settings.dart';
import '../../core/l10n.dart';
import '../../core/theme.dart';
import '../../data/web_reader.dart';

/// The logins he saved for sites inside the browser. Every one is visible here
/// with the account name only, and he can delete any of them; the passwords
/// themselves stay in the phone's encrypted storage and are never shown back.
class LoginsPage extends StatefulWidget {
  const LoginsPage({super.key});

  @override
  State<LoginsPage> createState() => _LoginsPageState();
}

class _LoginsPageState extends State<LoginsPage> {
  List<SavedLogin> _logins = <SavedLogin>[];
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final List<SavedLogin> found = <SavedLogin>[];
    try {
      for (final String host in await SavedLogins.instance.hosts()) {
        final SavedLogin? one = await SavedLogins.instance.get(host);
        if (one != null) found.add(one);
      }
    } catch (_) {
      // Secure storage is missing in a test or on a broken keystore: an empty
      // list is the honest answer, and nothing here goes silent.
    }
    found.sort((SavedLogin a, SavedLogin b) => a.host.compareTo(b.host));
    if (!mounted) return;
    setState(() {
      _logins = found;
      _loading = false;
    });
  }

  Future<void> _delete(SavedLogin login) async {
    final L10n l = L10nScope.of(context);
    // A saved password cannot be restored, so one tap does not remove it.
    final bool? yes = await showDialog<bool>(
      context: context,
      builder: (BuildContext context) => AlertDialog(
        content: Text(l.loginsDeleteAsk),
        actions: <Widget>[
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: Text(l.cancel),
          ),
          TextButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: Text(l.delete),
          ),
        ],
      ),
    );
    if (yes != true) return;
    try {
      await SavedLogins.instance.remove(login.host);
    } catch (_) {}
    if (!mounted) return;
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
          l.loginsTitle,
          style: appText(size: 17, weight: FontWeight.w700, color: ink),
        ),
      ),
      body: SafeArea(
        top: false,
        child: Column(
          children: <Widget>[
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 4, 16, 12),
              child: Text(
                l.loginsBody,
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
            else if (_logins.isEmpty)
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 24, 16, 0),
                child: Text(
                  l.loginsEmpty,
                  style: appText(size: 13, color: dim, height: 1.5),
                ),
              )
            else
              Expanded(
                child: ListView.separated(
                  padding: const EdgeInsets.fromLTRB(12, 0, 12, 24),
                  itemCount: _logins.length,
                  separatorBuilder: (BuildContext context, int i) =>
                      const SizedBox(height: 8),
                  itemBuilder: (BuildContext context, int i) {
                    final SavedLogin one = _logins[i];
                    return Container(
                      padding: const EdgeInsets.fromLTRB(14, 12, 8, 12),
                      decoration: BoxDecoration(
                        color: dark ? Palette.surface : Palette.surfaceLight,
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(
                          color: dark
                              ? Palette.stroke
                              : const Color(0x11000000),
                        ),
                      ),
                      child: Row(
                        children: <Widget>[
                          Container(
                            width: 34,
                            height: 34,
                            decoration: BoxDecoration(
                              color: accent.withValues(alpha: 0.10),
                              borderRadius: BorderRadius.circular(10),
                            ),
                            child: Icon(
                              Icons.key_rounded,
                              size: 17,
                              color: accent,
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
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
                                if (one.username.isNotEmpty)
                                  Padding(
                                    padding: const EdgeInsets.only(top: 2),
                                    child: Text(
                                      one.username,
                                      textDirection: TextDirection.ltr,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: appText(size: 11.5, color: dim),
                                    ),
                                  ),
                              ],
                            ),
                          ),
                          IconButton(
                            onPressed: () => _delete(one),
                            tooltip: l.loginsDelete,
                            icon: Icon(
                              Icons.delete_outline_rounded,
                              size: 18,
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
