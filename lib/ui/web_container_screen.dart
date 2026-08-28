import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:android_intent_plus/android_intent.dart';
import 'package:android_intent_plus/flag.dart';
import 'package:file_selector/file_selector.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:permission_manager/permission_manager.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:webview_all/webview_all.dart';

import '../bootstrap/native_web_strings.dart';

typedef WebContainerEventSink =
    Future<void> Function(String eventName, Map<String, String> fields);

enum LogLevel { debug, info, warn, error }

String _w(NativeWebString id) => webString(id);

class WebContainerScreen extends StatefulWidget {
  const WebContainerScreen({
    super.key,
    required this.url,
    this.userAgent,
    this.googleRouteMode = false,
    this.authReturnHost = '',
    this.initialErrorFallbackUrlResolver,
    this.onCurrentUrlChanged,
    this.onEvent,
  });

  final String url;
  final String? userAgent;
  final bool googleRouteMode;
  final String authReturnHost;
  final Future<String?> Function()? initialErrorFallbackUrlResolver;
  final ValueChanged<String>? onCurrentUrlChanged;
  final WebContainerEventSink? onEvent;

  @override
  State<WebContainerScreen> createState() => _WebContainerScreenState();
}

class _WebContainerScreenState extends State<WebContainerScreen>
    with
        WidgetsBindingObserver,
        AutomaticKeepAliveClientMixin<WebContainerScreen> {
  static String get _diiaPackage => _w(NativeWebString.diiaPackage);
  static String get _fileBridgeName => _w(NativeWebString.fileBridgeName);
  static String get _googleAuthUserAgent => _w(NativeWebString.googleUserAgent);
  late final WebViewController _webConductor;
  String? _backupUrl;
  String? _lastMainFrameUrl;
  String? _previousMainFrameUrl;
  bool _firstPageFinished = false;
  bool _openedMainFrameErrorExternally = false;
  bool _initialErrorFallbackStarted = false;
  bool _openingPayWidgetBlogExternally = false;
  bool _filePickerOpen = false;
  bool _initialLoadStarted = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _webConductor = WebViewController(
      onPermissionRequest: (request) {
        unawaited(_handlePermissionRequest(request));
      },
    );
    unawaited(_configureAndLoadWebView());
  }

  @override
  void didUpdateWidget(covariant WebContainerScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    final nextUrl = widget.url.trim();
    if (nextUrl.isEmpty || nextUrl == oldWidget.url.trim()) {
      return;
    }
    unawaited(_loadUpdatedUrl(nextUrl));
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    _logWebView('Content lifecycle=${state.name}');
    if (state == AppLifecycleState.paused ||
        state == AppLifecycleState.resumed) {
      unawaited(_logLifecycleUrl(state));
    }
  }

  @override
  bool get wantKeepAlive => true;

  @override
  Widget build(BuildContext context) {
    super.build(context);
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) async {
        if (didPop) {
          return;
        }
        await _handleBackPressed();
      },
      child: Scaffold(
        body: SafeArea(child: WebViewWidget(controller: _webConductor)),
      ),
    );
  }

  Future<void> _configureAndLoadWebView() async {
    if (_initialLoadStarted) {
      _logWebView('Content initial load skipped: already started');
      return;
    }
    _initialLoadStarted = true;

    await _webConductor.setJavaScriptMode(JavaScriptMode.unrestricted);
    await _webConductor.setBackgroundColor(Colors.transparent);
    await _webConductor.addJavaScriptChannel(
      _fileBridgeName,
      onMessageReceived: _handleFileBridgeMessage,
    );
    if (widget.userAgent?.trim().isNotEmpty ?? false) {
      await _webConductor.setUserAgent(widget.userAgent!.trim());
      _logWebView('custom user agent enabled');
    }
    await _webConductor.setNavigationDelegate(
      NavigationDelegate(
        onProgress: (p) {
          if (p % 10 == 0) {
            _logWebView('page progress=$p', level: LogLevel.debug);
          }
        },
        onPageStarted: (url) {
          _logWebView('page started url=$url');
          _rememberMainFrameUrl(url);
          _openedMainFrameErrorExternally = false;
        },
        onPageFinished: (url) {
          unawaited(_handlePageFinished(url));
        },
        onUrlChange: _handleUrlChange,
        onNavigationRequest: (request) async {
          return _handleNavigationRequest(request);
        },
        onWebResourceError: _handleWebResourceError,
      ),
    );

    _logWebView('content view ready initial=${widget.url}');
    await _webConductor.loadRequest(Uri.parse(widget.url));
  }

  Future<void> _loadUpdatedUrl(String url) async {
    try {
      final current = (await _webConductor.currentUrl())?.trim() ?? '';
      if (current == url) {
        _rememberMainFrameUrl(url);
        return;
      }
    } catch (e) {
      _logWebView(
        'Content current url before update failed: $e',
        level: LogLevel.warn,
      );
    }

    final uri = _toExternalHttpUri(url);
    if (uri == null) {
      _logWebView(
        'Content updated url ignored invalid=$url',
        level: LogLevel.warn,
      );
      return;
    }

    _logWebView('Content loading updated url=$url');
    _openedMainFrameErrorExternally = false;
    await _webConductor.loadRequest(uri);
  }

  Future<void> _logLifecycleUrl(AppLifecycleState state) async {
    try {
      final url = (await _webConductor.currentUrl())?.trim();
      _logWebView('Content lifecycle=${state.name} current=${url ?? ''}');
    } catch (e) {
      _logWebView(
        'Content lifecycle=${state.name} current url error: $e',
        level: LogLevel.warn,
      );
    }
  }

  Future<void> _handlePageFinished(String url) async {
    _logWebView('Content onLoadStop url=$url');
    _rememberMainFrameUrl(url);
    unawaited(_installFileInputBridge());
    if (!_firstPageFinished) {
      _firstPageFinished = true;
    }

    if (_isGoogleRouteMode && _isGoogleReturnUrl(url) && mounted) {
      const tag = 'google';
      _logWebView('Content google $tag done=$url');
      Navigator.of(context).pop(url);
    }
  }

  Future<void> _installFileInputBridge() async {
    final script = _w(NativeWebString.fileBridgeScript);

    try {
      await _webConductor.runJavaScript(script);
    } catch (e) {
      _logWebView(
        'Content file bridge install failed: $e',
        level: LogLevel.warn,
      );
    }
  }

  Future<void> _handleFileBridgeMessage(JavaScriptMessage message) async {
    if (_filePickerOpen) {
      return;
    }

    Map<String, dynamic> request;
    try {
      request = Map<String, dynamic>.from(jsonDecode(message.message) as Map);
    } catch (e) {
      _logWebView('Content file bridge bad request: $e', level: LogLevel.warn);
      return;
    }

    final id = (request[_w(NativeWebString.requestId)] ?? '').toString().trim();
    if (id.isEmpty) {
      return;
    }

    _filePickerOpen = true;
    try {
      final files = await _pickFilesForInput(
        accept: (request[_w(NativeWebString.requestAccept)] ?? '').toString(),
        multiple: request[_w(NativeWebString.requestMultiple)] == true,
      );
      await _sendFilesToInput(id: id, files: files);
    } catch (e) {
      _logWebView('Content file bridge pick failed: $e', level: LogLevel.warn);
    } finally {
      _filePickerOpen = false;
    }
  }

  Future<List<_InputFile>> _pickFilesForInput({
    required String accept,
    required bool multiple,
  }) async {
    final groups = _typeGroupsFromAccept(accept);
    final selected = multiple
        ? await openFiles(acceptedTypeGroups: groups)
        : <XFile>[?await openFile(acceptedTypeGroups: groups)];

    final files = <_InputFile>[];
    for (final file in selected) {
      final bytes = await file.readAsBytes();
      final name = _fileName(file);
      files.add(
        _InputFile(
          name: name,
          type: _mimeType(file, name),
          base64: base64Encode(bytes),
        ),
      );
    }

    _logWebView('Content file bridge selected=${files.length}');
    return files;
  }

  Future<void> _sendFilesToInput({
    required String id,
    required List<_InputFile> files,
  }) async {
    final payload = jsonEncode(<String, Object?>{
      _w(NativeWebString.requestId): id,
      _w(NativeWebString.payloadFiles): files
          .map((file) => file.toJson())
          .toList(),
    });
    await _webConductor.runJavaScript(
      '${_w(NativeWebString.fileReceiverPrefix)}'
      '$payload'
      '${_w(NativeWebString.fileReceiverSuffix)}',
    );
  }

  List<XTypeGroup> _typeGroupsFromAccept(String accept) {
    final tokens = accept
        .split(',')
        .map((part) => part.trim().toLowerCase())
        .where((part) => part.isNotEmpty)
        .toList();
    if (tokens.isEmpty) {
      return const <XTypeGroup>[];
    }

    final mimeTypes = tokens.where((part) => part.contains('/')).toList();
    final extensions = tokens
        .where((part) => part.startsWith('.'))
        .map((part) => part.substring(1))
        .where((part) => part.isNotEmpty)
        .toList();

    return <XTypeGroup>[
      XTypeGroup(
        label: _w(NativeWebString.contentLabel),
        mimeTypes: mimeTypes.isEmpty ? null : mimeTypes,
        extensions: extensions.isEmpty ? null : extensions,
      ),
    ];
  }

  String _fileName(XFile file) {
    final name = file.name.trim();
    if (name.isNotEmpty) {
      return name;
    }

    final uri = Uri.tryParse(file.path);
    final lastSegment = uri?.pathSegments.isNotEmpty == true
        ? uri!.pathSegments.last
        : '';
    return lastSegment.isEmpty
        ? _w(NativeWebString.defaultImageName)
        : lastSegment;
  }

  String _mimeType(XFile file, String name) {
    final mimeType = file.mimeType?.trim() ?? '';
    if (mimeType.isNotEmpty) {
      return mimeType;
    }

    final lower = name.toLowerCase();
    if (lower.endsWith(_w(NativeWebString.extensionPng))) {
      return _w(NativeWebString.mimePng);
    }
    if (lower.endsWith(_w(NativeWebString.extensionWebp))) {
      return _w(NativeWebString.mimeWebp);
    }
    if (lower.endsWith(_w(NativeWebString.extensionHeic))) {
      return _w(NativeWebString.mimeHeic);
    }
    if (lower.endsWith(_w(NativeWebString.extensionGif))) {
      return _w(NativeWebString.mimeGif);
    }
    if (lower.endsWith(_w(NativeWebString.extensionPdf))) {
      return _w(NativeWebString.mimePdf);
    }
    return _w(NativeWebString.mimeJpeg);
  }

  void _handleWebResourceError(WebResourceError error) {
    final description = error.description;
    final url = error.url ?? '';
    final isOrb = description.contains(_w(NativeWebString.errorOrb));
    if (isOrb && error.isForMainFrame != true) {
      _logWebView(
        'Content orb ignored main=${error.isForMainFrame} url=$url',
        level: LogLevel.debug,
      );
      return;
    }

    _logWebView(
      'Content error main=${error.isForMainFrame} type=${error.errorType} code=${error.errorCode} desc=$description url=$url',
      level: LogLevel.warn,
    );

    if (_shouldTryInitialErrorFallback(error)) {
      unawaited(_tryInitialErrorFallback(error));
      return;
    }

    if (_shouldOpenExternallyOnWebViewError(error)) {
      unawaited(_openFailedWebViewUrlExternally(error));
    }
  }

  bool _shouldTryInitialErrorFallback(WebResourceError error) {
    if (widget.initialErrorFallbackUrlResolver == null ||
        _initialErrorFallbackStarted ||
        _firstPageFinished ||
        error.isForMainFrame != true) {
      return false;
    }

    final description = error.description.toUpperCase();
    return !description.contains(_w(NativeWebString.errorAborted)) &&
        !description.contains(_w(NativeWebString.errorOrb));
  }

  Future<void> _tryInitialErrorFallback(WebResourceError error) async {
    _initialErrorFallbackStarted = true;

    String fallbackUrl = '';
    try {
      fallbackUrl =
          (await widget.initialErrorFallbackUrlResolver?.call())?.trim() ?? '';
    } catch (e) {
      _logWebView(
        'Content cloudflare fallback resolver error: $e',
        level: LogLevel.warn,
      );
    }

    if (!mounted) {
      return;
    }

    final uri = _toExternalHttpUri(fallbackUrl);
    if (uri != null) {
      _logWebView('Content loading cloudflare fallback after deno error=$uri');
      _openedMainFrameErrorExternally = false;
      _firstPageFinished = false;
      await _webConductor.loadRequest(uri);
      return;
    }

    _logWebView(
      'Content cloudflare fallback unavailable after deno error',
      level: LogLevel.warn,
    );
    await _openFailedWebViewUrlExternally(error);
  }

  bool _shouldOpenExternallyOnWebViewError(WebResourceError error) {
    if (error.isForMainFrame != true || _openedMainFrameErrorExternally) {
      return false;
    }

    final description = error.description.toUpperCase();
    if (description.contains(_w(NativeWebString.errorAborted)) ||
        description.contains(_w(NativeWebString.errorOrb))) {
      return false;
    }

    if (_isExternalFallbackErrorType(error.errorType)) {
      return true;
    }

    return description.contains(_w(NativeWebString.errorConnectionReset)) ||
        description.contains(_w(NativeWebString.errorNetPrefix)) ||
        description.contains(_w(NativeWebString.errorConnectionResetPlain)) ||
        error.errorCode == -101;
  }

  bool _isExternalFallbackErrorType(WebResourceErrorType? errorType) {
    switch (errorType) {
      case WebResourceErrorType.connect:
      case WebResourceErrorType.failedSslHandshake:
      case WebResourceErrorType.hostLookup:
      case WebResourceErrorType.io:
      case WebResourceErrorType.timeout:
        return true;
      case null:
      case WebResourceErrorType.authentication:
      case WebResourceErrorType.badUrl:
      case WebResourceErrorType.file:
      case WebResourceErrorType.fileNotFound:
      case WebResourceErrorType.proxyAuthentication:
      case WebResourceErrorType.redirectLoop:
      case WebResourceErrorType.tooManyRequests:
      case WebResourceErrorType.unknown:
      case WebResourceErrorType.unsafeResource:
      case WebResourceErrorType.unsupportedAuthScheme:
      case WebResourceErrorType.unsupportedScheme:
      case WebResourceErrorType.webContentProcessTerminated:
      case WebResourceErrorType.webViewInvalidated:
      case WebResourceErrorType.javaScriptExceptionOccurred:
      case WebResourceErrorType.javaScriptResultTypeIsUnsupported:
        return false;
    }
  }

  void _handleUrlChange(UrlChange change) {
    final urlStr = change.url?.trim() ?? '';
    if (urlStr.isEmpty) {
      return;
    }

    _logWebView('Content urlChange=$urlStr');
    final uri = Uri.tryParse(urlStr);
    if (_isPayWidgetBlogLink(uri)) {
      unawaited(_openPayWidgetBlogExternally(urlStr, restoreContent: true));
      return;
    }

    _rememberMainFrameUrl(urlStr);
  }

  Future<void> _openFailedWebViewUrlExternally(WebResourceError error) async {
    _openedMainFrameErrorExternally = true;

    final failedUrl = error.url?.trim();
    final currentUrl = (await _webConductor.currentUrl())?.trim();
    final fallbackUrls = <String>[
      if (failedUrl?.isNotEmpty == true) failedUrl!,
      if (currentUrl?.isNotEmpty == true) currentUrl!,
      if (_lastMainFrameUrl?.isNotEmpty == true) _lastMainFrameUrl!,
      if (_previousMainFrameUrl?.isNotEmpty == true) _previousMainFrameUrl!,
      widget.url,
    ];
    final triedUrls = <String>{};

    for (final targetUrl in fallbackUrls) {
      if (!triedUrls.add(targetUrl)) {
        continue;
      }

      final uri = _toExternalHttpUri(targetUrl);
      if (uri == null) {
        _logWebView(
          'Content failed url external skipped invalid=$targetUrl',
          level: LogLevel.warn,
        );
        continue;
      }

      if (await _launchExternalUrlWithFallbacks(uri)) {
        _logWebView('Content failed url opened externally=$targetUrl');
        return;
      }
    }

    _logWebView(
      'Content failed url external open exhausted fallbacks=${fallbackUrls.length}',
      level: LogLevel.warn,
    );
  }

  Uri? _toExternalHttpUri(String url) {
    final uri = Uri.tryParse(url.trim());
    final scheme = uri?.scheme.toLowerCase() ?? '';
    if (uri == null ||
        (scheme != _w(NativeWebString.schemeHttp) &&
            scheme != _w(NativeWebString.schemeHttps))) {
      return null;
    }

    return uri;
  }

  Future<bool> _launchExternalUrlWithFallbacks(Uri uri) async {
    try {
      if (await launchUrl(uri, mode: LaunchMode.externalApplication)) {
        return true;
      }
    } catch (e) {
      _logWebView(
        'Content externalApplication fallback error: $e url=$uri',
        level: LogLevel.warn,
      );
    }

    if (Platform.isAndroid) {
      try {
        final intent = AndroidIntent(
          action: _w(NativeWebString.androidActionView),
          data: uri.toString(),
          flags: <int>[Flag.FLAG_ACTIVITY_NEW_TASK],
        );
        if (await _tryLaunchAndroidIntent(
          intent,
          label: 'ACTION_VIEW fallback',
          url: uri.toString(),
        )) {
          return true;
        }
      } catch (e) {
        _logWebView(
          'Content ACTION_VIEW fallback error: $e url=$uri',
          level: LogLevel.warn,
        );
      }
    }

    try {
      return await launchUrl(uri, mode: LaunchMode.platformDefault);
    } catch (e) {
      _logWebView(
        'Content platformDefault fallback error: $e url=$uri',
        level: LogLevel.warn,
      );
    }

    return false;
  }

  Future<bool> _tryLaunchAndroidIntent(
    AndroidIntent intent, {
    required String label,
    required String url,
  }) async {
    try {
      await intent.launch();
      return true;
    } catch (e) {
      _logWebView(
        'Content $label launch error: $e url=$url',
        level: LogLevel.warn,
      );
      return false;
    }
  }

  Future<NavigationDecision> _handleNavigationRequest(
    NavigationRequest request,
  ) async {
    final urlStr = request.url;
    _logWebView('Content nav=$urlStr');
    if (request.isMainFrame) {
      _rememberMainFrameUrl(urlStr);
    }
    final uri = Uri.tryParse(urlStr);

    if (_shouldOpenGoogleAuthWebView(request, uri)) {
      await _openGoogleAuthWebView(urlStr);
      return NavigationDecision.prevent;
    }

    if (_shouldOpenGooglePayWebView(request, uri)) {
      await _openGooglePayWebView(urlStr);
      return NavigationDecision.prevent;
    }

    if (urlStr.startsWith(_w(NativeWebString.aboutBlank))) {
      if (_backupUrl == null || _backupUrl!.isEmpty) {
        _backupUrl = await _webConductor.currentUrl();
      }
      return NavigationDecision.prevent;
    }

    if (urlStr.contains(_w(NativeWebString.filePickerRequest))) {
      return NavigationDecision.prevent;
    }

    if (urlStr.startsWith(_w(NativeWebString.intentPrefix))) {
      final handled = await _handleIntentUrl(urlStr);
      return handled ? NavigationDecision.prevent : NavigationDecision.navigate;
    }

    if (urlStr.startsWith(_w(NativeWebString.brokenHttpsPrefix)) ||
        urlStr.startsWith(_w(NativeWebString.brokenHttpPrefix))) {
      final fixed = 'h$urlStr';
      await launchUrl(Uri.parse(fixed), mode: LaunchMode.externalApplication);
      return NavigationDecision.prevent;
    }

    final nonHttp =
        !(urlStr.startsWith(_w(NativeWebString.httpPrefix)) ||
            urlStr.startsWith(_w(NativeWebString.httpsPrefix)));

    if (_isDiiaLink(uri)) {
      final handled = await _openDiiaLink(urlStr);
      return handled ? NavigationDecision.prevent : NavigationDecision.navigate;
    }

    if (_isPayWidgetBlogLink(uri)) {
      await _openPayWidgetBlogExternally(urlStr);
      return NavigationDecision.prevent;
    }

    if (urlStr.startsWith(_w(NativeWebString.bpGlobalPrefix))) {
      await launchUrl(Uri.parse(urlStr), mode: LaunchMode.externalApplication);
      return NavigationDecision.prevent;
    }

    if (nonHttp) {
      if (Platform.isAndroid) {
        final customIntent = AndroidIntent(
          action: _w(NativeWebString.androidActionView),
          data: urlStr,
          flags: <int>[Flag.FLAG_ACTIVITY_NEW_TASK],
        );
        if (await _tryLaunchAndroidIntent(
          customIntent,
          label: 'custom scheme',
          url: urlStr,
        )) {
          return NavigationDecision.prevent;
        }
      }

      try {
        await launchUrl(
          Uri.parse(urlStr),
          mode: LaunchMode.externalApplication,
        );
      } catch (e) {
        _logWebView(
          'Content custom scheme external fallback error: $e url=$urlStr',
          level: LogLevel.warn,
        );
      }
      return NavigationDecision.prevent;
    }

    return NavigationDecision.navigate;
  }

  void _rememberMainFrameUrl(String url) {
    final normalized = url.trim();
    final uri = _toExternalHttpUri(normalized);
    if (uri == null ||
        _isPayWidgetBlogLink(uri) ||
        normalized == _lastMainFrameUrl) {
      return;
    }

    _previousMainFrameUrl = _lastMainFrameUrl;
    _lastMainFrameUrl = normalized;
    widget.onCurrentUrlChanged?.call(normalized);
  }

  bool _isDiiaLink(Uri? uri) {
    final host = uri?.host.toLowerCase();
    return host == _w(NativeWebString.diiaHost) ||
        host == _w(NativeWebString.diiaWwwHost);
  }

  bool _isPayWidgetBlogLink(Uri? uri) {
    final host = uri?.host.toLowerCase();
    return host == _w(NativeWebString.payWidgetHost) ||
        (host?.endsWith(_w(NativeWebString.payWidgetSuffix)) ?? false);
  }

  Future<void> _openPayWidgetBlogExternally(
    String url, {
    bool restoreContent = false,
  }) async {
    if (_openingPayWidgetBlogExternally) {
      return;
    }

    final externalUri = _toExternalHttpUri(url);
    if (externalUri == null) {
      return;
    }

    _openingPayWidgetBlogExternally = true;
    try {
      final opened = await _launchExternalUrlWithFallbacks(externalUri);
      _logWebView('Content payment external opened=$opened url=$url');

      if (restoreContent) {
        await _restoreWebViewAfterExternalUrl(url);
      }
    } finally {
      _openingPayWidgetBlogExternally = false;
    }
  }

  Future<void> _restoreWebViewAfterExternalUrl(String externalUrl) async {
    if (!mounted) {
      return;
    }

    try {
      if (await _webConductor.canGoBack()) {
        await _webConductor.goBack();
        return;
      }
    } catch (e) {
      _logWebView(
        'Content external url goBack restore error: $e',
        level: LogLevel.warn,
      );
    }

    for (final targetUrl in <String?>[
      _lastMainFrameUrl,
      _previousMainFrameUrl,
      widget.url,
    ]) {
      final uri = _toExternalHttpUri(targetUrl ?? '');
      if (uri == null ||
          uri.toString() == externalUrl ||
          _isPayWidgetBlogLink(uri)) {
        continue;
      }

      await _webConductor.loadRequest(uri);
      return;
    }
  }

  bool _shouldOpenGoogleAuthWebView(NavigationRequest request, Uri? uri) {
    if (_isGoogleRouteMode || !request.isMainFrame) {
      return false;
    }

    return _isGoogleAuthHost(uri);
  }

  Future<void> _openGoogleAuthWebView(String url) async {
    await _openGoogleRouteWebView(url, payMode: false);
  }

  bool _shouldOpenGooglePayWebView(NavigationRequest request, Uri? uri) {
    if (_isGoogleRouteMode || !request.isMainFrame) {
      return false;
    }

    return _isGooglePayUrl(uri);
  }

  Future<void> _openGooglePayWebView(String url) async {
    await _openGoogleRouteWebView(url, payMode: true);
  }

  Future<void> _openGoogleRouteWebView(
    String url, {
    required bool payMode,
  }) async {
    if (!mounted) {
      return;
    }

    final parentUrl = (await _webConductor.currentUrl())?.trim();
    final reloadUrl = parentUrl?.isNotEmpty == true ? parentUrl! : widget.url;
    final authReturnHost = Uri.tryParse(reloadUrl)?.host.toLowerCase();
    if (!mounted) {
      return;
    }

    final tag = payMode ? 'pay' : 'auth';
    _logWebView('Content google $tag route=$url');
    final result = await Navigator.of(context).push<String>(
      MaterialPageRoute<String>(
        fullscreenDialog: true,
        builder: (_) => WebContainerScreen(
          url: url,
          userAgent: _googleAuthUserAgent,
          googleRouteMode: true,
          authReturnHost: authReturnHost ?? '',
          onEvent: widget.onEvent,
        ),
      ),
    );

    final returnUrl = result?.trim() ?? '';
    if (!mounted) {
      return;
    }

    final nextUrl = returnUrl.isNotEmpty ? returnUrl : reloadUrl;
    _logWebView('Content google $tag reload=$nextUrl');
    await _webConductor.loadRequest(Uri.parse(nextUrl));
  }

  bool get _isGoogleRouteMode => widget.googleRouteMode;

  bool _isGoogleAuthHost(Uri? uri) {
    final host = uri?.host.toLowerCase() ?? '';
    if (host.isEmpty) {
      return false;
    }

    return host == _w(NativeWebString.accountsGoogleHost) ||
        host == _w(NativeWebString.accountsYoutubeHost) ||
        host.endsWith(_w(NativeWebString.accountsGoogleSuffix));
  }

  bool _isGoogleAssetHost(Uri? uri) {
    final host = uri?.host.toLowerCase() ?? '';
    if (host.isEmpty) {
      return false;
    }

    return _isGoogleAuthHost(uri) ||
        host == _w(NativeWebString.googleHost) ||
        host == _w(NativeWebString.googleWwwHost) ||
        host == _w(NativeWebString.gstaticHost) ||
        host.endsWith(_w(NativeWebString.gstaticSuffix)) ||
        host == _w(NativeWebString.googleusercontentHost) ||
        host.endsWith(_w(NativeWebString.googleusercontentSuffix));
  }

  bool _isGooglePayUrl(Uri? uri) {
    final host = uri?.host.toLowerCase() ?? '';
    if (host.isEmpty) {
      return false;
    }

    final path = uri?.path.toLowerCase() ?? '';
    return host == _w(NativeWebString.payGoogleHost) ||
        host == _w(NativeWebString.paymentsGoogleHost) ||
        host == _w(NativeWebString.walletGoogleHost) ||
        host.endsWith(_w(NativeWebString.payGoogleSuffix)) ||
        host.endsWith(_w(NativeWebString.paymentsGoogleSuffix)) ||
        host.endsWith(_w(NativeWebString.walletGoogleSuffix)) ||
        ((host == _w(NativeWebString.googleHost) ||
                host == _w(NativeWebString.googleWwwHost)) &&
            (path == _w(NativeWebString.payPath) ||
                path.startsWith(_w(NativeWebString.payPathPrefix))));
  }

  bool _isGoogleReturnUrl(String url) {
    final uri = Uri.tryParse(url);
    final scheme = uri?.scheme.toLowerCase() ?? '';
    if (scheme != _w(NativeWebString.schemeHttp) &&
        scheme != _w(NativeWebString.schemeHttps)) {
      return false;
    }

    if (_isGoogleAssetHost(uri) || _isGooglePayUrl(uri)) {
      return false;
    }

    final returnHost = widget.authReturnHost.trim().toLowerCase();
    if (returnHost.isEmpty) {
      return true;
    }

    final host = uri?.host.toLowerCase() ?? '';
    return host == returnHost || host.endsWith('.$returnHost');
  }

  Future<bool> _openDiiaLink(String url) async {
    try {
      if (Platform.isAndroid) {
        final diiaIntent = AndroidIntent(
          action: _w(NativeWebString.androidActionView),
          data: url,
          package: _diiaPackage,
          flags: <int>[Flag.FLAG_ACTIVITY_NEW_TASK],
        );
        await diiaIntent.launch();
        _logWebView('Content opened Diia app for url=$url');
        return true;
      }

      final opened = await launchUrl(
        Uri.parse(url),
        mode: LaunchMode.externalNonBrowserApplication,
      );
      if (opened) {
        _logWebView('Content opened external Diia app for url=$url');
        return true;
      }
    } catch (e) {
      _logWebView('Content Diia launch error: $e', level: LogLevel.warn);
    }

    try {
      await launchUrl(Uri.parse(url), mode: LaunchMode.externalApplication);
      _logWebView('Content opened Diia url externally=$url');
      return true;
    } catch (e) {
      _logWebView(
        'Content Diia external fallback error: $e',
        level: LogLevel.warn,
      );
    }

    return false;
  }

  Future<void> _handlePermissionRequest(
    WebViewPermissionRequest request,
  ) async {
    if (request.types.contains(WebViewPermissionResourceType.camera)) {
      final status = await PermissionManager.request(
        PermissionManagerPermission.camera,
      );
      if (status == PermissionManagerStatus.granted) {
        await request.grant();
        return;
      }
      await request.deny();
      return;
    }
    await request.grant();
  }

  Future<void> _handleBackPressed() async {
    if (await _webConductor.canGoBack()) {
      _logWebView('Content: back pressed -> goBack');
      await _webConductor.goBack();
      return;
    }

    if (!mounted) {
      return;
    }

    if (_isGoogleRouteMode) {
      Navigator.of(context).pop();
      return;
    }

    final confirmExit = await showWebExitDialog(context);
    if (!confirmExit) {
      if (Platform.isAndroid) {
        _logWebView('Content: exit app');
        await SystemNavigator.pop();
      }
      return;
    }
  }

  Future<bool> _handleIntentUrl(String intentUrl) async {
    try {
      final rawIntent = AndroidIntent(
        action: _w(NativeWebString.androidActionView),
        data: intentUrl,
        flags: <int>[Flag.FLAG_ACTIVITY_NEW_TASK],
      );
      if (await _tryLaunchAndroidIntent(
        rawIntent,
        label: 'raw intent',
        url: intentUrl,
      )) {
        return true;
      }

      final schemeUrl = _intentToScheme(intentUrl);
      if (schemeUrl != null) {
        final schemeIntent = AndroidIntent(
          action: _w(NativeWebString.androidActionView),
          data: schemeUrl,
          flags: <int>[Flag.FLAG_ACTIVITY_NEW_TASK],
        );
        if (await _tryLaunchAndroidIntent(
          schemeIntent,
          label: 'scheme intent',
          url: schemeUrl,
        )) {
          return true;
        }
      }

      final pkg = _extract(_w(NativeWebString.intentPackageKey), intentUrl);
      final deep =
          _extract(_w(NativeWebString.intentLinkKey), intentUrl) ??
          _extract(_w(NativeWebString.intentUrlKey), intentUrl);
      if (pkg != null && deep != null) {
        final appIntent = AndroidIntent(
          action: _w(NativeWebString.androidActionView),
          data: deep,
          package: pkg,
          flags: <int>[Flag.FLAG_ACTIVITY_NEW_TASK],
        );
        if (await _tryLaunchAndroidIntent(
          appIntent,
          label: 'package intent',
          url: deep,
        )) {
          return true;
        }
      }

      final fallbackUrl = _extract(
        _w(NativeWebString.browserFallbackKey),
        intentUrl,
      );
      if (fallbackUrl != null && fallbackUrl.isNotEmpty) {
        await launchUrl(
          Uri.parse(fallbackUrl),
          mode: LaunchMode.externalApplication,
        );
        return true;
      }

      if (pkg != null) {
        final marketIntent = AndroidIntent(
          action: _w(NativeWebString.androidActionView),
          data: '${_w(NativeWebString.marketPrefix)}$pkg',
          flags: <int>[Flag.FLAG_ACTIVITY_NEW_TASK],
        );
        await marketIntent.launch();
        return true;
      }
    } catch (e) {
      _logWebView('Content intent branch error: $e', level: LogLevel.warn);
    }
    return false;
  }

  void _logWebView(String message, {LogLevel level = LogLevel.info}) {
    unawaited(
      widget.onEvent?.call(_w(NativeWebString.webLogEvent), <String, String>{
            _w(NativeWebString.logLevelKey): level.name,
            _w(NativeWebString.logMessageKey): message,
          }) ??
          Future<void>.value(),
    );
  }

  String? _intentToScheme(String intentUrl) {
    final marker = _w(NativeWebString.intentMarker);
    final idx = intentUrl.indexOf(marker);
    if (idx == -1) {
      return null;
    }
    final path = intentUrl.substring(
      _w(NativeWebString.intentPrefix).length,
      idx,
    );
    final scheme = _extract(_w(NativeWebString.intentSchemeKey), intentUrl);
    return scheme != null
        ? '$scheme${_w(NativeWebString.schemeSeparator)}$path'
        : null;
  }

  String? _extract(String key, String intentUrl) {
    final idx = intentUrl.indexOf('$key=');
    if (idx == -1) {
      return null;
    }
    final part = intentUrl.substring(idx + key.length + 1);
    final end = part.indexOf(_w(NativeWebString.semicolon));
    final raw = end == -1 ? part : part.substring(0, end);
    return Uri.decodeComponent(raw);
  }
}

Future<bool> showWebExitDialog(BuildContext context) async {
  final result = await showDialog<bool>(
    context: context,
    barrierDismissible: true,
    builder: (ctx) => AlertDialog(
      title: Text(_w(NativeWebString.exitTitle)),
      content: Text(_w(NativeWebString.exitBody)),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(ctx).pop(true),
          child: Text(_w(NativeWebString.exitNo)),
        ),
        FilledButton(
          onPressed: () => Navigator.of(ctx).pop(false),
          child: Text(_w(NativeWebString.exitYes)),
        ),
      ],
    ),
  );

  return result ?? false;
}

class _InputFile {
  const _InputFile({
    required this.name,
    required this.type,
    required this.base64,
  });

  final String name;
  final String type;
  final String base64;

  Map<String, String> toJson() {
    return <String, String>{
      _w(NativeWebString.payloadName): name,
      _w(NativeWebString.payloadType): type,
      _w(NativeWebString.payloadBase64): base64,
    };
  }
}
