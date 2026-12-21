import 'dart:ffi';
import 'dart:io';
import 'package:ffi/ffi.dart';

/// Low-level C-ABI Struct for Field of View (FOV) telemetry
final class NativeFov extends Struct {
  @IntPtr()
  external int activeWorkers;

  @Double()
  external double tempCelsius;

  @Uint64()
  external int cpuFreqMhz;

  @IntPtr()
  external int recentSuccess;

  @IntPtr()
  external int recentFailure;
}

/// Low-level C-ABI Struct for Thermal Zone sample
final class NativeThermalSample extends Struct {
  @Uint32()
  external int zoneId;

  @Double()
  external double tempCelsius;

  @Uint64()
  external int cpuFreqMhz;

  @Bool()
  external bool isThrottling;
}

/// Low-level C-ABI Struct for Anomaly Classification
final class NativeAnomalyResult extends Struct {
  @Uint64()
  external int frameId;

  @Double()
  external double score;

  @Bool()
  external bool thresholdCrossed;
}

typedef _InitC = Int32 Function();
typedef _InitDart = int Function();

typedef _GetFovC = Int32 Function(Uint64 orchId, Pointer<NativeFov> outFov);
typedef _GetFovDart = int Function(int orchId, Pointer<NativeFov> outFov);

typedef _RecordEventC = Int32 Function(
  Uint64 orchId,
  IntPtr subagentId,
  Pointer<Utf8> event,
  Bool success,
  Pointer<Utf8> detail,
);
typedef _RecordEventDart = int Function(
  int orchId,
  int subagentId,
  Pointer<Utf8> event,
  bool success,
  Pointer<Utf8> detail,
);

typedef _ThermalSampleC = Int32 Function(
  Uint32 zoneId,
  Double simulatedTemp,
  Double criticalTemp,
  Pointer<NativeThermalSample> outSample,
);
typedef _ThermalSampleDart = int Function(
  int zoneId,
  double simulatedTemp,
  double criticalTemp,
  Pointer<NativeThermalSample> outSample,
);

typedef _ClassifyC = Int32 Function(
  Uint64 frameId,
  Pointer<NativeAnomalyResult> outResult,
);
typedef _ClassifyDart = int Function(
  int frameId,
  Pointer<NativeAnomalyResult> outResult,
);

typedef _ZeroArgJsonC = Pointer<Utf8> Function();
typedef _ZeroArgJsonDart = Pointer<Utf8> Function();

typedef _U64JsonC = Pointer<Utf8> Function(Uint64 orchId);
typedef _U64JsonDart = Pointer<Utf8> Function(int orchId);

typedef _OneArgJsonC = Pointer<Utf8> Function(Pointer<Utf8> requestJson);
typedef _OneArgJsonDart = Pointer<Utf8> Function(Pointer<Utf8> requestJson);

typedef _U64AndJsonC = Pointer<Utf8> Function(
  Uint64 orchId,
  Pointer<Utf8> requestJson,
);
typedef _U64AndJsonDart = Pointer<Utf8> Function(
  int orchId,
  Pointer<Utf8> requestJson,
);

typedef _FreeStringC = Void Function(Pointer<Utf8> ptr);
typedef _FreeStringDart = void Function(Pointer<Utf8> ptr);

/// Low-level FFI bindings to the unified `libsentient_ai` dynamic library.
class SentientFfiBindings {
  final DynamicLibrary _lib;

  late final _InitDart sentientInit;
  late final _ZeroArgJsonDart sentientHealth;
  late final _GetFovDart sentientGetFov;
  late final _RecordEventDart sentientRecordEvent;
  late final _ThermalSampleDart sentientThermalSample;
  late final _ClassifyDart sentientClassify;
  late final _U64JsonDart sentientStatus;
  late final _OneArgJsonDart sentientRecordEventJson;
  late final _OneArgJsonDart sentientExecutePayload;
  late final _U64AndJsonDart sentientDispatch;
  late final _OneArgJsonDart sentientCbtEvaluate;
  late final _OneArgJsonDart sentientCryptoEncrypt;
  late final _OneArgJsonDart sentientCryptoDecrypt;
  late final _OneArgJsonDart sentientCryptoHash;
  late final _OneArgJsonDart sentientCryptoAnalyze;
  late final _FreeStringDart sentientFreeString;

  SentientFfiBindings(this._lib) {
    sentientInit =
        _lib.lookupFunction<_InitC, _InitDart>('sentient_init');
    sentientHealth =
        _lib.lookupFunction<_ZeroArgJsonC, _ZeroArgJsonDart>('sentient_health');
    sentientGetFov =
        _lib.lookupFunction<_GetFovC, _GetFovDart>('sentient_get_fov');
    sentientRecordEvent = _lib
        .lookupFunction<_RecordEventC, _RecordEventDart>('sentient_record_event');
    sentientThermalSample = _lib.lookupFunction<_ThermalSampleC,
        _ThermalSampleDart>('sentient_thermal_sample');
    sentientClassify =
        _lib.lookupFunction<_ClassifyC, _ClassifyDart>('sentient_classify');
    sentientStatus =
        _lib.lookupFunction<_U64JsonC, _U64JsonDart>('sentient_status');
    sentientRecordEventJson = _lib.lookupFunction<_OneArgJsonC,
        _OneArgJsonDart>('sentient_record_event_json');
    sentientExecutePayload = _lib.lookupFunction<_OneArgJsonC, _OneArgJsonDart>(
        'sentient_execute_payload');
    sentientDispatch =
        _lib.lookupFunction<_U64AndJsonC, _U64AndJsonDart>('sentient_dispatch');
    sentientCbtEvaluate = _lib.lookupFunction<_OneArgJsonC, _OneArgJsonDart>(
        'sentient_cbt_evaluate');
    sentientCryptoEncrypt = _lib.lookupFunction<_OneArgJsonC, _OneArgJsonDart>(
        'sentient_crypto_encrypt');
    sentientCryptoDecrypt = _lib.lookupFunction<_OneArgJsonC, _OneArgJsonDart>(
        'sentient_crypto_decrypt');
    sentientCryptoHash = _lib
        .lookupFunction<_OneArgJsonC, _OneArgJsonDart>('sentient_crypto_hash');
    sentientCryptoAnalyze = _lib.lookupFunction<_OneArgJsonC, _OneArgJsonDart>(
        'sentient_crypto_analyze');
    sentientFreeString =
        _lib.lookupFunction<_FreeStringC, _FreeStringDart>('sentient_free_string');
  }

  /// Locates and opens the unified `libsentient_ai` dynamic library.
  static DynamicLibrary openLibrary() {
    if (Platform.isAndroid) {
      return DynamicLibrary.open('libsentient_ai.so');
    }

    if (Platform.isLinux) {
      final envDir = Platform.environment['SENTIENT_AI_LIB_DIR'];
      final candidates = [
        if (envDir != null && envDir.isNotEmpty) '$envDir/libsentient_ai.so',
        'libsentient_ai.so',
        'target/release/libsentient_ai.so',
        'target/debug/libsentient_ai.so',
        '../target/release/libsentient_ai.so',
        '../target/debug/libsentient_ai.so',
        '/usr/local/lib/libsentient_ai.so',
        '/usr/lib/libsentient_ai.so',
      ];
      for (final candidate in candidates) {
        try {
          return DynamicLibrary.open(candidate);
        } catch (_) {}
      }
    }

    if (Platform.isMacOS) {
      final candidates = [
        'libsentient_ai.dylib',
        'target/release/libsentient_ai.dylib',
        'target/debug/libsentient_ai.dylib',
      ];
      for (final candidate in candidates) {
        try {
          return DynamicLibrary.open(candidate);
        } catch (_) {}
      }
    }

    if (Platform.isWindows) {
      final candidates = [
        'sentient_ai.dll',
        'target/release/sentient_ai.dll',
        'target/debug/sentient_ai.dll',
      ];
      for (final candidate in candidates) {
        try {
          return DynamicLibrary.open(candidate);
        } catch (_) {}
      }
    }

    return DynamicLibrary.process();
  }
}
