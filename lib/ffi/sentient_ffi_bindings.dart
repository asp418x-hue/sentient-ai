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

typedef InitC = Int32 Function();
typedef InitDart = int Function();

typedef GetFovC = Int32 Function(Uint64 orchId, Pointer<NativeFov> outFov);
typedef GetFovDart = int Function(int orchId, Pointer<NativeFov> outFov);

typedef RecordEventC = Int32 Function(
  Uint64 orchId,
  IntPtr subagentId,
  Pointer<Utf8> event,
  Bool success,
  Pointer<Utf8> detail,
);
typedef RecordEventDart = int Function(
  int orchId,
  int subagentId,
  Pointer<Utf8> event,
  bool success,
  Pointer<Utf8> detail,
);

typedef ThermalSampleC = Int32 Function(
  Uint32 zoneId,
  Double simulatedTemp,
  Double criticalTemp,
  Pointer<NativeThermalSample> outSample,
);
typedef ThermalSampleDart = int Function(
  int zoneId,
  double simulatedTemp,
  double criticalTemp,
  Pointer<NativeThermalSample> outSample,
);

typedef ClassifyC = Int32 Function(
  Uint64 frameId,
  Pointer<NativeAnomalyResult> outResult,
);
typedef ClassifyDart = int Function(
  int frameId,
  Pointer<NativeAnomalyResult> outResult,
);

typedef ZeroArgJsonC = Pointer<Utf8> Function();
typedef ZeroArgJsonDart = Pointer<Utf8> Function();

typedef U64JsonC = Pointer<Utf8> Function(Uint64 orchId);
typedef U64JsonDart = Pointer<Utf8> Function(int orchId);

typedef OneArgJsonC = Pointer<Utf8> Function(Pointer<Utf8> requestJson);
typedef OneArgJsonDart = Pointer<Utf8> Function(Pointer<Utf8> requestJson);

typedef U64AndJsonC = Pointer<Utf8> Function(
  Uint64 orchId,
  Pointer<Utf8> requestJson,
);
typedef U64AndJsonDart = Pointer<Utf8> Function(
  int orchId,
  Pointer<Utf8> requestJson,
);

typedef FreeStringC = Void Function(Pointer<Utf8> ptr);
typedef FreeStringDart = void Function(Pointer<Utf8> ptr);

/// Low-level FFI bindings to the unified `libsentient_ai` dynamic library.
class SentientFfiBindings {
  final DynamicLibrary _lib;

  late final InitDart sentientInit;
  late final ZeroArgJsonDart sentientHealth;
  late final GetFovDart sentientGetFov;
  late final RecordEventDart sentientRecordEvent;
  late final ThermalSampleDart sentientThermalSample;
  late final ClassifyDart sentientClassify;
  late final U64JsonDart sentientStatus;
  late final OneArgJsonDart sentientRecordEventJson;
  late final OneArgJsonDart sentientExecutePayload;
  late final U64AndJsonDart sentientDispatch;
  late final OneArgJsonDart sentientCbtEvaluate;
  late final OneArgJsonDart sentientCryptoEncrypt;
  late final OneArgJsonDart sentientCryptoDecrypt;
  late final OneArgJsonDart sentientCryptoHash;
  late final OneArgJsonDart sentientCryptoAnalyze;
  late final FreeStringDart sentientFreeString;

  SentientFfiBindings(this._lib) {
    sentientInit =
        _lib.lookupFunction<InitC, InitDart>('sentient_init');
    sentientHealth =
        _lib.lookupFunction<ZeroArgJsonC, ZeroArgJsonDart>('sentient_health');
    sentientGetFov =
        _lib.lookupFunction<GetFovC, GetFovDart>('sentient_get_fov');
    sentientRecordEvent = _lib
        .lookupFunction<RecordEventC, RecordEventDart>('sentient_record_event');
    sentientThermalSample = _lib.lookupFunction<ThermalSampleC,
        ThermalSampleDart>('sentient_thermal_sample');
    sentientClassify =
        _lib.lookupFunction<ClassifyC, ClassifyDart>('sentient_classify');
    sentientStatus =
        _lib.lookupFunction<U64JsonC, U64JsonDart>('sentient_status');
    sentientRecordEventJson = _lib.lookupFunction<OneArgJsonC,
        OneArgJsonDart>('sentient_record_event_json');
    sentientExecutePayload = _lib.lookupFunction<OneArgJsonC, OneArgJsonDart>(
        'sentient_execute_payload');
    sentientDispatch =
        _lib.lookupFunction<U64AndJsonC, U64AndJsonDart>('sentient_dispatch');
    sentientCbtEvaluate = _lib.lookupFunction<OneArgJsonC, OneArgJsonDart>(
        'sentient_cbt_evaluate');
    sentientCryptoEncrypt = _lib.lookupFunction<OneArgJsonC, OneArgJsonDart>(
        'sentient_crypto_encrypt');
    sentientCryptoDecrypt = _lib.lookupFunction<OneArgJsonC, OneArgJsonDart>(
        'sentient_crypto_decrypt');
    sentientCryptoHash = _lib
        .lookupFunction<OneArgJsonC, OneArgJsonDart>('sentient_crypto_hash');
    sentientCryptoAnalyze = _lib.lookupFunction<OneArgJsonC, OneArgJsonDart>(
        'sentient_crypto_analyze');
    sentientFreeString =
        _lib.lookupFunction<FreeStringC, FreeStringDart>('sentient_free_string');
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
      Object? lastError;
      for (final candidate in candidates) {
        try {
          return DynamicLibrary.open(candidate);
        } catch (e) {
          lastError ??= '$candidate: $e';
        }
      }
      try {
        return DynamicLibrary.process();
      } catch (_) {
        throw ArgumentError('Could not load libsentient_ai.so ($lastError)');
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
