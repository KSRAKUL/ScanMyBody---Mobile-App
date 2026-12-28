import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:path_provider/path_provider.dart';

import '../models/analysis_result.dart';
import '../models/scan_record.dart';

/// Stores scans as files in the app's private documents folder.
class HistoryService {
  HistoryService._();
  static final HistoryService instance = HistoryService._();

  final List<ScanRecord> _records = [];
  Directory? _directory;

  Future<Directory> _open() async {
    if (_directory != null) return _directory!;
    final documents = await getApplicationDocumentsDirectory();
    final directory = await Directory('${documents.path}/scan_history').create(recursive: true);
    if (_directory != null) return _directory!; // Another caller finished first.

    final index = File('${directory.path}/history.json');
    if (index.existsSync()) {
      try {
        for (final json in jsonDecode(index.readAsStringSync()) as List) {
          _records.add(ScanRecord.fromJson(json as Map<String, dynamic>));
        }
        _records.sort((a, b) => b.timestamp.compareTo(a.timestamp));
      } catch (e) {
        // Keep the unreadable file for recovery instead of overwriting it.
        debugPrint('Could not read scan history: $e');
        index.renameSync('${index.path}.bak');
      }
    }
    return _directory = directory;
  }

  Future<void> _save() async {
    final directory = await _open();
    await File('${directory.path}/history.json')
        .writeAsString(jsonEncode([for (final record in _records) record.toJson()]));
  }

  Future<List<ScanRecord>> getHistory() async {
    await _open();
    return List.of(_records);
  }

  /// Only valid for records returned by [getHistory] or [addScan].
  File imageFile(ScanRecord record) => File('${_directory!.path}/${record.imageName}');

  Future<ScanRecord> addScan(AnalysisResult result, Uint8List image) async {
    final directory = await _open();
    final now = DateTime.now();
    final id = now.microsecondsSinceEpoch.toString();
    final record = ScanRecord(
      id: id,
      timestamp: now,
      tumorType: result.tumorType,
      confidence: result.confidence,
      risk: result.risk,
      imageName: 'scan_$id.png',
      heatmapName: result.heatmap == null ? null : 'heatmap_$id.png',
      location: result.location,
      explanation: result.explanation,
    );
    await File('${directory.path}/${record.imageName}').writeAsBytes(image);
    if (result.heatmap != null) {
      await File('${directory.path}/${record.heatmapName}').writeAsBytes(result.heatmap!);
    }
    _records.insert(0, record);
    await _save();
    return record;
  }

  /// Rebuilds the full result of a saved scan, so its report can be reopened.
  Future<AnalysisResult> loadResult(ScanRecord record) async {
    final directory = await _open();
    final heatmap = record.heatmapName == null ? null : File('${directory.path}/${record.heatmapName}');
    return AnalysisResult(
      tumorType: record.tumorType,
      confidence: record.confidence,
      risk: record.risk,
      explanation: record.explanation,
      location: record.location,
      heatmap: heatmap != null && heatmap.existsSync() ? await heatmap.readAsBytes() : null,
    );
  }

  Future<void> deleteRecord(ScanRecord record) async {
    final directory = await _open();
    _records.removeWhere((r) => r.id == record.id);
    await _save();
    for (final name in [record.imageName, record.heatmapName]) {
      final file = File('${directory.path}/$name');
      if (name != null && file.existsSync()) await file.delete();
    }
  }

  @visibleForTesting
  void reset() {
    _records.clear();
    _directory = null;
  }
}
