import 'dart:io';
import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:share_plus/share_plus.dart';
import 'package:video_thumbnail/video_thumbnail.dart';
import '../../core/common/app_state.dart';
import '../../core/billing/purchase_service.dart';
import '../../core/theme/app_colors.dart';
import '../../data/video_model.dart';
import '../../data/video_db.dart';

class ResultScreen extends StatefulWidget {
  final VideoJob job;
  const ResultScreen({super.key, required this.job});

  @override
  State<ResultScreen> createState() => _ResultScreenState();
}

class _ResultScreenState extends State<ResultScreen> {
  Uint8List? _thumb;
  bool _saved = false;

  @override
  void initState() {
    super.initState();
    _init();
  }

  Future<void> _init() async {
    // Save to DB and increment daily ops
    await VideoDb.insert(widget.job);
    final purchase = context.read<PurchaseService>();
    if (!purchase.isPro) {
      await context.read<AppState>().incrementOps();
    }
    _saved = true;

    // Load thumbnail for video outputs
    final isAudio = widget.job.outputFormat == 'mp3' ||
        widget.job.outputFormat == 'aac';
    if (!isAudio && widget.job.outputPath != null) {
      final data = await VideoThumbnail.thumbnailData(
        video: widget.job.outputPath!,
        imageFormat: ImageFormat.JPEG,
        maxWidth: 400,
        quality: 80,
      );
      if (mounted) setState(() => _thumb = data);
    }
  }

  Future<void> _share() async {
    final path = widget.job.outputPath;
    if (path == null) return;
    await Share.shareXFiles([XFile(path)]);
  }

  String _opDescription() {
    final op = widget.job.operation;
    final fmt = widget.job.outputFormat.toUpperCase();
    switch (op) {
      case 'compress':
        return 'Compressed · $fmt · Quality ${widget.job.qualityPercent}%';
      case 'convert':
        return 'Converted → $fmt';
      case 'trim':
        return 'Trimmed · $fmt';
      case 'speed':
        return 'Speed ${widget.job.speedFactor?.toStringAsFixed(2)}× · $fmt';
      default:
        return '$op · $fmt';
    }
  }

  String _sizeLabel() {
    final src = widget.job.sourceSizeBytes;
    final out = widget.job.outputSizeBytes;
    if (src == null || out == null) return '';
    final srcMb = (src / 1024 / 1024).toStringAsFixed(1);
    final outMb = (out / 1024 / 1024).toStringAsFixed(1);
    if (src > 0 && out < src) {
      final saved = ((1 - out / src) * 100).round();
      return '${srcMb} MB → ${outMb} MB · $saved% smaller';
    }
    return '${outMb} MB';
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final isAudio = widget.job.outputFormat == 'mp3' ||
        widget.job.outputFormat == 'aac';
    final fileName = widget.job.outputPath?.split('/').last ?? '';

    return Scaffold(
      appBar: AppBar(
        leading: IconButton(
          icon: const Icon(Icons.close_rounded),
          onPressed: () => context.go('/home'),
        ),
        title: const Text('Done!'),
      ),
      body: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          children: [
            // Preview
            Container(
              height: 200,
              width: double.infinity,
              decoration: BoxDecoration(
                color: scheme.surfaceContainerHighest,
                borderRadius: BorderRadius.circular(16),
              ),
              clipBehavior: Clip.antiAlias,
              child: _thumb != null
                  ? Image.memory(_thumb!, fit: BoxFit.cover)
                  : Center(
                      child: Icon(
                        isAudio
                            ? Icons.audio_file_rounded
                            : Icons.video_file_rounded,
                        size: 64,
                        color: AppColors.forgeViolet,
                      ),
                    ),
            ),
            const SizedBox(height: 20),

            // File name
            Text(
              fileName,
              style: GoogleFonts.inter(
                  fontSize: 15, fontWeight: FontWeight.w600),
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 6),

            // Operation description
            Text(
              _opDescription(),
              style: GoogleFonts.inter(
                  fontSize: 13, color: AppColors.forgeViolet,
                  fontWeight: FontWeight.w500),
            ),
            const SizedBox(height: 4),

            // Size
            if (_sizeLabel().isNotEmpty)
              Text(
                _sizeLabel(),
                style: GoogleFonts.inter(
                    fontSize: 13, color: scheme.secondary),
              ),

            const Spacer(),

            // Actions
            SizedBox(
              width: double.infinity,
              child: FilledButton.icon(
                onPressed: _share,
                icon: const Icon(Icons.share_rounded),
                label: const Text('Share'),
                style: FilledButton.styleFrom(
                    backgroundColor: AppColors.forgeViolet),
              ),
            ),
            const SizedBox(height: 12),
            SizedBox(
              width: double.infinity,
              child: OutlinedButton(
                onPressed: () => context.go('/home'),
                child: const Text('Back to Home'),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
