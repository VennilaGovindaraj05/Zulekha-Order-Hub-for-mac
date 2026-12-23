import 'dart:convert';
import 'package:http/http.dart' as http;
import 'token_storage.dart';

class AreaManagerDashboardApi {
  static const String _baseUrl =
      'https://backend.rockcliffegrouperp.co.uk/api';

  static Future<Map<String, dynamic>> fetchDashboard({
    String? period,
  }) async {
    final token = await TokenStorage.getToken();

    if (token == null || token.trim().isEmpty) {
      throw Exception('Login session expired. Please login again.');
    }

    final now = DateTime.now();

    final selectedPeriod = period ??
        '${now.year}-${now.month.toString().padLeft(2, '0')}';

    final uri = Uri.parse(
      '$_baseUrl/area-manager/dashboard',
    ).replace(
      queryParameters: {
        'period': selectedPeriod,
      },
    );

    final response = await http.get(
      uri,
      headers: {
        'Accept': 'application/json',
        'Authorization': 'Bearer $token',
      },
    ).timeout(const Duration(seconds: 30));

    if (response.statusCode == 401) {
      throw Exception('Session expired. Please login again.');
    }

    if (response.statusCode == 403) {
      throw Exception('Area Manager access is required.');
    }

    if (response.statusCode != 200) {
      throw Exception(
        'Unable to load dashboard (${response.statusCode}).',
      );
    }

    final decoded = jsonDecode(response.body);

    if (decoded is! Map<String, dynamic>) {
      throw Exception('Invalid dashboard response.');
    }

    if (decoded['success'] != true) {
      throw Exception(
        decoded['message']?.toString() ??
            'Unable to load dashboard.',
      );
    }

    final dashboard = decoded['area_manager_dashboard'];

    if (dashboard is! Map<String, dynamic>) {
      throw Exception('Dashboard data is missing.');
    }

    return dashboard;
  }
}