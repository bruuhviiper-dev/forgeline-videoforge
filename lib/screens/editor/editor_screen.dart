import 'dart:io';
import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:video_thumbnail/video_thumbnail.dart';
import 'package:uuid/uuid.dart';
import '../../core/common/app_state.dart';
import '../../core/billing/purchase_service.dart';
import '../../core/theme/app_colors.dart';
import '../../core/video/video_processor.dart';
import '../../data/video_model.dart';

class EditorScreen extends StatefulWidget {
  final String sourcePath;
  const EditorScreen({super.key, required this.sourcePath});

  @override
  State<EditorScreen> createState() => _EditorScreenState();
}

class _EditorScreenState extends State<EditorScreen>
    with SingleTickerProviderStateMixin {
  late final TabController _tabs;
  Uint8List? _thumb;
  bool _processing = false;

  // Compress tab state
  double _quality = 65;
  bool _removeAudio = false;

  // Convert tab state
  String _outputFormat = 'mp4';

  // Trim tab state
  double _trimStart = 0;
  double _trimEnd = 60; // updated when duration known
  double _videoDuration = 60;

  // Speed tab state
  double _speedFactor = 1.0;

  static const _formats = ['mp4', 'webm', 'mkv', 'mp3', 'aac'];
  static const _uuid = Uuid();

  @override
  void initState() {
    super.initState();
    _tabs = TabController(length: 4, vsync: this);
    _loadThumb();
  }

  Future<void> _loadThumb() async {
    final data = await VideoThumbnail.thumbnailData(
      video: widget.sourcePath,
      imageFormat: ImageFormat.JPEG,
      maxWidth: 320,
      quality: 70,
    );
    if (mounted) setState(() => _thumb = data);
  }

  @override
  void dispose() {
    _tabs.dispose();
    super.dispose();
  }

  String _qualityLabel() {
    if (_quality >= 80) return 'High quality';
    if (_quality >= 55) return 'Good — recommended';
    if (_quality >= 35) return 'Medium compression';
    return 'Maximum compression';
  }

  String _formatDuration(double secs) {
    final m = (secs ~/ 60).toString().padLeft(2, '0');
    final s = (secs % 60).round().toString().padLeft(2, '0');
    return '$m:$s';
  }

  Future<void> _export() async {
    final appState = context.read<AppState>();
    final purchase = context.read<PurchaseService>();
    final tab = _tabs.index;

    // Pro gate for trim / speed tabs
    if ((tab == 2 || tab == 3) && !purchase.isPro) {
      context.push('/paywall');
      return;
    }

    // Daily limit gate for free users
    if (!purchase.isPro && !appState.canExport) {
      context.push('/paywall');
      return;
    }

    setState(() => _processing = true);

    try {
      final src = widget.sourcePath;
      final srcSize = File(src).existsSync() ? await File(src).length() : 0;

      final String operation;
      final VideoJob jobDraft;

      switch (tab) {
        case 0: // Compress
          operation = 'compress';
          jobDraft = VideoJob(
            id: _uuid.v4(),
            sourcePath: src,
            operation: operation,
            outputFormat: 'mp4',
            qualityPercent: _quality.round(),
            removeAudio: _removeAudio,
            createdAt: DateTime.now(),
            sourceSizeBytes: srcSize,
          );
        case 1: // Convert
          operation = 'convert';
          jobDraft = VideoJob(
            id: _uuid.v4(),
            sourcePath: src,
            operation: operation,
            outputFormat: _outputFormat,
            qualityPercent: _outputFormat == 'mp3' || _outputFormat == 'aac'
                ? null
                : 65,
            createdAt: DateTime.now(),
            sourceSizeBytes: srcSize,
          );
        case 2: // Trim
          operation = 'trim';
          jobDraft = VideoJob(
            id: _uuid.v4(),
            sourcePath: src,
            operation: operation,
            outputFormat: 'mp4',
            qualityPercent: 65,
            trimStart: _trimStart,
            trimEnd: _trimEnd,
            createdAt: DateTime.now(),
            sourceSizeBytes: srcSize,
          );
        default: // Speed
          operation = 'speed';
          jobDraft = VideoJob(
            id: _uuid.v4(),
            sourcePath: src,
            operation: operation,
            outputFormat: 'mp4',
            qualityPercent: 65,
            speedFactor: _speedFactor,
            createdAt: DateTime.now(),
            sourceSizeBytes: srcSize,
          );
      }

      final result = await VideoProcessor.process(jobDraft);
      if (mounted) {
        context.pushReplacement('/result', extra: result);
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Processing failed: $e')),
        );
      }
    } finally {
      if (mounted) setState(() => _processing = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Edit Video'),
        bottom: TabBar(
          controller: _tabs,
          tabs: const [
            Tab(text: 'Compress'),
            Tab(text: 'Convert'),
            Tab(text: 'Trim'),
            Tab(text: 'Speed'),
          ],
        ),
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: 8),
            child: _processing
                ? const SizedBox(
                    width: 36,
                    height: 36,
                    child: Padding(
                      padding: EdgeInsets.all(8),
                      child: CircularProgressIndicator(strokeWidth: 2),
                    ),
                  )
                : FilledButton(
                    onPressed: _export,
                    style: FilledButton.styleFrom(
                      minimumSize: const Size(80, 36),
                      backgroundColor: AppColors.forgeViolet,
                    ),
                    child: const Text('Export'),
                  ),
          ),
        ],
      ),
      body: TabBarView(
        controller: _tabs,
        children: [
          _CompressTab(
            thumb: _thumb,
            quality: _quality,
            removeAudio: _removeAudio,
            qualityLabel: _qualityLabel(),
            onQualityChanged: (v) => setState(() => _quality = v),
            onRemoveAudioChanged: (v) => setState(() => _removeAudio = v),
          ),
          _ConvertTab(
            thumb: _thumb,
            selectedFormat: _outputFormat,
            onFormatSelected: (f) => setState(() => _outputFormat = f),
          ),
          _TrimTab(
            thumb: _thumb,
            duration: _videoDuration,
            trimStart: _trimStart,
            trimEnd: _trimEnd,
            isPro: context.watch<PurchaseService>().isPro,
            formatDuration: _formatDuration,
            onStartChanged: (v) => setState(() => _trimStart = v),
            onEndChanged: (v) => setState(() => _trimEnd = v),
            onUpgrade: () => context.push('/paywall'),
          ),
          _SpeedTab(
            thumb: _thumb,
            speedFactor: _speedFactor,
            isPro: context.watch<PurchaseService>().isPro,
            onSpeedChanged: (v) => setState(() => _speedFactor = v),
            onUpgrade: () => context.push('/paywall'),
          ),
        ],
      ),
    );
  }
}

class _VideoPreview extends StatelessWidget {
  final Uint8List? thumb;
  const _VideoPreview({this.thumb});

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Container(
      height: 180,
      margin: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: scheme.surfaceContainerHighest,
        borderRadius: BorderRadius.circular(12),
      ),
      clipBehavior: Clip.antiAlias,
      child: thumb != null
          ? Image.memory(thumb!, fit: BoxFit.cover, width: double.infinity)
          : const Center(child: Icon(Icons.videocam_rounded, size: 48)),
    );
  }
}

class _CompressTab extends StatelessWidget {
  final Uint8List? thumb;
  final double quality;
  final bool removeAudio;
  final String qualityLabel;
  final ValueChanged<double> onQualityChanged;
  final ValueChanged<bool> onRemoveAudioChanged;

  const _CompressTab({
    this.thumb,
    required this.quality,
    required this.removeAudio,
    required this.qualityLabel,
    required this.onQualityChanged,
    required this.onRemoveAudioChanged,
  });

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return ListView(
      children: [
        _VideoPreview(thumb: thumb),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text('Quality',
                      style: GoogleFonts.inter(fontWeight: FontWeight.w600)),
                  Text('${quality.round()}%',
                      style: GoogleFonts.inter(
                          fontWeight: FontWeight.w700,
                          color: AppColors.forgeViolet)),
                ],
              ),
              Slider(
                value: quality,
                min: 10,
                max: 100,
                divisions: 90,
                activeColor: AppColors.forgeViolet,
                onChanged: onQualityChanged,
              ),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text('Smaller file',
                      style: GoogleFonts.inter(
                          fontSize: 12, color: scheme.secondary)),
                  Text('Better quality',
                      style: GoogleFonts.inter(
                          fontSize: 12, color: scheme.secondary)),
                ],
              ),
              const SizedBox(height: 8),
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: AppColors.forgeVioletLight,
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Text(
                  qualityLabel,
                  style: GoogleFonts.inter(
                      color: AppColors.forgeVioletDark,
                      fontWeight: FontWeight.w500),
                ),
              ),
              const SizedBox(height: 16),
              SwitchListTile(
                title: Text('Remove audio track',
                    style: GoogleFonts.inter(fontWeight: FontWeight.w500)),
                value: removeAudio,
                activeColor: AppColors.forgeViolet,
                onChanged: onRemoveAudioChanged,
                contentPadding: EdgeInsets.zero,
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _ConvertTab extends StatelessWidget {
  final Uint8List? thumb;
  final String selectedFormat;
  final ValueChanged<String> onFormatSelected;

  const _ConvertTab({
    this.thumb,
    required this.selectedFormat,
    required this.onFormatSelected,
  });

  static const _formats = [
    ('mp4', 'MP4', false),
    ('webm', 'WebM', false),
    ('mkv', 'MKV', false),
    ('mp3', 'MP3', true),
    ('aac', 'AAC', true),
  ];

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return ListView(
      children: [
        _VideoPreview(thumb: thumb),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('Output Format',
                  style: GoogleFonts.inter(fontWeight: FontWeight.w600)),
              const SizedBox(height: 12),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: _formats.map((f) {
                  final (id, label, isAudio) = f;
                  final selected = selectedFormat == id;
                  return FilterChip(
                    label: Text(label),
                    selected: selected,
                    selectedColor: AppColors.forgeVioletLight,
                    checkmarkColor: AppColors.forgeViolet,
                    onSelected: (_) => onFormatSelected(id),
                  );
                }).toList(),
              ),
              const SizedBox(height: 16),
              if (selectedFormat == 'mp3' || selectedFormat == 'aac')
                Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: scheme.surfaceContainerHighest,
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Row(
                    children: [
                      Icon(Icons.info_outline_rounded,
                          size: 16, color: scheme.secondary),
                      const SizedBox(width: 8),
                      Text('Audio extraction — video track will be removed',
                          style: GoogleFonts.inter(
                              fontSize: 12, color: scheme.secondary)),
                    ],
                  ),
                ),
            ],
          ),
        ),
      ],
    );
  }
}

class _TrimTab extends StatelessWidget {
  final Uint8List? thumb;
  final double duration;
  final double trimStart;
  final double trimEnd;
  final bool isPro;
  final String Function(double) formatDuration;
  final ValueChanged<double> onStartChanged;
  final ValueChanged<double> onEndChanged;
  final VoidCallback onUpgrade;

  const _TrimTab({
    this.thumb,
    required this.duration,
    required this.trimStart,
    required this.trimEnd,
    required this.isPro,
    required this.formatDuration,
    required this.onStartChanged,
    required this.onEndChanged,
    required this.onUpgrade,
  });

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    if (!isPro) {
      return _ProGate(
        thumb: thumb,
        message: 'Upgrade to Pro to trim videos',
        onUpgrade: onUpgrade,
      );
    }
    return ListView(
      children: [
        _VideoPreview(thumb: thumb),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text('Start', style: GoogleFonts.inter(fontWeight: FontWeight.w600)),
                  Text(formatDuration(trimStart),
                      style: GoogleFonts.inter(
                          fontWeight: FontWeight.w700,
                          color: AppColors.forgeViolet)),
                ],
              ),
              Slider(
                value: trimStart,
                min: 0,
                max: trimEnd - 1,
                activeColor: AppColors.forgeViolet,
                onChanged: onStartChanged,
              ),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text('End', style: GoogleFonts.inter(fontWeight: FontWeight.w600)),
                  Text(formatDuration(trimEnd),
                      style: GoogleFonts.inter(
                          fontWeight: FontWeight.w700,
                          color: AppColors.forgeViolet)),
                ],
              ),
              Slider(
                value: trimEnd,
                min: trimStart + 1,
                max: duration,
                activeColor: AppColors.forgeViolet,
                onChanged: onEndChanged,
              ),
              const SizedBox(height: 8),
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: AppColors.forgeVioletLight,
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Text(
                  'Result duration: ${formatDuration(trimEnd - trimStart)}',
                  style: GoogleFonts.inter(
                      color: AppColors.forgeVioletDark,
                      fontWeight: FontWeight.w600),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _SpeedTab extends StatelessWidget {
  final Uint8List? thumb;
  final double speedFactor;
  final bool isPro;
  final ValueChanged<double> onSpeedChanged;
  final VoidCallback onUpgrade;

  const _SpeedTab({
    this.thumb,
    required this.speedFactor,
    required this.isPro,
    required this.onSpeedChanged,
    required this.onUpgrade,
  });

  static const _presets = [0.5, 1.0, 1.5, 2.0];

  @override
  Widget build(BuildContext context) {
    if (!isPro) {
      return _ProGate(
        thumb: thumb,
        message: 'Upgrade to Pro to change playback speed',
        onUpgrade: onUpgrade,
      );
    }
    return ListView(
      children: [
        _VideoPreview(thumb: thumb),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text('Speed', style: GoogleFonts.inter(fontWeight: FontWeight.w600)),
                  Text('${speedFactor.toStringAsFixed(2)}×',
                      style: GoogleFonts.inter(
                          fontWeight: FontWeight.w700,
                          color: AppColors.forgeViolet)),
                ],
              ),
              Slider(
                value: speedFactor,
                min: 0.25,
                max: 4.0,
                divisions: 75,
                activeColor: AppColors.forgeViolet,
                onChanged: onSpeedChanged,
              ),
              const SizedBox(height: 8),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                children: _presets.map((p) {
                  final selected = (speedFactor - p).abs() < 0.01;
                  return OutlinedButton(
                    onPressed: () => onSpeedChanged(p),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: selected
                          ? AppColors.forgeViolet
                          : null,
                      side: BorderSide(
                        color: selected
                            ? AppColors.forgeViolet
                            : Theme.of(context).colorScheme.outlineVariant,
                      ),
                    ),
                    child: Text('${p}×'),
                  );
                }).toList(),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _ProGate extends StatelessWidget {
  final Uint8List? thumb;
  final String message;
  final VoidCallback onUpgrade;

  const _ProGate(
      {this.thumb, required this.message, required this.onUpgrade});

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return ListView(
      children: [
        _VideoPreview(thumb: thumb),
        Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            children: [
              Container(
                width: 72,
                height: 72,
                decoration: BoxDecoration(
                  color: AppColors.forgeVioletLight,
                  shape: BoxShape.circle,
                ),
                child: const Icon(Icons.lock_rounded,
                    color: AppColors.forgeViolet, size: 32),
              ),
              const SizedBox(height: 16),
              Text(
                'Pro Feature',
                style: GoogleFonts.inter(
                    fontSize: 20, fontWeight: FontWeight.w700),
              ),
              const SizedBox(height: 8),
              Text(
                message,
                style: GoogleFonts.inter(
                    fontSize: 14, color: scheme.secondary, height: 1.5),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 24),
              FilledButton(
                onPressed: onUpgrade,
                style: FilledButton.styleFrom(
                    backgroundColor: AppColors.forgeViolet),
                child: const Text('Upgrade to Pro'),
              ),
            ],
          ),
        ),
      ],
    );
  }
}
