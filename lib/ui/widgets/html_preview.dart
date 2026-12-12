import 'package:flutter/material.dart';
import 'package:webview_flutter/webview_flutter.dart';

/// The preview tab of a code card: renders exactly the HTML the model produced,
/// in a WebView that is fenced off from the app.
///
/// What it is allowed to do: run the page's own JavaScript, because a game
/// needs it, and load the subresources that page asks for. What it cannot do:
/// talk back to the app. No JavaScript channels are registered, no message
/// handlers, no console bridge. Navigation is limited to the document itself,
/// so a link inside the page cannot walk the WebView anywhere else.
class HtmlPreview extends StatefulWidget {
  const HtmlPreview({super.key, required this.html, this.height = 300});

  final String html;
  final double height;

  @override
  State<HtmlPreview> createState() => _HtmlPreviewState();
}

class _HtmlPreviewState extends State<HtmlPreview> {
  late final WebViewController _controller = WebViewController()
    ..setJavaScriptMode(JavaScriptMode.unrestricted)
    ..setBackgroundColor(const Color(0xFF141413))
    ..setNavigationDelegate(
      NavigationDelegate(
        onNavigationRequest: (NavigationRequest request) {
          final bool ownDocument =
              request.url.startsWith('data:text/html') ||
              request.url == 'about:blank';
          return ownDocument
              ? NavigationDecision.navigate
              : NavigationDecision.prevent;
        },
      ),
    );

  @override
  void initState() {
    super.initState();
    _controller.loadHtmlString(widget.html);
  }

  @override
  void didUpdateWidget(HtmlPreview oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.html != widget.html) {
      _controller.loadHtmlString(widget.html);
    }
  }

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: widget.height,
      width: double.infinity,
      child: WebViewWidget(controller: _controller),
    );
  }
}
