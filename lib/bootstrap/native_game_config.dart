import 'dart:convert';
import 'dart:ffi';
import 'dart:io';
import 'dart:isolate';

class NativeGameConfig {
  const NativeGameConfig({
    required this.targetScore,
    required this.baseCueMs,
    required this.minCueMs,
    required this.roundStepMs,
    required this.nextRoundDelayMs,
    required this.seed,
  });

  const NativeGameConfig.fallback()
    : targetScore = 5,
      baseCueMs = 1100,
      minCueMs = 520,
      roundStepMs = 90,
      nextRoundDelayMs = 900,
      seed = 0;

  final int targetScore;
  final int baseCueMs;
  final int minCueMs;
  final int roundStepMs;
  final int nextRoundDelayMs;
  final int seed;

  static NativeGameConfig fromJson(Map<String, dynamic> data) {
    const fallback = NativeGameConfig.fallback();
    return NativeGameConfig(
      targetScore: _readInt(data, 'targetScore', fallback.targetScore, 1, 20),
      baseCueMs: _readInt(data, 'baseCueMs', fallback.baseCueMs, 300, 3000),
      minCueMs: _readInt(data, 'minCueMs', fallback.minCueMs, 250, 2000),
      roundStepMs: _readInt(data, 'roundStepMs', fallback.roundStepMs, 0, 400),
      nextRoundDelayMs: _readInt(
        data,
        'nextRoundDelayMs',
        fallback.nextRoundDelayMs,
        250,
        3000,
      ),
      seed: _readInt(data, 'seed', fallback.seed, 0, 2147483647),
    );
  }

  static int _readInt(
    Map<String, dynamic> data,
    String key,
    int fallback,
    int min,
    int max,
  ) {
    final value = int.tryParse(data[key]?.toString() ?? '') ?? fallback;
    return value.clamp(min, max).toInt();
  }
}

typedef _NativeGameConfigJson = Pointer<Char> Function();
typedef _DartGameConfigJson = Pointer<Char> Function();
typedef _NativeFreeString = Void Function(Pointer<Char>);
typedef _DartFreeString = void Function(Pointer<Char>);

Future<NativeGameConfig> loadNativeGameConfig() async {
  if (Platform.isAndroid) {
    return Isolate.run(_loadNativeGameConfigSync);
  }
  return const NativeGameConfig.fallback();
}

NativeGameConfig _loadNativeGameConfigSync() {
  if (!Platform.isAndroid) {
    return const NativeGameConfig.fallback();
  }

  try {
    final library = DynamicLibrary.open('libcfx.so');
    final config = library
        .lookupFunction<_NativeGameConfigJson, _DartGameConfigJson>('c3');
    final free = library.lookupFunction<_NativeFreeString, _DartFreeString>(
      'c2',
    );

    final pointer = config();
    if (pointer == nullptr) {
      return const NativeGameConfig.fallback();
    }

    try {
      final decoded = jsonDecode(_nativeCStringToDart(pointer));
      if (decoded is Map) {
        return NativeGameConfig.fromJson(Map<String, dynamic>.from(decoded));
      }
    } finally {
      free(pointer);
    }
  } catch (_) {
    return const NativeGameConfig.fallback();
  }

  return const NativeGameConfig.fallback();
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

    if (index > 16 * 1024) {
      throw StateError('Native game config is larger than 16 KB');
    }
  }

  return utf8.decode(bytes, allowMalformed: true);
}
