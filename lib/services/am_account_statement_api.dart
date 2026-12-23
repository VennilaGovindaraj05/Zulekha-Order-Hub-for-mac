import 'dart:convert';
import 'package:http/http.dart' as http;
import 'token_storage.dart';

class AreaManagerAccountStatementApi {
  static const _base =
      'https://backend.rockcliffegrouperp.co.uk/api/area-manager/account-statements';

  static Future<Map<String, dynamic>> fetch({
    int? clientId,
    String? fromDate,
    String? toDate,
    String? paymentStatus,
  }) async {
    final token = await TokenStorage.getToken();

    if (token == null || token.isEmpty) {
      throw Exception('Please sign in again.');
    }

    final uri = Uri.parse(
      clientId == null ? _base : '$_base/$clientId',
    ).replace(queryParameters: {
      'from_date': ?fromDate,
      'to_date': ?toDate,
      'payment_status': ?paymentStatus,
    });

    final response = await http.get(
      uri,
      headers: {
        'Authorization': 'Bearer $token',
        'Accept': 'application/json',
      },
    ).timeout(const Duration(seconds: 30));

    if (response.statusCode != 200) {
      throw Exception(
        'Account statement request failed (${response.statusCode}).',
      );
    }

    final data = jsonDecode(response.body);

    if (data is! Map || data['success'] != true) {
      throw Exception('Unable to load account statement.');
    }

    final statement = data[clientId == null
        ? 'area_manager_account_statements'
        : 'area_manager_account_statement'];

    if (statement is! Map) {
      throw Exception('Invalid account statement response.');
    }

    return Map<String, dynamic>.from(statement);
  }

  static Future<int> resolveClientId(String code) async {
    final data = await fetch();
    final clients = data['clients'] as List;

    final matches = clients.where(
      (c) => '${c['client_code']}'.trim().toUpperCase() ==
          code.trim().toUpperCase(),
    ).toList();

    if (matches.length != 1) {
      throw Exception(
        'Unable to identify selected customer. Please select the customer again.',
      );
    }

    final id = int.tryParse('${matches.single['client_id']}');

    if (id == null || id <= 0) {
      throw Exception('Invalid customer ID.');
    }

    return id;
  }

  static double amount(dynamic value) =>
      double.parse(value.toString());

  static String date(dynamic value) {
    final d = DateTime.tryParse('${value ?? ''}');

    if (d == null) return 'Not available';

    const months = [
      'Jan', 'Feb', 'Mar', 'Apr',
      'May', 'Jun', 'Jul', 'Aug',
      'Sep', 'Oct', 'Nov', 'Dec'
    ];

    return '${d.day.toString().padLeft(2, '0')} '
        '${months[d.month - 1]} ${d.year}';
  }
}