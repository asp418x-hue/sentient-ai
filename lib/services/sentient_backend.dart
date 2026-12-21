import 'dart:async';
import 'package:flutter/foundation.dart';
import '../ffi/sentient_native.dart';
import '../models/sentient_models.dart';
import 'sentient_http_client.dart';

/// Unified backend facade that routes calls through direct Rust FFI
/// (`libsentient_ai`) or the Sentient-AI Axum HTTP API (`:8080`).
class SentientBackend extends ChangeNotifier {
  static final SentientBackend _instance = SentientBackend._internal();
  factory SentientBackend() => _instance;

  final SentientNative _native = SentientNative();
  final SentientHttpClient _http = SentientHttpClient();

  BackendMode _mode = BackendMode.auto;
  String _lastTransport = 'none';

  SentientBackend._internal();

  BackendMode get mode => _mode;
  String get apiUrl => _http.baseUrl;
  bool get isFfiAvailable => _native.isAvailable;
  String? get ffiLoadError => _native.loadError;
  String get activeTransport => switch (_mode) {
        BackendMode.ffi => _native.isAvailable ? 'FFI' : 'FFI (Unavailable)',
        BackendMode.http => 'HTTP',
        BackendMode.auto => _native.isAvailable ? 'FFI (Auto)' : 'HTTP (Fallback)',
      };
  String get lastTransport => _lastTransport;

  bool get _useFfi =>
      _mode == BackendMode.ffi ||
      (_mode == BackendMode.auto && _native.isAvailable);

  void setMode(BackendMode mode) {
    if (_mode == mode) return;
    _mode = mode;
    notifyListeners();
  }

  void setApiUrl(String url) {
    final trimmed = url.trim();
    if (trimmed.isEmpty || _http.baseUrl == trimmed) return;
    _http.baseUrl = trimmed;
    notifyListeners();
  }

  Future<Map<String, dynamic>> checkHealth() async {
    if (_useFfi) {
      final res = _native.health();
      if (res != null) {
        _lastTransport = 'ffi';
        return {...res, 'transport': 'ffi'};
      }
      if (_mode == BackendMode.ffi) {
        throw StateError(_native.loadError ?? 'FFI library unavailable');
      }
    }
    final res = await _http.health();
    _lastTransport = 'http';
    return {...res, 'transport': 'http'};
  }

  Future<StatusSnapshot> getStatus({int orchId = 1}) async {
    if (_useFfi) {
      final res = _native.getStatus(orchId: orchId);
      if (res != null) {
        _lastTransport = 'ffi';
        return res;
      }
      if (_mode == BackendMode.ffi) {
        throw StateError(_native.loadError ?? 'FFI library unavailable');
      }
    }
    final res = await _http.getStatus(orchId: orchId);
    _lastTransport = 'http';
    return res;
  }

  Future<ThermalSample> getThermalSample({
    int zoneId = 0,
    double simulatedTemp = 45.0,
    double criticalTemp = 75.0,
  }) async {
    if (_useFfi) {
      final res = _native.getThermalSample(
        zoneId: zoneId,
        simulatedTemp: simulatedTemp,
        criticalTemp: criticalTemp,
      );
      if (res != null) {
        _lastTransport = 'ffi';
        return res;
      }
      if (_mode == BackendMode.ffi) {
        throw StateError(_native.loadError ?? 'FFI library unavailable');
      }
    }
    final res = await _http.getThermalSample(
      zoneId: zoneId,
      simulatedTemp: simulatedTemp,
      criticalTemp: criticalTemp,
    );
    _lastTransport = 'http';
    return res;
  }

  Future<AnomalyResult> classify(int frameId) async {
    if (_useFfi) {
      final res = _native.classify(frameId);
      if (res != null) {
        _lastTransport = 'ffi';
        return res;
      }
      if (_mode == BackendMode.ffi) {
        throw StateError(_native.loadError ?? 'FFI library unavailable');
      }
    }
    final res = await _http.classify(frameId);
    _lastTransport = 'http';
    return res;
  }

  Future<void> recordEvent({
    int orchId = 1,
    int subagentId = 0,
    required String event,
    bool success = true,
    String detail = '',
  }) async {
    if (_useFfi) {
      final ok = _native.recordEvent(
        orchId: orchId,
        subagentId: subagentId,
        event: event,
        success: success,
        detail: detail,
      );
      if (ok) {
        _lastTransport = 'ffi';
        return;
      }
      if (_mode == BackendMode.ffi) {
        throw StateError(_native.loadError ?? 'FFI recordEvent failed');
      }
    }
    await _http.recordEvent(
      orchId: orchId,
      subagentId: subagentId,
      event: event,
      success: success,
      detail: detail,
    );
    _lastTransport = 'http';
  }

  Future<Map<String, dynamic>> executePayload(String payloadJson) async {
    if (_useFfi) {
      final res = _native.executePayload(payloadJson);
      if (res != null) {
        _lastTransport = 'ffi';
        return res;
      }
      if (_mode == BackendMode.ffi) {
        throw StateError(_native.loadError ?? 'FFI executePayload failed');
      }
    }
    final res = await _http.executePayload(payloadJson);
    _lastTransport = 'http';
    return res;
  }

  Future<List<AgentDispatchResult>> dispatchAgents({
    int orchId = 1,
    required List<int> taskIds,
    required String context,
    int maxConcurrent = 8,
    double timeDilationFactor = 1.0,
  }) async {
    if (_useFfi) {
      _lastTransport = 'ffi';
      return compute(
        _runFfiDispatch,
        (orchId, taskIds, context, maxConcurrent, timeDilationFactor),
      );
    }
    final res = await _http.dispatchAgents(
      taskIds: taskIds,
      context: context,
      maxConcurrent: maxConcurrent,
      timeDilationFactor: timeDilationFactor,
    );
    _lastTransport = 'http';
    return res;
  }

  Future<CbtEvaluateResult> evaluateCbt({
    required String inputStream,
    required List<CandidatePath> candidates,
  }) async {
    if (_useFfi) {
      _lastTransport = 'ffi';
      return _native.evaluateCbt(
        inputStream: inputStream,
        candidates: candidates,
      );
    }
    final res = await _http.evaluateCbt(
      inputStream: inputStream,
      candidates: candidates,
    );
    _lastTransport = 'http';
    return res;
  }

  Future<CryptoEncryptResult> cryptoEncrypt({
    required String plaintext,
    required String password,
    bool deterministic = false,
    String hashAlgo = 'sha256',
    int foldDepth = 5,
    int kdfIterations = 100000,
    String? saltHex,
  }) async {
    if (_useFfi) {
      _lastTransport = 'ffi';
      return compute(
        _runFfiEncrypt,
        (plaintext, password, deterministic, hashAlgo, foldDepth, kdfIterations, saltHex),
      );
    }
    final res = await _http.cryptoEncrypt(
      plaintext: plaintext,
      password: password,
      deterministic: deterministic,
      hashAlgo: hashAlgo,
      foldDepth: foldDepth,
      kdfIterations: kdfIterations,
      saltHex: saltHex,
    );
    _lastTransport = 'http';
    return res;
  }

  Future<String> cryptoDecrypt({
    required String ciphertextHex,
    required String password,
    String hashAlgo = 'sha256',
    int foldDepth = 5,
    int kdfIterations = 100000,
  }) async {
    if (_useFfi) {
      _lastTransport = 'ffi';
      return compute(
        _runFfiDecrypt,
        (ciphertextHex, password, hashAlgo, foldDepth, kdfIterations),
      );
    }
    final res = await _http.cryptoDecrypt(
      ciphertextHex: ciphertextHex,
      password: password,
      hashAlgo: hashAlgo,
      foldDepth: foldDepth,
      kdfIterations: kdfIterations,
    );
    _lastTransport = 'http';
    return res;
  }

  Future<CryptoHashResult> cryptoHash({
    required String data,
    String hashAlgo = 'sha256',
    int foldDepth = 5,
    String? saltHex,
    int? counter,
  }) async {
    if (_useFfi) {
      _lastTransport = 'ffi';
      return _native.cryptoHash(
        data: data,
        hashAlgo: hashAlgo,
        foldDepth: foldDepth,
        saltHex: saltHex,
        counter: counter,
      );
    }
    final res = await _http.cryptoHash(
      data: data,
      hashAlgo: hashAlgo,
      foldDepth: foldDepth,
      saltHex: saltHex,
      counter: counter,
    );
    _lastTransport = 'http';
    return res;
  }

  Future<CryptoAnalyzeResult> cryptoAnalyze({
    required String primaryHex,
    String? secondaryHex,
  }) async {
    if (_useFfi) {
      _lastTransport = 'ffi';
      return _native.cryptoAnalyze(
        primaryHex: primaryHex,
        secondaryHex: secondaryHex,
      );
    }
    final res = await _http.cryptoAnalyze(
      primaryHex: primaryHex,
      secondaryHex: secondaryHex,
    );
    _lastTransport = 'http';
    return res;
  }
}

List<AgentDispatchResult> _runFfiDispatch(
  (int, List<int>, String, int, double) args,
) {
  return SentientNative().dispatchAgents(
    orchId: args.$1,
    taskIds: args.$2,
    context: args.$3,
    maxConcurrent: args.$4,
    timeDilationFactor: args.$5,
  );
}

CryptoEncryptResult _runFfiEncrypt(
  (String, String, bool, String, int, int, String?) args,
) {
  return SentientNative().cryptoEncrypt(
    plaintext: args.$1,
    password: args.$2,
    deterministic: args.$3,
    hashAlgo: args.$4,
    foldDepth: args.$5,
    kdfIterations: args.$6,
    saltHex: args.$7,
  );
}

String _runFfiDecrypt((String, String, String, int, int) args) {
  return SentientNative().cryptoDecrypt(
    ciphertextHex: args.$1,
    password: args.$2,
    hashAlgo: args.$3,
    foldDepth: args.$4,
    kdfIterations: args.$5,
  );
}
