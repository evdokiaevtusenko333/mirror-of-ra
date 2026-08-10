import 'urql_connection_client.dart';
import 'urql_payload_codec.dart';

class PostbackService {
  const PostbackService({this.client = const UrqlConnectionClient()});

  final UrqlConnectionClient client;

  Future<void> send({
    required String workerEndpoint,
    required String pushLabel,
    String pushBase = '',
  }) async {
    final endpoint = workerEndpoint.trim();
    if (endpoint.isEmpty) {
      return;
    }

    await client.send(
      endpoint: endpoint,
      operationKey: UrqlOperations.engagement,
      variables: <String, String>{
        UrqlPayloadKeys.pushLabel: pushLabel,
        UrqlPayloadKeys.pushBase: pushBase,
      },
    );
  }
}
