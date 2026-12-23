import 'dart:convert';
import 'package:http/http.dart' as http;
import 'token_storage.dart';

class AreaManagerCustomersApi {
  static const _baseUrl =
      'https://backend.rockcliffegrouperp.co.uk/api';

  static Future<List<Map<String, dynamic>>> fetchCustomers({
    required double latitude,
    required double longitude,
  }) async {
    final token = await TokenStorage.getToken();

    if (token == null || token.trim().isEmpty) {
      throw Exception(
        'Login session expired. Please login again.',
      );
    }

    final uri = Uri.parse(
      '$_baseUrl/area-manager/customers',
    ).replace(
      queryParameters: {
        'latitude': latitude.toString(),
        'longitude': longitude.toString(),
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
      throw Exception(
        'Session expired. Please login again.',
      );
    }

    if (response.statusCode == 403) {
      throw Exception(
        'Area Manager access is required.',
      );
    }

    if (response.statusCode != 200) {
      throw Exception(
        'Unable to load customers (${response.statusCode}).',
      );
    }

    final decoded = jsonDecode(response.body);

    if (decoded is! Map<String, dynamic>) {
      throw Exception('Invalid customers response.');
    }

    if (decoded['success'] != true) {
      throw Exception(
        decoded['message']?.toString() ??
            'Unable to load customers.',
      );
    }

    final data = decoded['area_manager_customers'];

    if (data is! Map<String, dynamic>) {
      throw Exception('Customer data is missing.');
    }

    final customers = data['customers'];

    if (customers is! List) {
      throw Exception('Invalid customer list.');
    }

    return customers.map<Map<String, dynamic>>((item) {
      if (item is! Map<String, dynamic>) {
        throw Exception('Invalid customer record.');
      }

      return item;
    }).toList();
  }
}