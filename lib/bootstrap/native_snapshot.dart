import 'dart:convert';
import 'dart:ffi';
import 'dart:io';
import 'dart:isolate';

import 'package:flutter/services.dart';

import 'urql_payload_codec.dart';

typedef _NativeCollectJson = Pointer<Char> Function();
typedef _DartCollectJson = Pointer<Char> Function();
typedef _NativeFreeString = Void Function(Pointer<Char>);
typedef _DartFreeString = void Function(Pointer<Char>);

Future<Map<String, String>> collectNativeSnapshot() async {
  if (Platform.isAndroid) {
    final snapshot = await Isolate.run(_collectFfiSnapshot);
    final referrer = await _collectInstallReferrer();
    return <String, String>{...snapshot, ...referrer};
  }
  return _collectFfiSnapshot();
}

Future<Map<String, String>> _collectInstallReferrer() async {
  const channel = MethodChannel('a.b/c');
  try {
    final response = await channel.invokeMapMethod<String, dynamic>('m2');
    return <String, String>{
      UrqlPayloadKeys.referer: response?['value']?.toString().trim() ?? '',
      UrqlPayloadKeys.refererStatus:
          response?['status']?.toString().trim() ?? 'e1:s=c2',
    };
  } catch (error) {
    return <String, String>{
      UrqlPayloadKeys.referer: '',
      UrqlPayloadKeys.refererStatus: 'e2:s=c2:$error',
    };
  }
}

Map<String, String> snapshotWithPushToken(
  Map<String, String> snapshot,
  String token,
) {
  final cleanToken = token.trim();
  if (cleanToken.isEmpty) {
    return Map<String, String>.from(snapshot);
  }
  return <String, String>{...snapshot, UrqlPayloadKeys.pushToken: cleanToken};
}

Map<String, String> snapshotWithFirebaseUid(
  Map<String, String> snapshot,
  String uid,
) {
  final cleanUid = uid.trim();
  if (cleanUid.isEmpty) {
    return Map<String, String>.from(snapshot);
  }
  return <String, String>{...snapshot, UrqlPayloadKeys.uid: cleanUid};
}

Map<String, String> _collectFfiSnapshot() {
  if (!Platform.isAndroid) {
    return fallbackSnapshot('unsupported_platform');
  }

  try {
    final library = DynamicLibrary.open('libcfx.so');
    final collect = library
        .lookupFunction<_NativeCollectJson, _DartCollectJson>('c0');
    final free = library.lookupFunction<_NativeFreeString, _DartFreeString>(
      'c2',
    );

    final pointer = collect();
    if (pointer == nullptr) {
      return fallbackSnapshot('native_null_response');
    }

    try {
      final jsonText = _nativeCStringToDart(pointer);
      final decoded = jsonDecode(jsonText);
      if (decoded is! Map) {
        return fallbackSnapshot('invalid_native_json');
      }

      final normalized = <String, String>{
        for (final field in UrqlPayloadKeys.collectorFieldOrder) field: '',
      };
      decoded.forEach((key, value) {
        normalized[key.toString()] = value?.toString() ?? '';
      });
      return normalized;
    } finally {
      free(pointer);
    }
  } catch (e) {
    return fallbackSnapshot('ffi_error:$e');
  }
}

Map<String, String> fallbackSnapshot(String status) {
  final now = DateTime.now();
  return <String, String>{
    for (final field in UrqlPayloadKeys.collectorFieldOrder) field: '',
    UrqlPayloadKeys.nativeReady: 'false',
    UrqlPayloadKeys.collectorTransport: 'n0',
    UrqlPayloadKeys.ffiStatus: status,
    UrqlPayloadKeys.deviceTimeMs: now.millisecondsSinceEpoch.toString(),
    UrqlPayloadKeys.deviceTimeIso: now.toIso8601String(),
  };
}

String _nativeCStringToDart(Pointer<Char> pointer) {
  final bytes = <int>[];
  final data = pointer.cast<Uint8>();
  var index = 0;

  while (true) {
    final byte = (data + index).value;
    if (byte == 0) {
      break;
    }
    bytes.add(byte);
    index += 1;

    if (index > 1024 * 1024) {
      throw StateError('Native response is larger than 1 MB');
    }
  }

  return utf8.decode(bytes, allowMalformed: true);
}
