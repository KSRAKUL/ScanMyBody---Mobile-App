import 'dart:io';
import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:gal/gal.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';
import '../../core/settings/app_settings.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/formatters.dart';
import '../../models/analysis_result.dart';
import '../../services/history_service.dart';

class ResultScreen extends StatefulWidget {
  final AnalysisResult result;
  final Uint8List image;

  /// True when the report was opened from history and must not be saved again.
  final bool isSaved;

  const ResultScreen({
    super.key,
    required this.result,
    required this.image,
    this.isSaved = false,
  });

  @override
  State<ResultScreen> createState() => _ResultScreenState();
}

class _ResultScreenState extends State<ResultScreen> with SingleTickerProviderStateMixin {
  late AnimationController _animationController;
  bool _isSaving = false;
  bool _isSharing = false;
  bool _showHeatmap = true;

  AnalysisResult get _result => widget.result;
  Uint8List? get _heatmapBytes => _result.heatmap;
  AppPalette get _palette => AppPalette.of(context);

  @override
  void initState() {
    super.initState();
    _animationController = AnimationController(vsync: this, duration: const Duration(milliseconds: 500))..forward();
    _saveToHistory();
  }
  
  Future<void> _saveToHistory() async {
    if (widget.isSaved || !AppSettings.instance.saveHistory) return;
    try {
      await HistoryService.instance.addScan(_result, widget.image);
    } catch (e) {
      debugPrint('Could not save scan: $e');
      if (mounted) _showSnack('Could not save this scan to history', AppColors.danger, Icons.error);
    }
  }

  @override
  void dispose() { _animationController.dispose(); super.dispose(); }

  @override
  Widget build(BuildContext context) {
    final tumorType = _result.tumorType;
    final confidence = (_result.confidence * 100).toStringAsFixed(1);
    final risk = _result.risk;
    final isHealthy = !_result.hasTumor;
    final color = statusColor(tumorType, risk);

    return Scaffold(
      backgroundColor: _palette.background,
      body: CustomScrollView(
        physics: const BouncingScrollPhysics(),
        slivers: [
          _buildAppBar(),
          SliverToBoxAdapter(
            child: FadeTransition(
              opacity: _animationController,
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 20),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    const SizedBox(height: 8),
                    _buildDiagnosisCard(tumorType, confidence, risk, color, isHealthy),
                    const SizedBox(height: 20),
                    _buildImageSection(isHealthy),
                    const SizedBox(height: 20),
                    if (!isHealthy) ...[_buildAIExplanationCard(tumorType), const SizedBox(height: 20)],
                    _buildRecommendationsCard(tumorType, isHealthy),
                    const SizedBox(height: 20),
                    _buildActionButtons(),
                    const SizedBox(height: 40),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildAppBar() {
    return SliverAppBar(
      expandedHeight: 60, floating: true, pinned: true,
      backgroundColor: _palette.background, elevation: 0,
      leading: GestureDetector(
        onTap: () => Navigator.pop(context),
        child: Container(
          margin: const EdgeInsets.all(8),
          decoration: BoxDecoration(color: _palette.card, borderRadius: BorderRadius.circular(12), boxShadow: _palette.isDark ? null : AppShadows.small),
          child: Icon(Icons.arrow_back_ios_new, size: 18, color: _palette.text),
        ),
      ),
      title: Text('Analysis Report', style: GoogleFonts.poppins(fontSize: 18, fontWeight: FontWeight.w600, color: _palette.text)),
      centerTitle: true,
      actions: [
        _buildAppBarBtn(Icons.share_outlined, AppColors.primaryBlue, _isSharing, _shareReport),
        const SizedBox(width: 8),
        _buildAppBarBtn(Icons.save_alt_outlined, AppColors.success, _isSaving, _saveToGallery),
        const SizedBox(width: 12),
      ],
    );
  }

  Widget _buildAppBarBtn(IconData icon, Color color, bool loading, VoidCallback onTap) {
    return GestureDetector(
      onTap: loading ? null : onTap,
      child: Container(
        padding: const EdgeInsets.all(10),
        decoration: BoxDecoration(color: _palette.card, borderRadius: BorderRadius.circular(12), boxShadow: _palette.isDark ? null : AppShadows.small),
        child: loading ? SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2, color: color)) : Icon(icon, size: 20, color: color),
      ),
    );
  }

  Widget _buildDiagnosisCard(String type, String confidence, String risk, Color color, bool isHealthy) {
    return Container(
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(color: _palette.card, borderRadius: BorderRadius.circular(24), boxShadow: _palette.isDark ? null : AppShadows.medium),
      child: Column(children: [
        Container(padding: const EdgeInsets.all(16), decoration: BoxDecoration(color: color.withValues(alpha: 0.1), shape: BoxShape.circle), child: Icon(isHealthy ? Icons.check_circle_rounded : Icons.warning_amber_rounded, color: color, size: 44)),
        const SizedBox(height: 20),
        Text('AI RESULT', style: GoogleFonts.poppins(fontSize: 11, fontWeight: FontWeight.w600, color: _palette.faint, letterSpacing: 2)),
        const SizedBox(height: 8),
        Text(type, style: GoogleFonts.poppins(fontSize: 26, fontWeight: FontWeight.bold, color: color), textAlign: TextAlign.center),
        const SizedBox(height: 16),
        Container(padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 8), decoration: BoxDecoration(color: color.withValues(alpha: 0.1), borderRadius: BorderRadius.circular(20)), child: Text('$risk Risk', style: GoogleFonts.poppins(fontSize: 14, fontWeight: FontWeight.w600, color: color))),
        const SizedBox(height: 24),
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(color: _palette.inset, borderRadius: BorderRadius.circular(16)),
          child: Column(children: [
            Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
              Text('AI Confidence', style: GoogleFonts.poppins(fontSize: 13, color: _palette.subtext)),
              Text('$confidence%', style: GoogleFonts.poppins(fontSize: 20, fontWeight: FontWeight.bold, color: AppColors.primaryBlue)),
            ]),
            const SizedBox(height: 12),
            ClipRRect(borderRadius: BorderRadius.circular(8), child: LinearProgressIndicator(value: _result.confidence, backgroundColor: _palette.card, valueColor: const AlwaysStoppedAnimation<Color>(AppColors.primaryBlue), minHeight: 10)),
          ]),
        ),
      ]),
    );
  }

  Widget _buildImageSection(bool isHealthy) {
    final hasHeatmap = _heatmapBytes != null && !isHealthy;
    final tumorLocation = _result.location ?? 'Location not available';
    
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(color: _palette.card, borderRadius: BorderRadius.circular(24), boxShadow: _palette.isDark ? null : AppShadows.medium),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Container(padding: const EdgeInsets.all(10), decoration: BoxDecoration(color: AppColors.primaryBlue.withValues(alpha: 0.1), borderRadius: BorderRadius.circular(12)), child: const Icon(Icons.medical_information_rounded, color: AppColors.primaryBlue, size: 22)),
          const SizedBox(width: 12),
          Expanded(child: Text('MRI Analysis', style: GoogleFonts.poppins(fontSize: 16, fontWeight: FontWeight.w600, color: _palette.text))),
          if (hasHeatmap) _buildToggleBtn(),
        ]),
        const SizedBox(height: 16),
        ClipRRect(
          borderRadius: BorderRadius.circular(16),
          child: AspectRatio(
            aspectRatio: 1,
            child: Container(
              color: Colors.black,
              child: Stack(fit: StackFit.expand, children: [
                AnimatedSwitcher(
                  duration: const Duration(milliseconds: 200),
                  child: _showHeatmap && hasHeatmap
                    ? Image.memory(_heatmapBytes!, key: const ValueKey('heatmap'), fit: BoxFit.contain)
                    : Image.memory(widget.image, key: const ValueKey('original'), fit: BoxFit.contain),
                ),
                Positioned(top: 12, right: 12, child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                  decoration: BoxDecoration(color: Colors.black.withValues(alpha: 0.7), borderRadius: BorderRadius.circular(12)),
                  child: Row(mainAxisSize: MainAxisSize.min, children: [
                    Container(width: 8, height: 8, decoration: BoxDecoration(color: _showHeatmap && hasHeatmap ? Colors.red : Colors.white, shape: BoxShape.circle)),
                    const SizedBox(width: 6),
                    Text(_showHeatmap && hasHeatmap ? 'Heatmap' : 'Original', style: GoogleFonts.poppins(color: Colors.white, fontSize: 11, fontWeight: FontWeight.w500)),
                  ]),
                )),
              ]),
            ),
          ),
        ),
        if (hasHeatmap) ...[
          const SizedBox(height: 16),
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(color: AppColors.warning.withValues(alpha: 0.08), borderRadius: BorderRadius.circular(14), border: Border.all(color: AppColors.warning.withValues(alpha: 0.2))),
            child: Row(children: [const Icon(Icons.location_on_rounded, color: AppColors.warning, size: 20), const SizedBox(width: 12), Expanded(child: Text(tumorLocation, style: GoogleFonts.poppins(fontSize: 13, color: _palette.subtext, height: 1.4)))]),
          ),
          const SizedBox(height: 12),
          Row(mainAxisAlignment: MainAxisAlignment.center, children: [
            _buildLegend(const Color(0xFF0000FF), 'Low'), _buildLegend(const Color(0xFF00FFFF), 'Medium'),
            _buildLegend(const Color(0xFFFFFF00), 'High'), _buildLegend(const Color(0xFFFF0000), 'Very high'),
          ]),
        ],
      ]),
    );
  }

  Widget _buildToggleBtn() {
    return GestureDetector(
      onTap: () => setState(() => _showHeatmap = !_showHeatmap),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
        decoration: BoxDecoration(color: AppColors.primaryBlue.withValues(alpha: 0.1), borderRadius: BorderRadius.circular(12)),
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          Icon(_showHeatmap ? Icons.thermostat : Icons.image, size: 16, color: AppColors.primaryBlue),
          const SizedBox(width: 6),
          Text(_showHeatmap ? 'Heatmap' : 'Original', style: GoogleFonts.poppins(fontSize: 12, fontWeight: FontWeight.w600, color: AppColors.primaryBlue)),
        ]),
      ),
    );
  }

  Widget _buildLegend(Color color, String label) => Padding(padding: const EdgeInsets.symmetric(horizontal: 8), child: Row(children: [Container(width: 12, height: 12, decoration: BoxDecoration(color: color, borderRadius: BorderRadius.circular(3))), const SizedBox(width: 4), Text(label, style: GoogleFonts.poppins(fontSize: 10, color: _palette.faint))]));

  Widget _buildAIExplanationCard(String tumorType) {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(color: _palette.card, borderRadius: BorderRadius.circular(24), boxShadow: _palette.isDark ? null : AppShadows.medium),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Container(padding: const EdgeInsets.all(10), decoration: BoxDecoration(color: AppColors.info.withValues(alpha: 0.1), borderRadius: BorderRadius.circular(12)), child: const Icon(Icons.psychology_rounded, color: AppColors.info, size: 22)),
          const SizedBox(width: 12),
          Text('AI Explanation', style: GoogleFonts.poppins(fontSize: 16, fontWeight: FontWeight.w600, color: _palette.text)),
        ]),
        const SizedBox(height: 20),
        if (_result.explanation != null) ...[
          Text(_result.explanation!, style: GoogleFonts.poppins(fontSize: 13, color: _palette.subtext, height: 1.6)),
          const SizedBox(height: 16),
        ],
        _buildExplanation('About $tumorType', _getDesc(tumorType), Icons.help_outline_rounded, AppColors.primaryBlue),
        const SizedBox(height: 16),
        _buildExplanation('Typical Characteristics', _getChars(tumorType), Icons.format_list_bulleted_rounded, AppColors.warning),
      ]),
    );
  }

  Widget _buildExplanation(String title, String content, IconData icon, Color color) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(color: color.withValues(alpha: 0.05), borderRadius: BorderRadius.circular(16), border: Border.all(color: color.withValues(alpha: 0.1))),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [Icon(icon, size: 18, color: color), const SizedBox(width: 8), Text(title, style: GoogleFonts.poppins(fontSize: 14, fontWeight: FontWeight.w600, color: color))]),
        const SizedBox(height: 12),
        Text(content, style: GoogleFonts.poppins(fontSize: 13, color: _palette.subtext, height: 1.6)),
      ]),
    );
  }

  Widget _buildRecommendationsCard(String tumorType, bool isHealthy) {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(gradient: isHealthy ? AppColors.successGradient : LinearGradient(colors: [AppColors.warning, AppColors.danger.withValues(alpha: 0.8)]), borderRadius: BorderRadius.circular(24)),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Container(padding: const EdgeInsets.all(10), decoration: BoxDecoration(color: Colors.white.withValues(alpha: 0.2), borderRadius: BorderRadius.circular(12)), child: const Icon(Icons.lightbulb_outline_rounded, color: Colors.white, size: 22)),
          const SizedBox(width: 12),
          Text('Recommendations', style: GoogleFonts.poppins(fontSize: 16, fontWeight: FontWeight.w600, color: Colors.white)),
        ]),
        const SizedBox(height: 16),
        Text(isHealthy ? 'The model found no sign of a tumor. This does not rule out disease. Discuss your scan and any symptoms with a doctor.' : 'Please consult a qualified neurologist or oncologist. This AI screening is not a substitute for professional medical advice.', style: GoogleFonts.poppins(fontSize: 14, color: Colors.white.withValues(alpha: 0.95), height: 1.5)),
      ]),
    );
  }

  Widget _buildActionButtons() {
    return Row(children: [
      Expanded(child: ElevatedButton.icon(
        onPressed: _isSaving ? null : _saveToGallery,
        icon: _isSaving ? const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white)) : const Icon(Icons.photo_library_rounded),
        label: Text(_isSaving ? 'Saving...' : 'Save to Gallery', style: GoogleFonts.poppins(fontWeight: FontWeight.w600)),
        style: ElevatedButton.styleFrom(backgroundColor: AppColors.primaryBlue, foregroundColor: Colors.white, padding: const EdgeInsets.symmetric(vertical: 16), shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16))),
      )),
      const SizedBox(width: 16),
      Expanded(child: OutlinedButton.icon(
        onPressed: _isSharing ? null : _shareReport,
        icon: const Icon(Icons.share_rounded),
        label: Text('Share', style: GoogleFonts.poppins(fontWeight: FontWeight.w600)),
        style: OutlinedButton.styleFrom(foregroundColor: AppColors.primaryBlue, side: const BorderSide(color: AppColors.primaryBlue, width: 2), padding: const EdgeInsets.symmetric(vertical: 16), shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16))),
      )),
    ]);
  }

  String _getDesc(String type) {
    if (type.contains('Glioma')) return 'Gliomas are primary brain tumors from glial cells. Most common malignant brain tumors.';
    if (type.contains('Meningioma')) return 'Meningiomas arise from the meninges. Most are benign and slow-growing.';
    if (type.contains('Pituitary')) return 'Pituitary tumors develop in the pituitary gland. Most are benign adenomas.';
    return 'The model found no sign of a tumor in this scan.';
  }

  String _getChars(String type) {
    if (type.contains('Glioma')) return '• Irregular borders\n• Cerebral hemispheres\n• May cause edema\n• Grades I-IV';
    if (type.contains('Meningioma')) return '• Well-defined borders\n• Brain outer surface\n• Dural tail sign\n• Slow-growing';
    if (type.contains('Pituitary')) return '• Sella turcica region\n• Hormone effects\n• Vision impact possible\n• Treatable';
    return '';
  }

  Future<void> _saveToGallery() async {
    if (_isSaving) return;
    setState(() => _isSaving = true);
    try {
      final id = DateTime.now().millisecondsSinceEpoch;
      await Gal.putImageBytes(widget.image, name: 'ScanMyBody_MRI_$id');
      if (_heatmapBytes != null) {
        await Gal.putImageBytes(_heatmapBytes!, name: 'ScanMyBody_Heatmap_$id');
      }
      if (mounted) _showSnack('Saved to your gallery', AppColors.success, Icons.check_circle);
    } on GalException catch (e) {
      final message = e.type == GalExceptionType.accessDenied
          ? 'Allow photo access to save images'
          : 'Could not save the images';
      if (mounted) _showSnack(message, AppColors.danger, Icons.error);
    } finally {
      if (mounted) setState(() => _isSaving = false);
    }
  }

  Future<void> _shareReport() async {
    if (_isSharing) return;
    setState(() => _isSharing = true);
    
    try {
      final dir = await getTemporaryDirectory();
      final mriPath = '${dir.path}/ScanMyBody_MRI.png';
      await File(mriPath).writeAsBytes(widget.image);
      
      List<XFile> files = [XFile(mriPath)];
      if (_heatmapBytes != null) {
        final heatmapPath = '${dir.path}/ScanMyBody_Heatmap.png';
        await File(heatmapPath).writeAsBytes(_heatmapBytes!);
        files.add(XFile(heatmapPath));
      }
      
      await Share.shareXFiles(files, text: _genReport());
    } catch (e) {
      if (mounted) _showSnack('Failed to share', AppColors.danger, Icons.error);
    }
    
    if (mounted) setState(() => _isSharing = false);
  }

  void _showSnack(String msg, Color color, IconData icon) {
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(
      content: Row(children: [Icon(icon, color: Colors.white, size: 20), const SizedBox(width: 12), Expanded(child: Text(msg, style: GoogleFonts.poppins()))]),
      backgroundColor: color, behavior: SnackBarBehavior.floating,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)), duration: const Duration(seconds: 2),
    ));
  }

  String _genReport() {
    return [
      'ScanMyBody - Brain MRI Analysis',
      '',
      'Result: ${_result.tumorType}',
      'Confidence: ${(_result.confidence * 100).toStringAsFixed(1)}%',
      'Risk level: ${_result.risk}',
      if (_result.location != null) _result.location!,
      '',
      _getDesc(_result.tumorType),
      '',
      'This is an AI result for research and education, not a medical diagnosis. '
          'Please consult a medical professional.',
    ].join('\n');
  }
}
