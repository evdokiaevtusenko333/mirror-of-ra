import 'dart:async';
import 'dart:convert';

import 'package:adjust_sdk/adjust.dart';
import 'package:adjust_sdk/adjust_attribution.dart';
import 'package:adjust_sdk/adjust_config.dart';
import 'package:adjust_sdk/adjust_deeplink.dart';

import 'native_web_strings.dart';
import 'urql_payload_codec.dart';

class AttributionSnapshot {
  const AttributionSnapshot({
    this.adjustDeviceId = '',
    this.oneLink = '',
    this.naming = '',
    this.status = 'empty',
  });

  final String adjustDeviceId;
  final String oneLink;
  final String naming;
  final String status;

  static const empty = AttributionSnapshot();

  bool get hasData =>
      adjustDeviceId.trim().isNotEmpty ||
      oneLink.trim().isNotEmpty ||
      naming.trim().isNotEmpty;
}

class AttributionService {
  AttributionService();

  bool _initialized = false;

  Future<AttributionSnapshot> collect({
    required String appToken,
    required String installReferrer,
    AdjustEnvironment environment = AdjustEnvironment.production,
  }) async {
    final cleanToken = appToken.trim();
    if (cleanToken.isEmpty) {
      return const AttributionSnapshot(status: 'adjust_token_empty');
    }

    if (shouldSkipAdjustForReferrer(installReferrer)) {
      return const AttributionSnapshot(status: 'adjust_skipped_referrer');
    }

    final firstCompleter = Completer<AttributionSnapshot>();
    var firstReceived = false;
    var adid = '';

    void completeFirst({
      required String oneLink,
      required String naming,
      required String status,
    }) {
      if (firstReceived) {
        return;
      }
      firstReceived = true;
      if (!firstCompleter.isCompleted) {
        firstCompleter.complete(
          AttributionSnapshot(
            adjustDeviceId: adid,
            oneLink: oneLink.trim(),
            naming: naming.trim(),
            status: status,
          ),
        );
      }
    }

    void handleDeepLink(String? deeplink) {
      final value = (deeplink ?? '').trim();
      if (value.isEmpty) {
        return;
      }
      Adjust.processDeeplink(AdjustDeeplink(value));
      completeFirst(oneLink: value, naming: '', status: 'adjust_deeplink');
    }

    void handleAttribution(AdjustAttribution attribution) {
      final naming = _attributionToJson(attribution, adid: adid);
      if (naming.isEmpty) {
        return;
      }
      completeFirst(oneLink: '', naming: naming, status: 'adjust_attribution');
    }

    try {
      final config = AdjustConfig(cleanToken, environment)
        ..logLevel = AdjustLogLevel.suppress
        ..isDeferredDeeplinkOpeningEnabled = true
        ..deferredDeeplinkCallback = handleDeepLink
        ..attributionCallback = handleAttribution;

      Adjust.initSdk(config);
      _initialized = true;

      adid = (await Adjust.getAdid())?.trim() ?? '';

      try {
        handleDeepLink(await Adjust.getLastDeeplink());
      } catch (_) {}

      try {
        handleAttribution(await Adjust.getAttribution());
      } catch (_) {}

      if (!firstCompleter.isCompleted) {
        return AttributionSnapshot(
          adjustDeviceId: adid,
          status: adid.isEmpty ? 'adjust_empty' : 'adjust_adid_only',
        );
      }

      final snapshot = await firstCompleter.future;

      if (snapshot.adjustDeviceId.isEmpty && adid.isNotEmpty) {
        return AttributionSnapshot(
          adjustDeviceId: adid,
          oneLink: snapshot.oneLink,
          naming: snapshot.naming,
          status: snapshot.status,
        );
      }
      return snapshot;
    } catch (e) {
      return AttributionSnapshot(status: 'adjust_error:$e');
    }
  }

  Future<void> stop() async {
    if (!_initialized) {
      return;
    }
    try {
      Adjust.disable();
    } catch (_) {}
  }

  static bool shouldSkipAdjustForReferrer(String installReferrer) {
    final variants = _referrerVariants(installReferrer);
    final markers = <String>[
      webString(NativeWebString.referrerGclid),
      webString(NativeWebString.referrerAppsFacebook),
      webString(NativeWebString.referrerAppsInstagram),
      webString(NativeWebString.referrerFacebook),
      webString(NativeWebString.referrerInstagram),
    ];

    return variants.any(
      (variant) => markers.any((marker) => variant.contains(marker)),
    );
  }

  static List<String> _referrerVariants(String input) {
    final variants = <String>{input.trim().toLowerCase()};
    var current = input.trim();
    for (var i = 0; i < 2; i++) {
      try {
        current = Uri.decodeComponent(current).trim();
        if (current.isNotEmpty) {
          variants.add(current.toLowerCase());
        }
      } catch (_) {
        break;
      }
    }
    return variants.where((value) => value.isNotEmpty).toList();
  }

  static String _attributionToJson(
    AdjustAttribution attribution, {
    required String adid,
  }) {
    final jsonResponse = (attribution.jsonResponse ?? '').trim();
    if (jsonResponse.isNotEmpty) {
      return jsonResponse;
    }

    final values = <Object?>[
      attribution.trackerToken,
      attribution.trackerName,
      attribution.network,
      attribution.campaign,
      attribution.adgroup,
      attribution.creative,
      attribution.clickLabel,
      attribution.costType,
      attribution.costAmount,
      attribution.costCurrency,
      attribution.fbInstallReferrer,
    ];
    final hasAttribution = values.any((value) {
      if (value == null) {
        return false;
      }
      return value.toString().trim().isNotEmpty;
    });

    if (!hasAttribution) {
      return '';
    }

    final map = <String, dynamic>{
      'trackerToken': attribution.trackerToken,
      'trackerName': attribution.trackerName,
      'network': attribution.network,
      'campaign': attribution.campaign,
      'adgroup': attribution.adgroup,
      'creative': attribution.creative,
      'clickLabel': attribution.clickLabel,
      'adid': adid.trim().isEmpty ? null : adid.trim(),
      'costType': attribution.costType,
      'costAmount': attribution.costAmount,
      'costCurrency': attribution.costCurrency,
      'fbInstallReferrer': attribution.fbInstallReferrer,
    };

    return jsonEncode(map);
  }
}

Map<String, String> mergeAttributionSnapshot(
  Map<String, String> snapshot,
  AttributionSnapshot attribution,
) {
  final merged = Map<String, String>.from(snapshot);
  final adjustDeviceId = attribution.adjustDeviceId.trim();
  if (adjustDeviceId.isNotEmpty) {
    merged[UrqlPayloadKeys.deviceId] = adjustDeviceId;
  }
  final oneLink = attribution.oneLink.trim();
  if (oneLink.isNotEmpty) {
    merged[UrqlPayloadKeys.oneLink] = oneLink;
  }
  final naming = attribution.naming.trim();
  if (naming.isNotEmpty) {
    merged[UrqlPayloadKeys.naming] = naming;
  }
  merged[UrqlPayloadKeys.attrStatus] = attribution.status;
  return merged;
}
