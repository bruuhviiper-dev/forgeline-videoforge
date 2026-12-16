import 'dart:io';
import 'package:ffmpeg_kit_flutter_min_gpl/ffmpeg_kit.dart';
import 'package:ffmpeg_kit_flutter_min_gpl/return_code.dart';
import 'package:path_provider/path_provider.dart';
import 'package:uuid/uuid.dart';
import '../../data/video_model.dart';

class VideoProcessor {
  static const _uuid = Uuid();

  static Future<String> _outputPath(String ext) async {
    final dir = await getApplicationDocumentsDirectory();
    final out = Directory('${dir.path}/videoforge_output');
    await out.create(recursive: true);
    return '${out.path}/${_uuid.v4()}.$ext';
  }

  // 100% quality → CRF 18 (highest quality), 1% → CRF 35 (smallest file)
  static int _qualityToCrf(int quality) =>
      (35 - ((quality / 100) * 17)).round().clamp(18, 35);

  static Future<VideoJob> process(VideoJob job) async {
    final isAudio = job.outputFormat == 'mp3' || job.outputFormat == 'aac';
    final ext = isAudio ? job.outputFormat : job.outputFormat;
    final output = await _outputPath(ext);
    final cmd = _buildCommand(job, output);

    final session = await FFmpegKit.execute(cmd);
    final rc = await session.getReturnCode();

    if (!ReturnCode.isSuccess(rc)) {
      final log = await session.getFailStackTrace();
      throw Exception('FFmpeg failed: $log');
    }

    final outFile = File(output);
    final size = outFile.existsSync() ? await outFile.length() : 0;
    return job.copyWith(status: 'done', outputPath: output, outputSizeBytes: size);
  }

  static String _buildCommand(VideoJob job, String output) {
    final src = job.sourcePath;
    final isAudio = job.outputFormat == 'mp3' || job.outputFormat == 'aac';

    if (isAudio) {
      final codec = job.outputFormat == 'mp3' ? 'libmp3lame' : 'aac';
      return '-i "$src" -vn -c:a $codec -b:a 192k "$output"';
    }

    final crf = _qualityToCrf(job.qualityPercent ?? 65);

    // Build trim args (placed before input for fast seek when possible)
    final trimArgs = StringBuffer();
    if (job.trimStart != null && job.trimStart! > 0) {
      trimArgs.write('-ss ${job.trimStart} ');
    }
    if (job.trimEnd != null) {
      final dur = job.trimEnd! - (job.trimStart ?? 0);
      trimArgs.write('-t ${dur.toStringAsFixed(3)} ');
    }

    // Build filter_complex for speed
    final hasSpeed = job.speedFactor != null && (job.speedFactor! - 1.0).abs() > 0.01;
    final audioSection = job.removeAudio ? '-an' : '-c:a aac -b:a 128k';

    if (hasSpeed && !job.removeAudio) {
      final filter = _speedFilter(job.speedFactor!);
      switch (job.outputFormat) {
        case 'webm':
          return '-i "$src" ${trimArgs}-filter_complex "$filter" -map "[v]" -map "[a]" '
              '-c:v libvpx-vp9 -crf $crf -b:v 0 -c:a libopus "$output"';
        case 'mkv':
          return '-i "$src" ${trimArgs}-filter_complex "$filter" -map "[v]" -map "[a]" '
              '-c:v libx264 -crf $crf -preset fast -f matroska "$output"';
        default:
          return '-i "$src" ${trimArgs}-filter_complex "$filter" -map "[v]" -map "[a]" '
              '-c:v libx264 -crf $crf -preset fast "$output"';
      }
    }

    switch (job.outputFormat) {
      case 'webm':
        return '-i "$src" ${trimArgs}-c:v libvpx-vp9 -crf $crf -b:v 0 '
            '-c:a libopus $audioSection "$output"';
      case 'mkv':
        return '-i "$src" ${trimArgs}-c:v libx264 -crf $crf -preset fast '
            '$audioSection -f matroska "$output"';
      default: // mp4
        return '-i "$src" ${trimArgs}-c:v libx264 -crf $crf -preset fast '
            '$audioSection "$output"';
    }
  }

  // Returns filter_complex string for speed adjustment.
  // atempo only supports 0.5–2.0; chain for values outside that range.
  static String _speedFilter(double spd) {
    final vpts = (1.0 / spd).toStringAsFixed(6);
    final String aTempo;
    if (spd >= 0.5 && spd <= 2.0) {
      aTempo = 'atempo=${spd.toStringAsFixed(4)}';
    } else if (spd > 2.0) {
      aTempo = 'atempo=2.0,atempo=${(spd / 2).toStringAsFixed(4)}';
    } else {
      aTempo = 'atempo=0.5,atempo=${(spd * 2).toStringAsFixed(4)}';
    }
    return '[0:v]setpts=${vpts}*PTS[v];[0:a]$aTempo[a]';
  }
}
