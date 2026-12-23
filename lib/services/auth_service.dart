import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'token_storage.dart';
import 'package:zulekha_food_app_v2/services/notification_api_service.dart';


class AuthService {
  static const String baseUrl = 'https://backend.rockcliffegrouperp.co.uk/api';

  static Future<Map<String, dynamic>> login({
    required String email,
    required String password,
  }) async {
    try {
      if (kDebugMode) debugPrint('Login API: $baseUrl/auth/login');
      final response = await http.post(
        Uri.parse('$baseUrl/auth/login'),
        headers: {'Content-Type': 'application/json', 'Accept': 'application/json'},
        body: jsonEncode({'email': email.trim(), 'password': password}),
      ).timeout(const Duration(seconds: 20));
      if (kDebugMode) debugPrint('Login API status: ${response.statusCode}');
      final responseData = jsonDecode(response.body) as Map<String, dynamic>;
      if (response.statusCode != 200) {
        throw Exception(responseData['message']?.toString() ?? 'Login failed (${response.statusCode})');
      }
      final data = responseData['data'];
      if (data is! Map<String, dynamic>) throw Exception('Invalid login response from server');
      final token = data['token'];
      final user = data['user'];
      if (token is! String || token.trim().isEmpty) throw Exception('Authentication token not found');
      if (user is! Map<String, dynamic>) throw Exception('User details not found');
      final userId = int.tryParse('${user['id'] ?? user['user_id'] ?? ''}');
      if (userId == null || userId <= 0) throw Exception('Valid user ID not found');
      // Only explicitly identified customer IDs; never substitute the user ID.
      final ids = <int>{};
      for (final raw in [user['customer_id'], data['customer_id'], responseData['customer_id']]) {
        final id = int.tryParse('${raw ?? ''}');
        if (id != null && id > 0) ids.add(id);
      }
      final customerId = ids.length == 1 ? ids.first : null;
      await TokenStorage.saveToken(token);
      await TokenStorage.saveUserId(userId);
      return {
        'success': true, 'token': token, 'user': user,
        'role': user['role'], 'userId': userId, 'customer_id': customerId,
      };
    } catch (e) {
      throw Exception(e.toString().replaceFirst('Exception: ', ''));
    }
  }

  // static Future<void> logout() async {
  //   await TokenStorage.deleteToken();
  // }

    static Future<void> logout() async {
  try {
    await NotificationApiService.unregisterDevice();
  } finally {
    await TokenStorage.deleteToken();
  }
}
}
