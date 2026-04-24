import 'package:flutter/material.dart';
import 'package:webview_flutter/webview_flutter.dart';

/// React Cell Leader Dashboard WebView Screen
///
/// This screen embeds the React dashboard into your Flutter app.
///
/// Usage:
/// ```dart
/// Navigator.push(
///   context,
///   MaterialPageRoute(builder: (_) => const ReactDashboardWebView()),
/// );
/// ```
class ReactDashboardWebView extends StatefulWidget {
  /// URL to load - defaults to localhost for development
  /// For production, use your hosted URL (e.g., 'https://yourdomain.com')
  final String? url;

  const ReactDashboardWebView({
    super.key,
    this.url,
  });

  @override
  State<ReactDashboardWebView> createState() => _ReactDashboardWebViewState();
}

class _ReactDashboardWebViewState extends State<ReactDashboardWebView> {
  late WebViewController _webViewController;
  bool isLoading = true;
  String? errorMessage;

  @override
  void initState() {
    super.initState();
    _initializeWebView();
  }

  void _initializeWebView() {
    _webViewController = WebViewController()
      // Enable JavaScript for React
      ..setJavaScriptMode(JavaScriptMode.unrestricted)

      // Enable zoom
      ..enableZoom(true)

      // Set background color
      ..setBackgroundColor(const Color(0xFFFAF8F5))

      // Configure navigation delegate
      ..setNavigationDelegate(
        NavigationDelegate(
          // Handle page load started
          onPageStarted: (String url) {
            setState(() {
              isLoading = true;
              errorMessage = null;
            });
            debugPrint('📱 Loading: $url');
          },

          // Handle page load finished
          onPageFinished: (String url) {
            setState(() => isLoading = false);
            debugPrint('✅ Page loaded: $url');
          },

          // Handle web resource errors
          onWebResourceError: (WebResourceError error) {
            setState(() {
              isLoading = false;
              errorMessage = error.description;
            });
            debugPrint('❌ WebView Error: ${error.description}');
            debugPrint('   Error Code: ${error.errorCode}');
            debugPrint('   Error Type: ${error.errorType}');
          },

          // Handle HTTP errors
          onHttpError: (HttpResponseError error) {
            debugPrint('❌ HTTP Error: ${error.response?.statusCode}');
            debugPrint('   URL: ${error.request?.url}');
          },
        ),
      )

      // Load the URL
      ..loadRequest(
        Uri.parse(widget.url ?? 'http://localhost:3000'),
      );
  }

  /// Reload the page
  void _reload() {
    debugPrint('🔄 Reloading page...');
    _webViewController.reload();
  }

  /// Go back if possible
  Future<bool> _onWillPop() async {
    if (await _webViewController.canGoBack()) {
      debugPrint('⬅️  Going back...');
      await _webViewController.goBack();
      return false;
    }
    return true;
  }

  /// Build error widget
  Widget _buildErrorWidget() {
    return Center(
      child: SingleChildScrollView(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const Icon(
                Icons.error_outline,
                size: 80,
                color: Color(0xFFEF4444),
              ),
              const SizedBox(height: 24),
              const Text(
                'Unable to Load Dashboard',
                style: TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.w600,
                  color: Color(0xFF1C1917),
                ),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 12),
              Text(
                errorMessage ?? 'An unknown error occurred',
                style: const TextStyle(
                  fontSize: 14,
                  color: Color(0xFF8B8680),
                ),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 24),
              // Retry button
              ElevatedButton.icon(
                onPressed: _reload,
                icon: const Icon(Icons.refresh),
                label: const Text('Retry'),
                style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xFF0C4A3E),
                  foregroundColor: Colors.white,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 32,
                    vertical: 12,
                  ),
                ),
              ),
              const SizedBox(height: 16),
              // Debug info
              if (errorMessage != null)
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: const Color(0xFFFAF8F5),
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(
                      color: const Color(0xFFE8E4DF),
                    ),
                  ),
                  child: SelectableText(
                    'URL: ${widget.url ?? "http://localhost:3000"}\n\nError: $errorMessage',
                    style: const TextStyle(
                      fontSize: 11,
                      fontFamily: 'monospace',
                      color: Color(0xFF8B8680),
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return WillPopScope(
      onWillPop: _onWillPop,
      child: Scaffold(
        appBar: AppBar(
          title: const Text('Cell Leader Portal'),
          titleTextStyle: const TextStyle(
            color: Colors.white,
            fontSize: 18,
            fontWeight: FontWeight.w600,
          ),
          backgroundColor: const Color(0xFF0C4A3E),
          elevation: 0,

          // Back button (optional, WillPopScope handles it)
          leading: IconButton(
            icon: const Icon(Icons.arrow_back),
            onPressed: () async {
              if (await _webViewController.canGoBack()) {
                _webViewController.goBack();
              } else {
                Navigator.pop(context);
              }
            },
          ),

          // Reload button
          actions: [
            IconButton(
              icon: const Icon(Icons.refresh),
              onPressed: _reload,
              tooltip: 'Reload',
            ),
            const SizedBox(width: 8),
          ],
        ),

        // Body
        body: errorMessage != null
            ? _buildErrorWidget()
            : Stack(
                children: [
                  // WebView
                  WebViewWidget(
                    controller: _webViewController,
                  ),

                  // Loading indicator
                  if (isLoading)
                    Container(
                      color: Colors.white.withOpacity(0.7),
                      child: const Center(
                        child: CircularProgressIndicator(
                          valueColor: AlwaysStoppedAnimation<Color>(
                            Color(0xFF0C4A3E),
                          ),
                          strokeWidth: 3,
                        ),
                      ),
                    ),
                ],
              ),
      ),
    );
  }

  @override
  void dispose() {
    super.dispose();
    debugPrint('🧹 Disposing WebView');
  }
}
