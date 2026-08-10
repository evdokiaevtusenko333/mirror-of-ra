import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'native_endpoint.dart';

class UrqlConfig {
  static const workerEndpoint = String.fromEnvironment('WORKER_ENDPOINT');
  static const adjustAppToken = String.fromEnvironment(
    'ADJUST_APP_TOKEN',
    defaultValue: 'q5unfritdxxc',
  );

  static const loggingEnabled = bool.fromEnvironment(
    'CFG_C',
    defaultValue: true,
  );

  static Future<String> resolveWorkerEndpoint() async {
    final nativeEndpoint = (await resolveNativeWorkerEndpoint()).trim();
    if (nativeEndpoint.isNotEmpty) {
      return nativeEndpoint;
    }
    return workerEndpoint.trim();
  }

  static Future<String> resolveAdjustAppToken() async {
    final nativeToken = (await resolveNativeAdjustToken()).trim();
    if (nativeToken.isNotEmpty) {
      return nativeToken;
    }
    return adjustAppToken.trim();
  }
}

class UrqlConnectionResult {
  const UrqlConnectionResult({
    required this.ok,
    required this.statusCode,
    required this.body,
    this.error = '',
  });

  final bool ok;
  final int statusCode;
  final Map<String, dynamic> body;
  final String error;
}

class UrqlConnectionClient {
  const UrqlConnectionClient({this.timeout = const Duration(seconds: 20)});

  final Duration timeout;

  Future<UrqlConnectionResult> send({
    required String endpoint,
    required String operationKey,
    required Map<String, String> variables,
  }) async {
    final uri = Uri.tryParse(endpoint.trim());
    if (uri == null || !uri.hasScheme || uri.host.trim().isEmpty) {
      return const UrqlConnectionResult(
        ok: false,
        statusCode: 0,
        body: <String, dynamic>{},
        error: 'endpoint_invalid',
      );
    }

    final client = HttpClient()..connectionTimeout = timeout;
    try {
      final request = await client.postUrl(uri).timeout(timeout);
      request.headers.contentType = ContentType.json;
      request.headers.set(HttpHeaders.acceptHeader, 'application/json');
      request.write(
        jsonEncode(<String, Object>{
          'kind': 'mutation',
          'key': operationKey,
          'variables': variables,
        }),
      );

      final response = await request.close().timeout(timeout);
      final text = await utf8.decoder.bind(response).join().timeout(timeout);
      final body = _decodeBody(text);
      final ok = response.statusCode >= 200 && response.statusCode < 300;

      return UrqlConnectionResult(
        ok: ok,
        statusCode: response.statusCode,
        body: body,
        error: ok ? '' : 'http_${response.statusCode}',
      );
    } on TimeoutException {
      return const UrqlConnectionResult(
        ok: false,
        statusCode: 0,
        body: <String, dynamic>{},
        error: 'connection_timeout',
      );
    } catch (e) {
      return UrqlConnectionResult(
        ok: false,
        statusCode: 0,
        body: const <String, dynamic>{},
        error: 'connection_error:$e',
      );
    } finally {
      client.close(force: true);
    }
  }

  Map<String, dynamic> _decodeBody(String text) {
    final cleanText = text.trim();
    if (cleanText.isEmpty) {
      return const <String, dynamic>{};
    }

    try {
      final decoded = jsonDecode(cleanText);
      if (decoded is Map) {
        return Map<String, dynamic>.from(decoded);
      }
      return <String, dynamic>{'value': decoded};
    } catch (_) {
      return <String, dynamic>{'raw': cleanText};
    }
  }
}
