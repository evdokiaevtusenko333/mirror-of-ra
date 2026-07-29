import 'urql_connection_client.dart';
import 'urql_payload_codec.dart';
import 'native_business_service.dart';

enum LaunchMode { local, web, wait, game }

class LaunchDecision {
  const LaunchDecision._({
    required this.mode,
    this.launchUrl = '',
    this.reason = '',
    this.retryAfterMs = 0,
  });

  const LaunchDecision.local(String reason)
    : this._(mode: LaunchMode.local, reason: reason);

  const LaunchDecision.web(String launchUrl)
    : this._(mode: LaunchMode.web, launchUrl: launchUrl);

  const LaunchDecision.wait({String reason = 'q1', int retryAfterMs = 0})
    : this._(mode: LaunchMode.wait, reason: reason, retryAfterMs: retryAfterMs);

  const LaunchDecision.game([String reason = 'g0'])
    : this._(mode: LaunchMode.game, reason: reason);

  final LaunchMode mode;
  final String launchUrl;
  final String reason;
  final int retryAfterMs;

  static LaunchDecision fromConnection(UrqlConnectionResult result) {
    if (!result.ok) {
      return LaunchDecision.wait(
        reason: result.error.isEmpty ? 'connection_error' : result.error,
        retryAfterMs: 3000,
      );
    }

    return fromMap(result.body);
  }

  static LaunchDecision fromMap(Map<String, dynamic> data) {
    final native = NativeBusinessService.instance.evaluateLaunchDecision(data);
    if (native != null) {
      final mode = native['mode']?.toString() ?? '';
      final reason = native['reason']?.toString() ?? '';
      final retry = int.tryParse(native['retry']?.toString() ?? '') ?? 0;
      switch (mode) {
        case 'web':
          return LaunchDecision.web(native['url']?.toString() ?? '');
        case 'game':
          return LaunchDecision.game(reason);
        case 'wait':
          return LaunchDecision.wait(reason: reason, retryAfterMs: retry);
        case 'local':
          return LaunchDecision.wait(
            reason: reason.isEmpty ? 'l0' : reason,
            retryAfterMs: retry,
          );
      }
    }

    final launchUrl = extractLaunchUrl(data);
    if (launchUrl.isNotEmpty) {
      return LaunchDecision.web(launchUrl);
    }

    final state = _read(data, <String>[UrqlResponseKeys.phase]).toLowerCase();
    final needPush = _boolLike(
      _read(data, <String>[UrqlResponseKeys.holdForToken]),
    );
    final waitForFirebase = _boolLike(
      _read(data, <String>[UrqlResponseKeys.holdForDelivery]),
    );
    final blocked = _boolLike(
      _read(data, <String>[UrqlResponseKeys.routeLocal]),
    );
    final reason = _read(data, <String>[UrqlResponseKeys.detail]);

    if (blocked || _isGameState(state) || _isGameState(reason)) {
      return LaunchDecision.game(reason.isEmpty ? 'g0' : reason);
    }

    if (needPush || state == 'q0') {
      return LaunchDecision.wait(
        reason: 'q0',
        retryAfterMs: _retryAfterMs(data),
      );
    }

    if (waitForFirebase || state == 'q1' || state == 'q2') {
      return LaunchDecision.wait(
        reason: 'q1',
        retryAfterMs: _retryAfterMs(data),
      );
    }

    return LaunchDecision.wait(
      reason: reason.isEmpty ? 'l0' : reason,
      retryAfterMs: _retryAfterMs(data),
    );
  }

  static String extractLaunchUrl(Map<String, dynamic> data) {
    final raw = _read(data, UrqlResponseKeys.launchTargets);
    final uri = Uri.tryParse(raw);
    if (uri == null) {
      return '';
    }

    final scheme = uri.scheme.toLowerCase();
    if ((scheme != 'http' && scheme != 'https') || uri.host.trim().isEmpty) {
      return '';
    }

    return uri.toString();
  }

  static String _read(Map<String, dynamic> data, List<String> keys) {
    for (final key in keys) {
      final value = data[key]?.toString().trim() ?? '';
      if (value.isNotEmpty) {
        return value;
      }
    }
    return '';
  }

  static bool _boolLike(String value) {
    final clean = value.trim().toLowerCase();
    return clean == 'true' || clean == '1' || clean == 'yes';
  }

  static bool _isGameState(String value) {
    final clean = value.trim().toLowerCase();
    return clean == 'g0' || clean == 'g1';
  }

  static int _retryAfterMs(Map<String, dynamic> data) {
    final raw = _read(data, <String>[UrqlResponseKeys.retryMs]);
    return (int.tryParse(raw) ?? 0).clamp(0, 15000).toInt();
  }
}
