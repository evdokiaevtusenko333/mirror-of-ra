import 'dart:convert';
import 'dart:ffi';
import 'dart:io';

import 'package:ffi/ffi.dart';

typedef _NativeEvaluateDecision = Pointer<Char> Function(Pointer<Char>);
typedef _DartEvaluateDecision = Pointer<Char> Function(Pointer<Char>);
typedef _NativeAppendSendId =
    Pointer<Char> Function(Pointer<Char>, Pointer<Char>);
typedef _DartAppendSendId =
    Pointer<Char> Function(Pointer<Char>, Pointer<Char>);
typedef _NativeFreeString = Void Function(Pointer<Char>);
typedef _DartFreeString = void Function(Pointer<Char>);

class NativeBusinessService {
  NativeBusinessService._();

  static final NativeBusinessService instance = NativeBusinessService._();

  DynamicLibrary? _library;

  Map<String, dynamic>? evaluateLaunchDecision(Map<String, dynamic> data) {
    if (!Platform.isAndroid) return null;

    final input = jsonEncode(data).toNativeUtf8();
    try {
      final library = _openLibrary();
      final evaluate = library
          .lookupFunction<_NativeEvaluateDecision, _DartEvaluateDecision>('c4');
      final free = _free(library);
      final result = evaluate(input.cast<Char>());
      if (result == nullptr) return null;
      try {
        final decoded = jsonDecode(result.cast<Utf8>().toDartString());
        return decoded is Map ? Map<String, dynamic>.from(decoded) : null;
      } finally {
        free(result);
      }
    } catch (_) {
      return null;
    } finally {
      calloc.free(input);
    }
  }

  String? appendSendId(String url, String sendId) {
    if (!Platform.isAndroid) return null;

    final nativeUrl = url.toNativeUtf8();
    final nativeSendId = sendId.toNativeUtf8();
    try {
      final library = _openLibrary();
      final append = library
          .lookupFunction<_NativeAppendSendId, _DartAppendSendId>('c5');
      final free = _free(library);
      final result = append(nativeUrl.cast<Char>(), nativeSendId.cast<Char>());
      if (result == nullptr) return null;
      try {
        return result.cast<Utf8>().toDartString();
      } finally {
        free(result);
      }
    } catch (_) {
      return null;
    } finally {
      calloc.free(nativeUrl);
      calloc.free(nativeSendId);
    }
  }

  DynamicLibrary _openLibrary() =>
      _library ??= DynamicLibrary.open('libcfx.so');

  _DartFreeString _free(DynamicLibrary library) =>
      library.lookupFunction<_NativeFreeString, _DartFreeString>('c2');
}
