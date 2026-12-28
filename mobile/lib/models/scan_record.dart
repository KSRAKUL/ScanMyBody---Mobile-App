/// One saved scan. Image paths are file names inside the history folder,
/// because the absolute app folder can change between app updates on iOS.
class ScanRecord {
  final String id;
  final DateTime timestamp;
  final String tumorType;
  final double confidence;
  final String risk;
  final String imageName;
  final String? heatmapName;
  final String? location;
  final String? explanation;

  const ScanRecord({
    required this.id,
    required this.timestamp,
    required this.tumorType,
    required this.confidence,
    required this.risk,
    required this.imageName,
    this.heatmapName,
    this.location,
    this.explanation,
  });

  Map<String, dynamic> toJson() => {
        'id': id,
        'timestamp': timestamp.toIso8601String(),
        'tumorType': tumorType,
        'confidence': confidence,
        'risk': risk,
        'imageName': imageName,
        'heatmapName': heatmapName,
        'location': location,
        'explanation': explanation,
      };

  factory ScanRecord.fromJson(Map<String, dynamic> json) => ScanRecord(
        id: json['id'] as String,
        timestamp: DateTime.parse(json['timestamp'] as String),
        tumorType: json['tumorType'] as String,
        confidence: (json['confidence'] as num).toDouble(),
        risk: json['risk'] as String,
        // Version 1.0 stored an absolute path under "imagePath".
        imageName: (json['imageName'] ?? json['imagePath'] as String).split('/').last,
        heatmapName: json['heatmapName'] as String?,
        location: json['location'] as String?,
        explanation: json['explanation'] as String?,
      );
}
