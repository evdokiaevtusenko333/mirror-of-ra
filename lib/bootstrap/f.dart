import 'dart:async';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';

import 'urql_payload_codec.dart';

@pragma('vm:entry-point')
Future<void> bg0(RemoteMessage message) async {
  await Firebase.initializeApp();
}

const _pushChannelId = 'c0';
const _pushChannelName = 'Book of Scarab';
const _pushFallbackTitle = '';

class FirebaseBootstrapMessage {
  const FirebaseBootstrapMessage(this.data);

  final Map<String, String> data;
}

class FirebasePushOpen {
  const FirebasePushOpen({required this.sendId, required this.source});

  final String sendId;
  final String source;
}

class FirebaseCoordinator {
  FirebaseCoordinator() : _disabled = false;

  FirebaseCoordinator.disabled({String token = '', String uid = ''})
    : _disabled = true,
      _currentToken = token.trim(),
      _currentUid = uid.trim(),
      _started = true;

  final bool _disabled;
  final StreamController<String> _tokenRefreshController =
      StreamController<String>.broadcast();
  final StreamController<String> _uidRefreshController =
      StreamController<String>.broadcast();
  final StreamController<FirebaseBootstrapMessage> _messageController =
      StreamController<FirebaseBootstrapMessage>.broadcast();
  final StreamController<FirebasePushOpen> _pushOpenController =
      StreamController<FirebasePushOpen>.broadcast();
  final FlutterLocalNotificationsPlugin _localNotifications =
      FlutterLocalNotificationsPlugin();

  StreamSubscription<String>? _tokenSub;
  StreamSubscription<User?>? _authSub;
  StreamSubscription<RemoteMessage>? _onMessageSub;
  StreamSubscription<RemoteMessage>? _onOpenSub;
  bool _started = false;
  bool _backgroundHandlerRegistered = false;
  String _currentToken = '';
  String _currentUid = '';
  FirebaseBootstrapMessage? _lastMessage;

  String get currentToken => _currentToken;

  String get currentUid => _currentUid;

  FirebaseBootstrapMessage? get lastMessage => _lastMessage;

  Stream<String> get tokenUpdates => _tokenRefreshController.stream;

  Stream<String> get uidUpdates => _uidRefreshController.stream;

  Stream<FirebaseBootstrapMessage> get messages => _messageController.stream;

  Stream<FirebasePushOpen> get pushOpens => _pushOpenController.stream;

  Future<void> start({
    Duration tokenTimeout = const Duration(seconds: 15),
  }) async {
    if (_disabled || _started) {
      return;
    }

    try {
      _registerBackgroundHandler();
      await Firebase.initializeApp();
      await _startAuth(timeout: tokenTimeout);

      final messaging = FirebaseMessaging.instance;
      await messaging.setAutoInitEnabled(true);
      await _requestPermission(messaging);
      await _initLocalNotifications();
      await _requestLocalNotificationPermission();
      await _handleLocalNotificationLaunch();

      _onMessageSub = FirebaseMessaging.onMessage.listen(
        _handleForegroundMessage,
      );
      _onOpenSub = FirebaseMessaging.onMessageOpenedApp.listen(
        _handleOpenedMessage,
      );
      _tokenSub = messaging.onTokenRefresh.listen(_setToken);

      final initialMessage = await messaging.getInitialMessage();
      if (initialMessage != null) {
        _handleOpenedMessage(initialMessage);
      }

      final token = await fetchToken(timeout: tokenTimeout);
      if (token.isNotEmpty) {
        _setToken(token);
      }
    } catch (_) {
      // Firebase is optional for local diagnostics. The app keeps running and
      // will send an empty token until a later build/environment provides one.
    } finally {
      _started = true;
    }
  }

  Future<String> fetchToken({
    Duration timeout = const Duration(seconds: 15),
  }) async {
    if (_disabled) {
      return _currentToken;
    }

    try {
      final token = await FirebaseMessaging.instance.getToken().timeout(
        timeout,
      );
      return token?.trim() ?? '';
    } on TimeoutException {
      return '';
    } catch (_) {
      return '';
    }
  }

  Future<void> dispose() async {
    await _tokenSub?.cancel();
    await _authSub?.cancel();
    await _onMessageSub?.cancel();
    await _onOpenSub?.cancel();
    await _tokenRefreshController.close();
    await _uidRefreshController.close();
    await _messageController.close();
    await _pushOpenController.close();
  }

  void injectMessageForTest(Map<String, String> data) {
    final message = FirebaseBootstrapMessage(Map<String, String>.from(data));
    _lastMessage = message;
    _messageController.add(message);
  }

  void _registerBackgroundHandler() {
    if (_backgroundHandlerRegistered) {
      return;
    }
    FirebaseMessaging.onBackgroundMessage(bg0);
    _backgroundHandlerRegistered = true;
  }

  Future<void> _requestPermission(FirebaseMessaging messaging) async {
    try {
      await messaging.requestPermission(alert: true, badge: true, sound: true);
    } catch (_) {
      // Permission requests are best-effort. Data messages can still be handled.
    }
  }

  void _setToken(String token) {
    final cleanToken = token.trim();
    if (cleanToken.isEmpty || cleanToken == _currentToken) {
      return;
    }
    _currentToken = cleanToken;
    _tokenRefreshController.add(cleanToken);
  }

  Future<void> _startAuth({required Duration timeout}) async {
    try {
      final auth = FirebaseAuth.instance;
      _authSub = auth.authStateChanges().listen((user) {
        _setUid(user?.uid ?? '');
      });

      final existingUid = _readCurrentAuthUid();
      if (existingUid.isNotEmpty) {
        _setUid(existingUid);
        return;
      }

      final credential = await auth.signInAnonymously().timeout(timeout);
      _setUid(credential.user?.uid ?? _readCurrentAuthUid());
    } on TimeoutException {
      _setUid(_readCurrentAuthUid());
    } catch (_) {
      _setUid(_readCurrentAuthUid());
    }
  }

  String _readCurrentAuthUid() {
    try {
      return FirebaseAuth.instance.currentUser?.uid.trim() ?? '';
    } catch (_) {
      return '';
    }
  }

  void _setUid(String uid) {
    final cleanUid = uid.trim();
    if (cleanUid.isEmpty || cleanUid == _currentUid) {
      return;
    }
    _currentUid = cleanUid;
    _uidRefreshController.add(cleanUid);
  }

  void _handleMessage(RemoteMessage message) {
    final data = <String, String>{
      for (final entry in message.data.entries)
        entry.key.toString(): entry.value.toString(),
    };
    final bootstrapMessage = FirebaseBootstrapMessage(data);
    _lastMessage = bootstrapMessage;
    _messageController.add(bootstrapMessage);
  }

  Future<void> _handleOpenedMessage(RemoteMessage message) async {
    if (_isBootstrapMessageData(message.data)) {
      _handleMessage(message);
      return;
    }

    _emitPushOpen(_sendIdFromData(message.data), 's4');
  }

  Future<void> _handleForegroundMessage(RemoteMessage message) async {
    if (_isBootstrapMessageData(message.data)) {
      _handleMessage(message);
      return;
    }

    await _showLocalPushNotification(message);
  }

  Future<void> _initLocalNotifications() async {
    const settings = InitializationSettings(
      android: AndroidInitializationSettings('@mipmap/ic_launcher'),
    );
    await _localNotifications.initialize(
      settings: settings,
      onDidReceiveNotificationResponse: (response) {
        _emitPushOpen(response.payload?.trim() ?? '', 's5');
      },
    );
  }

  Future<void> _requestLocalNotificationPermission() async {
    try {
      await _localNotifications
          .resolvePlatformSpecificImplementation<
            AndroidFlutterLocalNotificationsPlugin
          >()
          ?.requestNotificationsPermission();
    } catch (_) {}
  }

  Future<void> _handleLocalNotificationLaunch() async {
    try {
      final details = await _localNotifications
          .getNotificationAppLaunchDetails();
      if (details?.didNotificationLaunchApp != true) {
        return;
      }
      _emitPushOpen(details?.notificationResponse?.payload?.trim() ?? '', 's6');
    } catch (_) {}
  }

  Future<void> _showLocalPushNotification(RemoteMessage message) async {
    final data = message.data;
    final notification = message.notification;
    final title = _firstNotEmpty(
      notification?.title,
      data['title']?.toString(),
      _pushFallbackTitle,
    );
    final body = _firstNotEmpty(
      notification?.body,
      data['body']?.toString(),
      '',
    );
    final sendId = _sendIdFromData(data);

    await _localNotifications.show(
      id: DateTime.now().millisecondsSinceEpoch.remainder(0x7fffffff),
      title: title,
      body: body,
      notificationDetails: const NotificationDetails(
        android: AndroidNotificationDetails(
          _pushChannelId,
          _pushChannelName,
          importance: Importance.defaultImportance,
          priority: Priority.defaultPriority,
          autoCancel: true,
        ),
      ),
      payload: sendId,
    );
  }

  void _emitPushOpen(String sendId, String source) {
    _pushOpenController.add(
      FirebasePushOpen(sendId: sendId.trim(), source: source),
    );
  }
}

bool _isBootstrapMessageData(Map<String, dynamic> data) {
  if (_sendIdFromData(data).isNotEmpty) {
    return false;
  }

  final eventType = _firstDataValue(data, <String>[
    UrqlResponseKeys.deliveryKind,
    'type',
  ]).toLowerCase();
  if (eventType == 'b0') {
    return true;
  }

  final hasRequestId = UrqlResponseKeys.readSessionRef(data).isNotEmpty;
  final hasPayload = _firstDataValue(data, <String>[
    ...UrqlResponseKeys.launchTargets,
    UrqlResponseKeys.detail,
  ]).isNotEmpty;

  return hasRequestId && hasPayload;
}

String _sendIdFromData(Map<String, dynamic> data) {
  return _firstDataValue(data, const <String>['sendid', 'sendId', 'send_id']);
}

String _firstDataValue(Map<String, dynamic> data, List<String> keys) {
  for (final key in keys) {
    final value = data[key]?.toString().trim() ?? '';
    if (value.isNotEmpty) {
      return value;
    }
  }
  return '';
}

String _firstNotEmpty(String? first, String? second, String fallback) {
  final cleanFirst = first?.trim() ?? '';
  if (cleanFirst.isNotEmpty) {
    return cleanFirst;
  }

  final cleanSecond = second?.trim() ?? '';
  if (cleanSecond.isNotEmpty) {
    return cleanSecond;
  }

  return fallback;
}
