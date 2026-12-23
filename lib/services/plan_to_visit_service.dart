
import 'dart:async';
import 'dart:convert';

import 'package:http/http.dart' as http;

import 'token_storage.dart';

class PlanToVisitService {
  PlanToVisitService._();
static const String baseUrl =
    'https://backend.rockcliffegrouperp.co.uk/api/area-manager/plan-to-visit';
  static const Duration _timeout = Duration(seconds: 30);

  // ==========================================
  // COMMON API REQUEST
  // ==========================================

  static Future<Map<String, dynamic>> _request({
    required String method,
    required String endpoint,
    Map<String, String>? query,
    Map<String, dynamic>? body,
  }) async {
    final token = await TokenStorage.getToken();

    if (token == null || token.trim().isEmpty) {
      throw Exception('Authentication token missing. Please login again.');
    }

    final uri = Uri.parse('$baseUrl$endpoint').replace(
      queryParameters: query,
    );

    final headers = {
      'Authorization': 'Bearer $token',
      'Accept': 'application/json',
      'Content-Type': 'application/json',
    };

    late http.Response response;

    try {
      switch (method) {
        case 'GET':
          response = await http
              .get(uri, headers: headers)
              .timeout(_timeout);
          break;

        case 'POST':
          response = await http
              .post(
                uri,
                headers: headers,
                body: jsonEncode(body ?? {}),
              )
              .timeout(_timeout);
          break;

        case 'PUT':
          response = await http
              .put(
                uri,
                headers: headers,
                body: jsonEncode(body ?? {}),
              )
              .timeout(_timeout);
          break;

        case 'DELETE':
          response = await http
              .delete(uri, headers: headers)
              .timeout(_timeout);
          break;

        default:
          throw Exception('Unsupported HTTP method: $method');
      }
    } on TimeoutException {
      throw Exception('Request timed out. Please try again.');
    } on http.ClientException {
      throw Exception('Unable to connect to server.');
    }

    if (response.statusCode == 401) {
      throw Exception('Session expired. Please login again.');
    }

    if (response.statusCode == 403) {
      throw Exception('You do not have permission for this action.');
    }

    dynamic decoded;

    try {
      decoded = jsonDecode(response.body);
    } on FormatException {
      throw Exception(
        'Invalid server response (${response.statusCode})',
      );
    }

    if (decoded is! Map<String, dynamic>) {
      throw Exception('Unexpected API response format.');
    }

    final success = response.statusCode >= 200 &&
        response.statusCode < 300 &&
        decoded['success'] == true;

    if (!success) {
      throw Exception(
        decoded['message']?.toString() ??
            'Request failed (${response.statusCode})',
      );
    }

    return decoded;
  }

  // ==========================================
  // RESPONSE HELPERS
  // ==========================================

  static List<Map<String, dynamic>> _extractList(
    dynamic data,
  ) {
    // Handles both direct lists and paginated lists.
    final dynamic items =
        data is Map ? data['data'] : data;

    if (items is! List) {
      throw Exception('Invalid list response.');
    }

    return items.map<Map<String, dynamic>>((item) {
      if (item is! Map) {
        throw Exception('Invalid record format.');
      }

      return Map<String, dynamic>.from(item);
    }).toList();
  }

  static Map<String, dynamic> _extractObject(
    dynamic data,
  ) {
    if (data is! Map) {
      throw Exception('Invalid object response.');
    }

    return Map<String, dynamic>.from(data);
  }

  static String formatDate(DateTime date) {
    final year = date.year.toString().padLeft(4, '0');
    final month = date.month.toString().padLeft(2, '0');
    final day = date.day.toString().padLeft(2, '0');

    return '$year-$month-$day';
  }

  // ==========================================
  // 1. GET STORES
  // ==========================================

  static Future<List<Map<String, dynamic>>> getStores({
    String? area,
  }) async {
    final response = await _request(
      method: 'GET',
      endpoint: '/stores',
      query: {
        if (area != null && area.trim().isNotEmpty)
          'area': area.trim(),
      },
    );

    return _extractList(response['data']);
  }

  // ==========================================
  // 2. SAVE STORE LOCATION
  // ==========================================

  static Future<void> saveStoreLocation({
    required int storeId,
    required double latitude,
    required double longitude,
    required List<String> weekdays,
    required String storeNote,
  }) async {
    await _request(
      method: 'PUT',
      endpoint: '/stores/$storeId/location',
      body: {
        'latitude': latitude,
        'longitude': longitude,
        'weekdays': weekdays,
        'store_note': storeNote,
      },
    );
  }

  // ==========================================
  // 3. LIST PLANNED STORES
  // ==========================================

  static Future<List<Map<String, dynamic>>>
      getPlannedStores() async {
    final response = await _request(
      method: 'GET',
      endpoint: '/planned-stores',
    );

    return _extractList(response['data']);
  }

  // ==========================================
  // 4. ADD PLANNED STORE
  // ==========================================

  static Future<Map<String, dynamic>> addPlannedStore({
    required int storeId,
    required DateTime visitDate,
    required String remarks,
    required int routeOrder,
  }) async {
    final response = await _request(
      method: 'POST',
      endpoint: '/planned-stores',
      body: {
        'store_id': storeId,
        'visit_date': formatDate(visitDate),
        'remarks': remarks,
        'route_order': routeOrder,
      },
    );

    return _extractObject(response['data']);
  }

  // ==========================================
  // 5. CHECK IN
  // ==========================================

  static Future<void> checkIn({
    required int plannedVisitId,
    required double latitude,
    required double longitude,
    required String remarks,
  }) async {
    await _request(
      method: 'POST',
      endpoint: '/planned-stores/$plannedVisitId/check-in',
      body: {
        'latitude': latitude,
        'longitude': longitude,
        'remarks': remarks,
      },
    );
  }

  // ==========================================
  // 6. REMOVE PLANNED STORE
  // ==========================================

  static Future<void> removePlannedStore({
    required int plannedVisitId,
  }) async {
    await _request(
      method: 'DELETE',
      endpoint: '/planned-stores/$plannedVisitId',
    );
  }

  // ==========================================
  // PAGINATION HELPER
  // ==========================================

  static Future<List<Map<String, dynamic>>>
      _getAllPages(String endpoint) async {
    final records = <Map<String, dynamic>>[];

    int page = 1;

    while (true) {
      final response = await _request(
        method: 'GET',
        endpoint: endpoint,
        query: {
          'page': page.toString(),
        },
      );

      final data = _extractObject(response['data']);

      records.addAll(_extractList(data));

      final currentPage =
          int.tryParse('${data['current_page']}');

      final lastPage =
          int.tryParse('${data['last_page']}');

      if (currentPage == null || lastPage == null) {
        throw Exception('Invalid pagination response.');
      }

      if (currentPage != page) {
        throw Exception('Unexpected pagination page.');
      }

      if (currentPage >= lastPage) {
        break;
      }

      page++;
    }

    return records;
  }

  // ==========================================
  // 7. LIST LEADS
  // ==========================================

  static Future<List<Map<String, dynamic>>>
      getLeads() async {
    return _getAllPages('/leads');
  }

  // ==========================================
  // 8. LIST LEAD VISITS
  // ==========================================

  static Future<List<Map<String, dynamic>>>
      getLeadVisits() async {
    return _getAllPages('/lead-visits');
  }

  // ==========================================
  // 9. SAVE LEAD VISIT
  // ==========================================

  static Future<Map<String, dynamic>> saveLeadVisit({
    required int leadId,
    required String visitOutcome,
    DateTime? followUpDate,
    required String remarks,
  }) async {
    final response = await _request(
      method: 'POST',
      endpoint: '/lead-visits',
      body: {
        'lead_id': leadId,
        'visit_outcome': visitOutcome,
        'follow_up_date': followUpDate == null
            ? null
            : formatDate(followUpDate),
        'remarks': remarks,
      },
    );

    return _extractObject(response['data']);
  }

  // ==========================================
  // 10. SAVE END OF DAY
  // ==========================================

  static Future<Map<String, dynamic>> saveEndOfDay({
    required DateTime visitDate,
    required String startingArea,
    required double totalMilesDriven,
    required String lastVisitedStoreName,
  }) async {
    if (!totalMilesDriven.isFinite ||
        totalMilesDriven < 0) {
      throw Exception('Invalid miles driven.');
    }

    final response = await _request(
      method: 'POST',
      endpoint: '/end-of-day',
      body: {
        'visit_date': formatDate(visitDate),
        'starting_area': startingArea,
        'total_miles_driven': totalMilesDriven,
        'last_visited_store_name': lastVisitedStoreName,
      },
    );

    return _extractObject(response['data']);
  }

  // ==========================================
  // 11. GET END OF DAY
  // ==========================================

  static Future<Map<String, dynamic>?>
      getEndOfDay() async {
    final response = await _request(
      method: 'GET',
      endpoint: '/end-of-day',
    );

    final data = response['data'];

    if (data == null) {
      return null;
    }

    return _extractObject(data);
  }
}
