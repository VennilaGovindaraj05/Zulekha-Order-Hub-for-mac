import 'dart:convert';
import 'package:http/http.dart' as http;
import 'token_storage.dart';

class ProductPageResult {
  final List<Map<String, dynamic>> products;
  final int currentPage;
  final int lastPage;
  final int totalCount;

  const ProductPageResult({
    required this.products,
    required this.currentPage,
    required this.lastPage,
    required this.totalCount,
  });

  bool get hasMore => currentPage < lastPage;
}

class ProductApiService {
  static const String baseUrl =
      'https://backend.rockcliffegrouperp.co.uk/api';

  static final Map<int, List<Map<String, dynamic>>> _pageCache = {};

  static int _lastPage = 1;
  static int _totalCount = 0;

  // Clear old product data before refreshing catalogue.
  static void clearCache() {
    _pageCache.clear();
    _lastPage = 1;
    _totalCount = 0;
  }

  static Future<ProductPageResult> fetchPage(
    int page, {
    bool refresh = false,
  }) async {
    if (refresh) {
      clearCache();
    }

    final cached = _pageCache[page];

    if (cached != null) {
      return ProductPageResult(
        products: List<Map<String, dynamic>>.from(cached),
        currentPage: page,
        lastPage: _lastPage,
        totalCount: _totalCount,
      );
    }

    final token = await TokenStorage.getToken();

    if (token == null || token.trim().isEmpty) {
      throw Exception(
        'Authentication token not found. Please login again.',
      );
    }

    final uri = Uri.parse('$baseUrl/products').replace(
      queryParameters: {'page': '$page'},
    );

    final response = await http.get(
      uri,
      headers: {
        'Accept': 'application/json',
        'Authorization': 'Bearer $token',
      },
    );

    dynamic decoded;

    try {
      decoded = jsonDecode(response.body);
    } catch (_) {
      throw Exception('Invalid products API response.');
    }

    if (response.statusCode != 200) {
      final message = decoded is Map
          ? decoded['message']?.toString()
          : null;

      throw Exception(
        message ?? 'Products API failed (${response.statusCode}).',
      );
    }

    if (decoded is! Map) {
      throw Exception('Invalid products response format.');
    }

    // Support common Laravel and standard API response formats.
    dynamic payload = decoded['data'] ?? decoded;

    Map? pagination;

    if (payload is Map) {
      pagination = payload;

      payload = payload['data'] ??
          payload['items'] ??
          payload['products'];
    }

    if (payload is! List) {
      throw Exception(
        'Products list not found. Check the API response.',
      );
    }

    final pageProducts = <Map<String, dynamic>>[];

    for (final item in payload) {
      if (item is! Map) continue;

      final product = Map<String, dynamic>.from(item);

      if (_isActive(product)) {
        pageProducts.add(product);
      }
    }

    // Read pagination metadata.
    final meta = decoded['meta'];

    final currentValue =
        pagination?['current_page'] ??
        (meta is Map ? meta['current_page'] : null) ??
        decoded['current_page'];

    final lastValue =
        pagination?['last_page'] ??
        (meta is Map ? meta['last_page'] : null) ??
        decoded['last_page'];

    final totalValue =
        pagination?['total'] ??
        (meta is Map ? meta['total'] : null) ??
        decoded['total'];

    final current =
        int.tryParse(currentValue?.toString() ?? '') ?? page;

    final last =
        int.tryParse(lastValue?.toString() ?? '') ?? current;

    final total =
        int.tryParse(totalValue?.toString() ?? '') ?? 0;

    _lastPage = last < current ? current : last;
    _totalCount = total > 0 ? total : _totalCount;

    _pageCache[current] = pageProducts;

    return ProductPageResult(
      products: List<Map<String, dynamic>>.from(pageProducts),
      currentPage: current,
      lastPage: _lastPage,
      totalCount: _totalCount,
    );
  }

  static bool _isActive(Map<String, dynamic> item) {
    final value = item['is_active'];

    if (value == null) return true;

    if (value is bool) return value;

    final normalized = value.toString().toLowerCase().trim();

    return normalized == '1' ||
        normalized == 'true' ||
        normalized == 'yes' ||
        normalized == 'active';
  }
}