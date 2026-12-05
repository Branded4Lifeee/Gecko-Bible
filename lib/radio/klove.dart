import 'package:flutter/material.dart';
import 'package:webview_flutter/webview_flutter.dart';

/// K-LOVE's own web player. The app doesn't take their stream: it shows their
/// page in a window of its own.
final kloveAddress = Uri.https('listen.klove.com', '/');

/// Whether the window may go to an address. Nothing is ever handed to the
/// browser or to another app.
bool staysInside(String address) => const {
  'https',
  'about',
  'blob',
  'data',
}.contains(Uri.tryParse(address)?.scheme);

/// A web page shown inside the app.
abstract class WebPage {
  Widget view();

  /// Goes back a page; false if there is none to go back to.
  Future<bool> back();

  /// Ends whatever the page is playing.
  Future<void> close();
}

class _PhonePage implements WebPage {
  _PhonePage(Uri address) {
    controller
      ..setJavaScriptMode(JavaScriptMode.unrestricted)
      ..setNavigationDelegate(
        NavigationDelegate(
          onNavigationRequest: (request) => staysInside(request.url)
              ? NavigationDecision.navigate
              : NavigationDecision.prevent,
        ),
      )
      ..loadRequest(address);
  }

  final controller = WebViewController();

  @override
  Widget view() => WebViewWidget(controller: controller);

  @override
  Future<bool> back() async {
    if (!await controller.canGoBack()) return false;
    await controller.goBack();
    return true;
  }

  @override
  Future<void> close() => controller.loadRequest(Uri.parse('about:blank'));
}

/// Keeps K-LOVE's page alive while the reader moves around the app.
class KLove extends ChangeNotifier {
  KLove({WebPage Function(Uri address)? open}) : _open = open ?? _PhonePage.new;

  final WebPage Function(Uri address) _open;

  /// Null until opened, and again once closed.
  WebPage? page;

  /// Whether the page covers the app. Hidden, it plays on.
  var shown = false;

  bool get on => page != null;

  void show() {
    page ??= _open(kloveAddress);
    shown = true;
    notifyListeners();
  }

  void hide() {
    if (!shown) return;
    shown = false;
    notifyListeners();
  }

  /// Back a page, or back to the app from the first one.
  Future<void> back() async {
    if (await page?.back() != true) hide();
  }

  Future<void> close() async {
    final open = page;
    if (open == null) return;
    page = null;
    shown = false;
    notifyListeners();
    try {
      await open.close();
    } catch (error) {
      debugPrint('K-LOVE: $error');
    }
  }
}

/// The window itself, laid over the whole app. It stays in place while hidden,
/// so that the music doesn't stop.
class KLoveWindow extends StatelessWidget {
  const KLoveWindow({super.key, required this.klove});

  final KLove klove;

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: klove,
    builder: (context, _) {
      final page = klove.page;
      if (page == null) return const SizedBox.shrink();
      return Offstage(
        offstage: !klove.shown,
        child: Scaffold(
          appBar: AppBar(
            leading: IconButton(
              tooltip: 'Back to the app',
              icon: const Icon(Icons.keyboard_arrow_down),
              onPressed: klove.hide,
            ),
            title: const Text('K-LOVE'),
            actions: [
              TextButton(onPressed: klove.close, child: const Text('Stop')),
              const SizedBox(width: 8),
            ],
          ),
          body: SafeArea(top: false, child: page.view()),
        ),
      );
    },
  );
}

/// The way back to the window while it is hidden, above the foot of the screen.
class KLoveBar extends StatelessWidget {
  const KLoveBar({super.key, required this.klove});

  final KLove klove;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return ListenableBuilder(
      listenable: klove,
      builder: (context, _) {
        if (!klove.on) return const SizedBox.shrink();
        return Padding(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
          child: Material(
            color: scheme.surfaceContainerHigh,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(22),
              side: BorderSide(color: scheme.primary.withValues(alpha: 0.28)),
            ),
            clipBehavior: Clip.antiAlias,
            child: InkWell(
              onTap: klove.show,
              child: Row(
                children: [
                  const SizedBox(width: 12),
                  const Icon(Icons.radio),
                  const SizedBox(width: 12),
                  const Expanded(
                    child: Text(
                      'K-LOVE · tap to open',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                  IconButton(
                    tooltip: 'Stop K-LOVE',
                    icon: const Icon(Icons.close),
                    onPressed: klove.close,
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}
