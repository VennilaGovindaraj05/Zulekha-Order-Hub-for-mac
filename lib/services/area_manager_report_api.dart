import 'dart:convert';
import 'package:http/http.dart' as http;
import 'token_storage.dart';

class AreaManagerReportApi {
  static const String _baseUrl =
      'https://backend.rockcliffegrouperp.co.uk/api';

  static String _formatDate(DateTime date) {
    return '${date.year}-'
        '${date.month.toString().padLeft(2, '0')}-'
        '${date.day.toString().padLeft(2, '0')}';
  }

  static Future<Map<String, dynamic>> fetchReport({
    DateTime? startDate,
    DateTime? endDate,
  }) async {
    final token = await TokenStorage.getToken();

    if (token == null || token.trim().isEmpty) {
      throw Exception(
        'Login session expired. Please login again.',
      );
    }

    if ((startDate == null) != (endDate == null)) {
      throw Exception(
        'Both start date and end date are required.',
      );
    }

    if (startDate != null &&
        endDate != null &&
        startDate.isAfter(endDate)) {
      throw Exception('Invalid report date range.');
    }

    final Map<String, String> params = {};

    if (startDate != null && endDate != null) {
      params['start_date'] = _formatDate(startDate);
      params['end_date'] = _formatDate(endDate);
    }

    final baseUri = Uri.parse(
      '$_baseUrl/area-manager/report',
    );

    final uri = params.isEmpty
        ? baseUri
        : baseUri.replace(queryParameters: params);

    final response = await http.get(
      uri,
      headers: {
        'Accept': 'application/json',
        'Authorization': 'Bearer $token',
      },
    ).timeout(const Duration(seconds: 30));

    if (response.statusCode == 401) {
      throw Exception(
        'Session expired. Please login again.',
      );
    }

    if (response.statusCode == 403) {
      throw Exception(
        'Area Manager access is required.',
      );
    }

    if (response.statusCode == 404) {
      throw Exception(
        'Manager Report API is unavailable.',
      );
    }

    if (response.statusCode != 200) {
      throw Exception(
        'Unable to load report '
        '(${response.statusCode}).',
      );
    }

    final decoded = jsonDecode(response.body);

    if (decoded is! Map<String, dynamic>) {
      throw Exception('Invalid report response.');
    }

    if (decoded['success'] != true) {
      throw Exception(
        decoded['message']?.toString() ??
            'Unable to load manager report.',
      );
    }

    final report = decoded['manager_report'];

    if (report is! Map<String, dynamic>) {
      throw Exception('Manager report data is missing.');
    }

    return report;
  }
}