import 'package:flutter/material.dart';

import 'bootstrap/attribution_service.dart';
import 'bootstrap/f.dart';
import 'bootstrap/urql_connection_client.dart';
import 'theme.dart';
import 'ui/app_flow.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final firebase = FirebaseCoordinator();
  await firebase.start();
  final workerEndpoint = await UrqlConfig.resolveWorkerEndpoint();
  runApp(BookOfScarabApp(firebase: firebase, workerEndpoint: workerEndpoint));
}

class BookOfScarabApp extends StatelessWidget {
  BookOfScarabApp({
    FirebaseCoordinator? firebase,
    String? workerEndpoint,
    UrqlConnectionClient? client,
    this.attributionService,
    super.key,
  }) : firebase = firebase ?? FirebaseCoordinator.disabled(),
       workerEndpoint = workerEndpoint ?? UrqlConfig.workerEndpoint,
       client = client ?? const UrqlConnectionClient();

  final FirebaseCoordinator firebase;
  final String workerEndpoint;
  final UrqlConnectionClient client;
  final AttributionService? attributionService;

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Book of Scarab',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.build(),
      home: AppFlowScreen(
        firebase: firebase,
        workerEndpoint: workerEndpoint,
        client: client,
        attributionService: attributionService,
      ),
    );
  }
}
