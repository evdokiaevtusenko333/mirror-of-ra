import 'urql_connection_client.dart';
import 'urql_payload_codec.dart';

class RemoteEventLogger {
  const RemoteEventLogger({this.client = const UrqlConnectionClient()});

  final UrqlConnectionClient client;

  Future<void> send({
    required String workerEndpoint,
    required String eventName,
    required Map<String, String> snapshot,
    Map<String, String> fields = const <String, String>{},
  }) async {
    if (!UrqlConfig.loggingEnabled) {
      return;
    }

    final endpoint = workerEndpoint.trim();
    if (endpoint.isEmpty) {
      return;
    }

    await client.send(
      endpoint: endpoint,
      operationKey: UrqlOperations.telemetry,
      variables: <String, String>{
        ...urqlVariablesFromSnapshot(snapshot),
        UrqlPayloadKeys.logEvent: eventName,
        UrqlPayloadKeys.logTimeMs: DateTime.now().millisecondsSinceEpoch
            .toString(),
        ...fields,
      },
    );
  }
}
