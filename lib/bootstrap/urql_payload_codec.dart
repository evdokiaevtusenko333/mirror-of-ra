/// Wire-format keys exchanged with the worker.
///
/// The worker maps these short keys back to canonical field names.
class UrqlPayloadKeys {
  static const appId = 'x9a';
  static const uid = 'x9b';
  static const deviceId = 'x9c';
  static const adId = 'x9d';
  static const pushToken = 'x9e';
  static const referer = 'x9f';
  static const oneLink = 'x9g';
  static const naming = 'x9h';
  static const userAgent = 'x9i';
  static const deviceModel = 'x9j';
  static const androidId = 'x9k';
  static const appVersion = 'x9l';
  static const deviceTimeMs = 'x9m';
  static const deviceTimeIso = 'x9n';
  static const deviceTimezoneOffsetMinutes = 'x9o';
  static const sessionRef = 'x9p';

  static const nativeReady = 'r0';
  static const collectorTransport = 'r1';
  static const ffiStatus = 'r2';
  static const jvmBridgeStatus = 'r3';
  static const adIdStatus = 'r4';
  static const refererStatus = 'r5';
  static const timeCheck = 'r6';
  static const timeCheckReasons = 'r7';
  static const elapsedRealtimeMs = 'r8';
  static const uptimeMillis = 'r9';
  static const timezoneId = 'ra';
  static const isLikelyEmulator = 'rb';
  static const emulatorScore = 'rc';
  static const emulatorReasons = 'rd';
  static const buildFingerprint = 're';
  static const buildHardware = 'rf';
  static const buildProduct = 'rg';
  static const attrStatus = 'rh';

  static const logEvent = 't0a';
  static const logTimeMs = 't0b';
  static const pushLabel = 't0c';
  static const pushBase = 't0d';
  static const logSource = 't0e';
  static const logValueA = 't0f';
  static const logValueB = 't0g';
  static const logSendId = 't0h';

  static const workerVariableOrder = <String>[
    appId,
    uid,
    deviceId,
    adId,
    pushToken,
    referer,
    refererStatus,
    oneLink,
    naming,
    userAgent,
    deviceModel,
    androidId,
    appVersion,
    deviceTimeMs,
    deviceTimeIso,
    deviceTimezoneOffsetMinutes,
    sessionRef,
  ];

  static const collectorFieldOrder = <String>[
    nativeReady,
    collectorTransport,
    ffiStatus,
    jvmBridgeStatus,
    appId,
    uid,
    deviceId,
    adId,
    adIdStatus,
    pushToken,
    referer,
    refererStatus,
    oneLink,
    naming,
    userAgent,
    deviceModel,
    androidId,
    appVersion,
    deviceTimeMs,
    deviceTimeIso,
    deviceTimezoneOffsetMinutes,
    sessionRef,
    timeCheck,
    timeCheckReasons,
    elapsedRealtimeMs,
    uptimeMillis,
    timezoneId,
    isLikelyEmulator,
    emulatorScore,
    emulatorReasons,
    buildFingerprint,
    buildHardware,
    buildProduct,
    attrStatus,
  ];
}

class UrqlResponseKeys {
  static const launchA = 'y0a';
  static const launchB = 'y0b';
  static const launchC = 'y0c';
  static const launchD = 'y0d';
  static const launchE = 'y0e';
  static const launchF = 'y0f';
  static const launchG = 'y0g';

  static const phase = 'y0h';
  static const routeLocal = 'y0i';
  static const holdForToken = 'y0j';
  static const holdForDelivery = 'y0k';
  static const detail = 'y0l';
  static const retryMs = 'y0m';
  static const deliveryKind = 'y0t';

  static const launchTargets = <String>[
    launchA,
    launchB,
    launchC,
    launchD,
    launchE,
    launchF,
    launchG,
  ];

  static const sessionRefAliases = <String>[UrqlPayloadKeys.sessionRef, 'y0p'];

  static String readSessionRef(Map<String, dynamic> data) {
    for (final key in sessionRefAliases) {
      final value = data[key]?.toString().trim() ?? '';
      if (value.isNotEmpty) {
        return value;
      }
    }
    return '';
  }
}

class UrqlOperations {
  static const deviceSync = 'M0';
  static const tokenRefresh = 'M1';
  static const telemetry = 'M2';
  static const engagement = 'M3';
}

Map<String, String> urqlVariablesFromSnapshot(Map<String, String> snapshot) {
  return <String, String>{
    for (final field in UrqlPayloadKeys.workerVariableOrder)
      field: (snapshot[field] ?? '').trim(),
  };
}
