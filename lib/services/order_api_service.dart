import 'dart:convert';
import 'package:http/http.dart' as http;
import 'token_storage.dart';

class OrderApiService {
  static const String baseUrl =
      'https://backend.rockcliffegrouperp.co.uk/api';

  static Future<Map<String, dynamic>> getOrderDetails({
    required int orderId,
    required int customerId,
  }) async {
    if (orderId <= 0 || customerId <= 0) {
      throw StateError('Invalid order or customer ID');
    }
    final token = await TokenStorage.getToken();
    if (token == null || token.trim().isEmpty) {
      throw StateError('Please login again');
    }
    final response = await http.get(Uri.parse('$baseUrl/orders/$orderId'),
      headers: {'Accept': 'application/json', 'Authorization': 'Bearer $token'},
    ).timeout(const Duration(seconds: 20));
    if (response.statusCode != 200) {
      throw StateError('Order details unavailable (${response.statusCode})');
    }
    final data = _decodeResponse(response);
    final order = data['order'];
    final lines = data['lines'];
    if (order is! Map || lines is! List ||
        int.tryParse('${order['id']}') != orderId ||
        int.tryParse('${order['client_id']}') != customerId) {
      throw const FormatException('Invalid order details or ownership');
    }
    for (final line in lines) {
      if (line is! Map || int.tryParse('${line['order_id']}') != orderId) {
        throw const FormatException('Invalid order line');
      }
    }
    return data;
  }

  // GET: Fetch all orders
  static Future<List<dynamic>> getOrders() async {
    final token = await TokenStorage.getToken();
    if (token == null || token.isEmpty) {
      throw Exception('Authentication token not found. Please login again.');
    }
    final response = await http.get(
      Uri.parse('$baseUrl/orders'),
      headers: {
        'Accept': 'application/json',
        'Content-Type': 'application/json',
        'Authorization': 'Bearer $token',
      },
    );
    final responseData = _decodeResponse(response);
    if (response.statusCode == 200) {
      final data = responseData['data'];
      if (data is List) return data;
      // Supports APIs which return data inside a nested list.
      if (data is Map && data['data'] is List) {
        return data['data'] as List;
      }
      throw Exception('Orders response format is invalid.');
    }
    throw Exception(responseData['message']?.toString() ??
        'Unable to fetch orders (${response.statusCode})');
  }

  // POST: Create a new order
  static Future<Map<String, dynamic>> createOrder({
    required int clientId,
    required int placedBy,
    required String orderDate,
    required List<Map<String, dynamic>> lines,
    String status = 'Pending',
    String promoCode = '',
    String clientRemark = '',
    String managerRemark = '',
    String visitType = 'Delivery',
    double? visitDistanceKm,
  }) async {
    final token = await TokenStorage.getToken();
    if (token == null || token.isEmpty) {
      throw Exception('Authentication token not found. Please login again.');
    }
    if (lines.isEmpty) {
      throw Exception('Please add products to your order.');
    }
    final body = {
      'client_id': clientId,
      'placed_by': placedBy,
      'order_date': orderDate,
      'status': status,
      'promo_code': promoCode,
      'client_remark': clientRemark,
      'manager_remark': managerRemark,
      'visit_type': visitType,
      'visit_distance_km': visitDistanceKm,
      'ref': '',
      'analysis1': '',
      'analysis2': '',
      'invoiced': 'no',
      'lines': lines,
    };
    final response = await http.post(
      Uri.parse('$baseUrl/orders'),
      headers: {
        'Accept': 'application/json',
        'Content-Type': 'application/json',
        'Authorization': 'Bearer $token',
      },
      body: jsonEncode(body),
    );
    final responseData = _decodeResponse(response);
    if (response.statusCode == 200 || response.statusCode == 201) {
      return responseData;
    }
    throw Exception(responseData['message']?.toString() ??
        'Order creation failed (${response.statusCode})');
  }

  static Map<String, dynamic> _decodeResponse(http.Response response) {
    try {
      final decoded = jsonDecode(response.body);
      if (decoded is Map<String, dynamic>) return decoded;
      return {'data': decoded};
    } catch (_) {
      return {'message': response.body.isEmpty
          ? 'Empty server response' : response.body};
    }
  }
}
