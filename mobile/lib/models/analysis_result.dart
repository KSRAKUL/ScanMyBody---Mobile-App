import 'dart:convert';
import 'dart:typed_data';

/// Result of one MRI analysis, as returned by the backend.
class AnalysisResult {
  final String tumorType;
  final double confidence;
  final String risk;
  final String? explanation;
  final String? location;
  final Uint8List? heatmap;

  const AnalysisResult({
    required this.tumorType,
    required this.confidence,
    required this.risk,
    this.explanation,
    this.location,
    this.heatmap,
  });

  factory AnalysisResult.fromJson(Map<String, dynamic> json) {
    final classification = json['classification'] as Map<String, dynamic>;
    final gradcam = json['gradcam'] as Map<String, dynamic>? ?? const {};
    final heatmap = gradcam['heatmap_base64'] as String?;
    return AnalysisResult(
      tumorType: _displayName(classification['type'] as String),
      confidence: (classification['confidence'] as num).toDouble(),
      risk: classification['risk'] as String,
      explanation: (json['xai'] as Map<String, dynamic>?)?['explanation'] as String?,
      location: gradcam['tumor_location'] as String?,
      heatmap: heatmap == null ? null : base64Decode(heatmap),
    );
  }

  bool get hasTumor => isTumor(tumorType);

  static bool isTumor(String tumorType) => !tumorType.toLowerCase().contains('no tumor');

  static String _displayName(String label) => switch (label.toLowerCase()) {
        'glioma' => 'Glioma',
        'meningioma' => 'Meningioma',
        'pituitary' => 'Pituitary Tumor',
        'notumor' => 'No Tumor Detected',
        _ => label,
      };
}
