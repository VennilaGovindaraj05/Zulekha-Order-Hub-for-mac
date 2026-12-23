import 'dart:convert';
import 'package:http/http.dart' as http;
import 'token_storage.dart';

class AreaManagerInvoiceApi {
  static const String _baseUrl =
      'https://backend.rockcliffegrouperp.co.uk/api';

  static Future<List<Map<String, dynamic>>> fetchInvoices({
    required int customerId,
  }) async {
    if (customerId <= 0) {
      throw Exception('Invalid customer ID');
    }

    final token = await TokenStorage.getToken();

    if (token == null || token.trim().isEmpty) {
      throw Exception('Login session expired. Please login again.');
    }

    final List<Map<String, dynamic>> invoices = [];

    int page = 1;
    int lastPage = 1;

    do {
      final uri = Uri.parse('$_baseUrl/invoices').replace(
        queryParameters: {
          'client_id': customerId.toString(),
          'page': page.toString(),
        },
      );

      final response = await http.get(
        uri,
        headers: {
          'Authorization': 'Bearer $token',
          'Accept': 'application/json',
        },
      ).timeout(const Duration(seconds: 30));

      if (response.statusCode == 401) {
        throw Exception(
          'Session expired. Please login again.',
        );
      }

      if (response.statusCode == 403) {
        throw Exception(
          'You do not have access to this customer.',
        );
      }

      if (response.statusCode != 200) {
        throw Exception(
          'Failed to load invoices (${response.statusCode})',
        );
      }

      final decoded = jsonDecode(response.body);

      if (decoded is! Map<String, dynamic>) {
        throw Exception('Invalid invoice API response');
      }

      final data = decoded['data'];

      if (data is! List) {
        throw Exception('Invalid invoice list');
      }

      for (final item in data) {
        if (item is Map<String, dynamic>) {
          final invoiceCustomerId = int.tryParse(
            item['client_id'].toString(),
          );

          if (invoiceCustomerId == customerId) {
            invoices.add(item);
          }
        }
      }

      lastPage = int.tryParse(
            decoded['last_page'].toString(),
          ) ??
          1;

      page++;
    } while (page <= lastPage);

    return invoices;
  }

  static Future<List<Map<String, dynamic>>>
      fetchAssignedCustomerInvoices({
    required List<int> customerIds,
  }) async {
    final List<Map<String, dynamic>> allInvoices = [];

    final uniqueIds = customerIds
        .where((id) => id > 0)
        .toSet();

    for (final customerId in uniqueIds) {
      final invoices = await fetchInvoices(
        customerId: customerId,
      );

      allInvoices.addAll(invoices);
    }

    allInvoices.sort(
      (a, b) => (b['invoice_date'] ?? '')
          .toString()
          .compareTo(
            (a['invoice_date'] ?? '').toString(),
          ),
    );

    return allInvoices;
  }
}