class VideoJob {
  final String id;
  final String sourcePath;
  final String? outputPath;
  final String operation; // compress | convert | trim | speed
  final String outputFormat; // mp4 | webm | mkv | mp3 | aac
  final int? qualityPercent; // 1-100
  final double? trimStart; // seconds
  final double? trimEnd;   // seconds
  final double? speedFactor; // 0.25 - 4.0
  final bool removeAudio;
  final DateTime createdAt;
  final String status; // pending | done | error
  final int? outputSizeBytes;
  final int? sourceSizeBytes;

  const VideoJob({
    required this.id,
    required this.sourcePath,
    this.outputPath,
    required this.operation,
    this.outputFormat = 'mp4',
    this.qualityPercent,
    this.trimStart,
    this.trimEnd,
    this.speedFactor,
    this.removeAudio = false,
    required this.createdAt,
    this.status = 'pending',
    this.outputSizeBytes,
    this.sourceSizeBytes,
  });

  VideoJob copyWith({String? status, String? outputPath, int? outputSizeBytes}) {
    return VideoJob(
      id: id,
      sourcePath: sourcePath,
      outputPath: outputPath ?? this.outputPath,
      operation: operation,
      outputFormat: outputFormat,
      qualityPercent: qualityPercent,
      trimStart: trimStart,
      trimEnd: trimEnd,
      speedFactor: speedFactor,
      removeAudio: removeAudio,
      createdAt: createdAt,
      status: status ?? this.status,
      outputSizeBytes: outputSizeBytes ?? this.outputSizeBytes,
      sourceSizeBytes: sourceSizeBytes,
    );
  }

  Map<String, dynamic> toMap() => {
    'id': id,
    'source_path': sourcePath,
    'output_path': outputPath,
    'operation': operation,
    'output_format': outputFormat,
    'quality_percent': qualityPercent,
    'trim_start': trimStart,
    'trim_end': trimEnd,
    'speed_factor': speedFactor,
    'remove_audio': removeAudio ? 1 : 0,
    'created_at': createdAt.millisecondsSinceEpoch,
    'status': status,
    'output_size_bytes': outputSizeBytes,
    'source_size_bytes': sourceSizeBytes,
  };

  factory VideoJob.fromMap(Map<String, dynamic> m) => VideoJob(
    id: m['id'] as String,
    sourcePath: m['source_path'] as String,
    outputPath: m['output_path'] as String?,
    operation: m['operation'] as String,
    outputFormat: (m['output_format'] as String?) ?? 'mp4',
    qualityPercent: m['quality_percent'] as int?,
    trimStart: (m['trim_start'] as num?)?.toDouble(),
    trimEnd: (m['trim_end'] as num?)?.toDouble(),
    speedFactor: (m['speed_factor'] as num?)?.toDouble(),
    removeAudio: (m['remove_audio'] as int?) == 1,
    createdAt: DateTime.fromMillisecondsSinceEpoch(m['created_at'] as int),
    status: (m['status'] as String?) ?? 'pending',
    outputSizeBytes: m['output_size_bytes'] as int?,
    sourceSizeBytes: m['source_size_bytes'] as int?,
  );
}
