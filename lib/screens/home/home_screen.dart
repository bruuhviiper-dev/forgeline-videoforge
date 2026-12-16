import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:video_thumbnail/video_thumbnail.dart';
import '../../core/common/app_state.dart';
import '../../core/billing/purchase_service.dart';
import '../../core/theme/app_colors.dart';
import '../../data/video_model.dart';
import '../../data/video_db.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  List<VideoJob> _jobs = [];
  bool _loading = true;
  RouterDelegate<Object>? _delegate;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final newDelegate = GoRouter.of(context).routerDelegate;
    if (newDelegate != _delegate) {
      _delegate?.removeListener(_onRouteChanged);
      _delegate = newDelegate;
      newDelegate.addListener(_onRouteChanged);
    }
  }

  @override
  void dispose() {
    _delegate?.removeListener(_onRouteChanged);
    super.dispose();
  }

  void _onRouteChanged() {
    if (mounted && !_loading) _load();
  }

  Future<void> _load() async {
    final jobs = await VideoDb.recent();
    if (mounted) setState(() { _jobs = jobs; _loading = false; });
  }

  Future<void> _delete(String id) async {
    await VideoDb.delete(id);
    setState(() => _jobs.removeWhere((j) => j.id == id));
  }

  @override
  Widget build(BuildContext context) {
    final appState = context.watch<AppState>();
    final isPro = context.watch<PurchaseService>().isPro;
    final scheme = Theme.of(context).colorScheme;

    return Scaffold(
      appBar: AppBar(
        title: const Text('VideoForge'),
        actions: [
          IconButton(
            icon: const Icon(Icons.info_outline_rounded),
            onPressed: () => _showInfo(context),
          ),
        ],
      ),
      body: RefreshIndicator(
        onRefresh: _load,
        child: CustomScrollView(
          slivers: [
            if (!isPro)
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
                  child: _UsageBar(
                    used: appState.dailyOps,
                    total: AppState.freeDailyLimit,
                  ),
                ),
              ),
            if (_loading)
              const SliverFillRemaining(
                  child: Center(child: CircularProgressIndicator()))
            else if (_jobs.isEmpty)
              SliverFillRemaining(
                hasScrollBody: false,
                child: _EmptyState(scheme: scheme),
              )
            else
              SliverPadding(
                padding: const EdgeInsets.all(16),
                sliver: SliverList(
                  delegate: SliverChildBuilderDelegate(
                    (ctx, i) => _JobCard(
                      job: _jobs[i],
                      onDelete: () => _delete(_jobs[i].id),
                      onTap: () => context.push('/result', extra: _jobs[i]),
                    ),
                    childCount: _jobs.length,
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }

  void _showInfo(BuildContext context) {
    showDialog(
      context: context,
      builder: (_) => AlertDialog(
        title: const Text('VideoForge'),
        content: const Text(
          'All video processing happens 100% on-device. No files are ever uploaded or shared without your action.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('OK'),
          ),
        ],
      ),
    );
  }
}

class _UsageBar extends StatelessWidget {
  final int used;
  final int total;
  const _UsageBar({required this.used, required this.total});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.surfaceContainerHighest,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '$used / $total free exports today',
                  style: GoogleFonts.inter(fontSize: 13, fontWeight: FontWeight.w600),
                ),
                const SizedBox(height: 6),
                LinearProgressIndicator(
                  value: total > 0 ? used / total : 0,
                  backgroundColor: Theme.of(context).colorScheme.outlineVariant,
                  valueColor: const AlwaysStoppedAnimation(AppColors.forgeViolet),
                  borderRadius: BorderRadius.circular(4),
                ),
              ],
            ),
          ),
          const SizedBox(width: 12),
          TextButton(
            onPressed: () => context.push('/paywall'),
            child: Text(
              'Upgrade',
              style: GoogleFonts.inter(
                  color: AppColors.forgeViolet, fontWeight: FontWeight.w600),
            ),
          ),
        ],
      ),
    );
  }
}

class _EmptyState extends StatelessWidget {
  final ColorScheme scheme;
  const _EmptyState({required this.scheme});

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        Icon(Icons.videocam_off_rounded, size: 72, color: scheme.outlineVariant),
        const SizedBox(height: 16),
        Text(
          'No videos processed yet',
          style: GoogleFonts.inter(
              fontSize: 18, fontWeight: FontWeight.w600, color: scheme.onSurface),
        ),
        const SizedBox(height: 8),
        Text(
          'Tap Pick Video to get started',
          style: GoogleFonts.inter(fontSize: 14, color: scheme.secondary),
        ),
      ],
    );
  }
}

class _JobCard extends StatefulWidget {
  final VideoJob job;
  final VoidCallback onDelete;
  final VoidCallback onTap;
  const _JobCard(
      {required this.job, required this.onDelete, required this.onTap});

  @override
  State<_JobCard> createState() => _JobCardState();
}

class _JobCardState extends State<_JobCard> {
  Uint8List? _thumb;

  @override
  void initState() {
    super.initState();
    _loadThumb();
  }

  Future<void> _loadThumb() async {
    final isAudio = widget.job.outputFormat == 'mp3' ||
        widget.job.outputFormat == 'aac';
    if (isAudio) return;
    final path = widget.job.outputPath ?? widget.job.sourcePath;
    final data = await VideoThumbnail.thumbnailData(
      video: path,
      imageFormat: ImageFormat.JPEG,
      maxWidth: 128,
      quality: 50,
    );
    if (mounted) setState(() => _thumb = data);
  }

  String _opLabel(String op) {
    switch (op) {
      case 'compress': return 'Compress';
      case 'convert':  return 'Convert';
      case 'trim':     return 'Trim';
      case 'speed':    return 'Speed';
      default:         return op;
    }
  }

  String _sizeLabel() {
    final src = widget.job.sourceSizeBytes;
    final out = widget.job.outputSizeBytes;
    if (src == null || out == null) return '';
    final srcMb = (src / 1024 / 1024).toStringAsFixed(1);
    final outMb = (out / 1024 / 1024).toStringAsFixed(1);
    if (src > 0) {
      final saved = ((1 - out / src) * 100).round();
      return '${srcMb}MB → ${outMb}MB ($saved% saved)';
    }
    return '${outMb}MB';
  }

  String _formatDate(DateTime dt) =>
      '${dt.day}/${dt.month}/${dt.year} '
      '${dt.hour.toString().padLeft(2, '0')}:'
      '${dt.minute.toString().padLeft(2, '0')}';

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final isAudio = widget.job.outputFormat == 'mp3' ||
        widget.job.outputFormat == 'aac';

    return Dismissible(
      key: Key(widget.job.id),
      direction: DismissDirection.endToStart,
      onDismissed: (_) => widget.onDelete(),
      background: Container(
        alignment: Alignment.centerRight,
        padding: const EdgeInsets.only(right: 20),
        decoration: BoxDecoration(
          color: AppColors.error,
          borderRadius: BorderRadius.circular(12),
        ),
        child: const Icon(Icons.delete_rounded, color: Colors.white),
      ),
      child: Card(
        margin: const EdgeInsets.only(bottom: 10),
        child: InkWell(
          borderRadius: BorderRadius.circular(12),
          onTap: widget.onTap,
          child: Padding(
            padding: const EdgeInsets.all(10),
            child: Row(
              children: [
                ClipRRect(
                  borderRadius: BorderRadius.circular(8),
                  child: _thumb != null
                      ? Image.memory(_thumb!,
                          width: 56, height: 56, fit: BoxFit.cover)
                      : Container(
                          width: 56,
                          height: 56,
                          color: scheme.primaryContainer,
                          child: Icon(
                            isAudio
                                ? Icons.audio_file_rounded
                                : Icons.video_file_rounded,
                            size: 28,
                            color: AppColors.forgeViolet,
                          ),
                        ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 8, vertical: 2),
                        decoration: BoxDecoration(
                          color: AppColors.forgeVioletLight,
                          borderRadius: BorderRadius.circular(6),
                        ),
                        child: Text(
                          '${_opLabel(widget.job.operation)} · '
                          '${widget.job.outputFormat.toUpperCase()}',
                          style: GoogleFonts.inter(
                            fontSize: 11,
                            fontWeight: FontWeight.w600,
                            color: AppColors.forgeVioletDark,
                          ),
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        (widget.job.outputPath ?? widget.job.sourcePath)
                            .split('/')
                            .last,
                        style: GoogleFonts.inter(
                            fontSize: 13, fontWeight: FontWeight.w500),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                      if (_sizeLabel().isNotEmpty)
                        Text(
                          _sizeLabel(),
                          style: GoogleFonts.inter(
                              fontSize: 11, color: scheme.secondary),
                        ),
                      Text(
                        _formatDate(widget.job.createdAt),
                        style: GoogleFonts.inter(
                            fontSize: 12, color: scheme.secondary),
                      ),
                    ],
                  ),
                ),
                Icon(Icons.chevron_right_rounded, color: scheme.secondary),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
