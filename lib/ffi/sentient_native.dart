import 'dart:convert';
import 'dart:ffi';
import 'package:ffi/ffi.dart';
import 'package:flutter/foundation.dart';
import '../models/sentient_models.dart';
import 'sentient_ffi_bindings.dart';

/// High-level Dart FFI client for the unified `libsentient_ai` shared library.
class SentientNative {
  static final SentientNative _instance = SentientNative._internal();
  factory SentientNative() => _instance;

  SentientFfiBindings? _bindings;
  bool _initialized = false;
  String? _loadError;

  SentientNative._internal() {
    _initLibrary();
  }

  void _initLibrary() {
    try {
      final lib = SentientFfiBindings.openLibrary();
      _bindings = SentientFfiBindings(lib);
      final rc = _bindings!.sentientInit();
      _initialized = (rc == 0);
      _loadError = _initialized ? null : 'sentient_init returned $rc';
      debugPrint('[SentientNative] Loaded libsentient_ai (init rc=$rc).');
    } catch (e) {
      _bindings = null;
      _initialized = false;
      _loadError = e.toString();
      debugPrint('[SentientNative] Native library unavailable: $e');
    }
  }

  bool get isAvailable => _initialized && _bindings != null;
  String? get loadError => _loadError;

  dynamic _consumeJson(Pointer<Utf8> ptr) {
    if (ptr == nullptr) return null;
    try {
      return jsonDecode(ptr.toDartString());
    } finally {
      _bindings!.sentientFreeString(ptr);
    }
  }

  dynamic _callJson(
    Pointer<Utf8> Function(Pointer<Utf8>) fn,
    Map<String, dynamic> request,
  ) {
    if (!isAvailable) return null;
    final inputPtr = jsonEncode(request).toNativeUtf8();
    try {
      return _consumeJson(fn(inputPtr));
    } finally {
      calloc.free(inputPtr);
    }
  }

  Map<String, dynamic>? health() {
    if (!isAvailable) return null;
    final res = _consumeJson(_bindings!.sentientHealth());
    return res is Map<String, dynamic> ? res : null;
  }

  FovData? getFov({int orchId = 1}) {
    if (!isAvailable) return null;
    final outPtr = calloc<NativeFov>();
    try {
      if (_bindings!.sentientGetFov(orchId, outPtr) != 0) return null;
      final n = outPtr.ref;
      return FovData(
        activeWorkers: n.activeWorkers,
        tempCelsius: n.tempCelsius,
        cpuFreqMhz: n.cpuFreqMhz,
        recentSuccess: n.recentSuccess,
        recentFailure: n.recentFailure,
      );
    } finally {
      calloc.free(outPtr);
    }
  }

  StatusSnapshot? getStatus({int orchId = 1}) {
    if (!isAvailable) return null;
    final res = _consumeJson(_bindings!.sentientStatus(orchId));
    if (res is Map<String, dynamic>) {
      return StatusSnapshot.fromJson(res, source: 'ffi');
    }
    return null;
  }

  ThermalSample? getThermalSample({
    int zoneId = 0,
    double simulatedTemp = 45.0,
    double criticalTemp = 75.0,
  }) {
    if (!isAvailable) return null;
    final outPtr = calloc<NativeThermalSample>();
    try {
      if (_bindings!.sentientThermalSample(
            zoneId,
            simulatedTemp,
            criticalTemp,
            outPtr,
          ) !=
          0) {
        return null;
      }
      final n = outPtr.ref;
      return ThermalSample(
        zoneId: n.zoneId,
        tempCelsius: n.tempCelsius,
        cpuFreqMhz: n.cpuFreqMhz,
        isThrottling: n.isThrottling,
      );
    } finally {
      calloc.free(outPtr);
    }
  }

  AnomalyResult? classify(int frameId) {
    if (!isAvailable) return null;
    final outPtr = calloc<NativeAnomalyResult>();
    try {
      if (_bindings!.sentientClassify(frameId, outPtr) != 0) return null;
      final n = outPtr.ref;
      return AnomalyResult(
        frameId: n.frameId,
        score: n.score,
        thresholdCrossed: n.thresholdCrossed,
      );
    } finally {
      calloc.free(outPtr);
    }
  }

  bool recordEvent({
    int orchId = 1,
    int subagentId = 0,
    required String event,
    bool success = true,
    String detail = '',
  }) {
    if (!isAvailable) return false;
    final eventPtr = event.toNativeUtf8();
    final detailPtr = detail.toNativeUtf8();
    try {
      return _bindings!.sentientRecordEvent(
            orchId,
            subagentId,
            eventPtr,
            success,
            detailPtr,
          ) ==
          0;
    } finally {
      calloc.free(eventPtr);
      calloc.free(detailPtr);
    }
  }

  Map<String, dynamic>? executePayload(String payloadJson) {
    if (!isAvailable) return null;
    final inputPtr = payloadJson.toNativeUtf8();
    try {
      final res = _consumeJson(_bindings!.sentientExecutePayload(inputPtr));
      return res is Map<String, dynamic> ? res : null;
    } finally {
      calloc.free(inputPtr);
    }
  }

  List<AgentDispatchResult> dispatchAgents({
    int orchId = 1,
    required List<int> taskIds,
    required String context,
    int maxConcurrent = 8,
    double timeDilationFactor = 1.0,
  }) {
    if (!isAvailable) {
      throw StateError('Native library is not available');
    }
    final payload = jsonEncode({
      'task_ids': taskIds,
      'context': context,
      'max_concurrent': maxConcurrent,
      'time_dilation_factor': timeDilationFactor,
    });
    final inputPtr = payload.toNativeUtf8();
    try {
      final res = _consumeJson(_bindings!.sentientDispatch(orchId, inputPtr));
      if (res is Map<String, dynamic> && res.containsKey('error')) {
        throw StateError(res['error'].toString());
      }
      if (res is List) {
        return res
            .whereType<Map<String, dynamic>>()
            .map(AgentDispatchResult.fromJson)
            .toList();
      }
      throw StateError('Unexpected dispatch response: $res');
    } finally {
      calloc.free(inputPtr);
    }
  }

  CbtEvaluateResult evaluateCbt({
    required String inputStream,
    required List<CandidatePath> candidates,
  }) {
    final res = _callJson(_bindings!.sentientCbtEvaluate, {
      'input_stream': inputStream,
      'candidates': candidates.map((c) => c.toJson()).toList(),
    });
    if (res is Map<String, dynamic>) {
      if (res.containsKey('error') && !res.containsKey('examination')) {
        throw StateError(res['error'].toString());
      }
      return CbtEvaluateResult.fromJson(res);
    }
    throw StateError('Unexpected CBT response: $res');
  }

  CryptoEncryptResult cryptoEncrypt({
    required String plaintext,
    required String password,
    bool deterministic = false,
    String hashAlgo = 'sha256',
    int foldDepth = 5,
    int kdfIterations = 100000,
    String? saltHex,
  }) {
    final res = _callJson(_bindings!.sentientCryptoEncrypt, {
      'plaintext': plaintext,
      'password': password,
      'deterministic': deterministic,
      'hash_algo': hashAlgo,
      'fold_depth': foldDepth,
      'kdf_iterations': kdfIterations,
      if (saltHex != null && saltHex.trim().isNotEmpty) 'salt_hex': saltHex,
    });
    if (res is Map<String, dynamic>) {
      if (res.containsKey('error')) {
        throw StateError(res['error'].toString());
      }
      return CryptoEncryptResult.fromJson(res);
    }
    throw StateError('Unexpected encrypt response: $res');
  }

  String cryptoDecrypt({
    required String ciphertextHex,
    required String password,
    String hashAlgo = 'sha256',
    int foldDepth = 5,
    int kdfIterations = 100000,
  }) {
    final res = _callJson(_bindings!.sentientCryptoDecrypt, {
      'ciphertext_hex': ciphertextHex,
      'password': password,
      'hash_algo': hashAlgo,
      'fold_depth': foldDepth,
      'kdf_iterations': kdfIterations,
    });
    if (res is Map<String, dynamic>) {
      if (res.containsKey('error')) {
        throw StateError(res['error'].toString());
      }
      return res['plaintext'] as String? ?? '';
    }
    throw StateError('Unexpected decrypt response: $res');
  }

  CryptoHashResult cryptoHash({
    required String data,
    String hashAlgo = 'sha256',
    int foldDepth = 5,
    String? saltHex,
    int? counter,
  }) {
    final res = _callJson(_bindings!.sentientCryptoHash, {
      'data': data,
      'hash_algo': hashAlgo,
      'fold_depth': foldDepth,
      if (saltHex != null && saltHex.trim().isNotEmpty) 'salt_hex': saltHex,
      if (counter != null) 'counter': counter,
    });
    if (res is Map<String, dynamic>) {
      if (res.containsKey('error')) {
        throw StateError(res['error'].toString());
      }
      return CryptoHashResult.fromJson(res);
    }
    throw StateError('Unexpected hash response: $res');
  }

  CryptoAnalyzeResult cryptoAnalyze({
    required String primaryHex,
    String? secondaryHex,
  }) {
    final res = _callJson(_bindings!.sentientCryptoAnalyze, {
      'primary_hex': primaryHex,
      if (secondaryHex != null && secondaryHex.trim().isNotEmpty)
        'secondary_hex': secondaryHex,
    });
    if (res is Map<String, dynamic>) {
      if (res.containsKey('error')) {
        throw StateError(res['error'].toString());
      }
      return CryptoAnalyzeResult.fromJson(res);
    }
    throw StateError('Unexpected analyze response: $res');
  }
}
