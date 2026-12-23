import 'dart:convert';
import 'package:http/http.dart' as http;
import 'token_storage.dart';
import 'client_dashboard_service.dart';

class CustomerUpdateException implements Exception {
  const CustomerUpdateException(this.message);
  final String message;
}

class CustomerUpdateService {
  static const _baseUrl = 'https://backend.rockcliffegrouperp.co.uk/api';
  static const _editable = {
    'customer_name', 'contact_name', 'phone', 'email',
    'address1', 'address2', 'address3', 'postcode',
  };

  static Future<void> update(int customerId, Map<String, String> changes) async {
    if (customerId <= 0 || changes.keys.any((key) => !_editable.contains(key))) {
      throw const CustomerUpdateException('Invalid customer update.');
    }
    if (changes.isEmpty) return;
    final token = await TokenStorage.getToken();
    if (token == null || token.trim().isEmpty) {
      throw const CustomerUpdateException('Please login again.');
    }
    final response = await http.patch(
      Uri.parse('$_baseUrl/customers/$customerId'),
      headers: {
        'Accept': 'application/json',
        'Content-Type': 'application/json',
        'Authorization': 'Bearer $token',
      },
      body: jsonEncode(changes),
    ).timeout(const Duration(seconds: 20));
    if (response.statusCode == 401 || response.statusCode == 403) {
      throw const CustomerUpdateException('You are not authorized to update these details.');
    }

    dynamic body;
    try { body = jsonDecode(response.body); } on FormatException { body = null; }
    if (response.statusCode == 422) {
      final errors = body is Map ? body['errors'] : null;
      final messages = errors is Map ? errors.values.expand((v) => v is List ? v.map((e) => e.toString()) : [v.toString()]).join('\n') : '';
      throw CustomerUpdateException(messages.isEmpty ? 'Please check the entered details.' : messages);
    }
    if (![200, 202, 204].contains(response.statusCode) ||
        (body is Map && (body['status'] == false || body['success'] == false))) {
      throw CustomerUpdateException('Update could not be confirmed (${response.statusCode}).');
    }
    for (var attempt = 0; attempt < 5; attempt++) {
      if (attempt > 0) await Future<void>.delayed(const Duration(seconds: 2));
      try {
        final customer = await ClientDashboardService.getCustomerDetails(customerId);
        if (changes.entries.every((entry) =>
            (customer[entry.key] ?? '').toString().trim() == entry.value.trim())) {
          return;
        }
      } catch (_) {
        // A temporary read failure does not establish whether the write succeeded.
      }
    }
    throw const CustomerUpdateException(
      'Update accepted, but not yet verified. Close and refresh details before saving again.',
    );
  }
}