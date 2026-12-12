import 'dart:convert';
import 'dart:math' show Random;
import 'dart:ui' show Color;

import 'package:webview_flutter/webview_flutter.dart';

/// The page as the agent sees it: a numbered list of things it can touch, the
/// words on the page, and the one thing that must stop it dead (a captcha, a
/// code to his phone, or a card).
class PageMap {
  const PageMap({
    required this.url,
    required this.title,
    required this.text,
    required this.elements,
    this.stop = '',
  });

  final String url;
  final String title;
  final String text;
  final List<PageElement> elements;

  /// Empty when the page is safe to keep working on. Otherwise the reason the
  /// agent must stop and ask him, in his language.
  final String stop;

  /// A page drawn in canvas or inside a closed shadow root gives nothing to
  /// read and nothing to press. That is not a failure, it is a page he has to
  /// drive himself for a moment.
  bool get unreadable =>
      stop.isEmpty && elements.isEmpty && text.trim().length < 40;

  bool get blocked => stop.isNotEmpty;

  /// What the model is handed after every page turn.
  String describe({int textLimit = 1200, int elementLimit = 40}) {
    final StringBuffer out = StringBuffer();
    out.writeln('الصفحة: ${title.isEmpty ? url : title}');
    out.writeln(url);
    if (text.isNotEmpty) {
      final String body = text.length > textLimit
          ? '${text.substring(0, textLimit)}…'
          : text;
      out.writeln();
      out.writeln('الكلام اللي في الصفحة:');
      out.writeln(body);
    }
    if (elements.isEmpty) {
      out.writeln();
      out.writeln('مفيش عناصر تتضغط في الصفحة دي.');
    } else {
      out.writeln();
      out.writeln('عناصر تقدر تتعامل معاها (استعمل الرقم):');
      final int n = elements.length < elementLimit ? elements.length : elementLimit;
      for (int i = 0; i < n; i++) {
        out.writeln(elements[i].line(i));
      }
    }
    if (blocked) {
      out.writeln();
      out.writeln('STOP: $stop');
    }
    return out.toString();
  }
}

/// One link, button or field on the page.
class PageElement {
  const PageElement({
    required this.kind,
    required this.label,
    required this.name,
    this.href = '',
    this.filled = false,
  });

  final String kind;
  final String label;
  final String name;
  final String href;
  final bool filled;

  String line(int i) {
    final StringBuffer out = StringBuffer('${i + 1}. [$kind]');
    if (label.isNotEmpty) out.write(' "$label"');
    if (kind == 'link' && href.isNotEmpty) out.write(' -> $href');
    if (name.isNotEmpty && kind != 'link') out.write(' (name: $name)');
    if (filled) out.write(' [فيه كلام]');
    return out.toString();
  }
}

/// Drives the hidden browser for the model. The page itself lives in a WebView
/// that is on screen only while a task runs, so he can watch it work.
class WebAgent {
  WebAgent._();

  static final WebAgent instance = WebAgent._();

  static const int kMaxSteps = 25;

  WebViewController? _web;
  bool _attached = false;
  int steps = 0;
  String url = '';
  String title = '';

  /// Set when the agent hit something only he can clear.
  String stopped = '';

  /// Bumped on cancel so a running loop stops at its next step.
  bool cancelled = false;

  WebViewController get controller => _web ??= _make();

  /// The site being worked on, for saving a login against it.
  String get host {
    try {
      return Uri.parse(url).host;
    } catch (_) {
      return '';
    }
  }

  /// A password the app made up, so a new account never reuses his own. Never
  /// shown to the model; the page gets it through fillPassword.
  static String generatePassword() {
    const String alphabet =
        'abcdefghijkmnpqrstuvwxyzABCDEFGHJKLMNPQRSTUVWXYZ23456789';
    final Random rnd = Random.secure();
    final StringBuffer out = StringBuffer();
    for (int i = 0; i < 18; i++) {
      out.write(alphabet[rnd.nextInt(alphabet.length)]);
    }
    return out.toString();
  }

  bool get attached => _attached;

  /// Called by the widget that puts the browser on screen.
  void attach() {
    _attached = true;
  }

  void detach() {
    _attached = false;
  }

  WebViewController _make() {
    final WebViewController c = WebViewController()
      ..setJavaScriptMode(JavaScriptMode.unrestricted)
      ..setBackgroundColor(const Color(0x00000000))
      ..setNavigationDelegate(
        NavigationDelegate(
          onPageFinished: (String u) {
            url = u;
          },
        ),
      );
    return c;
  }

  void reset() {
    steps = 0;
    stopped = '';
    cancelled = false;
  }

  /// Gives the page a moment to load after a click that navigates, then maps it.
  Future<PageMap> settle({int waitMs = 900}) async {
    await Future<void>.delayed(Duration(milliseconds: waitMs));
    return map();
  }

  Future<PageMap> open(String rawUrl) async {
    final String target = normalise(rawUrl);
    await controller.loadRequest(Uri.parse(target));
    url = target;
    return settle(waitMs: 1400);
  }

  /// The page as it stands now.
  Future<PageMap> map() async {
    final String raw = await _eval(_mapScript);
    return parseMap(raw);
  }

  Future<String> click(int index) async {
    final String raw = await _eval('(function(){return ($clickFn)($index);})()');
    return raw;
  }

  Future<String> type(int index, String text) async {
    final String js =
        '(function(){return ($typeFn)($index, ${jsonEncode(text)});})()';
    return _eval(js);
  }

  Future<String> submit(int index) async {
    final String raw = await _eval('(function(){return ($submitFn)($index);})()');
    return raw;
  }

  Future<String> scroll(String direction) async {
    final int dy = direction == 'up' ? -700 : 700;
    return _eval('(function(){window.scrollBy(0,$dy);return "scrolled";})()');
  }

  Future<String> back() async {
    await controller.goBack();
    return 'back';
  }

  Future<String> _eval(String js) async {
    // The browser has to be in the tree before its page can be driven; a task
    // that starts before the card mounts waits for it instead of failing.
    for (int i = 0; i < 20 && !_attached; i++) {
      await Future<void>.delayed(const Duration(milliseconds: 120));
    }
    final Object result = await controller.runJavaScriptReturningResult(js);
    return unquote(result.toString());
  }

  /// webview_flutter hands back a JSON string, so the quotes come off.
  static String unquote(String raw) {
    String s = raw;
    if (s.length >= 2 && s.startsWith('"') && s.endsWith('"')) {
      s = s.substring(1, s.length - 1);
    }
    try {
      return const JsonDecoder().convert('"$s"') as String;
    } catch (_) {
      return s;
    }
  }

  static String normalise(String raw) {
    final String t = raw.trim();
    if (t.startsWith('http://') || t.startsWith('https://')) return t;
    if (t.contains('.') && !t.contains(' ')) return 'https://$t';
    return 'https://www.google.com/search?q=${Uri.encodeComponent(t)}';
  }

  /// Turns the JSON the page returns into a [PageMap], and decides whether the
  /// agent has to stop. Pure, so the rules can be tested without a browser.
  static PageMap parseMap(String raw) {
    Map<String, dynamic> data = <String, dynamic>{};
    try {
      final Object? decoded = jsonDecode(raw);
      if (decoded is Map<String, dynamic>) data = decoded;
    } catch (_) {
      // A page that answers with plain text is still a page.
      return PageMap(
        url: '',
        title: '',
        text: raw.trim(),
        elements: const <PageElement>[],
      );
    }
    final List<PageElement> elements = <PageElement>[];
    final Object? rawEls = data['els'];
    if (rawEls is List) {
      for (final Object? one in rawEls) {
        if (one is! Map<String, dynamic>) continue;
        elements.add(
          PageElement(
            kind: (one['k'] as String? ?? 'other').toLowerCase(),
            label: one['l'] as String? ?? '',
            name: (one['n'] as String? ?? '').toLowerCase(),
            href: one['h'] as String? ?? '',
            filled: one['f'] == true,
          ),
        );
      }
    }
    final String text = data['t'] as String? ?? '';
    return PageMap(
      url: data['u'] as String? ?? '',
      title: data['ti'] as String? ?? '',
      text: text,
      elements: elements,
      stop: stopReason(text: text, elements: elements),
    );
  }

  /// The hard stops. Payment first, because it is the one thing that must never
  /// happen; then the two that only he can clear.
  static String stopReason({
    required String text,
    required List<PageElement> elements,
  }) {
    for (final PageElement e in elements) {
      final String n = '${e.name} ${e.label}'.toLowerCase();
      if (_paymentMarkers.any(n.contains)) {
        return 'الصفحة فيها خانة دفع. أنا مش بدخل بيانات كارت، قوله خلص الدفع بنفسه.';
      }
    }
    final String t = text.toLowerCase();
    if (_captchaMarkers.any(t.contains)) {
      return 'الموقع طالب كابتشا أو تأكيد إنك مش روبوت، و ده حاجة أنا مش بقدر أحلها.';
    }
    if (_phoneMarkers.any(t.contains)) {
      return 'الموقع طالب كود على تليفونك.';
    }
    return '';
  }

  static const List<String> _paymentMarkers = <String>[
    'cc-number',
    'cc-csc',
    'cc-exp',
    'card number',
    'cardnumber',
    'cvv',
    'cvc',
    'security code',
    'رقم الكارت',
    'كارت الائتمان',
  ];

  static const List<String> _captchaMarkers = <String>[
    'captcha',
    'recaptcha',
    'hcaptcha',
    'are you a robot',
    'verify you are human',
    'checking your browser',
    'cf-challenge',
  ];

  static const List<String> _phoneMarkers = <String>[
    'verification code',
    'we sent a code',
    '6-digit code',
    'one-time code',
    'كود التحقق',
    'كود على تليفونك',
  ];

  static const String clickFn = r'''
function(i){
  var els = window.__lumenEls || [];
  var e = els[i-1];
  if(!e) return 'no-such-element';
  if (e.scrollIntoView) e.scrollIntoView({block:'center'});
  if (e.focus) e.focus();
  e.click();
  return 'clicked';
}''';

  static const String typeFn = r'''
function(i, text){
  var els = window.__lumenEls || [];
  var e = els[i-1];
  if(!e) return 'no-such-element';
  var tag = e.tagName.toLowerCase();
  if(tag !== 'input' && tag !== 'textarea' && tag !== 'select'){
    return 'not-a-field';
  }
  if (e.scrollIntoView) e.scrollIntoView({block:'center'});
  if (e.focus) e.focus();
  var proto = tag === 'textarea' ? window.HTMLTextAreaElement.prototype
            : tag === 'select' ? window.HTMLSelectElement.prototype
            : window.HTMLInputElement.prototype;
  var setter = Object.getOwnPropertyDescriptor(proto, 'value');
  if(setter && setter.set){ setter.set.call(e, text); } else { e.value = text; }
  e.dispatchEvent(new Event('input', {bubbles:true}));
  e.dispatchEvent(new Event('change', {bubbles:true}));
  e.dispatchEvent(new KeyboardEvent('keyup', {bubbles:true}));
  return 'typed';
}''';

  static const String submitFn = r'''
function(i){
  var els = window.__lumenEls || [];
  var e = els[i-1];
  if(!e) return 'no-such-element';
  var form = e.form || (e.closest ? e.closest('form') : null);
  if(form){
    if(form.requestSubmit){ form.requestSubmit(); return 'submitted'; }
    form.submit(); return 'submitted';
  }
  var btn = document.querySelector('button[type=submit],input[type=submit]');
  if(btn){ btn.click(); return 'submitted'; }
  e.focus();
  e.dispatchEvent(new KeyboardEvent('keydown', {key:'Enter', keyCode:13, bubbles:true}));
  e.dispatchEvent(new KeyboardEvent('keyup', {key:'Enter', keyCode:13, bubbles:true}));
  return 'pressed-enter';
}''';

  /// Looks for something that reads like an API key in the page text or in an
  /// input, and hands it back to the app, not to the model.
  Future<String> findKey() async {
    return _eval(_keyScript);
  }

  static const String _keyScript = r'''
(function(){
  var pat = /(AIza[0-9A-Za-z_\-]{35}|sk-[A-Za-z0-9_\-]{20,}|[A-Za-z0-9_\-]{32,})/;
  var inputs = document.querySelectorAll('input,textarea,code,pre');
  for (var i=0;i<inputs.length;i++){
    var v = inputs[i].value || inputs[i].textContent || '';
    var m = String(v).match(pat);
    if (m) return m[0];
  }
  var body = document.body ? (document.body.innerText || document.body.textContent || '') : '';
  var m2 = body.match(pat);
  return m2 ? m2[0] : '';
})();''';

  static const String _mapScript = r'''
(function(){
  function txt(el){
    var s = (el.innerText || el.textContent || el.value ||
             el.getAttribute('aria-label') ||
             el.getAttribute('placeholder') || el.getAttribute('title') ||
             el.getAttribute('name') || '');
    return String(s).replace(/\s+/g,' ').trim().slice(0,80);
  }
  var all = document.querySelectorAll('a[href],button,input,textarea,select,[role=button],[onclick]');
  var els = []; var out = [];
  for (var i=0;i<all.length && els.length<60;i++){
    var e = all[i];
    var r = e.getBoundingClientRect();
    if (r.width < 4 || r.height < 4) continue;
    var st = window.getComputedStyle(e);
    if (st.display === 'none' || st.visibility === 'hidden' || st.opacity === '0') continue;
    var tag = e.tagName.toLowerCase();
    var type = (e.getAttribute('type') || '').toLowerCase();
    var kind = tag;
    if (tag === 'a') kind = 'link';
    else if (tag === 'input') kind = type === 'password' ? 'password' : (type || 'text');
    else if (tag === 'button' || e.getAttribute('role') === 'button') kind = 'button';
    els.push(e);
    out.push({
      k: kind,
      l: txt(e),
      n: ((e.getAttribute('name') || '') + ' ' + (e.id || '') + ' ' +
          (e.getAttribute('autocomplete') || '') + ' ' +
          (e.getAttribute('placeholder') || '')).replace(/\s+/g,' ').trim(),
      h: e.href ? String(e.href).slice(0,120) : '',
      f: !!(e.value && String(e.value).length)
    });
  }
  window.__lumenEls = els;
  var body = document.body
      ? (document.body.innerText || document.body.textContent || '')
      : '';
  body = body.replace(/\s+/g,' ').trim();
  return JSON.stringify({
    u: location.href,
    ti: document.title || '',
    t: body.slice(0,4000),
    els: out
  });
})();''';
}
