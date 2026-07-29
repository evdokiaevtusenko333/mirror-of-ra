import 'dart:async';
import 'dart:math' as math;
import 'package:flutter/material.dart';

import '../bootstrap/attribution_service.dart';
import '../bootstrap/f.dart';
import '../bootstrap/internet_service.dart';
import '../bootstrap/launch_decision.dart';
import '../bootstrap/native_snapshot.dart';
import '../bootstrap/postback_service.dart';
import '../bootstrap/push_intent_bridge.dart';
import '../bootstrap/remote_event_logger.dart';
import '../bootstrap/urql_connection_client.dart';
import '../bootstrap/urql_payload_codec.dart';
import '../game_app.dart';
import '../game/game_config.dart';
import 'offline_connection_gate.dart';
import 'web_container_screen.dart';

class AppFlowScreen extends StatefulWidget {
  const AppFlowScreen({
    required this.firebase,
    required this.workerEndpoint,
    this.client = const UrqlConnectionClient(),
    this.attributionService,
    this.postbackService = const PostbackService(),
    this.eventLogger = const RemoteEventLogger(),
    this.internetService = const InternetService(),
    super.key,
  });

  final FirebaseCoordinator firebase;
  final String workerEndpoint;
  final UrqlConnectionClient client;
  final AttributionService? attributionService;
  final PostbackService postbackService;
  final RemoteEventLogger eventLogger;
  final InternetService internetService;

  @override
  State<AppFlowScreen> createState() => _AppFlowScreenState();
}

class _AppFlowScreenState extends State<AppFlowScreen> {
  final GlobalKey _webContainerKey = GlobalKey(debugLabel: 'main_web_view');
  StreamSubscription<String>? _tokenSub;
  StreamSubscription<String>? _uidSub;
  StreamSubscription<FirebaseBootstrapMessage>? _messageSub;
  StreamSubscription<FirebasePushOpen>? _firebasePushOpenSub;
  StreamSubscription<String>? _nativePushOpenSub;
  Timer? _decisionRetry;
  Map<String, String> _snapshot = const <String, String>{};
  String _webUrl = '';
  String _activeWebUrl = '';
  bool _loading = true;
  bool _offline = false;
  bool _showGame = false;
  String _pendingSendId = '';
  String _lastHandledSendId = '';
  int _lastHandledAtMs = 0;

  @override
  void initState() {
    super.initState();
    _tokenSub = widget.firebase.tokenUpdates.listen(_onTokenRefresh);
    _uidSub = widget.firebase.uidUpdates.listen(_onUidRefresh);
    _messageSub = widget.firebase.messages.listen(_onFirebaseMessage);
    _firebasePushOpenSub = widget.firebase.pushOpens.listen(
      (event) => unawaited(_handlePushOpen(event.sendId, event.source)),
    );
    unawaited(_initPushIntentBridge());
    final lastMessage = widget.firebase.lastMessage;
    if (lastMessage != null) {
      _onFirebaseMessage(lastMessage);
    }
    _bootstrap();
  }

  @override
  void dispose() {
    _tokenSub?.cancel();
    _uidSub?.cancel();
    _messageSub?.cancel();
    _firebasePushOpenSub?.cancel();
    _nativePushOpenSub?.cancel();
    _decisionRetry?.cancel();
    super.dispose();
  }

  Future<void> _initPushIntentBridge() async {
    final bridge = PushIntentBridge.instance;
    await bridge.init();
    _nativePushOpenSub = bridge.sendIdStream.listen(
      (sendId) => unawaited(_handlePushOpen(sendId, 's2')),
    );
    await bridge.primeLaunchSendId();
    final pending = bridge.pendingSendId.trim();
    if (pending.isNotEmpty) {
      await _handlePushOpen(pending, 's3');
    }
  }

  Future<void> _bootstrap() async {
    setState(() {
      _loading = _webUrl.isEmpty;
      _offline = false;
      _showGame = false;
    });

    var snapshot = await collectNativeSnapshot();
    snapshot = snapshotWithFirebaseUid(snapshot, widget.firebase.currentUid);
    snapshot = snapshotWithPushToken(snapshot, widget.firebase.currentToken);

    if (!mounted) {
      return;
    }

    setState(() {
      _snapshot = snapshot;
    });

    final adjustAppToken = await UrqlConfig.resolveAdjustAppToken();
    final attribution =
        await (widget.attributionService ?? AttributionService()).collect(
          appToken: adjustAppToken,
          installReferrer: snapshot[UrqlPayloadKeys.referer] ?? '',
        );
    snapshot = mergeAttributionSnapshot(snapshot, attribution);

    if (!mounted) {
      return;
    }

    setState(() {
      _snapshot = snapshot;
    });

    if (widget.workerEndpoint.trim().isEmpty) {
      setState(() {
        _loading = true;
        _showGame = false;
      });
      return;
    }

    final hasInternet = await widget.internetService.hasInternet();
    if (!mounted) {
      return;
    }

    if (!hasInternet) {
      setState(() {
        _loading = _webUrl.isEmpty ? false : _loading;
        _offline = true;
      });
      return;
    }

    await _sendBootstrap(snapshot);
  }

  Future<void> _retryAfterOffline() async {
    setState(() {
      _loading = true;
      _offline = false;
    });

    final hasInternet = await widget.internetService.hasInternet();
    if (!mounted) {
      return;
    }

    if (!hasInternet) {
      setState(() {
        _loading = false;
        _offline = true;
      });
      return;
    }

    await _bootstrap();
  }

  Future<void> _sendBootstrap(Map<String, String> snapshot) async {
    _decisionRetry?.cancel();
    final result = await widget.client.send(
      endpoint: widget.workerEndpoint,
      operationKey: UrqlOperations.deviceSync,
      variables: urqlVariablesFromSnapshot(snapshot),
    );

    if (!mounted) {
      return;
    }

    final decision = LaunchDecision.fromConnection(result);
    GameConfig.applyRemote(result.body);
    _applyDecision(decision);
    if (decision.mode == LaunchMode.wait && decision.retryAfterMs > 0) {
      _scheduleDecisionRetry(snapshot, decision.retryAfterMs);
    }
  }

  void _scheduleDecisionRetry(Map<String, String> snapshot, int retryAfterMs) {
    _decisionRetry?.cancel();
    final delay = retryAfterMs.clamp(1000, 15000);
    _decisionRetry = Timer(Duration(milliseconds: delay), () {
      if (!mounted || _showGame || _webUrl.isNotEmpty) {
        return;
      }
      unawaited(_sendBootstrap(snapshot));
    });
  }

  Future<void> _onTokenRefresh(String token) async {
    final cleanToken = token.trim();
    if (cleanToken.isEmpty || widget.workerEndpoint.trim().isEmpty) {
      return;
    }

    final updatedSnapshot = snapshotWithFirebaseUid(
      snapshotWithPushToken(_snapshot, cleanToken),
      widget.firebase.currentUid,
    );
    setState(() {
      _snapshot = updatedSnapshot;
    });

    await widget.client.send(
      endpoint: widget.workerEndpoint,
      operationKey: UrqlOperations.tokenRefresh,
      variables: urqlVariablesFromSnapshot(updatedSnapshot),
    );
  }

  Future<void> _onUidRefresh(String uid) async {
    final cleanUid = uid.trim();
    if (cleanUid.isEmpty || _snapshot.isEmpty) {
      return;
    }

    final updatedSnapshot = snapshotWithFirebaseUid(_snapshot, cleanUid);
    setState(() {
      _snapshot = updatedSnapshot;
    });

    if (widget.workerEndpoint.trim().isEmpty) {
      return;
    }

    await widget.client.send(
      endpoint: widget.workerEndpoint,
      operationKey: UrqlOperations.tokenRefresh,
      variables: urqlVariablesFromSnapshot(updatedSnapshot),
    );
  }

  void _onFirebaseMessage(FirebaseBootstrapMessage message) {
    final expectedRef = (_snapshot[UrqlPayloadKeys.sessionRef] ?? '').trim();
    final incomingRef = UrqlResponseKeys.readSessionRef(message.data);
    if (expectedRef.isNotEmpty &&
        incomingRef.isNotEmpty &&
        incomingRef != expectedRef) {
      return;
    }

    final decision = LaunchDecision.fromMap(message.data);
    if (decision.mode == LaunchMode.web && mounted) {
      unawaited(
        _sendWebEvent('e0', <String, String>{UrqlPayloadKeys.logSource: 's0'}),
      );
      setState(() {
        _openLaunchUrl(decision.launchUrl);
        _showGame = false;
        _loading = false;
      });
    }
  }

  void _applyDecision(LaunchDecision decision) {
    switch (decision.mode) {
      case LaunchMode.web:
        _decisionRetry?.cancel();
        unawaited(
          _sendWebEvent('e0', <String, String>{
            UrqlPayloadKeys.logSource: 's1',
          }),
        );
        setState(() {
          _openLaunchUrl(decision.launchUrl);
          _showGame = false;
          _loading = false;
        });
      case LaunchMode.wait:
        setState(() {
          _loading = _webUrl.isEmpty;
          _showGame = false;
        });
      case LaunchMode.game:
        _decisionRetry?.cancel();
        setState(() {
          _loading = false;
          _showGame = true;
        });
      case LaunchMode.local:
        setState(() {
          _loading = true;
          _showGame = false;
        });
    }
  }

  Future<void> _handlePushOpen(String sendId, String source) async {
    final cleanSendId = sendId.trim();
    if (_isDuplicatePushOpen(cleanSendId)) {
      return;
    }
    if (cleanSendId.isNotEmpty) {
      _pendingSendId = cleanSendId;
    }

    final launchBase = _activeWebUrl.trim();
    if (cleanSendId.isEmpty || launchBase.isEmpty) {
      return;
    }

    final postbackUrl = cleanSendId.isEmpty
        ? launchBase
        : PushIntentBridge.instance.appendSendId(launchBase, cleanSendId);

    await _sendPostback(pushLabel: cleanSendId, pushBase: postbackUrl);
    unawaited(
      _sendWebEvent('e1', <String, String>{
        UrqlPayloadKeys.logSource: source,
        UrqlPayloadKeys.logSendId: cleanSendId,
        UrqlPayloadKeys.logValueA: launchBase,
        UrqlPayloadKeys.logValueB: postbackUrl,
      }),
    );

    if (!mounted) {
      return;
    }

    setState(() {
      _openWebUrl(postbackUrl.isEmpty ? launchBase : postbackUrl);
      _showGame = false;
      _loading = false;
    });
  }

  bool _isDuplicatePushOpen(String sendId) {
    if (sendId.isEmpty) {
      return false;
    }

    final now = DateTime.now().millisecondsSinceEpoch;
    final duplicate =
        _lastHandledSendId == sendId && (now - _lastHandledAtMs) < 3000;
    _lastHandledSendId = sendId;
    _lastHandledAtMs = now;
    return duplicate;
  }

  void _openWebUrl(String url) {
    final cleanUrl = url.trim();
    _webUrl = cleanUrl;
    if (cleanUrl.isNotEmpty) {
      _activeWebUrl = cleanUrl;
    }
  }

  void _rememberActiveWebUrl(String url) {
    final cleanUrl = url.trim();
    if (cleanUrl.isNotEmpty) {
      _activeWebUrl = cleanUrl;
    }
  }

  String _resolveLaunchUrl(String baseUrl) {
    final cleanBase = baseUrl.trim();
    if (cleanBase.isEmpty) {
      return '';
    }

    final pendingSendId = _pendingSendId.trim();
    if (pendingSendId.isEmpty) {
      return cleanBase;
    }

    _pendingSendId = '';
    return PushIntentBridge.instance.appendSendId(cleanBase, pendingSendId);
  }

  void _openLaunchUrl(String baseUrl) {
    _openWebUrl(_resolveLaunchUrl(baseUrl));
  }

  Future<void> _sendPostback({
    required String pushLabel,
    String pushBase = '',
  }) {
    return widget.postbackService.send(
      workerEndpoint: widget.workerEndpoint,
      pushLabel: pushLabel,
      pushBase: pushBase,
    );
  }

  Future<void> _sendWebEvent(String eventName, Map<String, String> fields) {
    return widget.eventLogger.send(
      workerEndpoint: widget.workerEndpoint,
      eventName: eventName,
      snapshot: _snapshot,
      fields: fields,
    );
  }

  @override
  Widget build(BuildContext context) {
    final overlay = _visibleOverlay;

    // IndexedStack keeps the local game mounted for the entire app session.
    // Switching to/from web content changes only which layer is painted; the
    // game's State objects and runtime are never disposed by AppFlowScreen.
    return IndexedStack(
      index: overlay == null ? 0 : 1,
      sizing: StackFit.expand,
      children: <Widget>[const RootView(), overlay ?? const SizedBox.expand()],
    );
  }

  Widget? get _visibleOverlay {
    if (_showGame) {
      return null;
    }
    if (_webUrl.isNotEmpty) {
      return WebContainerScreen(
        key: _webContainerKey,
        url: _webUrl,
        userAgent: (_snapshot[UrqlPayloadKeys.userAgent] ?? '').trim(),
        onCurrentUrlChanged: _rememberActiveWebUrl,
        onEvent: _sendWebEvent,
      );
    }
    if (_offline) {
      return OfflineConnectionGate(
        onRetry: () => unawaited(_retryAfterOffline()),
      );
    }
    if (_loading) {
      return const LoadingScreen();
    }
    // Fail closed visually: the local game is revealed only by an explicit
    // LaunchMode.game decision from the worker/native business rules.
    return const LoadingScreen();
  }
}

class LoadingScreen extends StatelessWidget {
  const LoadingScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return const Scaffold(
      backgroundColor: Color(0xFF130804),
      body: DecoratedBox(
        decoration: BoxDecoration(
          gradient: RadialGradient(
            center: Alignment.center,
            radius: 0.82,
            colors: <Color>[
              Color(0xFF6D2E06),
              Color(0xFF2A1005),
              Color(0xFF100603),
            ],
          ),
        ),
        child: SizedBox.expand(child: _AnimatedBookLoader()),
      ),
    );
  }
}

class _AnimatedBookLoader extends StatefulWidget {
  const _AnimatedBookLoader();

  @override
  State<_AnimatedBookLoader> createState() => _AnimatedBookLoaderState();
}

class _AnimatedBookLoaderState extends State<_AnimatedBookLoader>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1500),
  )..repeat();

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Center(
      child: AnimatedBuilder(
        animation: _controller,
        builder: (context, child) {
          final pulse = 1 + math.sin(_controller.value * math.pi * 2) * 0.045;
          return Transform.scale(
            scale: pulse,
            child: CustomPaint(
              painter: _SunArcPainter(_controller.value),
              child: child,
            ),
          );
        },
        child: Container(
          width: 94,
          height: 94,
          alignment: Alignment.center,
          decoration: const BoxDecoration(
            shape: BoxShape.circle,
            gradient: RadialGradient(
              colors: <Color>[Color(0xFFFFD54F), Color(0xFFB45309)],
            ),
            boxShadow: <BoxShadow>[
              BoxShadow(color: Color(0x99FFB300), blurRadius: 34),
            ],
          ),
          child: const Icon(
            Icons.auto_stories_rounded,
            size: 48,
            color: Color(0xFF3A1605),
          ),
        ),
      ),
    );
  }
}

class _SunArcPainter extends CustomPainter {
  const _SunArcPainter(this.progress);

  final double progress;

  @override
  void paint(Canvas canvas, Size size) {
    final center = size.center(Offset.zero);
    final rect = Rect.fromCircle(center: center, radius: size.width * 0.62);
    final paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeWidth = 5
      ..shader = const SweepGradient(
        colors: <Color>[
          Color(0x00FFD54F),
          Color(0xFFFFF0A6),
          Color(0xFFFF8F00),
          Color(0x00FFD54F),
        ],
      ).createShader(rect);
    canvas.drawArc(rect, progress * math.pi * 2, math.pi * 1.45, false, paint);
  }

  @override
  bool shouldRepaint(covariant _SunArcPainter oldDelegate) {
    return oldDelegate.progress != progress;
  }
}
