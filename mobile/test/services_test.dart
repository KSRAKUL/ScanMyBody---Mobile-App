import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:image_picker/image_picker.dart';
import 'package:path_provider_platform_interface/path_provider_platform_interface.dart';
import 'package:scanmybody/core/settings/app_settings.dart';
import 'package:scanmybody/core/utils/formatters.dart';
import 'package:scanmybody/models/analysis_result.dart';
import 'package:scanmybody/services/api_service.dart';
import 'package:scanmybody/services/history_service.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _FakePaths extends PathProviderPlatform {
  final String path;
  _FakePaths(this.path);

  @override
  Future<String?> getApplicationDocumentsPath() async => path;
}

const _response = {
  'classification': {'type': 'pituitary', 'confidence': 1, 'risk': 'Medium'},
  'xai': {'explanation': 'Explained.'},
  'gradcam': {'heatmap_base64': 'AQID', 'tumor_location': 'Center'},
};

final _image = XFile.fromData(Uint8List.fromList([1, 2]), name: 'scan.png');

ApiService _api(Future<http.Response> Function(http.Request) handler) => ApiService(client: MockClient(handler));

Matcher _failsWith(String text) => throwsA(isA<ApiException>().having((e) => e.message, 'message', contains(text)));

void main() {
  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    await AppSettings.instance.load();
  });

  group('settings', () {
    test('server address is normalized', () {
      for (final input in ['192.168.1.5:8000', ' http://192.168.1.5:8000/ ', 'http://192.168.1.5:8000/api/v1/']) {
        expect(AppSettings.normalizeUrl(input), 'http://192.168.1.5:8000');
      }
    });

    test('empty server address restores the default', () async {
      await AppSettings.instance.setServerUrl('example.org');
      expect(AppSettings.instance.serverUrl, 'http://example.org');
      await AppSettings.instance.setServerUrl('');
      expect(AppSettings.instance.serverUrl, AppSettings.defaultServerUrl);
    });

    test('values survive a restart', () async {
      await AppSettings.instance.setDarkMode(true);
      await AppSettings.instance.load();
      expect(AppSettings.instance.isDarkMode, isTrue);
    });
  });

  group('api', () {
    test('parses a successful analysis', () async {
      late Uri url;
      final result = await _api((request) async {
        url = request.url;
        return http.Response(jsonEncode(_response), 200);
      }).analyzeImage(_image);
      expect(url.path, '/api/v1/analyze');
      expect(result.tumorType, 'Pituitary Tumor');
      expect(result.confidence, 1.0);
      expect(result.heatmap, [1, 2, 3]);
      expect(result.hasTumor, isTrue);
    });

    test('shows the reason when the server rejects an image', () {
      final api = _api((_) async => http.Response('{"detail": "Not an MRI"}', 400));
      expect(api.analyzeImage(_image), _failsWith('Not an MRI'));
    });

    test('handles error pages, wrong servers and lost connections', () {
      expect(_api((_) async => http.Response('<html>', 502)).analyzeImage(_image), _failsWith('502'));
      expect(_api((_) async => http.Response('<html>', 200)).analyzeImage(_image), _failsWith('unexpected'));
      expect(_api((_) async => throw http.ClientException('x')).analyzeImage(_image), _failsWith('Cannot reach'));
    });
  });

  group('history', () {
    late Directory folder;
    final history = HistoryService.instance;
    const result = AnalysisResult(tumorType: 'No Tumor Detected', confidence: 0.9, risk: 'Low');

    setUp(() {
      folder = Directory.systemTemp.createTempSync('scanmybody');
      PathProviderPlatform.instance = _FakePaths(folder.path);
      history.reset();
    });
    tearDown(() => folder.deleteSync(recursive: true));

    test('saves, reloads and deletes a scan', () async {
      final withHeatmap = AnalysisResult(
        tumorType: 'Glioma', confidence: 0.8, risk: 'High', location: 'Center', heatmap: Uint8List.fromList([9]));
      await history.addScan(result, Uint8List.fromList([1]));
      await history.addScan(withHeatmap, Uint8List.fromList([2]));

      history.reset(); // Simulates an app restart.
      final records = await history.getHistory();
      expect(records.map((r) => r.tumorType), ['Glioma', 'No Tumor Detected']);
      expect(history.imageFile(records.first).readAsBytesSync(), [2]);
      final reopened = await history.loadResult(records.first);
      expect(reopened.heatmap, [9]);
      expect(reopened.location, 'Center');

      await history.deleteRecord(records.first);
      expect(await history.getHistory(), hasLength(1));
      expect(history.imageFile(records.first).existsSync(), isFalse);
    });

    test('reads history written by version 1.0', () async {
      Directory('${folder.path}/scan_history').createSync();
      File('${folder.path}/scan_history/history.json').writeAsStringSync(jsonEncode([
        {
          'id': '1', 'timestamp': '2026-03-08T23:36:00', 'tumorType': 'Glioma', 'confidence': 0.98,
          'risk': 'High', 'imagePath': '/data/old/scan_history/scan_1.png', 'xaiData': {},
        }
      ]));
      expect((await history.getHistory()).single.imageName, 'scan_1.png');
    });

    test('a corrupt file is kept aside and does not block the app', () async {
      Directory('${folder.path}/scan_history').createSync();
      File('${folder.path}/scan_history/history.json').writeAsStringSync('{broken');
      expect(await history.getHistory(), isEmpty);
      expect(File('${folder.path}/scan_history/history.json.bak').existsSync(), isTrue);
    });
  });

  test('dates use a 12-hour clock', () {
    expect(formatDateTime(DateTime(2026, 3, 8, 0, 5)), 'Mar 8, 2026 at 12:05 AM');
    expect(formatDateTime(DateTime(2026, 3, 8, 12, 5)), 'Mar 8, 2026 at 12:05 PM');
    expect(formatDateTime(DateTime(2026, 3, 8, 23, 36)), 'Mar 8, 2026 at 11:36 PM');
  });
}
