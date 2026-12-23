import 'dart:convert';
import 'package:http/http.dart' as http;
import 'package:flutter/foundation.dart';
import 'token_storage.dart';

class ClientDashboardService {
  static const baseUrl = 'https://backend.rockcliffegrouperp.co.uk/api';

  static Future<dynamic> _get(String path, [Map<String, String>? query]) async {
    final token = await TokenStorage.getToken();
    if (token == null || token.trim().isEmpty) throw StateError('Login required');
    final response = await http.get(
      Uri.parse('$baseUrl/$path').replace(queryParameters: query),
      headers: {'Accept': 'application/json', 'Authorization': 'Bearer $token'},
    ).timeout(const Duration(seconds: 20));
    if (kDebugMode) {
      debugPrint('Dashboard API: $path | Status: ${response.statusCode}');
      if (response.statusCode != 200) {
        debugPrint('Dashboard API error: ${response.body}');
      }
    }
    if (response.statusCode != 200) throw StateError('API failed: ${response.statusCode}');
    final body = jsonDecode(response.body);
    if (body is Map && (body['status'] == false || body['success'] == false)) {
      throw StateError('API rejected request');
    }
    return body;
  }

  static Future<Map<String, dynamic>> getCustomerDetails(int id) async {
    final body = await _get('customers/$id');
    if (body is! Map || body['data'] is! Map) throw FormatException('Invalid customer response');
    final customer = Map<String, dynamic>.from(body['data']);
    if (int.tryParse('${customer['id']}') != id) throw StateError('Customer mismatch');
    return customer;
  }

  // Development fallback only: the current API exposes a customer directory.
  // Disable before production; use a server-authenticated customer_id instead.
  static const bool enableDevelopmentEmailLookup = true;

  static Future<int?> resolveCustomerId(String email) async {
    if (!enableDevelopmentEmailLookup) return null;
    final target = email.trim().toLowerCase();
    if (target.isEmpty) return null;
    final matches = <int>{};
    for (var page = 1; ; page++) {
      final body = await _get('customers', {'page': '$page'});
      if (body is! Map || body['data'] is! Map) {
        throw FormatException('Invalid customers response');
      }
      final data = body['data'] as Map;
      final rows = data['data'];
      final current = int.tryParse('${data['current_page']}');
      final last = int.tryParse('${data['last_page']}');
      if (rows is! List || current != page || last == null || last < page) {
        throw FormatException('Invalid customers pagination');
      }
      for (final row in rows) {
        if (row is! Map) throw FormatException('Invalid customer row');
        if ((row['email'] ?? '').toString().trim().toLowerCase() != target) continue;
        final id = int.tryParse('${row['id']}');
        if (id == null || id <= 0) throw FormatException('Invalid matched customer ID');
        matches.add(id);
      }
      if (matches.length > 1) throw StateError('Multiple customers match login email');
      if (page >= last) return matches.isEmpty ? null : matches.single;
    }
  }

  static Future<List<Map<String, dynamic>>> getOrders(int id) async {
    if (id <= 0) throw StateError('Valid client ID required');
    final rows = <Map<String, dynamic>>[];
    for (var page = 1; page <= 100; page++) {
      final body = await _get('orders', {'client_id': '$id', 'page': '$page'});
      if (body is! Map || body['data'] is! List) throw FormatException('Invalid orders response');
      for (final row in body['data'] as List) {
        if (row is! Map || int.tryParse('${row['client_id']}') != id) continue;
        rows.add(Map<String, dynamic>.from(row));
      }
      final last = int.tryParse('${body['last_page']}');
      final current = int.tryParse('${body['current_page']}');
      if (last == null || last < page || current != page) throw FormatException('Invalid orders pagination');
      if (page >= last) {
        DateTime orderTime(Map<String, dynamic> row) =>
            DateTime.tryParse('${row['created_at']}') ??
            DateTime.tryParse('${row['order_date']}') ?? DateTime.fromMillisecondsSinceEpoch(0);
        rows.sort((a, b) {
          final time = orderTime(b).compareTo(orderTime(a));
          return time != 0 ? time : (int.tryParse('${b['id']}') ?? 0).compareTo(int.tryParse('${a['id']}') ?? 0);
        });
        return rows;
      }
    }
    throw StateError('Orders pagination limit reached');
  }
  static Future<List<Map<String, dynamic>>> getInvoices(int id) async {
    if (id <= 0) throw StateError('Valid client ID required');
    final result = <int, Map<String, dynamic>>{};
    for (var page = 1; page <= 100; page++) {
      final body = await _get('invoices', {'client_id': '$id', 'page': '$page'});
      if (body is! Map || body['data'] is! List ||
          int.tryParse('${body['current_page']}') != page) {
        throw FormatException('Invalid invoice response');
      }
      final last = int.tryParse('${body['last_page']}');
      if (last == null || last < page) throw FormatException('Invalid invoice pagination');
      for (final row in body['data'] as List) {
        if (row is! Map || int.tryParse('${row['client_id']}') != id) {
          throw StateError('Invoice API returned another customer or invalid ownership');
        }
        final key = int.tryParse('${row['id']}');
        if (key == null || key <= 0) throw StateError('Invalid invoice ID');
        result[key] = Map<String, dynamic>.from(row);
      }
      if (page == last) return result.values.toList();
    }
    throw StateError('Invoice pagination limit reached');
  }
}
