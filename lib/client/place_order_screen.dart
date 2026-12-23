

import 'package:zulekha_food_app_v2/common/app_sizes.dart';
import 'package:zulekha_food_app_v2/common/app_bottom_nav.dart';
import 'package:zulekha_food_app_v2/common/app_refresh.dart';
import 'package:zulekha_food_app_v2/common/app_colour.dart';
import 'package:zulekha_food_app_v2/common/app_header.dart';
import 'package:zulekha_food_app_v2/common/app_font.dart';

import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';
import 'package:zulekha_food_app_v2/client/client_dashboard.dart';
import 'dart:async';
import 'dart:convert';
import 'dart:ui' show PointerDeviceKind;

import 'package:http/http.dart' as http;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'package:zulekha_food_app_v2/client/client_invoice.dart';
import 'package:zulekha_food_app_v2/client/myoffere.dart';
import 'package:zulekha_food_app_v2/client/contact_support.dart';
import 'package:zulekha_food_app_v2/services/client_product_api.dart';
import 'package:zulekha_food_app_v2/services/order_api_service.dart';
import 'package:zulekha_food_app_v2/services/token_storage.dart';
import 'package:zulekha_food_app_v2/services/client_dashboard_service.dart';
import 'package:zulekha_food_app_v2/services/notification_services.dart';

// Existing PlaceOrderScreen now displays the product catalogue directly.
// No additional page or route is created for the catalogue.

class _OrderProduct {
  const _OrderProduct(this.name, this.code, this.category, this.price,
      this.shortCode, this.imageUrl);
  final String name, code, category, shortCode, imageUrl;
  final double price;
}

class PlaceOrderScreen extends StatefulWidget {
  const PlaceOrderScreen({
    super.key,
    this.isAtStore = true,
    this.storeName = 'Al-Noor Superstore',
    this.storeCode = 'ALN001',
    this.onPlanToVisitTap,
    this.onHomeTap,
    this.clientId,
    this.placedBy,
    this.initialPromoCode,
  });

  final String? initialPromoCode;

  // Pass these from the authenticated Client login response.
  // They remain nullable so existing screen navigation keeps compiling.
  final int? clientId;
  final int? placedBy;

  final bool isAtStore;
  final String storeName;
  final String storeCode;
  final VoidCallback? onPlanToVisitTap;
  final VoidCallback? onHomeTap;

  @override
  State<PlaceOrderScreen> createState() => _PlaceOrderScreenState();
}

class _PlaceOrderScreenState extends State<PlaceOrderScreen> {
  static const burgundy = AppColors.primary; // Header + product image placeholder
  static const navy = AppColors.navy;       // Main catalogue controls
  static const red = navy;
  static const pageBackground = AppColors.roseBackground;
  static const border = AppColors.border;
  TextStyle get font => AppFonts.jakarta();

  final search = TextEditingController();
  String category = 'All';
  bool useGridView = true;
  final Map<String, int> quantities = {};
  final Map<String, TextEditingController> _quantityControllers = {};

  final List<_OrderProduct> products = [];
  int _currentPage = 1;
  int _lastPage = 1;
  int _totalProducts = 0;

  bool _isLoadingProducts = false;
  String? _productsError;
  static const int _cataloguePageSize = 15;

  @override
  void initState() {
    super.initState();
    _loadProductPage(1);
  }

  Future<void> _loadProductPage(int page, {bool refresh = false}) async {
    if (_isLoadingProducts || !mounted) return;
    setState(() {
      _isLoadingProducts = true;
      _productsError = null;
    });
    try {
      
      final all = <_OrderProduct>[];
      final seenCodes = <String>{};
      var apiPage = 1;
      var apiLastPage = 1;

      // Fetch every API page once, then paginate locally by 15 products.
      do {
        final result = await ProductApiService.fetchPage(apiPage);
        if (!mounted) return;
        for (final product in result.products.map(_mapApiProduct)) {
          if (!product.price.isFinite || product.price <= 0) continue;
          final key = product.code.trim().toUpperCase();
          if (key.isNotEmpty && seenCodes.add(key)) all.add(product);
        }
        apiLastPage = result.lastPage;
        apiPage = result.currentPage + 1;
        if (result.currentPage >= result.lastPage) break;
      } while (apiPage <= apiLastPage);

      if (!mounted) return;
      setState(() {
        final previousPage = _currentPage;
        // Keep the existing catalogue if a selected item disappears, so cart data is not silently lost.
        if (refresh && products.any((p) => (quantities[p.code] ?? 0) > 0 && !all.any((n) => n.code == p.code))) {
          debugPrint('Catalogue refresh skipped: a selected product is no longer returned.');
          return;
        }
        products
          ..clear()
          ..addAll(all);

        // If the previously selected category is no longer in the API data,
        // return to All instead of showing an empty catalogue.
        if (category != 'All' &&
            !products.any((product) =>
                product.category.trim().toLowerCase() ==
                category.trim().toLowerCase())) {
          category = 'All';
        }

        _totalProducts = all.length;
        _syncCataloguePagination();
        if (refresh) _currentPage = previousPage.clamp(1, _lastPage).toInt();
      });
    } catch (e) {
      debugPrint('Catalogue load failed: ${e.runtimeType}');
      if (mounted && products.isEmpty) {
        setState(() => _productsError =
            e.toString().replaceFirst('Exception: ', ''));
      }
    } finally {
      if (mounted) {
        setState(() {
          _isLoadingProducts = false;
            });
      }
    }
  }

  Widget _catalogueSkeleton() {
    return Padding(
      padding: const EdgeInsets.all(18),
      child: GridView.builder(
        shrinkWrap: true,
        physics: const NeverScrollableScrollPhysics(),
        itemCount: 6,
        gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
          crossAxisCount: 2, crossAxisSpacing: 11, mainAxisSpacing: 11,
          childAspectRatio: .60,
        ),
        itemBuilder: (_, index) => Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(color: Colors.white,
            border: Border.all(color: border), borderRadius: BorderRadius.circular(15)),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Expanded(child: Container(decoration: BoxDecoration(color: const Color(0xFFE5DDE2), borderRadius: BorderRadius.circular(10)))),
            const SizedBox(height: 12),
            Container(height: 14, width: double.infinity, color: const Color(0xFFE5DDE2)),
            const SizedBox(height: 8),
            Container(height: 12, width: 70, color: const Color(0xFFE5DDE2)),
            const SizedBox(height: 12),
            Container(height: 30, width: double.infinity, decoration: BoxDecoration(color: const Color(0xFFE5DDE2), borderRadius: BorderRadius.circular(8))),
          ]),
        ),
      ),
    );
  }

  void _syncCataloguePagination() {
    _lastPage = (visibleProducts.length / _cataloguePageSize)
        .ceil().clamp(1, 999999).toInt();
    _currentPage = 1;
  }

  void _loadNextProducts() {
    if (_currentPage < _lastPage) setState(() => _currentPage++);
  }

  void _loadPreviousProducts() {
    if (_currentPage > 1) setState(() => _currentPage--);
  }

  List<_OrderProduct> get paginatedProducts {
    final filtered = visibleProducts;
    final start = (_currentPage - 1) * _cataloguePageSize;
    if (start >= filtered.length) return [];
    final end = (start + _cataloguePageSize).clamp(0, filtered.length).toInt();
    return filtered.sublist(start, end);
  }

  _OrderProduct _mapApiProduct(Map<String, dynamic> item) {
    final name = (item['product_name'] ?? item['name'] ?? 'Unnamed product').toString();
    final code = (item['product_code'] ?? item['code'] ?? item['id'] ?? '').toString();
    final categoryValue = item['category'] ?? item['category_name'];
    final categoryName = (categoryValue is Map
        ? (categoryValue['name'] ?? categoryValue['category_name'] ?? 'Other')
        : categoryValue ?? 'Other').toString();
    final rawPrice = item['standard_price'] ?? item['price'] ?? 0;
    final price = rawPrice is num ? rawPrice.toDouble() : double.tryParse(rawPrice.toString()) ?? 0;
    final image = (item['image'] ?? item['image_url'] ?? '').toString();
    final shortCode = categoryName.split(RegExp(r'\s+'))
        .where((part) => part.isNotEmpty).map((part) => part[0]).take(3).join().toUpperCase();
    return _OrderProduct(name, code, categoryName, price, shortCode.isEmpty ? 'PRD' : shortCode, image);
  }

  int get cartCount => quantities.values.fold(0, (a, b) => a + b);
  double get cartTotal => products.fold(
      0, (sum, p) => sum + p.price * (quantities[p.code] ?? 0));

  // Categories are generated only from the products returned by the API.
  // No category names or display order are hardcoded in the app.
  int categoryCount(String name) {
    if (name.trim().toLowerCase() == 'all') return products.length;

    final key = name.trim().toLowerCase();
    return products.where((product) =>
      product.category.trim().toLowerCase() == key
    ).length;
  }

  List<String> get categories {
    final found = products
        .map((product) => product.category.trim())
        .where((name) => name.isNotEmpty)
        .toSet()
        .toList();

    found.sort(
      (a, b) => a.toLowerCase().compareTo(b.toLowerCase()),
    );

    return ['All', ...found];
  }

  void _selectCatalogueCategory(String value) {
    if (!mounted) return;
    setState(() {
      category = value;
      _syncCataloguePagination();
    });
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final chipContext = _categoryKeys[value]?.currentContext;
      if (chipContext != null) {
        if (!_categoryScrollController.hasClients) return;
        final renderObject = chipContext.findRenderObject();
        if (renderObject == null || !renderObject.attached) return;
        _categoryScrollController.position.ensureVisible(renderObject, alignment: 0.5,
          duration: const Duration(milliseconds: 250), curve: Curves.easeOut);
      }
    });
  }

  Future<void> _showCatalogueCategories() async {
    final items = categories;
    final result = await showModalBottomSheet<String>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(22))),
      builder: (sheetContext) => SafeArea(
        top: false,
        child: SizedBox(
          height: MediaQuery.sizeOf(sheetContext).height * .65,
          child: Column(children: [
            const SizedBox(height: 12),
            Container(width: 36, height: 4,
              decoration: BoxDecoration(color: border,
                borderRadius: BorderRadius.circular(4))),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 8, 8, 4),
              child: Row(children: [
                Expanded(child: Text('Select Category', style: font.copyWith(
                  color: navy, fontSize: 18, fontWeight: FontWeight.w800))),
                IconButton(tooltip: 'Close', icon: const Icon(Icons.close, color: navy),
                  onPressed: () => Navigator.of(sheetContext).pop()),
              ]),
            ),
            const Divider(height: 1, color: border),
            Expanded(child: ListView.separated(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
              physics: const ClampingScrollPhysics(),
              itemCount: items.length,
              separatorBuilder: (_, _) => const Divider(height: 1, color: border),
              itemBuilder: (_, index) {
                final item = items[index];
                final selected = category == item;
                return ListTile(
                  selected: selected,
                  selectedColor: burgundy,
                  leading: Icon(selected ? Icons.check_circle : Icons.radio_button_unchecked,
                    color: selected ? burgundy : navy),
                  title: Text(item == 'All' ? 'All Products' : item,
                    style: font.copyWith(color: selected ? burgundy : navy,
                      fontSize: 14, fontWeight: FontWeight.w600)),
                  trailing: Text('${categoryCount(item)}', style: font.copyWith(
                    color: navy, fontWeight: FontWeight.w700)),
                  onTap: () => Navigator.of(sheetContext).pop(item),
                );
              },
            )),
          ]),
        ),
      ),
    );
    if (result != null && mounted) _selectCatalogueCategory(result);
  }

  final ScrollController _categoryScrollController = ScrollController();
  final Map<String, GlobalKey> _categoryKeys = {};

  void _scrollCategories() {
    if (!_categoryScrollController.hasClients) return;
    final position = _categoryScrollController.position;
    final target = position.pixels >= position.maxScrollExtent - 1
        ? position.minScrollExtent
        : (position.pixels + position.viewportDimension * 0.8)
            .clamp(position.minScrollExtent, position.maxScrollExtent).toDouble();
    _categoryScrollController.animateTo(target,
      duration: const Duration(milliseconds: 280), curve: Curves.easeOut);
  }

  Widget _categoryArrow() {
    return SizedBox(
      width: 30, height: 32,
      child: Material(
        color: const Color(0xFFF9E4ED),
        borderRadius: BorderRadius.circular(10),
        child: IconButton(
          padding: EdgeInsets.zero,
          tooltip: 'Next categories',
          onPressed: _scrollCategories,
          icon: const Icon(Icons.chevron_right, color: AppColors.header, size: 18),
        ),
      ),
    );
  }

  Widget _buildCategoryStrip() {
    final items = categories;
    return Column(key: const ValueKey('category-strip-arrows-v2'), crossAxisAlignment: CrossAxisAlignment.start, children: [
      Padding(
        padding: const EdgeInsets.fromLTRB(18, 0, 18, 0),
        child: Row(children: [
          Expanded(child: Text('Categories', style: font.copyWith(
            color: navy, fontSize: 15, fontWeight: FontWeight.w800))),
          TextButton(onPressed: _showCatalogueCategories,
            child: Text('View All ›', style: font.copyWith(
              color: burgundy, fontWeight: FontWeight.w700))),
        ]),
      ),
      Padding(
        padding: const EdgeInsets.symmetric(horizontal: 12),
        child: Row(children: [
        Expanded(child: ScrollConfiguration(
        behavior: ScrollConfiguration.of(context).copyWith(
          overscroll: false,
          dragDevices: const {
            PointerDeviceKind.touch,
            PointerDeviceKind.mouse,
            PointerDeviceKind.stylus,
            PointerDeviceKind.invertedStylus,
            PointerDeviceKind.trackpad,
          },
        ),
        child: SizedBox(
          width: double.infinity,
          height: 56,
          child: SingleChildScrollView(
            controller: _categoryScrollController,
            primary: false,
            scrollDirection: Axis.horizontal,
            physics: const ClampingScrollPhysics(),
            child: Row(children: [
              for (final item in items)
                Padding(
                  padding: const EdgeInsets.only(right: 8),
                  child: Center(child: ChoiceChip(
                    key: _categoryKeys.putIfAbsent(item, () => GlobalKey()),
                    label: Text('$item ${categoryCount(item)}',
                      maxLines: 1, softWrap: false,
                      style: font.copyWith(
                        color: category == item ? burgundy : navy,
                        fontSize: 12, fontWeight: FontWeight.w600)),
                    selected: category == item,
                    showCheckmark: false,
                    selectedColor: const Color(0xFFF9E4ED),
                    backgroundColor: Colors.white,
                    side: BorderSide(color: category == item
                      ? const Color(0xFFE9B8CD) : border),
                    shape: const StadiumBorder(),
                    onSelected: (_) => _selectCatalogueCategory(item),
                  )),
                ),
            ]),
          ),
        ),
      )),
        const SizedBox(width: 6),
        _categoryArrow(),
      ]),
      ),
    ]);
  }

  List<_OrderProduct> get visibleProducts {
    final q = search.text.trim().toLowerCase();
    final selected = category.trim().toLowerCase();
    return products.where((p) {
      final productCategory = p.category.trim().toLowerCase();
      final matchesCategory = selected == 'all' || productCategory == selected;
      return matchesCategory &&
          (q.isEmpty || p.name.toLowerCase().contains(q) ||
              p.code.toLowerCase().contains(q));
    }).toList();
  }

  @override
  void dispose() {
    _categoryScrollController.dispose();
    search.dispose();
    for (final controller in _quantityControllers.values) {
      controller.dispose();
    }
    super.dispose();
  }

  TextEditingController _quantityController(_OrderProduct product, int quantity) {
    return _quantityControllers.putIfAbsent(
      product.code,
      () => TextEditingController(text: '$quantity'),
    );
  }

  void _setProductQuantity(_OrderProduct product, String rawValue) {
    final value = int.tryParse(rawValue.trim());
    if (value == null || value < 0 || value > 99999) return;
    setState(() {
      if (value == 0) {
        quantities.remove(product.code);
      } else {
        quantities[product.code] = value;
      }
      final controller = _quantityControllers[product.code];
      if (controller != null && controller.text != '$value') {
        controller.value = TextEditingValue(
          text: '$value',
          selection: TextSelection.collapsed(offset: '$value'.length),
        );
      }
    });
  }

  void changeQty(_OrderProduct p, int delta) {
    setState(() {
      final next = ((quantities[p.code] ?? 0) + delta).clamp(0, 99999);
      if (next == 0) {
        quantities.remove(p.code);
      } else {
        quantities[p.code] = next;
      }
      final controller = _quantityControllers[p.code];
      if (controller != null) {
        controller.value = TextEditingValue(
          text: '$next',
          selection: TextSelection.collapsed(offset: '$next'.toString().length),
        );
      }
    });
  }

  void message(String value) {
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(
      content: Text(value, style: font),
      backgroundColor: burgundy,
      behavior: SnackBarBehavior.floating,
    ));
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: pageBackground,
      appBar: AppHeader(
        backgroundColor: AppColors.header,
        systemOverlayStyle: const SystemUiOverlayStyle(
          statusBarColor: AppColors.header,
          statusBarIconBrightness: Brightness.light,
          statusBarBrightness: Brightness.dark,
        ),
        foregroundColor: Colors.white,
        elevation: 0,
        toolbarHeight: AppSizes.header,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_rounded),
          onPressed: () => Navigator.pop(context),
        ),
        titleSpacing: 0,
        title: Text(
          'Place Order',
          style: font.copyWith(fontSize: 21, fontWeight: FontWeight.w700, color: Colors.white),
        ),
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: 12),
            child: Image.asset(
              AppHeader.logoAsset,
              width: 100,
              height: 70,
              fit: BoxFit.contain,
              errorBuilder: (_, _, _) => const Icon(Icons.storefront_rounded, color: Colors.white),
            ),
          ),
        ],
      ),
      body: ScrollConfiguration(
        behavior: ScrollConfiguration.of(context).copyWith(overscroll: false),
        child: AppRefresh(
          color: burgundy,
          onRefresh: () => _loadProductPage(1, refresh: true),
          child: SingleChildScrollView(
            physics: const AlwaysScrollableScrollPhysics(parent: ClampingScrollPhysics()),
        child: Column(children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 5),
          child: Row(children: [
            Expanded(child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Catalogue', style: font.copyWith(
                    color: navy, fontSize: 21, fontWeight: FontWeight.w800)),
                const SizedBox(height: 2),
                Text('${_totalProducts > 0 ? _totalProducts : products.length} products available',
                    style: font.copyWith(color: navy, fontSize: 13)),
              ],
            )),
            _catalogueActionIcon(Icons.storefront_outlined, 'Statement', () =>
                Navigator.of(context).push(MaterialPageRoute<void>(
                  builder: (_) => PlaceOrderStatementDetailsScreen(
                    clientId: widget.clientId,
                    cartBadgeCount: cartCount,
                    onCartTap: () {
                      Navigator.of(context).pop();
                      openCart();
                    },
                  ),
                ))),
            const SizedBox(width: 8),
            _catalogueActionIcon(Icons.description_outlined, 'Invoices', () =>
                Navigator.of(context).push(MaterialPageRoute<void>(
                  builder: (_) => ClientInvoicesScreen(
                    customerId: widget.clientId,
                    onHomeTap: _goHome,
                    showPaidInvoices: false,
                    cartBadgeCount: cartCount,
                    onCartTap: () {
                      Navigator.of(context).pop();
                      openCart();
                    },
                  ),
                ))),
          ]),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(18, 8, 18, 7),
          child: TextField(
            controller: search,
            onChanged: (_) => setState(_syncCataloguePagination),
            style: font.copyWith(color: navy, fontSize: 14),
            decoration: InputDecoration(
              hintText: 'Search products by name or code',
              hintStyle: font.copyWith(color: Colors.black54, fontSize: 14),
              prefixIcon: const Icon(Icons.search, color: navy),
              filled: true, fillColor: Colors.white,
              contentPadding: const EdgeInsets.symmetric(vertical: 13),
              enabledBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(15),
                borderSide: const BorderSide(color: border)),
              focusedBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(15),
                borderSide: const BorderSide(color: navy)),
            ),
          ),
        ),
        _isLoadingProducts && products.isEmpty
            ? _catalogueSkeleton()
            : _productsError != null && products.isEmpty
              ? Center(child: Padding(
                  padding: const EdgeInsets.all(24),
                  child: Column(mainAxisSize: MainAxisSize.min, children: [
                    Text(_productsError!, textAlign: TextAlign.center,
                        style: font.copyWith(color: navy, fontSize: 12)),
                    const SizedBox(height: 12),
                    ElevatedButton(
                      onPressed: () => _loadProductPage(1),
                      style: ElevatedButton.styleFrom(
                          backgroundColor: navy, foregroundColor: Colors.white),
                      child: const Text('Retry')),
                  ]),
                ))
              : Column(children: [
                    _buildCategoryStrip(),
                    Padding(
                      padding: const EdgeInsets.fromLTRB(18, 2, 18, 7),
                      child: Row(children: [
                        Expanded(child: Text(category == 'All' ? 'All Products' : category,
                          maxLines: 2, overflow: TextOverflow.ellipsis,
                          style: font.copyWith(color: navy, fontSize: 13,
                              fontWeight: FontWeight.w700))),
                        const SizedBox(width: 8),
                        _catalogueViewButton(Icons.grid_view_rounded,
                            useGridView, () => setState(() => useGridView = true)),
                        const SizedBox(width: 6),
                        _catalogueViewButton(Icons.view_list_rounded,
                            !useGridView, () => setState(() => useGridView = false)),
                      ]),
                    ),
                    if (paginatedProducts.isEmpty)
                      Padding(
                        padding: const EdgeInsets.all(24),
                        child: Text(products.isEmpty
                            ? 'No products available' : 'No products found',
                          style: font.copyWith(color: navy)),
                      )
                    else if (useGridView)
                      Padding(
                        padding: const EdgeInsets.fromLTRB(18, 8, 18, 10),
                        child: GridView.builder(
                          shrinkWrap: true,
                          physics: const NeverScrollableScrollPhysics(),
                          itemCount: paginatedProducts.length,
                          gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                            crossAxisCount: 2,
                            crossAxisSpacing: 11,
                            mainAxisSpacing: 11,
                            childAspectRatio: .60,
                          ),
                          itemBuilder: (_, i) => productGridCard(paginatedProducts[i]),
                        ),
                      )
                    else
                      ListView.separated(
                        shrinkWrap: true,
                        physics: const NeverScrollableScrollPhysics(),
                        padding: const EdgeInsets.fromLTRB(18, 8, 18, 10),
                        itemCount: paginatedProducts.length,
                        separatorBuilder: (_, _) => const SizedBox(height: 11),
                        itemBuilder: (_, i) => productCard(paginatedProducts[i]),
                      ),
                    if (products.isNotEmpty) Padding(
                      padding: const EdgeInsets.fromLTRB(18, 8, 18, 18),
                      child: Column(children: [
                        Text('Page $_currentPage of $_lastPage',
                          style: font.copyWith(color: navy, fontSize: 12,
                              fontWeight: FontWeight.w700)),
                        const SizedBox(height: 9),
                        Row(children: [
                          Expanded(child: OutlinedButton(
                            onPressed: _currentPage > 1 ? _loadPreviousProducts : null,
                            style: OutlinedButton.styleFrom(
                                foregroundColor: navy, side: const BorderSide(color: navy)),
                            child: const Text('Previous'))),
                          const SizedBox(width: 12),
                          Expanded(child: ElevatedButton(
                            onPressed: _currentPage < _lastPage ? _loadNextProducts : null,
                            style: ElevatedButton.styleFrom(
                                backgroundColor: navy, foregroundColor: Colors.white),
                            child: const Text('Next'))),
                        ]),
                        const SizedBox(height: 5),
                        Text('Showing ${paginatedProducts.length} of ${visibleProducts.length} products',
                          style: font.copyWith(color: Colors.black54, fontSize: 12)),
                      ]),
                    ),
                  ]),
      ]),
      ),
      ),
      ),
      bottomNavigationBar: SafeArea(
        top: false,
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          Container(
            padding: const EdgeInsets.fromLTRB(18, 9, 18, 10),
            decoration: const BoxDecoration(
              color: Colors.white,
              border: Border(top: BorderSide(color: border))),
            child: Row(
              children: [
                Expanded(child: SizedBox(
              height: 50, width: double.infinity,
              child: ElevatedButton(
                onPressed: cartCount == 0 ? null : openCart,
                style: ElevatedButton.styleFrom(
                  backgroundColor: navy,
                  disabledBackgroundColor: navy.withValues(alpha: .45),
                  foregroundColor: Colors.white, elevation: 0,
                  shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14))),
                child: Text('Review cart ($cartCount) · £${cartTotal.toStringAsFixed(2)}',
                  style: font.copyWith(fontSize: 13, fontWeight: FontWeight.w800),
                  textAlign: TextAlign.center),
              ),
            )),
                const SizedBox(width: 12),
                _ClientCartFloatingAction(count: cartCount, onTap: openCart),
              ],
            ),
          ),
          Container(
            decoration: const BoxDecoration(
              color: Colors.white,
              border: Border(top: BorderSide(color: border))),
            child: SafeArea(top: false, child: SizedBox(
              height: 62,
              child: Row(children: [
                _dashboardNavItem(Icons.home_outlined, 'Home', false, _goHome),
                _dashboardNavItem(Icons.shopping_cart_outlined, 'Order', true, () {}),
                _dashboardNavItem(Icons.description_outlined, 'Invoices', false, () =>
                  Navigator.of(context).push(MaterialPageRoute<void>(
                    builder: (_) => ClientInvoicesScreen(customerId: widget.clientId, onHomeTap: _goHome)))),
                _dashboardNavItem(Icons.sell_outlined, 'Offers', false, () =>
                  Navigator.of(context).push(MaterialPageRoute<void>(
                    builder: (_) => MyOffersScreen(customerId: widget.clientId)))),
                _dashboardNavItem(Icons.support_agent_rounded, 'Support', false, () =>
                  Navigator.of(context).push(MaterialPageRoute<void>(
                    builder: (_) => ContactSupportScreen(customerId: widget.clientId)))),
              ]),
            )),
          ),
        ]),
      ),
    );
  }

  Widget _catalogueViewButton(IconData icon, bool selected, VoidCallback onTap) {
    return Material(
      color: selected ? navy : Colors.white,
      borderRadius: BorderRadius.circular(9),
      child: InkWell(onTap: onTap, borderRadius: BorderRadius.circular(9),
        child: Container(width: 38, height: 36, alignment: Alignment.center,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(9),
            border: Border.all(color: selected ? navy : border)),
          child: Icon(icon, size: 19, color: selected ? Colors.white : navy)),
      ),
    );
  }

  void _showProductDetails(_OrderProduct p) {
    showDialog<void>(
      context: context,
      builder: (dialogContext) => Dialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
        child: Padding(
          padding: const EdgeInsets.all(17),
          child: Column(mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start, children: [
              ClipRRect(
                borderRadius: BorderRadius.circular(12),
                child: SizedBox(height: 175, width: double.infinity,
                  child: p.imageUrl.startsWith('http')
                    ? Image.network(p.imageUrl, fit: BoxFit.contain,
                        errorBuilder: (_, _, _) => _productPlaceholder(p))
                    : _productPlaceholder(p)),
              ),
              const SizedBox(height: 13),
              Text(p.name, style: font.copyWith(
                  fontSize: 17, fontWeight: FontWeight.w800, color: navy)),
              const SizedBox(height: 7),
              _detailLine('Product code', p.code),
              _detailLine('Category', p.category),
              _detailLine('Price', '£${p.price.toStringAsFixed(2)}'),
              _detailLine('Quantity in cart', '${quantities[p.code] ?? 0}'),
              const SizedBox(height: 13),
              SizedBox(width: double.infinity, child: ElevatedButton(
                style: ElevatedButton.styleFrom(
                    backgroundColor: navy, foregroundColor: Colors.white),
                onPressed: () => Navigator.pop(dialogContext),
                child: const Text('Close'))),
            ]),
        ),
      ),
    );
  }

  Widget _productPlaceholder(_OrderProduct p) => Container(
    color: burgundy, alignment: Alignment.center,
    child: Text(p.shortCode, style: font.copyWith(
        color: Colors.white, fontWeight: FontWeight.w800, fontSize: 20)));

  Widget _detailLine(String label, String value) => Padding(
    padding: const EdgeInsets.only(top: 5),
    child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
      SizedBox(width: 112, child: Text(label,
          style: font.copyWith(color: Colors.black54, fontSize: 12))),
      Expanded(child: Text(value,
          style: font.copyWith(color: navy, fontSize: 12,
              fontWeight: FontWeight.w700))),
    ]),
  );

  Widget productGridCard(_OrderProduct p) {
    final qty = quantities[p.code] ?? 0;
    return Container(
      padding: const EdgeInsets.all(9),
      decoration: BoxDecoration(color: Colors.white,
        border: Border.all(color: border), borderRadius: BorderRadius.circular(15)),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Expanded(child: ClipRRect(
          borderRadius: BorderRadius.circular(11),
          child: Material(
            child: InkWell(
              onTap: () => _showProductDetails(p),
              child: SizedBox(width: double.infinity,
                child: p.imageUrl.startsWith('http')
                  ? Image.network(p.imageUrl, fit: BoxFit.cover,
                      errorBuilder: (_, _, _) => _productPlaceholder(p))
                  : _productPlaceholder(p)),
            ),
          ),
        )),
        const SizedBox(height: 7),
        Text(p.name, maxLines: 2, overflow: TextOverflow.ellipsis,
          style: font.copyWith(color: navy, fontSize: 13,
              fontWeight: FontWeight.w800, height: 1.2)),
        Text('${p.code} · ${p.category}', maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: font.copyWith(color: const Color(0xFF4B5563), fontSize: 11, fontWeight: FontWeight.w500)),
        const SizedBox(height: 3),
        Row(children: [
          Expanded(child: Text('£${p.price.toStringAsFixed(2)}',
            style: font.copyWith(color: navy, fontSize: 14,
                fontWeight: FontWeight.w800))),
          TextButton(
            onPressed: () => _showProductDetails(p),
            style: TextButton.styleFrom(padding: EdgeInsets.zero,
              minimumSize: const Size(0, 25),
              tapTargetSize: MaterialTapTargetSize.shrinkWrap),
            child: Text('View details', style: font.copyWith(
                color: navy, fontSize: 11, fontWeight: FontWeight.w700))),
        ]),
        Row(children: [
          quantityButton(Icons.remove, qty > 0, () => changeQty(p, -1), true),
          Expanded(
            child: Container(
              height: 39,
              alignment: Alignment.center,
              decoration: const BoxDecoration(
                border: Border.symmetric(
                  horizontal: BorderSide(color: border),
                ),
              ),
              child: TextField(
                key: ValueKey('client-grid-product-qty-${p.code}'),
                controller: _quantityController(p, qty),
                textAlign: TextAlign.center,
                keyboardType: TextInputType.number,
                textInputAction: TextInputAction.done,
                onTap: () {
                  final controller = _quantityController(p, quantities[p.code] ?? 0);
                  controller.selection = TextSelection(
                    baseOffset: 0,
                    extentOffset: controller.text.length,
                  );
                },
                inputFormatters: [
                  FilteringTextInputFormatter.digitsOnly,
                  LengthLimitingTextInputFormatter(5),
                ],
                style: font.copyWith(
                  color: navy,
                  fontSize: 13,
                  fontWeight: FontWeight.w800,
                ),
                decoration: const InputDecoration(
                  border: InputBorder.none,
                  contentPadding: EdgeInsets.zero,
                  isDense: true,
                ),
                onChanged: (value) {
                  if (value.isEmpty) {
                    quantities.remove(p.code);
                    setState(() {});
                    return;
                  }

                  final parsed = int.tryParse(value);
                  if (parsed != null && parsed >= 0 && parsed <= 99999) {
                    if (parsed == 0) {
                      quantities.remove(p.code);
                    } else {
                      quantities[p.code] = parsed;
                    }
                    setState(() {});
                  }
                },
                onSubmitted: (value) {
                  _setProductQuantity(p, value);
                  FocusScope.of(context).unfocus();
                },
              ),
            ),
          ),
          quantityButton(Icons.add, true, () => changeQty(p, 1), false),
        ]),
      ]),
    );
  }

  void _goHome() {
    FocusScope.of(context).unfocus();
    ClientDashboard.goHome(context, widget.clientId);
  }

  Widget _dashboardNavItem(IconData icon, String label, bool selected, VoidCallback onTap) => AppNavItem(icon: icon, label: label, selected: selected, onTap: onTap);

  Widget productCard(_OrderProduct p) {
    final qty = quantities[p.code] ?? 0;
    return Container(
      constraints: const BoxConstraints(minHeight: 126),
      padding: const EdgeInsets.all(11),
      decoration: BoxDecoration(color: Colors.white,
        border: Border.all(color: border), borderRadius: BorderRadius.circular(17)),
      child: Row(children: [
        ClipRRect(
          borderRadius: BorderRadius.circular(13),
          child: SizedBox(
            width: 82, height: 92,
            child: Material(
              child: InkWell(
                onTap: () => _showProductDetails(p),
                child: p.imageUrl.startsWith('http')
                  ? Image.network(p.imageUrl, fit: BoxFit.cover,
                      errorBuilder: (_, _, _) => _productPlaceholder(p))
                  : _productPlaceholder(p),
              ),
            ),
          ),
        ),
        const SizedBox(width: 12),
        Expanded(child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Text(p.name, maxLines: 2, overflow: TextOverflow.ellipsis,
              style: font.copyWith(color: navy, fontSize: 13,
                  fontWeight: FontWeight.w800, height: 1.25)),
            Text('${p.code} · ${p.category}', maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: font.copyWith(color: const Color(0xFF4B5563), fontSize: 11, fontWeight: FontWeight.w500)),
            Text('£${p.price.toStringAsFixed(2)}',
              style: font.copyWith(color: navy, fontSize: 15,
                  fontWeight: FontWeight.w800)),
            Align(alignment: Alignment.centerLeft,
              child: TextButton(
                onPressed: () => _showProductDetails(p),
                style: TextButton.styleFrom(padding: EdgeInsets.zero,
                  minimumSize: const Size(0, 24),
                  tapTargetSize: MaterialTapTargetSize.shrinkWrap),
                child: Text('View details', style: font.copyWith(
                    color: navy, fontSize: 11, fontWeight: FontWeight.w700)))),
            Row(children: [
              quantityButton(Icons.remove, qty > 0, () => changeQty(p, -1), true),
              Container(
                width: 52, height: 39, alignment: Alignment.center,
                decoration: const BoxDecoration(color: Colors.white,
                  border: Border.symmetric(horizontal: BorderSide(color: border))),
                child: TextField(
                  key: ValueKey('client-product-qty-${p.code}'),
                  controller: _quantityController(p, qty),
                  textAlign: TextAlign.center,
                  keyboardType: TextInputType.number,
                  onTap: () {
                    final controller = _quantityController(p, quantities[p.code] ?? 0);
                    controller.selection = TextSelection(
                      baseOffset: 0,
                      extentOffset: controller.text.length,
                    );
                  },
                  inputFormatters: [
                    FilteringTextInputFormatter.digitsOnly,
                    LengthLimitingTextInputFormatter(5),
                  ],
                  style: font.copyWith(color: navy, fontSize: 14,
                      fontWeight: FontWeight.w800),
                  decoration: const InputDecoration(border: InputBorder.none,
                    contentPadding: EdgeInsets.zero, isDense: true),
                  textInputAction: TextInputAction.done,
                  onChanged: (value) {
                    if (value.isEmpty) {
                      quantities.remove(p.code);
                      setState(() {});
                      return;
                    }
                    final parsed = int.tryParse(value);
                    if (parsed != null && parsed >= 0 && parsed <= 99999) {
                      if (parsed == 0) {
                        quantities.remove(p.code);
                      } else {
                        quantities[p.code] = parsed;
                      }
                      setState(() {});
                    }
                  },
                  onSubmitted: (value) => _setProductQuantity(p, value),
                ),
              ),
              quantityButton(Icons.add, true, () => changeQty(p, 1), false),
            ]),
          ],
        )),
      ]),
    );
  }

  Widget quantityButton(IconData icon, bool enabled, VoidCallback action, bool outlined) {
    return SizedBox(
      width: 43, height: 39,
      child: Material(
        color: outlined ? Colors.white : navy,
        borderRadius: BorderRadius.horizontal(
          left: outlined ? const Radius.circular(11) : Radius.zero,
          right: outlined ? Radius.zero : const Radius.circular(11)),
        child: InkWell(
          onTap: enabled ? action : null,
          child: Container(
            decoration: BoxDecoration(
              border: outlined ? Border.all(color: border) : null,
              borderRadius: BorderRadius.horizontal(
                left: outlined ? const Radius.circular(11) : Radius.zero,
                right: outlined ? Radius.zero : const Radius.circular(11))),
            child: Icon(icon, color: outlined ? navy : Colors.white, size: 19),
          ),
        ),
      ),
    );
  }

  Widget _catalogueActionIcon(
    IconData icon,
    String tooltip,
    VoidCallback onTap, {
    int badge = 0,
  }) {
    return Tooltip(
      message: tooltip,
      child: Material(
        color: Colors.white,
        shape: const CircleBorder(),
        elevation: 1,
        child: InkWell(
          onTap: onTap,
          customBorder: const CircleBorder(),
          child: SizedBox(
            width: 44,
            height: 44,
            child: Stack(
              clipBehavior: Clip.none,
              alignment: Alignment.center,
              children: [
                Icon(icon, color: navy, size: 21),
                if (badge > 0)
                  Positioned(
                    right: 1,
                    top: 0,
                    child: Container(
                      padding: const EdgeInsets.all(4),
                      decoration: const BoxDecoration(
                        color: red,
                        shape: BoxShape.circle,
                      ),
                      constraints: const BoxConstraints(minWidth: 17, minHeight: 17),
                      child: Text(
                        '$badge',
                        textAlign: TextAlign.center,
                        style: font.copyWith(
                          color: Colors.white,
                          fontSize: 9,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget floatingAction(IconData icon, String label, VoidCallback action, {int badge = 0, bool filled = false}) {
    return Material(
      color: filled ? burgundy : Colors.white, elevation: 4,
      borderRadius: BorderRadius.circular(19),
      child: InkWell(
        onTap: action, borderRadius: BorderRadius.circular(19),
        child: SizedBox(width: 67, height: 76,
          child: Stack(clipBehavior: Clip.none, children: [
            Center(child: Column(mainAxisSize: MainAxisSize.min, children: [
              Icon(icon, color: filled ? Colors.white : burgundy, size: 24),
              const SizedBox(height: 4),
              Text(label, style: font.copyWith(color: filled ? Colors.white : burgundy, fontSize: 9, fontWeight: FontWeight.w800)),
            ])),
            if (badge > 0) Positioned(right: -3, top: -5,
              child: Container(padding: const EdgeInsets.all(4),
                decoration: const BoxDecoration(color: Color(0xFFFFC247), shape: BoxShape.circle),
                child: Text('$badge', style: font.copyWith(color: navy, fontSize: 10, fontWeight: FontWeight.w800)))),
          ]),
        ),
      ),
    );
  }

  void openCart() {
    if (widget.clientId == null || widget.clientId! <= 0) {
      message('Customer ID unavailable. Please login again.');
      return;
    }
    if (cartCount == 0) {
      message('Please add products to your cart.');
      return;
    }
    final selectedLines = products
        .where((product) => (quantities[product.code] ?? 0) > 0)
        .map((product) => _CartLine(
              product: product,
              quantity: quantities[product.code]!,
            ))
        .toList();

    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => _CartReviewScreen(
          lines: selectedLines,
          isAtStore: widget.isAtStore,
          clientId: widget.clientId,
          selectedCustomerId: widget.clientId,
          selectedCustomerName: '',
          selectedCustomerCode: '',
          placedBy: widget.placedBy,
          initialPromoCode: widget.initialPromoCode,
          onCartChanged: (updated) {
            setState(() {
              quantities
                ..clear()
                ..addAll(updated);
            });
          },
        ),
      ),
    );
  }
}






// ignore: unused_element
class _ClientPageWithCart extends StatelessWidget {
  const _ClientPageWithCart({
    required this.page,
    required this.cartBadgeCount,
    required this.onCartTap,
  });

  final Widget page;
  final int cartBadgeCount;
  final VoidCallback onCartTap;

  @override
  Widget build(BuildContext context) {
    return Stack(
      fit: StackFit.expand,
      children: [
        page,
        Positioned(
          right: 18,
          bottom: 22,
          child: _ClientCartFloatingAction(
            count: cartBadgeCount,
            onTap: onCartTap,
          ),
        ),
      ],
    );
  }
}

class _ClientCartFloatingAction extends StatelessWidget {
  const _ClientCartFloatingAction({required this.count, required this.onTap});

  final int count;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: AppColors.primary,
      elevation: 5,
      shape: const CircleBorder(),
      child: InkWell(
        onTap: onTap,
        customBorder: const CircleBorder(),
        child: SizedBox(
          width: 58,
          height: 58,
          child: Stack(
            clipBehavior: Clip.none,
            alignment: Alignment.center,
            children: [
              const Icon(Icons.shopping_cart_checkout_rounded, color: Colors.white, size: 25),
              if (count > 0)
                Positioned(
                  right: 0,
                  top: 0,
                  child: Container(
                    constraints: const BoxConstraints(minWidth: 19, minHeight: 19),
                    padding: const EdgeInsets.all(4),
                    decoration: const BoxDecoration(color: Color(0xFFFFC247), shape: BoxShape.circle),
                    child: Text('$count', textAlign: TextAlign.center,
                      style: const TextStyle(color: AppColors.navy, fontSize: 9, fontWeight: FontWeight.w800)),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class _SharedStatementData {
  static List<_PlaceOrderStatementInvoice> invoices = [
    _PlaceOrderStatementInvoice(
      number: 'INV-1134',
      date: '24 Nov 2026',
      due: '08 Dec 2026',
      orderNumber: 'ORD-1012',
      total: 248.50,
      paid: 0,
      balance: 248.50,
      status: 'Unpaid',
      items: const [
        _StatementLineItem(name: 'Chicken Roll 50 (6x1.6kg)', quantity: 4, total: 154.00),
        _StatementLineItem(name: 'Chicken Panko Fillet Bites (8x720g)', quantity: 3, total: 94.50),
      ],
    ),
    _PlaceOrderStatementInvoice(
      number: 'INV-1131',
      date: '18 Nov 2026',
      due: '02 Dec 2026',
      orderNumber: 'ORD-1009',
      total: 255.70,
      paid: 255.70,
      balance: 0,
      status: 'Paid',
      items: const [],
    ),
    _PlaceOrderStatementInvoice(
      number: 'INV-1127',
      date: '10 Nov 2026',
      due: '24 Nov 2026',
      orderNumber: 'ORD-1005',
      total: 779.80,
      paid: 779.80,
      balance: 0,
      status: 'Paid',
      items: const [],
    ),
  ];
}

class PlaceOrderStatementDetailsScreen extends StatefulWidget {
  const PlaceOrderStatementDetailsScreen({
    super.key,
    this.cartBadgeCount = 0,
    this.clientId,
    this.onCartTap,
  });

  final int cartBadgeCount;
  final int? clientId;
  final VoidCallback? onCartTap;

  @override
  State<PlaceOrderStatementDetailsScreen> createState() =>
      _PlaceOrderStatementDetailsScreenState();
}

class _PlaceOrderStatementDetailsScreenState
    extends State<PlaceOrderStatementDetailsScreen> {
  static const burgundy = AppColors.primary;
  static const navy = AppColors.navy;
  static const red = AppColors.primary;
  static const green = Color(0xFF176B3B);
  static const background = AppColors.background;
  static const cream = AppColors.balance;
  static const creamBorder = Color(0xFFEBD8B5);
  static const olive = Color(0xFF526B43);
  static const brown = Color(0xFF95601F);
  static const balanceInk = Color(0xFF704718);
  static const unpaidInk = AppColors.cancelled;
  static const border = AppColors.border;

  TextStyle get font => AppFonts.jakarta();

  List<_PlaceOrderStatementInvoice> invoices = [];
  bool _loading = true;
  bool _fetching = false;
  bool _loaded = false;
  String? _error;
  String _customerLabel = '';
  String _period = '';
  double _statementBalance = 0;
  double get balanceDue => _statementBalance;
  int get unpaidCount => invoices.where((invoice) => invoice.balance > 0).length;

  @override
  void initState() {
    super.initState();
    _loadStatement();
  }

  String _date(dynamic value) {
    final d = DateTime.tryParse('$value');
    if (d == null) return 'Unavailable';
    const months = ['Jan','Feb','Mar','Apr','May','Jun','Jul','Aug','Sep','Oct','Nov','Dec'];
    return '${d.day.toString().padLeft(2, '0')} ${months[d.month - 1]} ${d.year}';
  }

  double _amount(dynamic value) {
    final n = double.tryParse('$value');
    if (n == null || !n.isFinite) throw const FormatException('Invalid amount');
    return n;
  }

  Future<Map<String, dynamic>> _statementGet(String path) async {
    final token = await TokenStorage.getToken();
    if (token == null || token.trim().isEmpty) throw StateError('Login required');
    final response = await http.get(
      Uri.parse('${ClientDashboardService.baseUrl}/$path'),
      headers: {'Accept': 'application/json', 'Authorization': 'Bearer $token'},
    ).timeout(const Duration(seconds: 20));
    assert(() {
      debugPrint('Statement API: $path | Status: ${response.statusCode}');
      if (response.statusCode != 200) {
        debugPrint('Statement API error: ${response.body}');
      }
      return true;
    }());
    if (response.statusCode != 200) {
      throw StateError('API failed: ${response.statusCode}');
    }
    final body = jsonDecode(response.body);
    if (body is! Map<String, dynamic> || body['success'] == false || body['status'] == false) {
      throw const FormatException('Invalid API response');
    }
    return body;
  }

  _PlaceOrderStatementInvoice _mapInvoice(Map row, {List items = const []}) {
    final id = int.tryParse('${row['id']}');
    if (id == null || id <= 0 || int.tryParse('${row['client_id']}') != widget.clientId) {
      throw StateError('Invalid invoice ownership');
    }
    final balance = _amount(row['balance_due']);
    final order = RegExp(r'ORD-[A-Za-z0-9-]+').firstMatch('${row['notes'] ?? ''}')?.group(0);
    return _PlaceOrderStatementInvoice(
      apiId: id,
      number: '${row['invoice_number']}', date: _date(row['invoice_date']),
      due: _date(row['due_date']), orderNumber: order ?? 'Order ID: ${row['order_id'] ?? 'Unavailable'}',
      total: _amount(row['total']), paid: _amount(row['amount_paid']), balance: balance,
      status: balance > 0 ? 'Unpaid' : 'Paid',
      items: items.map((item) {
        if (item is! Map || int.tryParse('${item['invoice_id']}') != id) {
          throw const FormatException('Invalid invoice item');
        }
        return _StatementLineItem(name: '${item['product_name']}',
          quantity: _amount(item['qty']), total: _amount(item['line_total']));
      }).toList(),
    );
  }

  Future<void> _loadStatement() async {
    if (_fetching || !mounted) return;
    _fetching = true;
    setState(() { _loading = !_loaded; _error = null; });
    try {
      final id = widget.clientId;
      if (id == null || id <= 0) throw StateError('Customer ID unavailable. Please login again.');
      final customer = await ClientDashboardService.getCustomerDetails(id);
      
      final now = DateTime.now();
      final fromDate = DateTime(now.year, now.month, 1)
          .toIso8601String().split('T').first;
      final toDate = now.toIso8601String().split('T').first;
      final body = await _statementGet(
        'client-portal/account-statement'
        '?from_date=$fromDate&to_date=$toDate',
      );

      final statement = body['client_account_statement'];
      if (statement is! Map || statement['statement_period'] is! Map) {
        throw const FormatException('Invalid statement response');
      }
      if ('${statement['client_code']}' != '${customer['customer_code']}') {
        throw StateError('Statement customer mismatch');
      }
      final period = statement['statement_period'] as Map;
      final rows = await ClientDashboardService.getInvoices(id);
      final mapped = rows.map((row) => _mapInvoice(row)).toList();
      final balance = _amount(statement['balance_due']);
      if (!mounted) return;
      setState(() {
        invoices = mapped;
        _loaded = true;
        _statementBalance = balance;
        _customerLabel = [statement['client_code'], customer['address1']]
            .where((v) => v != null && '$v'.trim().isNotEmpty).join(' · ');
        _period = '${_date(period['from_date'])} – ${_date(period['to_date'])}';
        _loading = false;
      });
    } catch (e) {
      if (mounted) setState(() { _loading = false; _error = 'Unable to load statement. $e'; });
    } finally { _fetching = false; }
  }

  Future<void> _openInvoice(_PlaceOrderStatementInvoice invoice) async {
    await Navigator.push<void>(context, MaterialPageRoute(builder: (_) =>
      _StatementInvoiceLoader(load: () async {
        final body = await _statementGet('invoices/${invoice.apiId}');
        final row = body['invoice'];
        if (row is! Map || int.tryParse('${row['id']}') != invoice.apiId) {
          throw const FormatException('Invalid invoice response');
        }
        final items = body['items'] ?? row['items'];
        if (items is! List) throw const FormatException('Invalid invoice items');
        return _mapInvoice(row, items: items);
      })));
    if (mounted) await _loadStatement();
  }

  Future<void> _printStatement() async {
    try {
      final doc = pw.Document();
      final rows = invoices.where((i) => i.balance > 0).toList();
      doc.addPage(pw.MultiPage(build: (_) => [
        pw.Text('Zulekha Order Hub - Customer Statement', style: pw.TextStyle(fontSize: 20, fontWeight: pw.FontWeight.bold)),
        pw.Text(_customerLabel.replaceAll('·', '-')), pw.Text(_period.replaceAll('–', '-')),
        pw.Text('Statement balance due (GBP): ${balanceDue.toStringAsFixed(2)}'),
        pw.SizedBox(height: 16), pw.Text('Outstanding invoices (GBP)'),
        pw.TableHelper.fromTextArray(headers: ['Invoice', 'Date', 'Due', 'Total', 'Paid', 'Balance'], data: rows.map((i) => [i.number, i.date, i.due, i.total.toStringAsFixed(2), i.paid.toStringAsFixed(2), i.balance.toStringAsFixed(2)]).toList()),
      ]));
      await Printing.layoutPdf(onLayout: (_) => doc.save());
    } catch (_) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Unable to print statement')));
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: background,
      appBar: AppHeader(
        backgroundColor: burgundy,
        foregroundColor: Colors.white,
        elevation: 0,
        toolbarHeight: AppSizes.header,
        leading: IconButton(
          onPressed: () => Navigator.pop(context),
          icon: const Icon(Icons.arrow_back_rounded),
        ),
        titleSpacing: 0,
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('CLIENT STATEMENT', style: font.copyWith(color: Colors.white.withValues(alpha: .9), fontSize: 11, fontWeight: FontWeight.w700, letterSpacing: .5)),
            Text('Customer Statement', style: font.copyWith(color: Colors.white, fontSize: 20, fontWeight: FontWeight.w800)),
            Text(_customerLabel, maxLines: 1, overflow: TextOverflow.ellipsis, style: font.copyWith(color: Colors.white.withValues(alpha: .9), fontSize: 12)),
          ],
        ),
      ),
      floatingActionButton: widget.onCartTap == null
          ? null
          : _ClientCartFloatingAction(
              count: widget.cartBadgeCount,
              onTap: widget.onCartTap!,
            ),
      body: _loading ? ListView(padding: const EdgeInsets.all(16), children: List.generate(3, (_) => Container(height: 100, margin: const EdgeInsets.only(bottom: 12), decoration: BoxDecoration(color: const Color(0xFFEDEAE4), borderRadius: BorderRadius.circular(16)))))
          : _error != null && !_loaded ? Center(child: Padding(padding: const EdgeInsets.all(20),
              child: Column(mainAxisSize: MainAxisSize.min, children: [
                Text(_error!, textAlign: TextAlign.center),
                ElevatedButton(onPressed: _loadStatement, child: const Text('Retry')),
              ]))) : LayoutBuilder(
        builder: (context, constraints) {
          final compact = constraints.maxWidth < 390;
          // Match the Area Manager statement: show only invoices with an
          // outstanding balance. Paid invoices remain in shared data/history.
          final visibleInvoices = invoices.where((invoice) => invoice.balance > 0).toList();
          return AppRefresh(color: burgundy, onRefresh: _loadStatement, child: ListView(
            physics: const AlwaysScrollableScrollPhysics(parent: ClampingScrollPhysics()),
            padding: EdgeInsets.fromLTRB(compact ? 15 : 20, compact ? 14 : 18, compact ? 15 : 20, 25),
            children: [
              Row(
                children: [
                  Text('Statement', style: font.copyWith(color: navy, fontSize: 16, fontWeight: FontWeight.w800)),
                  const Spacer(),
                  Flexible(child: Text(_period, textAlign: TextAlign.end, style: font.copyWith(color: navy, fontSize: 12))),
                ],
              ),
              const SizedBox(height: 10),
              Container(
                padding: EdgeInsets.all(compact ? 14 : 17),
                decoration: BoxDecoration(color: cream, border: Border.all(color: creamBorder), borderRadius: BorderRadius.circular(16)),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('BALANCE DUE', style: font.copyWith(color: brown, fontSize: 12, fontWeight: FontWeight.w800, letterSpacing: .4)),
                    Text('£${balanceDue.toStringAsFixed(2)}', style: font.copyWith(color: balanceInk, fontSize: 22, fontWeight: FontWeight.w800, height: 1.12)),
                    Text('$unpaidCount unpaid invoice${unpaidCount == 1 ? '' : 's'} · tap an invoice to open it', style: font.copyWith(color: brown, fontSize: 12)),
                  ],
                ),
              ),
              const SizedBox(height: 12),
              FilledButton.icon(style: FilledButton.styleFrom(backgroundColor: olive, foregroundColor: Colors.white, minimumSize: const Size.fromHeight(46), shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12))), onPressed: _printStatement, icon: const Icon(Icons.print_outlined), label: Text("Print Statement", style: font.copyWith(fontSize: 13))),
              const SizedBox(height: 12),
              Text("Outstanding Invoices", style: font.copyWith(color: navy, fontSize: 16, fontWeight: FontWeight.w700)),
              const SizedBox(height: 8),
              if (visibleInvoices.isEmpty)
                Container(
                  padding: const EdgeInsets.all(18),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(15),
                    border: Border.all(color: border),
                  ),
                  child: Text(
                    'No invoices with an outstanding balance.',
                    textAlign: TextAlign.center,
                    style: font.copyWith(color: navy, fontSize: 12),
                  ),
                )
              else
                ...visibleInvoices.map((invoice) => Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: _statementCard(context, invoice, compact),
                )),
            ],
          ));
        },
      ),
      bottomNavigationBar: _statementBottomNavigation(),
    );
  }

  Widget _statementBottomNavigation() {
    return Container(
      decoration: const BoxDecoration(
        color: Colors.white,
        border: Border(top: BorderSide(color: border)),
      ),
      child: SafeArea(
        top: false,
        child: SizedBox(
          height: 62,
          child: Row(
            children: [
              _statementNavItem(Icons.home_outlined, 'Home', false, () {
                ClientDashboard.goHome(context, widget.clientId);
              }),
              _statementNavItem(Icons.shopping_cart_outlined, 'Order', false, () {
                Navigator.of(context).pop();
              }),
              _statementNavItem(Icons.description_outlined, 'Invoices', false, () {
                Navigator.of(context).push(
                  MaterialPageRoute<void>(
                    builder: (_) => ClientInvoicesScreen(customerId: widget.clientId),
                  ),
                );
              }),
              _statementNavItem(Icons.sell_outlined, 'Offers', false, () {
                Navigator.of(context).push(
                  MaterialPageRoute<void>(builder: (_) => MyOffersScreen(customerId: widget.clientId)),
                );
              }),
              _statementNavItem(Icons.support_agent_rounded, 'Support', false, () {
                Navigator.of(context).push(
                  MaterialPageRoute<void>(builder: (_) => ContactSupportScreen(customerId: widget.clientId)),
                );
              }),
            ],
          ),
        ),
      ),
    );
  }

  Widget _statementNavItem(IconData icon, String label, bool selected, VoidCallback onTap) => AppNavItem(icon: icon, label: label, selected: selected, onTap: onTap);

  Widget _statementCard(BuildContext context, _PlaceOrderStatementInvoice invoice, bool compact) {
    final paid = invoice.balance <= 0;
    final statusColor = paid ? green : unpaidInk;
    final statusBg = paid ? const Color(0xFFE2F4EA) : const Color(0xFFFCE8E5);
    return Material(
      color: Colors.white,
      borderRadius: BorderRadius.circular(15),
      child: InkWell(
        onTap: () => _openInvoice(invoice),
        borderRadius: BorderRadius.circular(15),
        child: Container(
          padding: EdgeInsets.all(compact ? 11 : 13),
          decoration: BoxDecoration(border: Border.all(color: border), borderRadius: BorderRadius.circular(15)),
          child: Column(
            children: [
              Row(children: [
                Expanded(child: Text(invoice.number, style: font.copyWith(color: navy, fontSize: 14, fontWeight: FontWeight.w800))),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                  decoration: BoxDecoration(color: statusBg, borderRadius: BorderRadius.circular(20)),
                  child: Text(paid ? 'Paid' : 'Unpaid', style: font.copyWith(color: statusColor, fontSize: 11, fontWeight: FontWeight.w800)),
                ),
              ]),
              const SizedBox(height: 8),
              Align(alignment: Alignment.centerLeft, child: Text('${invoice.date} · Due ${invoice.due}', style: font.copyWith(color: navy, fontSize: 12))),
              const Divider(height: 20, color: border),
              Row(children: [
                Expanded(child: _statementAmount('Total', invoice.total, navy)),
                Expanded(child: _statementAmount('Paid', invoice.paid, olive)),
                Expanded(child: _statementAmount('Balance', invoice.balance, unpaidInk)),
              ]),
            ],
          ),
        ),
      ),
    );
  }
  Widget _statementAmount(String label, double amount, Color color) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label, style: font.copyWith(color: navy, fontSize: 12)),
        const SizedBox(height: 4),
        FittedBox(fit: BoxFit.scaleDown, alignment: Alignment.centerLeft,
          child: Text('£${amount.toStringAsFixed(2)}', style: font.copyWith(color: color, fontSize: 14, fontWeight: FontWeight.w800))),
      ],
    );
  }

}


class CollectPaymentScreen extends StatefulWidget {
  const CollectPaymentScreen({super.key});

  @override
  State<CollectPaymentScreen> createState() => _CollectPaymentScreenState();
}

class _CollectPaymentScreenState extends State<CollectPaymentScreen> {
  static const burgundy = AppColors.primary;
  static const red = AppColors.primary;
  static const navy = AppColors.navy;
  static const green = Color(0xFF176B3B);
  static const background = AppColors.roseBackground;
  static const border = AppColors.border;

  TextStyle get font => AppFonts.jakarta();

  List<_PlaceOrderStatementInvoice> get invoices => _SharedStatementData.invoices;
  List<_PlaceOrderStatementInvoice> get paidInvoices =>
      invoices.where((invoice) => invoice.paid > 0).toList()
        ..sort((a, b) => b.date.compareTo(a.date));
  List<_PlaceOrderStatementInvoice> get unpaidInvoices =>
      invoices.where((invoice) => invoice.balance > 0).toList();

  double get totalCollected =>
      invoices.fold(0, (sum, invoice) => sum + invoice.paid);
  double get outstanding =>
      invoices.fold(0, (sum, invoice) => sum + invoice.balance);

  Future<void> _collect(_PlaceOrderStatementInvoice invoice) async {
    final updated = await Navigator.of(context).push<_PlaceOrderStatementInvoice>(
      MaterialPageRoute(
        builder: (_) => _PlaceOrderPaymentScreen(invoice: invoice),
      ),
    );
    if (updated == null || !mounted) return;
    final index = invoices.indexWhere((item) => item.number == updated.number);
    if (index != -1) {
      setState(() => invoices[index] = updated);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Payment updated for ${updated.number}', style: font),
          backgroundColor: green,
          behavior: SnackBarBehavior.floating,
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final width = MediaQuery.sizeOf(context).width;
    final compact = width < 370;
    return Scaffold(
      backgroundColor: background,
      appBar: AppHeader(
        backgroundColor: burgundy,
        foregroundColor: Colors.white,
        elevation: 0,
        titleSpacing: 0,
        title: Text('Collect Payment',
            style: font.copyWith(fontSize: 17, fontWeight: FontWeight.w700)),
      ),
      body: ListView(
        padding: EdgeInsets.fromLTRB(compact ? 13 : 16, 15, compact ? 13 : 16, 24),
        children: [
          Container(
            padding: const EdgeInsets.all(15),
            decoration: BoxDecoration(
              color: const Color(0xFFE7F3EB),
              borderRadius: BorderRadius.circular(15),
              border: Border.all(color: const Color(0xFFCFE5D5)),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('TOTAL PAID BY THIS CUSTOMER',
                    style: font.copyWith(
                        color: green, fontSize: 10, fontWeight: FontWeight.w700,
                        letterSpacing: .4)),
                const SizedBox(height: 4),
                Text('£${totalCollected.toStringAsFixed(2)}',
                    style: font.copyWith(
                        color: const Color(0xFF174D2D),
                        fontSize: 25, fontWeight: FontWeight.w800)),
                Text('${paidInvoices.length} invoice payment records',
                    style: font.copyWith(color: green, fontSize: 10.5)),
              ],
            ),
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(child: _summaryTile('Outstanding balance',
                  '£${outstanding.toStringAsFixed(2)}', const Color(0xFFFFF0F2), red)),
              const SizedBox(width: 9),
              Expanded(child: _summaryTile('Unpaid invoices',
                  '${unpaidInvoices.length}', const Color(0xFFEAF0FA), navy)),
            ],
          ),
          const SizedBox(height: 19),
          Text('Previous Payments',
              style: font.copyWith(color: navy, fontSize: 15, fontWeight: FontWeight.w700)),
          const SizedBox(height: 9),
          if (paidInvoices.isEmpty)
            _emptyCard('No payments have been recorded yet.')
          else
            ...paidInvoices.map(_paymentHistoryCard),
          const SizedBox(height: 18),
          Row(
            children: [
              Expanded(
                child: Text('Collect New Payment',
                    style: font.copyWith(color: navy, fontSize: 15, fontWeight: FontWeight.w700)),
              ),
              Text('${unpaidInvoices.length} unpaid',
                  style: font.copyWith(color: red, fontSize: 10.5, fontWeight: FontWeight.w600)),
            ],
          ),
          const SizedBox(height: 9),
          if (unpaidInvoices.isEmpty)
            _emptyCard('All invoices are fully paid.')
          else
            ...unpaidInvoices.map(_unpaidInvoiceCard),
        ],
      ),
    );
  }

  Widget _summaryTile(String label, String value, Color fill, Color accent) =>
      Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: fill,
          borderRadius: BorderRadius.circular(13),
          border: Border.all(color: accent.withValues(alpha: .16)),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(label, style: font.copyWith(color: Colors.black, fontSize: 10.5)),
            const SizedBox(height: 4),
            Text(value, style: font.copyWith(
                color: Colors.black, fontSize: 16, fontWeight: FontWeight.w700)),
          ],
        ),
      );

  Widget _paymentHistoryCard(_PlaceOrderStatementInvoice invoice) =>
      Container(
        margin: const EdgeInsets.only(bottom: 8),
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(13),
          border: Border.all(color: border),
        ),
        child: Row(
          children: [
            Container(
              width: 35, height: 35,
              decoration: const BoxDecoration(color: Color(0xFFE5F3E9), shape: BoxShape.circle),
              child: const Icon(Icons.check_rounded, color: green, size: 19),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(invoice.number,
                      style: font.copyWith(color: navy, fontSize: 12, fontWeight: FontWeight.w700)),
                  const SizedBox(height: 2),
                  Text('${invoice.date} · ${invoice.paymentMethod ?? 'Method not specified'}',
                      style: font.copyWith(color: Colors.black, fontSize: 10)),
                ],
              ),
            ),
            Column(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Text('£${invoice.paid.toStringAsFixed(2)}',
                    style: font.copyWith(color: Colors.black, fontSize: 12, fontWeight: FontWeight.w700)),
                const SizedBox(height: 3),
                Text(invoice.balance <= 0 ? 'Paid' : 'Part paid',
                    style: font.copyWith(color: green, fontSize: 9.5, fontWeight: FontWeight.w700)),
              ],
            ),
          ],
        ),
      );

  Widget _unpaidInvoiceCard(_PlaceOrderStatementInvoice invoice) =>
      Container(
        margin: const EdgeInsets.only(bottom: 9),
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(13),
          border: Border.all(color: border),
        ),
        child: Column(
          children: [
            Row(
              children: [
                Expanded(child: Text(invoice.number,
                    style: font.copyWith(color: navy, fontSize: 12, fontWeight: FontWeight.w700))),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
                  decoration: BoxDecoration(color: const Color(0xFFFCE5EB), borderRadius: BorderRadius.circular(20)),
                  child: Text('Unpaid', style: font.copyWith(color: red, fontSize: 9.5, fontWeight: FontWeight.w700)),
                ),
              ],
            ),
            const SizedBox(height: 7),
            Row(
              children: [
                Expanded(child: Text('Invoice total', style: font.copyWith(color: Colors.black, fontSize: 10.5))),
                Text('£${invoice.total.toStringAsFixed(2)}',
                    style: font.copyWith(color: Colors.black, fontSize: 10.5)),
              ],
            ),
            const SizedBox(height: 3),
            Row(
              children: [
                Expanded(child: Text('Remaining balance', style: font.copyWith(color: Colors.black, fontSize: 10.5, fontWeight: FontWeight.w600))),
                Text('£${invoice.balance.toStringAsFixed(2)}',
                    style: font.copyWith(color: red, fontSize: 12, fontWeight: FontWeight.w700)),
              ],
            ),
            const SizedBox(height: 10),
            SizedBox(
              width: double.infinity,
              height: 40,
              child: ElevatedButton.icon(
                onPressed: () => _collect(invoice),
                icon: const Icon(Icons.payments_outlined, size: 17),
                label: Text('Collect payment',
                    style: font.copyWith(fontSize: 11.5, fontWeight: FontWeight.w700)),
                style: ElevatedButton.styleFrom(
                  backgroundColor: green,
                  foregroundColor: Colors.white,
                  elevation: 0,
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                ),
              ),
            ),
          ],
        ),
      );

  Widget _emptyCard(String message) => Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: Colors.white, border: Border.all(color: border),
          borderRadius: BorderRadius.circular(12),
        ),
        child: Text(message, style: font.copyWith(color: Colors.black, fontSize: 11)),
      );
}

class _StatementInvoiceLoader extends StatefulWidget {
  const _StatementInvoiceLoader({required this.load});
  final Future<_PlaceOrderStatementInvoice> Function() load;
  @override
  State<_StatementInvoiceLoader> createState() => _StatementInvoiceLoaderState();
}

class _StatementInvoiceLoaderState extends State<_StatementInvoiceLoader> {
  late Future<_PlaceOrderStatementInvoice> _future;
  @override
  void initState() { super.initState(); _future = widget.load(); }
  @override
  Widget build(BuildContext context) => FutureBuilder<_PlaceOrderStatementInvoice>(
    future: _future,
    builder: (context, snapshot) {
      if (snapshot.connectionState == ConnectionState.done && snapshot.hasData) {
        return _PlaceOrderInvoiceDetailScreen(invoice: snapshot.data!);
      }
      return Scaffold(appBar: AppHeader(title: const Text('Invoice details')),
        body: Center(child: snapshot.hasError
          ? Column(mainAxisSize: MainAxisSize.min, children: [
              const Text('Unable to load invoice details.'),
              ElevatedButton(onPressed: () => setState(() { _future = widget.load(); }), child: const Text('Retry')),
            ]) : const CircularProgressIndicator()));
    },
  );
}

class _PlaceOrderInvoiceDetailScreen extends StatelessWidget {
  const _PlaceOrderInvoiceDetailScreen({required this.invoice});
  final _PlaceOrderStatementInvoice invoice;

  static const navy = AppColors.navy;
  static const red = AppColors.primary;
  static const green = Color(0xFF176B3B);
  static const background = AppColors.roseBackground;
  static const border = AppColors.border;
  TextStyle get font => AppFonts.jakarta();

  @override
  Widget build(BuildContext context) {
    final isPaid = invoice.balance <= 0;
    return Scaffold(
      backgroundColor: background,
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(17, 12, 17, 24),
          children: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              style: TextButton.styleFrom(alignment: Alignment.centerLeft, padding: EdgeInsets.zero),
              child: Text('← Back to statement', style: font.copyWith(color: red, fontSize: 13, fontWeight: FontWeight.w700)),
            ),
            const SizedBox(height: 12),
            _invoiceInfoCard(invoice, isPaid),
            const SizedBox(height: 10),
            OutlinedButton(
              onPressed: () => Navigator.pop(context),
              style: OutlinedButton.styleFrom(foregroundColor: red, side: const BorderSide(color: red), minimumSize: const Size.fromHeight(52), shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14))),
              child: Text('Back to statement', style: font.copyWith(fontWeight: FontWeight.w700)),
            ),
          ],
        ),
      ),
    );
  }

  Widget _invoiceInfoCard(_PlaceOrderStatementInvoice invoice, bool isPaid) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(color: Colors.white, border: Border.all(color: border), borderRadius: BorderRadius.circular(17)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(children: [
            Expanded(child: Text(invoice.number, style: font.copyWith(color: navy, fontSize: 22, fontWeight: FontWeight.w800))),
            _statusPill(isPaid ? 'Paid' : 'Unpaid', isPaid),
          ]),
          Text('Invoice date ${invoice.date} · Due ${invoice.due} · ${invoice.orderNumber}', style: font.copyWith(color: navy, fontSize: 12, height: 1.4)),
          const SizedBox(height: 8),
          if (invoice.items.isNotEmpty) ...invoice.items.map((item) => Padding(
            padding: const EdgeInsets.symmetric(vertical: 7),
            child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Expanded(child: Text('${item.name} × ${item.quantity % 1 == 0 ? item.quantity.toInt() : item.quantity}', style: font.copyWith(color: navy, fontSize: 12))),
              Text('£${item.total.toStringAsFixed(2)}', style: font.copyWith(color: navy, fontSize: 12, fontWeight: FontWeight.w700)),
            ]),
          )),
          const Divider(color: navy, thickness: 1.2),
          _moneyRow('Net + VAT', invoice.total),
          _moneyRow('Paid so far', -invoice.paid, color: green),
          Row(children: [
            Expanded(child: Text('Balance due', style: font.copyWith(color: navy, fontSize: 17, fontWeight: FontWeight.w800))),
            Text('£${invoice.balance.toStringAsFixed(2)}', style: font.copyWith(color: red, fontSize: 19, fontWeight: FontWeight.w800)),
          ]),
        ],
      ),
    );
  }

  Widget _statusPill(String label, bool paid) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 5),
    decoration: BoxDecoration(color: paid ? const Color(0xFFE2F4EA) : const Color(0xFFFCE5EB), borderRadius: BorderRadius.circular(20)),
    child: Text(label, style: font.copyWith(color: paid ? green : red, fontSize: 11, fontWeight: FontWeight.w800)),
  );

  Widget _moneyRow(String label, double value, {Color color = navy}) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 4),
    child: Row(children: [
      Expanded(child: Text(label, style: font.copyWith(color: color, fontSize: 13))),
      Text('${value < 0 ? '−' : ''}£${value.abs().toStringAsFixed(2)}', style: font.copyWith(color: color, fontSize: 13)),
    ]),
  );
}

class _PlaceOrderPaymentScreen extends StatefulWidget {
  const _PlaceOrderPaymentScreen({required this.invoice});
  final _PlaceOrderStatementInvoice invoice;

  @override
  State<_PlaceOrderPaymentScreen> createState() => _PlaceOrderPaymentScreenState();
}

class _PlaceOrderPaymentScreenState extends State<_PlaceOrderPaymentScreen> {
  static const red = AppColors.primary;
  static const navy = AppColors.navy;
  static const green = Color(0xFF176B3B);
  static const background = AppColors.roseBackground;
  TextStyle get font => AppFonts.jakarta();
  late final TextEditingController _amountController = TextEditingController(text: widget.invoice.balance.toStringAsFixed(2));
  final TextEditingController _paidByController = TextEditingController(text: 'Amir Hussain');
  String _method = 'Cash';

  @override
  void dispose() {
    _amountController.dispose();
    _paidByController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final amount = double.tryParse(_amountController.text) ?? 0;
    return Scaffold(
      backgroundColor: background,
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(17, 15, 17, 25),
          children: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              style: TextButton.styleFrom(alignment: Alignment.centerLeft, padding: EdgeInsets.zero),
              child: Text('← Back to invoice', style: font.copyWith(color: red, fontWeight: FontWeight.w700)),
            ),
            const SizedBox(height: 15),
            Text('Invoice payment · ${widget.invoice.number}', style: font.copyWith(color: navy, fontSize: 20, fontWeight: FontWeight.w800)),
            const SizedBox(height: 12),
            RichText(text: TextSpan(style: font.copyWith(color: navy, fontSize: 14), children: [
              const TextSpan(text: 'Balance due '),
              TextSpan(text: '£${widget.invoice.balance.toStringAsFixed(2)}', style: font.copyWith(color: red, fontWeight: FontWeight.w800)),
            ])),
            const SizedBox(height: 15),
            Text('Amount paid (£)', style: font.copyWith(color: navy, fontSize: 13, fontWeight: FontWeight.w700)),
            const SizedBox(height: 6),
            TextField(
              controller: _amountController,
              keyboardType: const TextInputType.numberWithOptions(decimal: true),
              onChanged: (_) => setState(() {}),
              style: font.copyWith(color: navy, fontSize: 20, fontWeight: FontWeight.w800),
              decoration: _paymentFieldDecoration('Amount'),
            ),
            const SizedBox(height: 10),
            Wrap(spacing: 8, crossAxisAlignment: WrapCrossAlignment.center, children: [
              OutlinedButton(
                onPressed: () => setState(() => _amountController.text = widget.invoice.balance.toStringAsFixed(2)),
                style: OutlinedButton.styleFrom(foregroundColor: navy, side: const BorderSide(color: AppColors.border), shape: const StadiumBorder()),
                child: Text('Fill full balance', style: font.copyWith(fontSize: 12)),
              ),
              Text('or type a part payment', style: font.copyWith(color: navy, fontSize: 11)),
            ]),
            const SizedBox(height: 13),
            Text('Method', style: font.copyWith(color: navy, fontSize: 13, fontWeight: FontWeight.w700)),
            const SizedBox(height: 8),
            Wrap(spacing: 8, runSpacing: 8, children: ['Cash', 'Card', 'Apple Pay', 'Cheque', 'Bank transfer'].map((method) {
              final selected = _method == method;
              return ChoiceChip(
                label: Text(method),
                selected: selected,
                onSelected: (_) => setState(() => _method = method),
                showCheckmark: false,
                backgroundColor: Colors.white,
                selectedColor: AppColors.primary,
                side: BorderSide(color: selected ? AppColors.primary : AppColors.border),
                labelStyle: font.copyWith(color: selected ? Colors.white : navy, fontSize: 12, fontWeight: FontWeight.w600),
              );
            }).toList()),
            const SizedBox(height: 15),
            Text('Paid by', style: font.copyWith(color: navy, fontSize: 13, fontWeight: FontWeight.w700)),
            const SizedBox(height: 6),
            TextField(controller: _paidByController, style: font.copyWith(color: navy, fontSize: 14), decoration: _paymentFieldDecoration('Paid by')),
            const SizedBox(height: 14),
            SizedBox(
              height: 53,
              child: ElevatedButton(
                onPressed: amount > 0 && amount <= widget.invoice.balance && _paidByController.text.trim().isNotEmpty
                    ? () {
                        final updatedPaid = widget.invoice.paid + amount;
                        final remaining = (widget.invoice.total - updatedPaid).clamp(0.0, widget.invoice.total).toDouble();
                        final updated = widget.invoice.copyWith(
                          paid: updatedPaid,
                          balance: remaining,
                          status: remaining <= 0 ? 'Paid' : 'Unpaid',
                          paymentMethod: _method,
                        );
                        Navigator.pop(context, updated);
                      }
                    : null,
                style: ElevatedButton.styleFrom(backgroundColor: green, foregroundColor: Colors.white, disabledBackgroundColor: green.withValues(alpha: .4), shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)), elevation: 0),
                child: Text('Confirm payment · £${amount.toStringAsFixed(2)}', style: font.copyWith(fontSize: 14, fontWeight: FontWeight.w800)),
              ),
            ),
          ],
        ),
      ),
    );
  }

  InputDecoration _paymentFieldDecoration(String hint) => InputDecoration(
    hintText: hint,
    filled: true,
    fillColor: Colors.white,
    contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
    enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(13), borderSide: const BorderSide(color: AppColors.border)),
    focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(13), borderSide: const BorderSide(color: AppColors.primary)),
  );
}


// ignore: unused_element
class _PlaceOrderPaymentSuccessScreen extends StatelessWidget {
  const _PlaceOrderPaymentSuccessScreen({
    required this.invoice,
    required this.amountPaid,
    required this.paymentMethod,
  });

  final _PlaceOrderStatementInvoice invoice;
  final double amountPaid;
  final String paymentMethod;

  static const navy = AppColors.navy;
  static const red = AppColors.primary;
  static const green = Color(0xFF176B3B);
  static const background = AppColors.roseBackground;
  static const border = AppColors.border;
  TextStyle get font => AppFonts.jakarta();

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: background,
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(15, 0, 15, 24),
          children: [
            Container(
              margin: const EdgeInsets.only(bottom: 18),
              padding: const EdgeInsets.symmetric(vertical: 13, horizontal: 12),
              decoration: const BoxDecoration(color: Color(0xFFE2F4EA)),
              child: Text(
                '£${amountPaid.toStringAsFixed(2)} $paymentMethod recorded on ${invoice.number}. Cart still holds 7 items.',
                style: font.copyWith(color: green, fontSize: 12, fontWeight: FontWeight.w700),
              ),
            ),
            TextButton(
              onPressed: () => Navigator.pop(context),
              style: TextButton.styleFrom(alignment: Alignment.centerLeft, padding: EdgeInsets.zero),
              child: Text('← Back to statement', style: font.copyWith(color: red, fontSize: 13, fontWeight: FontWeight.w700)),
            ),
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(color: Colors.white, border: Border.all(color: border), borderRadius: BorderRadius.circular(17)),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(children: [
                    Expanded(child: Text(invoice.number, style: font.copyWith(color: navy, fontSize: 22, fontWeight: FontWeight.w800))),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 5),
                      decoration: BoxDecoration(color: const Color(0xFFE2F4EA), borderRadius: BorderRadius.circular(20)),
                      child: Text(invoice.balance <= 0 ? 'Paid' : 'Partially paid', style: font.copyWith(color: green, fontSize: 11, fontWeight: FontWeight.w800)),
                    ),
                  ]),
                  Text('Invoice date ${invoice.date} · Due ${invoice.due} · ${invoice.orderNumber}', style: font.copyWith(color: navy, fontSize: 12, height: 1.4)),
                  const SizedBox(height: 8),
                  ...invoice.items.map((item) => Padding(
                    padding: const EdgeInsets.symmetric(vertical: 7),
                    child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Expanded(child: Text('${item.name} × ${item.quantity % 1 == 0 ? item.quantity.toInt() : item.quantity}', style: font.copyWith(color: navy, fontSize: 12))),
                      Text('£${item.total.toStringAsFixed(2)}', style: font.copyWith(color: navy, fontSize: 12, fontWeight: FontWeight.w700)),
                    ]),
                  )),
                  const Divider(color: navy, thickness: 1.2),
                  _successMoneyRow('Net + VAT', invoice.total),
                  _successMoneyRow('Paid so far', -invoice.paid, color: green),
                  Row(children: [
                    Expanded(child: Text('Balance due', style: font.copyWith(color: navy, fontSize: 17, fontWeight: FontWeight.w800))),
                    Text('£${invoice.balance.toStringAsFixed(2)}', style: font.copyWith(color: red, fontSize: 19, fontWeight: FontWeight.w800)),
                  ]),
                ],
              ),
            ),
            const SizedBox(height: 13),
            Text(
              'Payment: 27 Nov · $paymentMethod · £${amountPaid.toStringAsFixed(2)}',
              style: font.copyWith(color: const Color(0xFF78859A), fontSize: 12),
            ),
            const SizedBox(height: 12),
            OutlinedButton(
              onPressed: () => Navigator.pop(context),
              style: OutlinedButton.styleFrom(foregroundColor: red, side: const BorderSide(color: red), minimumSize: const Size.fromHeight(52), shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14))),
              child: Text('Back to statement', style: font.copyWith(fontWeight: FontWeight.w700)),
            ),
          ],
        ),
      ),
    );
  }

  Widget _successMoneyRow(String label, double value, {Color color = navy}) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 4),
    child: Row(children: [
      Expanded(child: Text(label, style: font.copyWith(color: color, fontSize: 13))),
      Text('${value < 0 ? '−' : ''}£${value.abs().toStringAsFixed(2)}', style: font.copyWith(color: color, fontSize: 13)),
    ]),
  );
}

class _PlaceOrderStatementInvoice {
  const _PlaceOrderStatementInvoice({
    required this.number,
    required this.date,
    required this.due,
    required this.orderNumber,
    required this.total,
    required this.paid,
    required this.balance,
    required this.status,
    required this.items,
    this.paymentMethod,
    this.apiId,
  });

  final int? apiId;
  final String number;
  final String date;
  final String due;
  final String orderNumber;
  final double total;
  final double paid;
  final double balance;
  final String status;
  final List<_StatementLineItem> items;
  final String? paymentMethod;

  _PlaceOrderStatementInvoice copyWith({
    double? paid,
    double? balance,
    String? status,
    String? paymentMethod,
  }) => _PlaceOrderStatementInvoice(
    apiId: apiId,
    number: number,
    date: date,
    due: due,
    orderNumber: orderNumber,
    total: total,
    paid: paid ?? this.paid,
    balance: balance ?? this.balance,
    status: status ?? this.status,
    items: items,
    paymentMethod: paymentMethod ?? this.paymentMethod,
  );
}

class _StatementLineItem {
  const _StatementLineItem({required this.name, required this.quantity, required this.total});
  final String name;
  final num quantity;
  final double total;
}

class _CartLine {
  const _CartLine({required this.product, required this.quantity});
  final _OrderProduct product;
  final int quantity;

  double get lineTotal => product.price * quantity;
}

class _CartReviewScreen extends StatefulWidget {
  const _CartReviewScreen({
    required this.lines,
    required this.isAtStore,
    required this.clientId,
    required this.selectedCustomerId,
    required this.selectedCustomerName,
    required this.selectedCustomerCode,
    required this.placedBy,
    required this.onCartChanged,
    this.initialPromoCode,
  });
  final String? initialPromoCode;
  final List<_CartLine> lines;
  final bool isAtStore;
  final int? clientId;
  final int? selectedCustomerId;
  final String selectedCustomerName;
  final String selectedCustomerCode;
  final int? placedBy;
  final ValueChanged<Map<String, int>> onCartChanged;

  @override
  State<_CartReviewScreen> createState() => _CartReviewScreenState();
}

class _CartReviewScreenState extends State<_CartReviewScreen> {
  static const burgundy = AppColors.primary;
  static const red = AppColors.primary;
  static const navy = AppColors.navy;
  static const pageBackground = AppColors.roseBackground;
  static const border = AppColors.border;

  static const String _promotionsApiBase =
      'https://backend.rockcliffegrouperp.co.uk/api';

  final TextEditingController _remarkController = TextEditingController();
  late List<_CartLine> _cartLines;
  final List<Map<String, dynamic>> _promotions = [];
  Map<String, dynamic>? _appliedPromotion;
  bool _isLoadingPromotions = false;
  bool _promotionsLoaded = false;
  bool _isPlacingOrder = false;
  String? _promoMessage;
  late final bool _isAtStore = widget.isAtStore;
  TextStyle get font => AppFonts.jakarta();

  double get subtotal =>
      _cartLines.fold(0, (sum, line) => sum + line.lineTotal);
  int get totalItems =>
      _cartLines.fold<int>(0, (sum, line) => sum + line.quantity);

  bool _isTrue(dynamic value) =>
      value == true || value == 1 || value.toString() == '1' || value.toString().toLowerCase() == 'true';

  double _number(dynamic value) =>
      value is num ? value.toDouble() : double.tryParse('$value') ?? 0;

  @override
  void initState() {
    super.initState();
    _cartLines = List<_CartLine>.from(widget.lines);
    _loadPromotions();
  }

  Future<void> _loadPromotions() async {
    if (_isLoadingPromotions) return;
    setState(() {
      _isLoadingPromotions = true;
      _promoMessage = null;
    });

    try {
      final token = await TokenStorage.getToken();
      if (token == null || token.trim().isEmpty) {
        throw Exception('Login token not found. Please login again.');
      }

      final loaded = <Map<String, dynamic>>[];
      var page = 1;
      var lastPage = 1;
      do {
        final uri = Uri.parse('$_promotionsApiBase/promotions').replace(
          queryParameters: {'is_active': '1', 'page': '$page'},
        );
        final response = await http.get(uri, headers: {
          'Accept': 'application/json',
          'Authorization': 'Bearer $token',
        });

        if (response.statusCode != 200) {
          throw Exception('Promotions API failed (${response.statusCode}).');
        }

        final decoded = jsonDecode(response.body);
        if (decoded is! Map<String, dynamic>) {
          throw Exception('Invalid promotions API response.');
        }

        final outerData = decoded['data'];
        dynamic rows;
        if (outerData is Map<String, dynamic>) {
          rows = outerData['data'];
          lastPage = int.tryParse('${outerData['last_page'] ?? 1}') ?? 1;
        } else if (outerData is List) {
          rows = outerData;
        } else {
          rows = decoded['promotions'];
        }

        if (rows is List) {
          for (final row in rows) {
            if (row is Map) {
              loaded.add(Map<String, dynamic>.from(row));
            }
          }
        }
        page++;
      } while (page <= lastPage);

      if (!mounted) return;
      setState(() {
        _promotionsLoaded = true;
        _promotions
          ..clear()
          ..addAll(loaded);
        _isLoadingPromotions = false;
      });
      _refreshPromotionForCart();
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _isLoadingPromotions = false;
        _promoMessage =
            'Offers could not be loaded: ${e.toString().replaceFirst('Exception: ', '')}';
      });
    }
  }

  bool _promotionIsCurrentlyValid(Map<String, dynamic> promotion) {
    if (!_isTrue(promotion['is_active'])) return false;

    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final startRaw = promotion['start_date']?.toString();
    final endRaw = promotion['end_date']?.toString();
    final start = startRaw == null || startRaw.isEmpty
        ? null
        : DateTime.tryParse(startRaw);
    final end = endRaw == null || endRaw.isEmpty
        ? null
        : DateTime.tryParse(endRaw);

    if (start != null && today.isBefore(DateTime(start.year, start.month, start.day))) {
      return false;
    }
    if (end != null && today.isAfter(DateTime(end.year, end.month, end.day))) {
      return false;
    }

    final allClients = _isTrue(promotion['all_clients']);
    final rawClientIds = promotion['client_ids'];
    final clientIds = rawClientIds is List
        ? rawClientIds.map((value) => value.toString()).toSet()
        : <String>{};
    if (!allClients &&
        (widget.selectedCustomerId == null ||
            !clientIds.contains(widget.selectedCustomerId.toString()))) {
      return false;
    }

    return true;
  }

  double _discountFor(Map<String, dynamic> promotion) {
    if (!_promotionIsCurrentlyValid(promotion) ||
        (promotion['code'] ?? '').toString().trim().isEmpty) {
      return 0;
    }

    final rawCodes = promotion['product_codes'];
    final productCodes = rawCodes is List
        ? rawCodes.map((value) => value.toString().trim().toUpperCase()).toSet()
        : <String>{};

    final eligibleLines = _cartLines.where((line) =>
        productCodes.isEmpty ||
        productCodes.contains(line.product.code.trim().toUpperCase()));

    final eligibleSubtotal =
        eligibleLines.fold<double>(0, (sum, line) => sum + line.lineTotal);
    final eligibleQuantity =
        eligibleLines.fold<int>(0, (sum, line) => sum + line.quantity);

    final minimumOrder = _number(promotion['min_order']);
    final minimumQuantity = int.tryParse('${promotion['min_qty'] ?? 0}') ?? 0;
    if (eligibleSubtotal <= 0 ||
        subtotal < minimumOrder ||
        eligibleQuantity < minimumQuantity) {
      return 0;
    }

    final type = (promotion['promo_type'] ?? '').toString().toLowerCase();
    if (type == 'percentage' || type == 'percent') {
      final percentage = _number(promotion['pct']);
      if (percentage <= 0) return 0;
      return (eligibleSubtotal * percentage / 100).clamp(0, eligibleSubtotal).toDouble();
    }

    // The supplied Promotions API examples define Percentage promotions.
    // Unknown promotion types are not discounted by the app.
    return 0;
  }

  Map<String, dynamic>? _bestEligiblePromotion() {
    Map<String, dynamic>? best;
    var bestDiscount = 0.0;
    for (final promotion in _promotions) {
      final value = _discountFor(promotion);
      if (value > bestDiscount) {
        bestDiscount = value;
        best = promotion;
      }
    }
    return best;
  }

  void _refreshPromotionForCart() {
    if (!mounted || _isLoadingPromotions || !_promotionsLoaded) return;
    final best = _bestEligiblePromotion();
    setState(() {
      _appliedPromotion = best;
      _promoMessage = best == null
          ? 'No applicable offers for this order.'
          : '${best['code']} automatically applied — You saved £${_discountFor(best).toStringAsFixed(2)}';
    });
  }

  void _syncCart() {
    widget.onCartChanged({
      for (final line in _cartLines) line.product.code: line.quantity,
    });
  }

  void _changeLineQuantity(_CartLine line, int change) {
    setState(() {
      final index = _cartLines.indexWhere(
        (item) => item.product.code == line.product.code,
      );
      if (index < 0) return;
      final next = _cartLines[index].quantity + change;
      if (next <= 0) {
        _cartLines.removeAt(index);
      } else {
        _cartLines[index] = _CartLine(
          product: line.product,
          quantity: next,
        );
      }
      _syncCart();
    });
    _refreshPromotionForCart();
  }

  void _removeLine(_CartLine line) {
    setState(() {
      _cartLines.removeWhere(
        (item) => item.product.code == line.product.code,
      );
      _syncCart();
    });
    _refreshPromotionForCart();
  }

  bool get _promoApplied => _appliedPromotion != null && discount > 0;
  String get _appliedPromoCode =>
      (_appliedPromotion?['code'] ?? '').toString();
  double get discount =>
      _appliedPromotion == null ? 0 : _discountFor(_appliedPromotion!);
  double get orderTotal => (subtotal - discount).clamp(0, subtotal).toDouble();



  Future<void> _placeOrder() async {
    if (_cartLines.isEmpty || _isPlacingOrder || _isLoadingPromotions) return;
    if (!_promotionsLoaded) {
      await _loadPromotions();
      if (!mounted || !_promotionsLoaded) return;
    }
    _refreshPromotionForCart();


    setState(() => _isPlacingOrder = true);
    final orderType = _isAtStore ? 'onsite' : 'offsite';

    try {
      // Customer ID and authenticated user ID are distinct.
      final savedUserId = await TokenStorage.getUserId();
      final clientId = widget.selectedCustomerId ?? widget.clientId;
      final placedBy = widget.placedBy ?? savedUserId;

      if (clientId == null || clientId <= 0 || placedBy == null || placedBy <= 0) {
        throw Exception(
          'Client login ID is not available. Please logout and login again.',
        );
      }
      final orderLines = _cartLines.map((line) {
        return <String, dynamic>{
          'code': line.product.code,
          'qty': line.quantity,
          'price': line.product.price,
        };
      }).toList();

      final response = await OrderApiService.createOrder(
        clientId: clientId,
        placedBy: placedBy,
        orderDate: DateTime.now().toIso8601String().split('T').first,
        lines: orderLines,
        status: 'Pending',
        promoCode: _promoApplied ? _appliedPromoCode : '',
        clientRemark: _remarkController.text.trim(),
        visitType: orderType,
      );

      // Notify only after the order API completes successfully.
      unawaited(NotificationService.showNotification(
        title: 'Order Placed Successfully',
        body: 'Your order has been placed successfully.',
      ));

      if (!mounted) return;
      _confirmOrder(orderType, response);
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'Order failed: ${e.toString().replaceFirst('Exception: ', '')}',
          ),
          backgroundColor: burgundy,
          behavior: SnackBarBehavior.floating,
        ),
      );
    } finally {
      if (mounted) setState(() => _isPlacingOrder = false);
    }
  }

  void _confirmOrder(String orderType, Map<String, dynamic> response) {
    final data = response['data'];
    final nested = response['order'] ?? (data is Map ? data['order'] ?? data : null);
    final order = nested is Map ? nested : response;
    final number = (order['order_number'] ?? response['order_number'] ?? '').toString().trim();
    final id = (order['id'] ?? order['order_id'] ?? response['order_id'] ?? '').toString().trim();
    final orderReference = number.isNotEmpty ? number : (id.isNotEmpty ? id : 'Not returned by server');
    final customerName = (order['customer_name'] ?? order['client_name'] ?? widget.selectedCustomerName).toString().trim();
    final placedItems = totalItems;
    final placedTotal = orderTotal;

    widget.onCartChanged({});

    Navigator.of(context).pushReplacement(
      MaterialPageRoute(
        builder: (_) => _OrderPlacedScreen(
          itemCount: placedItems,
          orderTotal: placedTotal,
          orderType: orderType,
          orderReference: orderReference,
          customerName: customerName,
        ),
      ),
    );
  }

  @override
  void dispose() {
    _remarkController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: pageBackground,
      appBar: AppHeader(
        backgroundColor: burgundy,
        foregroundColor: Colors.white,
        elevation: 0,
        toolbarHeight: 78,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_rounded),
          onPressed: () => Navigator.pop(context),
        ),
        titleSpacing: 0,
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'PLACE ORDER › CART',
              style: font.copyWith(
                color: Colors.white.withValues(alpha: .9),
                fontSize: 10,
                fontWeight: FontWeight.w800,
                letterSpacing: .5,
              ),
            ),
            Text(
              widget.selectedCustomerName.isEmpty ? 'Review cart' : widget.selectedCustomerName,
              style: font.copyWith(
                color: Colors.white,
                fontSize: 17,
                fontWeight: FontWeight.w800,
              ),
            ),
            Text(
              widget.selectedCustomerCode.isEmpty ? 'Your order' : widget.selectedCustomerCode,
              style: font.copyWith(color: Colors.white, fontSize: 10),
            ),
          ],
        ),
      ),
      body: LayoutBuilder(
        builder: (context, constraints) {
          final compact = constraints.maxWidth < 390;
          final horizontal = compact ? 13.0 : 18.0;
          return ListView(
        padding: EdgeInsets.fromLTRB(horizontal, compact ? 12 : 18, horizontal, 20),
        children: [
          Container(
            padding: EdgeInsets.all(compact ? 12 : 15),
            decoration: BoxDecoration(
              color: Colors.white,
              border: Border.all(color: border),
              borderRadius: BorderRadius.circular(16),
            ),
            child: Row(
              children: [
                Icon(
                  Icons.shopping_cart_rounded,
                  color: red,
                  size: compact ? 24 : 28,
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Your cart',
                        style: font.copyWith(
                          color: navy,
                          fontSize: compact ? 18 : 21,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      Text(
                        '${_cartLines.length} products · $totalItems items',
                        style: font.copyWith(
                          color: Colors.black,
                          fontSize: compact ? 11 : 12,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          SizedBox(height: compact ? 10 : 16),
          SizedBox(height: compact ? 10 : 14),
          if (_cartLines.isEmpty)
            Container(
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(
                color: Colors.white,
                border: Border.all(color: border),
                borderRadius: BorderRadius.circular(16),
              ),
              child: Text(
                'Your cart is empty.',
                style: font.copyWith(color: navy, fontSize: 14),
              ),
            )
          else
            ..._cartLines.map(
              (line) => Padding(
                padding: EdgeInsets.only(bottom: compact ? 11 : 15),
                child: _cartProductCard(line, compact),
              ),
            ),
          SizedBox(height: compact ? 5 : 10),
          Container(
            padding: EdgeInsets.all(compact ? 14 : 20),
            decoration: BoxDecoration(
              gradient: const LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [
                  AppColors.primary,
                  Color(0xFF78002C),
                  Color(0xFF9E0039),
                ],
              ),
              borderRadius: BorderRadius.circular(compact ? 18 : 24),
              boxShadow: [
                BoxShadow(
                  color: navy.withValues(alpha: .16),
                  blurRadius: 18,
                  offset: const Offset(0, 8),
                ),
              ],
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    const Icon(Icons.receipt_long_rounded,
                        color: Colors.white, size: 21),
                    const SizedBox(width: 9),
                    Text(
                      'ORDER SUMMARY',
                      style: font.copyWith(
                        color: Colors.white,
                        fontSize: compact ? 13 : 16,
                        fontWeight: FontWeight.w800,
                        letterSpacing: .7,
                      ),
                    ),
                  ],
                ),
                SizedBox(height: compact ? 16 : 24),
                Text('AUTOMATIC OFFER', style: font.copyWith(
                  color: Colors.white, fontSize: compact ? 11 : 13,
                  fontWeight: FontWeight.w800)),
                const SizedBox(height: 10),
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: Colors.white.withValues(alpha: .12),
                    borderRadius: BorderRadius.circular(15),
                    border: Border.all(color: Colors.white.withValues(alpha: .4)),
                  ),
                  child: Text(_isLoadingPromotions ? 'Loading available offers...'
                    : (_promoMessage ?? 'No applicable offers for this order.'),
                    style: font.copyWith(color: Colors.white, fontWeight: FontWeight.w600)),
                ),
                SizedBox(height: compact ? 17 : 25),
                Divider(color: Colors.white.withValues(alpha: .35)),
                SizedBox(height: compact ? 12 : 19),
                _summaryLine('Items', '$totalItems'),
                SizedBox(height: compact ? 8 : 13),
                _summaryLine('Subtotal', '£${subtotal.toStringAsFixed(2)}'),
                if (discount > 0) ...[
                  SizedBox(height: compact ? 8 : 12),
                  _summaryLine(
                    '$_appliedPromoCode discount',
                    '-£${discount.toStringAsFixed(2)}',
                  ),
                ],
                SizedBox(height: compact ? 14 : 20),
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Icon(
                      Icons.card_giftcard_rounded,
                      color: Colors.white,
                      size: 21,
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        discount > 0
                            ? '$_appliedPromoCode promotion applied. Your eligible products receive the discount.'
                            : (_isLoadingPromotions
                                ? 'Checking available promotions...'
                                : 'No eligible promotion is currently applied to this cart.'),
                        style: font.copyWith(
                          color: Colors.white,
                          fontSize: compact ? 10 : 12,
                          fontWeight: FontWeight.w600,
                          height: 1.4,
                        ),
                      ),
                    ),
                  ],
                ),
                SizedBox(height: compact ? 16 : 25),
                Container(
                  width: double.infinity,
                  padding: EdgeInsets.symmetric(
                    horizontal: compact ? 12 : 17,
                    vertical: compact ? 12 : 17,
                  ),
                  decoration: BoxDecoration(
                    color: Colors.white.withValues(alpha: .12),
                    border: Border.all(
                      color: Colors.white.withValues(alpha: .45),
                    ),
                    borderRadius: BorderRadius.circular(17),
                  ),
                  child: Row(
                    children: [
                      Expanded(
                        child: Text(
                          'ORDER TOTAL',
                          style: font.copyWith(
                            color: Colors.white,
                            fontSize: 15,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ),
                      Text(
                        '£${orderTotal.toStringAsFixed(2)}',
                        style: font.copyWith(
                          color: Colors.white,
                          fontSize: 29,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ],
                  ),
                ),
                SizedBox(height: compact ? 16 : 23),
                Text(
                  'CLIENT REMARK (optional)',
                  style: font.copyWith(
                    color: Colors.white,
                    fontSize: compact ? 11 : 13,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                SizedBox(height: compact ? 6 : 9),
                TextField(
                  controller: _remarkController,
                  minLines: 3,
                  maxLines: 4,
                  maxLength: 250,
                  style: font.copyWith(color: Colors.white, fontSize: 14),
                  decoration: InputDecoration(
                    hintText: 'Delivery instructions, special notes...',
                    hintStyle: font.copyWith(
                      color: Colors.white.withValues(alpha: .78),
                      fontSize: 14,
                    ),
                    counterStyle: font.copyWith(
                      color: Colors.white.withValues(alpha: .85),
                      fontSize: 10,
                    ),
                    filled: true,
                    fillColor: Colors.white.withValues(alpha: .10),
                    contentPadding: EdgeInsets.all(compact ? 11 : 15),
                    enabledBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(16),
                      borderSide: BorderSide(
                        color: Colors.white.withValues(alpha: .45),
                      ),
                    ),
                    focusedBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(16),
                      borderSide: const BorderSide(
                        color: Colors.white,
                        width: 1.3,
                      ),
                    ),
                  ),
                ),
                SizedBox(height: compact ? 6 : 9),
                SizedBox(
                  width: double.infinity,
                  height: compact ? 48 : 57,
                  child: ElevatedButton.icon(
                    onPressed: _cartLines.isEmpty || _isPlacingOrder
                        ? null
                        : _placeOrder,
                    icon: _isPlacingOrder
                        ? const SizedBox(
                            width: 18,
                            height: 18,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              color: navy,
                            ),
                          )
                        : const Icon(Icons.send_rounded, color: navy),
                    label: Text(
                      _isPlacingOrder ? 'Placing order...' : 'Place order',
                      style: font.copyWith(
                        color: navy,
                        fontSize: 16,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: Colors.white,
                      foregroundColor: navy,
                      elevation: 1,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(15),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      );
        },
      ),
    );
  }

  Widget _cartProductCard(_CartLine line, bool compact) {
    return Container(
      padding: EdgeInsets.all(compact ? 10 : 13),
      decoration: BoxDecoration(
        color: Colors.white,
        border: Border.all(color: border),
        borderRadius: BorderRadius.circular(15),
      ),
      child: Column(
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              ClipRRect(
                borderRadius: BorderRadius.circular(12),
                child: SizedBox(
                  width: compact ? 58 : 68,
                  height: compact ? 58 : 68,
                  child: Image.network(
                    line.product.imageUrl,
                    fit: BoxFit.cover,
                    errorBuilder: (_, _, _) => Container(
                      color: const Color(0xFFF0ECEE),
                      alignment: Alignment.center,
                      child: Text(
                        line.product.shortCode,
                        style: font.copyWith(
                          color: burgundy,
                          fontSize: 12,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                  ),
                ),
              ),
              SizedBox(width: compact ? 11 : 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      line.product.name,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: font.copyWith(
                        color: navy,
                        fontSize: compact ? 12 : 13,
                        fontWeight: FontWeight.w800,
                        height: 1.25,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      '${line.product.code} · ${line.product.category}',
                      style: font.copyWith(
                        color: Colors.black,
                        fontSize: compact ? 10 : 11,
                      ),
                    ),
                    Text(
                      '£${line.product.price.toStringAsFixed(2)} each',
                      style: font.copyWith(
                        color: Colors.black,
                        fontSize: compact ? 10 : 11,
                      ),
                    ),
                  ],
                ),
              ),
              IconButton(
                onPressed: () => _removeLine(line),
                visualDensity: VisualDensity.compact,
                constraints: const BoxConstraints.tightFor(
                  width: 34,
                  height: 34,
                ),
                padding: EdgeInsets.zero,
                icon: Icon(
                  Icons.close_rounded,
                  color: const Color(0xFF718096),
                  size: compact ? 23 : 26,
                ),
              ),
            ],
          ),
          SizedBox(height: compact ? 13 : 17),
          Row(
            children: [
              Text(
                'Quantity',
                style: font.copyWith(
                  color: const Color(0xFF78859A),
                  fontSize: compact ? 11 : 12,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const Spacer(),
              Container(
                decoration: BoxDecoration(
                  color: const Color(0xFFFFF2F5),
                  border: Border.all(color: const Color(0xFFEBCBD5)),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Row(
                  children: [
                    _cartQuantityButton(
                      Icons.remove,
                      () => _changeLineQuantity(line, -1),
                    ),
                    SizedBox(
                      width: compact ? 29 : 34,
                      child: Center(
                        child: Text(
                          '${line.quantity}',
                          style: font.copyWith(
                            color: navy,
                            fontSize: compact ? 12 : 13,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ),
                    ),
                    _cartQuantityButton(
                      Icons.add,
                      () => _changeLineQuantity(line, 1),
                    ),
                  ],
                ),
              ),
              SizedBox(width: compact ? 12 : 18),
              Text(
                '£${line.lineTotal.toStringAsFixed(2)}',
                style: font.copyWith(
                  color: navy,
                  fontSize: compact ? 12 : 13,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _cartQuantityButton(IconData icon, VoidCallback onPressed) {
    return SizedBox(
      width: 35,
      height: 37,
      child: IconButton(
        onPressed: onPressed,
        padding: EdgeInsets.zero,
        visualDensity: VisualDensity.compact,
        icon: Icon(
          icon,
          size: 19,
          color: red,
        ),
      ),
    );
  }

  Widget _summaryLine(String label, String value) {
    return Row(
      children: [
        Text(
          label,
          style: font.copyWith(
            color: Colors.white,
            fontSize: 12,
            fontWeight: FontWeight.w600,
          ),
        ),
        const Spacer(),
        Text(
          value,
          style: font.copyWith(
            color: Colors.white,
            fontSize: 12,
            fontWeight: FontWeight.w800,
          ),
        ),
      ],
    );
  }
}


class VisitSavedScreen extends StatelessWidget {
  const VisitSavedScreen({
    super.key,
    required this.storeName,
    required this.checkInAt,
    required this.checkOutAt,
    required this.paymentCollected,
    required this.comment,
  });

  final String storeName;
  final DateTime checkInAt;
  final DateTime checkOutAt;
  final double paymentCollected;
  final String comment;

  static const burgundy = AppColors.primary;
  static const navy = AppColors.navy;
  static const red = AppColors.primary;
  static const pageBackground = AppColors.roseBackground;

  TextStyle get _font => AppFonts.jakarta();

  String _time(DateTime value) {
    final hour = value.hour % 12 == 0 ? 12 : value.hour % 12;
    final minute = value.minute.toString().padLeft(2, '0');
    return '$hour:$minute';
  }

  String _duration() {
    final difference = checkOutAt.difference(checkInAt);
    final minutes = difference.inMinutes;
    final seconds = difference.inSeconds.remainder(60);
    if (minutes < 1) return '$seconds sec';
    return '$minutes min';
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: pageBackground,
      appBar: AppHeader(
        backgroundColor: burgundy,
        foregroundColor: Colors.white,
        elevation: 0,
        automaticallyImplyLeading: false,
        toolbarHeight: 32,
        title: Text(
          'ALN001 · 142 Ladypool Road · 0.6 mi',
          style: _font.copyWith(fontSize: 11, color: Colors.white),
        ),
      ),
      body: SafeArea(
        top: false,
        child: Padding(
          padding: EdgeInsets.fromLTRB(
            MediaQuery.sizeOf(context).width < 360 ? 18 : 22, 34,
            MediaQuery.sizeOf(context).width < 360 ? 18 : 22, 20),
          child: Column(
            children: [
              Container(
                width: 78,
                height: 78,
                decoration: const BoxDecoration(
                  color: Color(0xFFE3F3E9),
                  shape: BoxShape.circle,
                ),
                child: const Icon(
                  Icons.check_rounded,
                  color: Color(0xFF176B3B),
                  size: 46,
                ),
              ),
              const SizedBox(height: 17),
              Text(
                'Visit saved',
                style: _font.copyWith(
                  color: navy,
                  fontSize: 22,
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: 12),
              Text(
                '$storeName · ${_time(checkInAt)}–${_time(checkOutAt)} (${_duration()}) · payments £${paymentCollected.toStringAsFixed(2)}\n${comment.isEmpty ? 'No comment' : comment}',
                textAlign: TextAlign.center,
                style: _font.copyWith(
                  color: navy,
                  fontSize: 11.5,
                  height: 1.5,
                ),
              ),
              const SizedBox(height: 32),
              SizedBox(
                width: double.infinity,
                height: 47,
                child: ElevatedButton(
                  onPressed: () {
                    Navigator.of(context).popUntil((route) => route.isFirst);
                  },
                  style: ElevatedButton.styleFrom(
                    backgroundColor: red,
                    foregroundColor: Colors.white,
                    elevation: 0,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(13),
                    ),
                  ),
                  child: Text(
                    'Back to my route',
                    style: _font.copyWith(
                      fontSize: 13.5,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 12),
              SizedBox(
                width: double.infinity,
                height: 47,
                child: OutlinedButton(
                  onPressed: () {
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(
                        content: Text('Customers screen will be connected next.', style: _font),
                        backgroundColor: burgundy,
                      ),
                    );
                  },
                  style: OutlinedButton.styleFrom(
                    foregroundColor: red,
                    side: const BorderSide(color: red),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(13),
                    ),
                  ),
                  child: Text(
                    'Customers',
                    style: _font.copyWith(
                      fontSize: 13.5,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
              ),
              const Spacer(),
            ],
          ),
        ),
      ),
    );
  }
}


class _OrderPlacedScreen extends StatelessWidget {
  const _OrderPlacedScreen({
    required this.itemCount,
    required this.orderTotal,
    required this.orderType,
    required this.orderReference,
    required this.customerName,
  });

  final int itemCount;
  final double orderTotal;
  final String orderType;
  final String orderReference;
  final String customerName;

  static const burgundy = AppColors.primary;
  static const green = Color(0xFF176B3B);
  static const background = AppColors.roseBackground;

  TextStyle get font => AppFonts.jakarta();

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: background,
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: Container(
              width: double.infinity,
              padding: const EdgeInsets.all(22),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(22),
                border: Border.all(color: AppColors.border),
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    width: 76,
                    height: 76,
                    decoration: const BoxDecoration(
                      color: Color(0xFFE2F4EA),
                      shape: BoxShape.circle,
                    ),
                    child: const Icon(
                      Icons.check_rounded,
                      color: green,
                      size: 43,
                    ),
                  ),
                  const SizedBox(height: 18),
                  Text(
                    'Order has been placed!',
                    textAlign: TextAlign.center,
                    style: font.copyWith(
                      color: green,
                      fontSize: 20,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    'Your order has been recorded successfully.',
                    textAlign: TextAlign.center,
                    style: font.copyWith(
                      color: Colors.black,
                      fontSize: 13,
                      height: 1.45,
                    ),
                  ),
                  const SizedBox(height: 20),
                  Container(
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: background,
                      borderRadius: BorderRadius.circular(14),
                    ),
                    child: Column(
                      children: [
                        _successDetail('Order ID', orderReference,
                            color: const Color(0xFF2456A6)),
                        const SizedBox(height: 9),
                        if (customerName.isNotEmpty) ...[
                          _successDetail('Store', customerName),
                          const SizedBox(height: 9),
                        ],
                        _successDetail('Items', '$itemCount'),
                        const SizedBox(height: 9),
                        _successDetail(
                          'Order total',
                          '£${orderTotal.toStringAsFixed(2)}',
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 20),
                  SizedBox(
                    width: double.infinity,
                    height: 48,
                    child: ElevatedButton(
                      onPressed: () => Navigator.of(context).pop(),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: burgundy,
                        foregroundColor: Colors.white,
                        elevation: 0,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(13),
                        ),
                      ),
                      child: Text(
                        'Back to products',
                        style: font.copyWith(
                          fontSize: 13,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _successDetail(String label, String value, {Color color = Colors.black}) => Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(label,
              style: font.copyWith(fontSize: 12, color: Colors.black)),
          const SizedBox(width: 12),
          Expanded(child: Text(value,
              textAlign: TextAlign.end,
              style: font.copyWith(
                  fontSize: 12,
                  color: color,
                  fontWeight: FontWeight.w700))),
        ],
      );
}


