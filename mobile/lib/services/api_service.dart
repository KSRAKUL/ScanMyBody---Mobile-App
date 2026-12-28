import 'dart:async';
import 'dart:convert';

import 'package:http/http.dart' as http;
import 'package:image_picker/image_picker.dart';

import '../core/settings/app_settings.dart';
import '../models/analysis_result.dart';

/// An error with a message that can be shown to the user.
class ApiException implements Exception {
  final String message;
  const ApiException(this.message);

  @override
  String toString() => message;
}

class ApiService {
  final http.Client _client;
  ApiService({http.Client? client}) : _client = client ?? http.Client();

  Uri _uri(String path) => Uri.parse('${AppSettings.instance.serverUrl}/api/v1/$path');

  Future<AnalysisResult> analyzeImage(XFile image) async {
    final bytes = await image.readAsBytes();
    try {
      final request = http.MultipartRequest('POST', _uri('analyze'))
        ..files.add(http.MultipartFile.fromBytes('file', bytes, filename: image.name));
      // Free hosting can take over a minute to wake up.
      final response = await _client.send(request).then(http.Response.fromStream).timeout(const Duration(seconds: 120));
      if (response.statusCode == 200) {
        return AnalysisResult.fromJson(jsonDecode(response.body) as Map<String, dynamic>);
      }
      throw ApiException(_errorDetail(response));
    } on ApiException {
      rethrow;
    } on TimeoutException {
      throw const ApiException('The server took too long to answer. Please try again.');
    } on http.ClientException {
      throw const ApiException('Cannot reach the server. Check your connection and the server address in Settings.');
    } catch (_) {
      throw const ApiException('The server sent an unexpected answer. Check the server address in Settings.');
    }
  }

  Future<bool> isServerReachable() async {
    try {
      final response = await _client.get(_uri('health')).timeout(const Duration(seconds: 60));
      return response.statusCode == 200 && (jsonDecode(response.body) as Map)['status'] == 'ok';
    } catch (_) {
      return false;
    }
  }

  static String _errorDetail(http.Response response) {
    try {
      final detail = (jsonDecode(response.body) as Map)['detail'];
      if (detail is String) return detail;
    } catch (_) {
      // Not JSON, for example a proxy error page.
    }
    return 'Server error (${response.statusCode}). Check the server address in Settings.';
  }
}
