import 'dart:convert';
import 'package:http/http.dart' as http;
import 'token_storage.dart';

class AreaManagerCreditAgingApi {
  static Future<Map<String, dynamic>> fetchCreditAging({
    String searchClient = '',
    bool excludeCurrent = false,
    bool excludePaid = true,
  }) async {
    final token = await TokenStorage.getToken();
    if (token == null || token.trim().isEmpty) {
      throw Exception('Please login again.');
    }
    final uri = Uri.https('backend.rockcliffegrouperp.co.uk',
        '/api/area-manager/client-credit-aging', {
      'search_client': searchClient.trim(),
      'exclude_current': excludeCurrent ? '1' : '0',
      'exclude_paid': excludePaid ? '1' : '0',
    });
    final response = await http.get(uri, headers: {
      'Accept': 'application/json',
      'Authorization': 'Bearer $token',
    }).timeout(const Duration(seconds: 30));
    if (response.statusCode == 401 || response.statusCode == 403) {
      throw Exception('Session expired or access denied.');
    }
    if (response.statusCode != 200) {
      throw Exception('Unable to load credit aging (${response.statusCode}).');
    }
    final root = jsonDecode(response.body);
    if (root is! Map || root['success'] != true) {
      throw Exception('Invalid credit aging response.');
    }
    final data = root['area_manager_dashboard_client_credit_aging'];
    if (data is! Map || data['summary'] is! Map || data['clients'] is! List) {
      throw Exception('Credit aging data unavailable.');
    }
    return Map<String, dynamic>.from(data);
  }
}