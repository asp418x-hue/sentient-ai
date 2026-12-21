/// Shared Dart models matching the JSON contracts in `src/services.rs`.
library;

enum BackendMode {
  auto,
  ffi,
  http;

  String get label => switch (this) {
        BackendMode.auto => 'Auto (FFI → HTTP)',
        BackendMode.ffi => 'Direct FFI',
        BackendMode.http => 'HTTP API',
      };
}

class FovData {
  final int activeWorkers;
  final double tempCelsius;
  final int cpuFreqMhz;
  final int recentSuccess;
  final int recentFailure;

  const FovData({
    required this.activeWorkers,
    required this.tempCelsius,
    required this.cpuFreqMhz,
    required this.recentSuccess,
    required this.recentFailure,
  });

  factory FovData.fromJson(Map<String, dynamic> json) => FovData(
        activeWorkers: (json['active_workers'] as num?)?.toInt() ?? 0,
        tempCelsius: (json['temp_celsius'] as num?)?.toDouble() ?? 0.0,
        cpuFreqMhz: (json['cpu_freq_mhz'] as num?)?.toInt() ?? 0,
        recentSuccess: (json['recent_success'] as num?)?.toInt() ?? 0,
        recentFailure: (json['recent_failure'] as num?)?.toInt() ?? 0,
      );

  @override
  String toString() =>
      'FovData(workers: $activeWorkers, temp: ${tempCelsius.toStringAsFixed(1)}°C, '
      'freq: ${cpuFreqMhz}MHz, ok: $recentSuccess, fail: $recentFailure)';
}

class HistoryRecord {
  final int timestampMs;
  final int orchestratorId;
  final int subagentId;
  final String event;
  final bool success;
  final String detail;

  const HistoryRecord({
    required this.timestampMs,
    required this.orchestratorId,
    required this.subagentId,
    required this.event,
    required this.success,
    required this.detail,
  });

  factory HistoryRecord.fromJson(Map<String, dynamic> json) => HistoryRecord(
        timestampMs: (json['timestamp_ms'] as num?)?.toInt() ?? 0,
        orchestratorId: (json['orchestrator_id'] as num?)?.toInt() ?? 1,
        subagentId: (json['subagent_id'] as num?)?.toInt() ?? 0,
        event: json['event'] as String? ?? '',
        success: json['success'] as bool? ?? false,
        detail: json['detail'] as String? ?? '',
      );
}

class AgentStatus {
  final int id;
  final Map<String, String> metadata;

  const AgentStatus({
    required this.id,
    required this.metadata,
  });

  factory AgentStatus.fromJson(Map<String, dynamic> json) {
    final rawMeta = json['metadata'] as Map<String, dynamic>? ?? const {};
    return AgentStatus(
      id: (json['id'] as num?)?.toInt() ?? 0,
      metadata: rawMeta.map((k, v) => MapEntry(k, v.toString())),
    );
  }
}

class StatusSnapshot {
  final int orchestratorId;
  final int activeWorkers;
  final FovData fov;
  final List<AgentStatus> agents;
  final List<HistoryRecord> history;
  final String source;

  const StatusSnapshot({
    required this.orchestratorId,
    required this.activeWorkers,
    required this.fov,
    required this.agents,
    required this.history,
    this.source = 'unknown',
  });

  factory StatusSnapshot.fromJson(Map<String, dynamic> json,
      {String source = 'unknown'}) {
    final fovJson = json['fov'] as Map<String, dynamic>? ?? const {};
    final agentsJson = json['agents'] as List<dynamic>? ?? const [];
    final historyJson = json['history'] as List<dynamic>? ?? const [];
    return StatusSnapshot(
      orchestratorId: (json['orchestrator_id'] as num?)?.toInt() ?? 1,
      activeWorkers: (json['active_workers'] as num?)?.toInt() ?? 0,
      fov: FovData.fromJson(fovJson),
      agents: agentsJson
          .whereType<Map<String, dynamic>>()
          .map(AgentStatus.fromJson)
          .toList(),
      history: historyJson
          .whereType<Map<String, dynamic>>()
          .map(HistoryRecord.fromJson)
          .toList(),
      source: source,
    );
  }
}

class ThermalSample {
  final int zoneId;
  final double tempCelsius;
  final int cpuFreqMhz;
  final bool isThrottling;

  const ThermalSample({
    required this.zoneId,
    required this.tempCelsius,
    required this.cpuFreqMhz,
    required this.isThrottling,
  });

  factory ThermalSample.fromJson(Map<String, dynamic> json) => ThermalSample(
        zoneId: (json['zone_id'] as num?)?.toInt() ?? 0,
        tempCelsius: (json['temp_celsius'] as num?)?.toDouble() ?? 0.0,
        cpuFreqMhz: (json['cpu_freq_mhz'] as num?)?.toInt() ?? 0,
        isThrottling: json['is_throttling'] as bool? ?? false,
      );

  @override
  String toString() =>
      '[Zone $zoneId] ${tempCelsius.toStringAsFixed(1)}°C | ${cpuFreqMhz}MHz | '
      '${isThrottling ? 'WARNING Throttling' : 'Nominal'}';
}

class AnomalyResult {
  final int frameId;
  final double score;
  final bool thresholdCrossed;

  const AnomalyResult({
    required this.frameId,
    required this.score,
    required this.thresholdCrossed,
  });

  factory AnomalyResult.fromJson(Map<String, dynamic> json) => AnomalyResult(
        frameId: (json['frame_id'] as num?)?.toInt() ?? 0,
        score: (json['score'] as num?)?.toDouble() ?? 0.0,
        thresholdCrossed: json['threshold_crossed'] as bool? ?? false,
      );

  @override
  String toString() =>
      'Frame $frameId | Score ${score.toStringAsFixed(2)} | '
      'Threshold crossed: $thresholdCrossed';
}

class SubjectiveTiming {
  final int objectiveElapsedNs;
  final int subjectiveElapsedNs;
  final double dilationFactor;

  const SubjectiveTiming({
    required this.objectiveElapsedNs,
    required this.subjectiveElapsedNs,
    required this.dilationFactor,
  });

  factory SubjectiveTiming.fromJson(Map<String, dynamic> json) =>
      SubjectiveTiming(
        objectiveElapsedNs:
            (json['objective_elapsed_ns'] as num?)?.toInt() ?? 0,
        subjectiveElapsedNs:
            (json['subjective_elapsed_ns'] as num?)?.toInt() ?? 0,
        dilationFactor: (json['dilation_factor'] as num?)?.toDouble() ?? 1.0,
      );
}

class AgentDispatchResult {
  final int taskId;
  final bool success;
  final Map<String, dynamic>? output;
  final String? error;
  final SubjectiveTiming timing;

  const AgentDispatchResult({
    required this.taskId,
    required this.success,
    this.output,
    this.error,
    required this.timing,
  });

  factory AgentDispatchResult.fromJson(Map<String, dynamic> json) =>
      AgentDispatchResult(
        taskId: (json['task_id'] as num?)?.toInt() ?? 0,
        success: json['success'] as bool? ?? false,
        output: json['output'] as Map<String, dynamic>?,
        error: json['error'] as String?,
        timing: SubjectiveTiming.fromJson(
          json['timing'] as Map<String, dynamic>? ?? const {},
        ),
      );
}

class CandidatePath {
  final String id;
  final String description;
  final int resourceCost;
  final double confidenceScore;

  const CandidatePath({
    required this.id,
    required this.description,
    required this.resourceCost,
    required this.confidenceScore,
  });

  Map<String, dynamic> toJson() => {
        'id': id,
        'description': description,
        'resource_cost': resourceCost,
        'confidence_score': confidenceScore,
      };

  factory CandidatePath.fromJson(Map<String, dynamic> json) => CandidatePath(
        id: json['id'] as String? ?? '',
        description: json['description'] as String? ?? '',
        resourceCost: (json['resource_cost'] as num?)?.toInt() ?? 0,
        confidenceScore: (json['confidence_score'] as num?)?.toDouble() ?? 0.0,
      );
}

class CbtExaminationResult {
  final String rawTelemetry;
  final List<String> verifiedFacts;

  const CbtExaminationResult({
    required this.rawTelemetry,
    required this.verifiedFacts,
  });

  factory CbtExaminationResult.fromJson(Map<String, dynamic> json) =>
      CbtExaminationResult(
        rawTelemetry: json['raw_telemetry'] as String? ?? '',
        verifiedFacts: (json['verified_facts'] as List<dynamic>? ?? const [])
            .map((e) => e.toString())
            .toList(),
      );
}

class OemSynopsis {
  final String observedState;
  final List<(String, String)> eliminatedVectors;
  final String chosenAction;
  final String resultSummary;

  const OemSynopsis({
    required this.observedState,
    required this.eliminatedVectors,
    required this.chosenAction,
    required this.resultSummary,
  });

  factory OemSynopsis.fromJson(Map<String, dynamic> json) {
    final rawElim = json['eliminated_vectors'] as List<dynamic>? ?? const [];
    final eliminated = <(String, String)>[];
    for (final entry in rawElim) {
      if (entry is List && entry.length >= 2) {
        eliminated.add((entry[0].toString(), entry[1].toString()));
      }
    }
    return OemSynopsis(
      observedState: json['observed_state'] as String? ?? '',
      eliminatedVectors: eliminated,
      chosenAction: json['chosen_action'] as String? ?? '',
      resultSummary: json['result_summary'] as String? ?? '',
    );
  }
}

class CbtEvaluateResult {
  final CbtExaminationResult examination;
  final CandidatePath? selected;
  final OemSynopsis? synopsis;
  final String? error;

  const CbtEvaluateResult({
    required this.examination,
    this.selected,
    this.synopsis,
    this.error,
  });

  factory CbtEvaluateResult.fromJson(Map<String, dynamic> json) =>
      CbtEvaluateResult(
        examination: CbtExaminationResult.fromJson(
          json['examination'] as Map<String, dynamic>? ?? const {},
        ),
        selected: json['selected'] is Map<String, dynamic>
            ? CandidatePath.fromJson(json['selected'] as Map<String, dynamic>)
            : null,
        synopsis: json['synopsis'] is Map<String, dynamic>
            ? OemSynopsis.fromJson(json['synopsis'] as Map<String, dynamic>)
            : null,
        error: json['error'] as String?,
      );
}

class CryptoEncryptResult {
  final String ciphertextHex;
  final int plaintextSize;
  final int ciphertextSize;
  final double expansionRatio;
  final String hashAlgo;
  final int foldDepth;
  final int kdfIterations;
  final bool deterministic;
  final double entropyBitsPerByte;
  final int uniqueBytes;

  const CryptoEncryptResult({
    required this.ciphertextHex,
    required this.plaintextSize,
    required this.ciphertextSize,
    required this.expansionRatio,
    required this.hashAlgo,
    required this.foldDepth,
    required this.kdfIterations,
    required this.deterministic,
    required this.entropyBitsPerByte,
    required this.uniqueBytes,
  });

  factory CryptoEncryptResult.fromJson(Map<String, dynamic> json) =>
      CryptoEncryptResult(
        ciphertextHex: json['ciphertext_hex'] as String? ?? '',
        plaintextSize: (json['plaintext_size'] as num?)?.toInt() ?? 0,
        ciphertextSize: (json['ciphertext_size'] as num?)?.toInt() ?? 0,
        expansionRatio: (json['expansion_ratio'] as num?)?.toDouble() ?? 0.0,
        hashAlgo: json['hash_algo'] as String? ?? 'sha256',
        foldDepth: (json['fold_depth'] as num?)?.toInt() ?? 5,
        kdfIterations: (json['kdf_iterations'] as num?)?.toInt() ?? 100000,
        deterministic: json['deterministic'] as bool? ?? false,
        entropyBitsPerByte:
            (json['entropy_bits_per_byte'] as num?)?.toDouble() ?? 0.0,
        uniqueBytes: (json['unique_bytes'] as num?)?.toInt() ?? 0,
      );
}

class CryptoHashResult {
  final String digestHex;
  final String hashAlgo;
  final int foldDepth;
  final double entropyBitsPerByte;
  final int uniqueBytes;

  const CryptoHashResult({
    required this.digestHex,
    required this.hashAlgo,
    required this.foldDepth,
    required this.entropyBitsPerByte,
    required this.uniqueBytes,
  });

  factory CryptoHashResult.fromJson(Map<String, dynamic> json) =>
      CryptoHashResult(
        digestHex: json['digest_hex'] as String? ?? '',
        hashAlgo: json['hash_algo'] as String? ?? 'sha256',
        foldDepth: (json['fold_depth'] as num?)?.toInt() ?? 5,
        entropyBitsPerByte:
            (json['entropy_bits_per_byte'] as num?)?.toDouble() ?? 0.0,
        uniqueBytes: (json['unique_bytes'] as num?)?.toInt() ?? 0,
      );
}

class CryptoAnalyzeResult {
  final int? totalBytes;
  final int? uniqueBytes;
  final double? entropy;
  final bool? lengthMatch;
  final bool? identical;
  final int? differentBits;
  final double? bitDifferenceRatio;
  final String? avalancheEffect;

  const CryptoAnalyzeResult({
    this.totalBytes,
    this.uniqueBytes,
    this.entropy,
    this.lengthMatch,
    this.identical,
    this.differentBits,
    this.bitDifferenceRatio,
    this.avalancheEffect,
  });

  factory CryptoAnalyzeResult.fromJson(Map<String, dynamic> json) {
    final ent = json['primary_entropy'] as Map<String, dynamic>?;
    final cmp = json['comparison'] as Map<String, dynamic>?;
    return CryptoAnalyzeResult(
      totalBytes: (ent?['total_bytes'] as num?)?.toInt(),
      uniqueBytes: (ent?['unique_bytes'] as num?)?.toInt(),
      entropy: (ent?['entropy'] as num?)?.toDouble(),
      lengthMatch: cmp?['length_match'] as bool?,
      identical: cmp?['identical'] as bool?,
      differentBits: (cmp?['different_bits'] as num?)?.toInt(),
      bitDifferenceRatio: (cmp?['bit_difference_ratio'] as num?)?.toDouble(),
      avalancheEffect: cmp?['avalanche_effect'] as String?,
    );
  }
}
