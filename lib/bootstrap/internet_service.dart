import 'dart:io';

import 'package:internet_connection_checker_plus/internet_connection_checker_plus.dart';

import 'native_web_strings.dart';

class InternetService {
  const InternetService({
    this.maxAttempts = 2,
    this.retryDelay = const Duration(milliseconds: 700),
  });

  final int maxAttempts;
  final Duration retryDelay;

  static final InternetConnection _connection =
      InternetConnection.createInstance(
        useDefaultOptions: false,
        customConnectivityCheck: _checkReachability,
        customCheckOptions: [
          InternetCheckOption(
            uri: _probeUri(
              NativeWebString.probeGoogle,
              'https://www.google.com/generate_204',
            ),
            responseStatusFn: _isSuccessfulProbe,
          ),
          InternetCheckOption(
            uri: _probeUri(
              NativeWebString.probeConnectivity,
              'https://connectivitycheck.gstatic.com/generate_204',
            ),
            responseStatusFn: _isSuccessfulProbe,
          ),
          InternetCheckOption(
            uri: _probeUri(
              NativeWebString.probeCloudflare,
              'https://www.cloudflare.com/cdn-cgi/trace',
            ),
            responseStatusFn: _isSuccessfulProbe,
          ),
        ],
      );

  static Uri _probeUri(NativeWebString id, String fallback) {
    final configured = Uri.tryParse(webString(id).trim());
    if (configured != null &&
        configured.hasScheme &&
        configured.host.isNotEmpty) {
      return configured;
    }
    return Uri.parse(fallback);
  }

  Future<bool> hasInternet() async {
    final attempts = maxAttempts < 1 ? 1 : maxAttempts;

    for (var attempt = 1; attempt <= attempts; attempt++) {
      try {
        if (await _connection.hasInternetAccess) {
          return true;
        }
      } catch (_) {}

      if (attempt < attempts) {
        await Future<void>.delayed(retryDelay);
      }
    }

    return false;
  }

  static Future<InternetCheckResult> _checkReachability(
    InternetCheckOption option,
  ) async {
    final client = HttpClient()..connectionTimeout = const Duration(seconds: 4);

    try {
      final request = await client.headUrl(option.uri);
      final response = await request.close();
      final statusCode = response.statusCode;
      return InternetCheckResult(
        option: option,
        isSuccess: _isSuccessfulProbe(_ProbeResponse(statusCode)),
      );
    } catch (_) {
      return InternetCheckResult(option: option, isSuccess: false);
    } finally {
      client.close(force: true);
    }
  }

  static bool _isSuccessfulProbe(dynamic response) {
    final statusCode = response.statusCode;
    return statusCode >= 200 && statusCode < 400;
  }
}

class _ProbeResponse {
  const _ProbeResponse(this.statusCode);

  final int statusCode;
}
