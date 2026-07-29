import 'dart:async';

import 'package:flutter/services.dart';

import 'native_business_service.dart';

class PushIntentBridge {
  PushIntentBridge._();

  static final PushIntentBridge instance = PushIntentBridge._();
  static const MethodChannel _channel = MethodChannel('a.b/c');

  final StreamController<String> _sendIdController =
      StreamController<String>.broadcast();

  bool _initialized = false;
  String _pendingSendId = '';

  Stream<String> get sendIdStream => _sendIdController.stream;

  String get pendingSendId => _pendingSendId;

  Future<void> init() async {
    if (_initialized) {
      return;
    }

    _channel.setMethodCallHandler(_handleMethodCall);
    _initialized = true;
  }

  Future<void> primeLaunchSendId() async {
    await init();
    try {
      final sendId = await _channel.invokeMethod<String>('m0');
      _store(sendId, emit: false);
    } catch (_) {}
  }

  String appendSendId(String url, String sendId) {
    final cleanUrl = url.trim();
    final cleanSendId = sendId.trim();
    if (cleanUrl.isEmpty || cleanSendId.isEmpty) {
      return cleanUrl;
    }

    final nativeResult = NativeBusinessService.instance.appendSendId(
      cleanUrl,
      cleanSendId,
    );
    if (nativeResult != null && nativeResult.isNotEmpty) {
      return nativeResult;
    }

    final uri = Uri.tryParse(cleanUrl);
    if (uri == null) {
      final separator = cleanUrl.contains('?') ? '&' : '?';
      return '$cleanUrl${separator}sendid=${Uri.encodeQueryComponent(cleanSendId)}';
    }

    final query = Map<String, String>.from(uri.queryParameters);
    query['sendid'] = cleanSendId;
    return uri.replace(queryParameters: query).toString();
  }

  Future<void> _handleMethodCall(MethodCall call) async {
    if (call.method != 'm1') {
      throw MissingPluginException('Unhandled method: ${call.method}');
    }

    final args = Map<String, dynamic>.from(call.arguments as Map? ?? const {});
    _store(args['sendid']?.toString(), emit: true);
  }

  void _store(String? sendId, {required bool emit}) {
    final cleanSendId = sendId?.trim() ?? '';
    if (cleanSendId.isEmpty) {
      return;
    }

    _pendingSendId = cleanSendId;
    if (emit) {
      _sendIdController.add(cleanSendId);
    }
  }
}
