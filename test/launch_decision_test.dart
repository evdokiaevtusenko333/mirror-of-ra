import 'package:book_of_ra/bootstrap/launch_decision.dart';
import 'package:book_of_ra/bootstrap/urql_connection_client.dart';
import 'package:book_of_ra/bootstrap/urql_payload_codec.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('opens a valid web URL returned by the worker response', () {
    const url = 'https://example.com/launch';
    const result = UrqlConnectionResult(
      ok: true,
      statusCode: 200,
      body: <String, dynamic>{UrqlResponseKeys.launchA: url},
    );

    final decision = LaunchDecision.fromConnection(result);

    expect(decision.mode, LaunchMode.web);
    expect(decision.launchUrl, url);
  });

  test('keeps the loader visible and retries after network failures', () {
    const result = UrqlConnectionResult(
      ok: false,
      statusCode: 503,
      body: <String, dynamic>{},
      error: 'http_503',
    );

    final decision = LaunchDecision.fromConnection(result);

    expect(decision.mode, LaunchMode.wait);
    expect(decision.reason, 'http_503');
    expect(decision.retryAfterMs, 3000);
  });

  test('rejects a non-http launch target without revealing the game', () {
    const result = UrqlConnectionResult(
      ok: true,
      statusCode: 200,
      body: <String, dynamic>{UrqlResponseKeys.launchA: 'javascript:alert(1)'},
    );

    final decision = LaunchDecision.fromConnection(result);

    expect(decision.mode, LaunchMode.wait);
  });

  test('opens the game only for an explicit game response', () {
    const result = UrqlConnectionResult(
      ok: true,
      statusCode: 200,
      body: <String, dynamic>{UrqlResponseKeys.phase: 'g0'},
    );

    final decision = LaunchDecision.fromConnection(result);

    expect(decision.mode, LaunchMode.game);
  });
}
