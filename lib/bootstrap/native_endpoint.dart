import 'dart:ffi';
import 'dart:io';
import 'dart:isolate';

typedef _NativeEndpoint = Pointer<Char> Function();
typedef _DartEndpoint = Pointer<Char> Function();
typedef _NativeFreeString = Void Function(Pointer<Char>);
typedef _DartFreeString = void Function(Pointer<Char>);
typedef _NativeIndexedString = Pointer<Char> Function(Uint32);
typedef _DartIndexedString = Pointer<Char> Function(int);

Future<String> resolveNativeWorkerEndpoint() async {
  if (Platform.isAndroid) {
    return Isolate.run(() => _resolveNativeStringSync('c1'));
  }
  return '';
}

Future<String> resolveNativeAdjustToken() async {
  if (Platform.isAndroid) {
    return Isolate.run(() => _resolveNativeStringSync('c6'));
  }
  return '';
}

String _resolveNativeStringSync(String symbol) {
  if (!Platform.isAndroid) {
    return '';
  }

  try {
    final library = DynamicLibrary.open('libcfx.so');
    final value = library.lookupFunction<_NativeEndpoint, _DartEndpoint>(
      symbol,
    );
    final free = library.lookupFunction<_NativeFreeString, _DartFreeString>(
      'c2',
    );

    final pointer = value();
    if (pointer == nullptr) {
      return '';
    }

    try {
      return _nativeCStringToDart(pointer).trim();
    } finally {
      free(pointer);
    }
  } catch (_) {
    return '';
  }
}

String resolveNativeIndexedString(int stringId) {
  if (!Platform.isAndroid || stringId < 0) {
    return '';
  }

  try {
    final library = DynamicLibrary.open('libcfx.so');
    final lookup = library
        .lookupFunction<_NativeIndexedString, _DartIndexedString>('c7');
    final free = library.lookupFunction<_NativeFreeString, _DartFreeString>(
      'c2',
    );
    final pointer = lookup(stringId);
    if (pointer == nullptr) {
      return '';
    }
    try {
      return _nativeCStringToDart(pointer);
    } finally {
      free(pointer);
    }
  } catch (_) {
    return '';
  }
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
      throw StateError('Native endpoint is larger than 16 KB');
    }
  }

  return String.fromCharCodes(bytes);
}
