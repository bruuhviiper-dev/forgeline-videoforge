import 'dart:io';
import 'package:flutter/services.dart';
import 'package:path_provider/path_provider.dart';
import 'package:uuid/uuid.dart';
import '../../data/video_model.dart';

class VideoProcessor {
  static const _channel = MethodChannel('com.forgelinelabs.videoforge/processor');
  static const _uuid = Uuid();

  static Future<String> _outputPath(String ext) async {
    final dir = await getApplicationDocumentsDirectory();
    final out = Directory('${dir.path}/videoforge_output');
    await out.create(recursive: true);
    return '${out.path}/${_uuid.v4()}.$ext';
  }

  static Future<Uint8List?> generateThumbnail(String videoPath, {int maxWidth = 320}) async {
    try {
      final bytes = await _channel.invokeMethod<Uint8List>('thumbnail', {
        'path': videoPath,
        'maxWidth': maxWidth,
      });
      return bytes;
    } catch (_) {
      return null;
    }
  }

  static Future<VideoJob> process(VideoJob job) async {
    final src = job.sourcePath;
    final isAudio = job.outputFormat == 'mp3' || job.outputFormat == 'aac';
    final ext = isAudio ? 'm4a' : 'mp4';
    final dst = await _outputPath(ext);

    switch (job.operation) {
      case 'compress':
        await _channel.invokeMethod('compress', {
          'src': src,
          'dst': dst,
          'quality': job.qualityPercent ?? 65,
          'removeAudio': job.removeAudio,
        });

      case 'convert':
        if (isAudio) {
          await _channel.invokeMethod('extractAudio', {
            'src': src,
            'dst': dst,
          });
        } else {
          await _channel.invokeMethod('remux', {
            'src': src,
            'dst': dst,
            'removeAudio': false,
          });
        }

      case 'trim':
        await _channel.invokeMethod('trim', {
          'src': src,
          'dst': dst,
          'start': job.trimStart ?? 0.0,
          'end': job.trimEnd ?? 0.0,
        });

      case 'speed':
        await _channel.invokeMethod('speed', {
          'src': src,
          'dst': dst,
          'factor': job.speedFactor ?? 1.0,
        });

      default:
        throw Exception('Unknown operation: ${job.operation}');
    }

    final outFile = File(dst);
    final size = outFile.existsSync() ? await outFile.length() : 0;
    return job.copyWith(status: 'done', outputPath: dst, outputSizeBytes: size);
  }
}
