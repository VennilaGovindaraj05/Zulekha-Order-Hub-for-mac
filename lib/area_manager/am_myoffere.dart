import 'dart:async';

import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:zulekha_food_app_v2/area_manager/areamanager_invoice.dart';

// Existing PlaceOrderScreen now displays the product catalogue directly.
// No additional page or route is created for the catalogue.


/// Store selection screen shown from the Area Manager dashboard's
/// "Place order for client" action. Customer-page ordering can still open
/// PlaceOrderScreen directly with its already-selected customer store.
class ManagerStoreSelectionScreen extends StatefulWidget {
  const ManagerStoreSelectionScreen({
    super.key,
    this.loggedInStoreCode = 'ALN001',
  });

  final String loggedInStoreCode;

  @override
  State<ManagerStoreSelectionScreen> createState() =>
      _ManagerStoreSelectionScreenState();
}

class _ManagerStoreSelectionScreenState
    extends State<ManagerStoreSelectionScreen> {
  static const burgundy = Color(0xFFB00041);
  static const accent = Color(0xFFB00041);
  static const navy = Color(0xFF1B2A4A);
  static const background = Color(0xFFFBF7F8);
  static const border = Color(0xFFECE3E6);
  static const green = Color(0xFF176B3B);
  static const muted = Color(0xFF625D66);

  TextStyle get font => GoogleFonts.plusJakartaSans();

  final TextEditingController _searchController = TextEditingController();
  final List<_ManagerOrderStore> _stores = const [
    _ManagerOrderStore(
      name: 'Al-Noor Superstore',
      code: 'ALN001',
      address: '142 Ladypool Road',
      distance: '0.6 mi',
    ),
    _ManagerOrderStore(
      name: 'Bismillah Cash and Carry',
      code: 'BIS002',
      address: 'Soho Road, Handsworth',
      distance: '3.2 mi',
    ),
    _ManagerOrderStore(
      name: 'Madina Halal Meat',
      code: 'MAD003',
      address: 'Coventry Road, Small Heath',
      distance: '2.1 mi',
    ),
    _ManagerOrderStore(
      name: 'Pak Continental Grocers',
      code: 'PAK004',
      address: 'Stratford Road, Sparkhill',
      distance: '1.4 mi',
    ),
  ];

  _ManagerOrderStore? _selectedStore;
  bool _checkedIn = false;
  DateTime? _checkedInAt;

  List<_ManagerOrderStore> get _filteredStores {
    final query = _searchController.text.trim().toLowerCase();
    if (query.isEmpty) return _stores;
    return _stores.where((store) =>
      store.name.toLowerCase().contains(query) ||
      store.code.toLowerCase().contains(query)
    ).toList();
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _chooseStore() async {
    final chosen = await showModalBottomSheet<_ManagerOrderStore>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (sheetContext) {
        return StatefulBuilder(
          builder: (context, setSheetState) {
            final results = _filteredStores;

            return SafeArea(
              child: Container(
                height: MediaQuery.sizeOf(context).height * .72,
                padding: const EdgeInsets.fromLTRB(18, 14, 18, 18),
                decoration: const BoxDecoration(
                  color: background,
                  borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
                ),
                child: Column(
                  children: [
                    Container(
                      width: 38, height: 4,
                      decoration: BoxDecoration(
                        color: const Color(0xFFD8CDD1),
                        borderRadius: BorderRadius.circular(10),
                      ),
                    ),
                    const SizedBox(height: 16),
                    Align(
                      alignment: Alignment.centerLeft,
                      child: Text('SELECT CUSTOMER STORE',
                        style: font.copyWith(
                          color: navy, fontSize: 12, fontWeight: FontWeight.w800,
                        )),
                    ),
                    const SizedBox(height: 10),
                    TextField(
                      controller: _searchController,
                      onChanged: (_) => setSheetState(() {}),
                      decoration: InputDecoration(
                        hintText: 'Search store name or code',
                        prefixIcon: const Icon(Icons.search, color: burgundy),
                        filled: true,
                        fillColor: Colors.white,
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(15),
                          borderSide: const BorderSide(color: border),
                        ),
                        enabledBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(15),
                          borderSide: const BorderSide(color: border),
                        ),
                      ),
                    ),
                    const SizedBox(height: 10),
                    Expanded(
                      child: results.isEmpty
                        ? Center(child: Text('No stores found', style: font.copyWith(color: muted)))
                        : ListView.separated(
                            itemCount: results.length,
                            separatorBuilder: (_, _) => const Divider(height: 1),
                            itemBuilder: (_, index) {
                              final store = results[index];
                              return ListTile(
                                contentPadding: const EdgeInsets.symmetric(horizontal: 6),
                                leading: const CircleAvatar(
                                  backgroundColor: Color(0xFFF7E8ED),
                                  child: Icon(Icons.storefront_rounded, color: burgundy),
                                ),
                                title: Text(store.name,
                                  style: font.copyWith(color: navy, fontWeight: FontWeight.w700)),
                                subtitle: Text('${store.code} · ${store.address}',
                                  style: font.copyWith(color: muted, fontSize: 11)),
                                onTap: () => Navigator.pop(sheetContext, store),
                              );
                            },
                          ),
                    ),
                  ],
                ),
              ),
            );
          },
        );
      },
    );

    if (chosen == null || !mounted) return;
    setState(() {
      _selectedStore = chosen;
      _checkedIn = false;
      _checkedInAt = null;
    });
  }

  void _checkIn() {
    if (_selectedStore == null) return;
    setState(() {
      _checkedIn = true;
      _checkedInAt = DateTime.now();
    });
  }

  void _checkOut() {
    if (!_checkedIn) return;
    setState(() {
      _checkedIn = false;
      _checkedInAt = null;
    });
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text('You have left ${_selectedStore?.name ?? 'the store'}.', style: font),
        backgroundColor: burgundy,
        behavior: SnackBarBehavior.floating,
      ),
    );
  }

  void _openCatalogue() {
    final store = _selectedStore;
    if (store == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Please select a customer store first.', style: font),
          backgroundColor: burgundy,
        ),
      );
      return;
    }

    Navigator.of(context).push(MaterialPageRoute<void>(
      builder: (_) => PlaceOrderScreen(
        entryFlow: OrderEntryFlow.dashboard,
        storeName: store.name,
        storeCode: store.code,
        initialStoreName: store.name,
        initialStoreCode: store.code,
        initialStoreAddress: store.address,
        initialStoreDistance: store.distance,
        // This is only the current frontend login-store comparison.
        // Real GPS verification will be wired with the backend.
        isAtStore: store.code.toUpperCase() ==
            widget.loggedInStoreCode.toUpperCase(),
      ),
    ));
  }

  void _openStatement() {
    Navigator.of(context).push(MaterialPageRoute<void>(
      builder: (_) => const PlaceOrderStatementDetailsScreen(),
    ));
  }

  void _openInvoice() {
    Navigator.of(context).push(MaterialPageRoute<void>(
      builder: (_) => const ManagerClientInvoicesScreen(),
    ));
  }

  @override
  Widget build(BuildContext context) {
    final selected = _selectedStore;
    return Scaffold(
      backgroundColor: background,
      appBar: AppBar(
        backgroundColor: burgundy,
        foregroundColor: Colors.white,
        elevation: 0,
        toolbarHeight: 105,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_rounded),
          onPressed: () => Navigator.pop(context),
        ),
        titleSpacing: 0,
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(_checkedIn ? 'CHECKED IN' : 'NOT CHECKED IN',
              style: font.copyWith(
                color: Colors.white.withValues(alpha: .82),
                fontSize: 10, fontWeight: FontWeight.w800, letterSpacing: .6,
              )),
            Text(selected?.name ?? 'Select a store',
              maxLines: 1, overflow: TextOverflow.ellipsis,
              style: font.copyWith(color: Colors.white, fontSize: 18, fontWeight: FontWeight.w800)),
            Text(selected == null
                ? 'Choose a store to start your visit'
                : '${selected.code} · ${selected.address}',
              maxLines: 1, overflow: TextOverflow.ellipsis,
              style: font.copyWith(color: Colors.white.withValues(alpha: .9), fontSize: 11)),
          ],
        ),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
        children: [
          Container(
            padding: const EdgeInsets.all(15),
            decoration: BoxDecoration(
              color: Colors.white,
              border: Border.all(color: border),
              borderRadius: BorderRadius.circular(19),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('SELECT CUSTOMER STORE',
                  style: font.copyWith(color: navy, fontSize: 12, fontWeight: FontWeight.w700)),
                const SizedBox(height: 11),
                InkWell(
                  onTap: _chooseStore,
                  borderRadius: BorderRadius.circular(14),
                  child: Container(
                    height: 56,
                    padding: const EdgeInsets.symmetric(horizontal: 14),
                    decoration: BoxDecoration(
                      color: background,
                      border: Border.all(color: border),
                      borderRadius: BorderRadius.circular(14),
                    ),
                    child: Row(
                      children: [
                        const Icon(Icons.search, color: burgundy, size: 23),
                        const SizedBox(width: 14),
                        Expanded(
                          child: Text(selected?.name ?? 'Search store name or code',
                            maxLines: 1, overflow: TextOverflow.ellipsis,
                            style: font.copyWith(
                              color: selected == null ? muted : navy,
                              fontSize: 14,
                            )),
                        ),
                        const Icon(Icons.keyboard_arrow_down_rounded, color: navy, size: 23),
                      ],
                    ),
                  ),
                ),
                if (selected != null) ...[
                  const SizedBox(height: 9),
                  Row(
                    children: [
                      const Icon(Icons.check_circle, color: green, size: 17),
                      const SizedBox(width: 7),
                      Expanded(child: Text('Selected: ${selected.name}',
                        style: font.copyWith(color: green, fontSize: 11.5, fontWeight: FontWeight.w600))),
                    ],
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(height: 15),
          Container(
            padding: const EdgeInsets.all(15),
            decoration: BoxDecoration(
              color: _checkedIn ? const Color(0xFFE5F4EB) : const Color(0xFFF2EFF1),
              border: Border.all(color: border),
              borderRadius: BorderRadius.circular(18),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  selected == null
                    ? 'Select a store to continue'
                    : _checkedIn ? 'IN STORE · CHECKED IN' : 'Store selected · Not checked in',
                  style: font.copyWith(color: navy, fontSize: 14, fontWeight: FontWeight.w700),
                ),
                const SizedBox(height: 5),
                Text(
                  selected == null
                    ? 'Search and select a customer store above, then check in to start the visit.'
                    : _checkedIn
                      ? 'Checked in at ${TimeOfDay.fromDateTime(_checkedInAt!).format(context)}'
                      : 'You can check in to start this store visit. Place order is also available without check-in.',
                  style: font.copyWith(color: muted, fontSize: 11.5, height: 1.45),
                ),
                const SizedBox(height: 12),
                SizedBox(
                  width: double.infinity,
                  height: 48,
                  child: ElevatedButton(
                    onPressed: selected == null
                        ? null
                        : (_checkedIn ? _checkOut : _checkIn),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: _checkedIn ? burgundy : green,
                      disabledBackgroundColor: const Color(0xFFE2DFE1),
                      foregroundColor: Colors.white,
                      disabledForegroundColor: muted,
                      elevation: 0,
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                    ),
                    child: Text(_checkedIn ? 'Check out / Leave store' : 'Check in',
                      style: font.copyWith(fontSize: 14, fontWeight: FontWeight.w700)),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          Row(
            children: [
              Expanded(
                child: _storeActionCard(
                  color: accent,
                  icon: Icons.shopping_cart_checkout_rounded,
                  title: 'Place order',
                  subtitle: 'Cart: 0 items',
                  value: 'Open catalogue',
                  onTap: _openCatalogue,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: _storeActionCard(
                  color: const Color(0xFF315A91),
                  icon: Icons.description_outlined,
                  title: 'Account statement',
                  subtitle: 'View balance due',
                  value: 'Statement',
                  onTap: _openStatement,
                ),
              ),
            ],
          ),
          const SizedBox(height: 13),
          Material(
            color: green,
            borderRadius: BorderRadius.circular(18),
            child: InkWell(
              onTap: _openInvoice,
              borderRadius: BorderRadius.circular(18),
              child: Padding(
                padding: const EdgeInsets.all(17),
                child: Row(
                  children: [
                    Container(
                      width: 48, height: 48,
                      decoration: BoxDecoration(
                        color: Colors.white.withValues(alpha: .18),
                        borderRadius: BorderRadius.circular(13),
                      ),
                      child: const Icon(Icons.receipt_long_outlined, color: Colors.white, size: 25),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text('Invoice', style: font.copyWith(color: Colors.white, fontSize: 16, fontWeight: FontWeight.w700)),
                          Text('View latest invoice', style: font.copyWith(color: Colors.white.withValues(alpha: .85), fontSize: 11)),
                        ],
                      ),
                    ),
                    const Icon(Icons.chevron_right_rounded, color: Colors.white, size: 24),
                  ],
                ),
              ),
            ),
          ),
          const SizedBox(height: 13),
          Center(
            child: Text('The cart is held while you switch between these.',
              textAlign: TextAlign.center,
              style: font.copyWith(color: muted, fontSize: 11.5)),
          ),
        ],
      ),
    );
  }

  Widget _storeActionCard({
    required Color color,
    required IconData icon,
    required String title,
    required String subtitle,
    required String value,
    required VoidCallback onTap,
  }) {
    return Material(
      color: color,
      borderRadius: BorderRadius.circular(18),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(18),
        child: SizedBox(
          height: 145,
          child: Padding(
            padding: const EdgeInsets.all(11),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Container(
                  width: 34, height: 34,
                  decoration: BoxDecoration(
                    color: Colors.white.withValues(alpha: .2),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Icon(icon, color: Colors.white, size: 19),
                ),
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(title, maxLines: 1, overflow: TextOverflow.ellipsis,
                      style: font.copyWith(color: Colors.white, fontSize: 12, fontWeight: FontWeight.w700)),
                    Text(subtitle, maxLines: 1, overflow: TextOverflow.ellipsis,
                      style: font.copyWith(color: Colors.white.withValues(alpha: .8), fontSize: 9.5)),
                    Text(value, maxLines: 1, overflow: TextOverflow.ellipsis,
                      style: font.copyWith(color: Colors.white, fontSize: 15, fontWeight: FontWeight.w800)),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _ManagerOrderStore {
  const _ManagerOrderStore({
    required this.name,
    required this.code,
    required this.address,
    required this.distance,
  });
  final String name;
  final String code;
  final String address;
  final String distance;
}


/// Distinguishes the two independent order-entry journeys.
enum OrderEntryFlow { dashboard, customer }

class _OrderProduct {
  const _OrderProduct(this.name, this.code, this.category, this.price,
      this.shortCode, this.imageUrl);
  final String name, code, category, shortCode, imageUrl;
  final double price;
}

class PlaceOrderScreen extends StatefulWidget {
  const PlaceOrderScreen({
    super.key,
    // Dashboard's normal Place Order entry defaults to the login-store flow.
    // CustomerPage overrides this using loggedInStoreCode vs customer.code.
    this.isAtStore = true,
    this.entryFlow = OrderEntryFlow.dashboard,
    this.verifyStoreLocation,
    this.storeName = 'Al-Noor Superstore',
    this.storeCode = 'ALN001',
    this.initialStoreName,
    this.initialStoreCode,
    this.initialStoreAddress,
    this.initialStoreDistance,
    this.onPlanToVisitTap,
  });

  // Store selected from the Customers page. `isAtStore` is currently a
  // frontend comparison against the logged-in store code. Backend GPS
  // verification will replace this flag after integration.
  final bool isAtStore;
  final OrderEntryFlow entryFlow;
  final Future<bool> Function()? verifyStoreLocation;
  final String storeName;
  final String storeCode;
  final String? initialStoreName;
  final String? initialStoreCode;
  final String? initialStoreAddress;
  final String? initialStoreDistance;
  final VoidCallback? onPlanToVisitTap;

  String get effectiveStoreName => initialStoreName ?? storeName;
  String get effectiveStoreCode => initialStoreCode ?? storeCode;
  String get effectiveStoreAddress => initialStoreAddress ?? '';
  String get effectiveStoreDistance => initialStoreDistance ?? '';

  @override
  State<PlaceOrderScreen> createState() => _PlaceOrderScreenState();
}

class _PlaceOrderScreenState extends State<PlaceOrderScreen> {
  static const burgundy = Color(0xFFB00041);
  static const red = Color(0xFFB00041);
  static const navy = Color(0xFF1B2A4A);
  static const pageBackground = Color(0xFFFBF7F8);
  static const border = Color(0xFFECE3E6);
  TextStyle get font => GoogleFonts.plusJakartaSans();

  final search = TextEditingController();
  String category = 'All';
  bool useGridView = false;
  final Map<String, int> quantities = {};

  final products = const <_OrderProduct>[
    _OrderProduct('Chicken Samosa 50 (6×1.6kg)', '5260', 'Samosa & Rolls', 38.50, 'SMR',
      'https://images.unsplash.com/photo-1601050690597-df0568f70950?w=400&auto=format&fit=crop'),
    _OrderProduct('Chicken Samosa 20 (10×650g)', '5279', 'Samosa & Rolls', 27, 'SMR',
      'https://images.unsplash.com/photo-1601050690117-94f5f6fa8bd7?w=400&auto=format&fit=crop'),
    _OrderProduct('Meat Samosa 50 (6×1.6kg)', '5264', 'Samosa & Rolls', 40.50, 'SMR',
      'https://images.unsplash.com/photo-1601050690597-df0568f70950?w=400&auto=format&fit=crop'),
    _OrderProduct('Vegetable Samosa 50 (6×1.6kg)', '5269', 'Samosa & Rolls', 32, 'SMR',
      'https://images.unsplash.com/photo-1601050690117-94f5f6fa8bd7?w=400&auto=format&fit=crop'),
    _OrderProduct('Doner (10×700g)', '5309', 'Kebabs', 33.50, 'KEB',
      'https://images.unsplash.com/photo-1529006557810-274b9b2fc783?w=400&auto=format&fit=crop'),
    _OrderProduct('Spicy Gyoza (10×600g)', '4167', 'Dumplings', 30, 'DUM',
      'https://images.unsplash.com/photo-1563245372-f21724e3856d?w=400&auto=format&fit=crop'),
    _OrderProduct('Chicken Soup Dumplings (20×210g)', '3287', 'Dumplings', 29, 'DUM',
      'https://images.unsplash.com/photo-1563245372-f21724e3856d?w=400&auto=format&fit=crop'),
    _OrderProduct('Chicken Panko Fillet Bites (8×720g)', '5282', 'Chicken', 31.50, 'CHK',
      'https://images.unsplash.com/photo-1562967914-608f82629710?w=400&auto=format&fit=crop'),
    _OrderProduct('Chicken Charcoal Grill Tikka', '5285', 'Chicken', 34, 'CHK',
      'https://images.unsplash.com/photo-1599487488170-d11ec9c172f0?w=400&auto=format&fit=crop'),
  ];

  int get cartCount => quantities.values.fold(0, (a, b) => a + b);
  double get cartTotal => products.fold(0, (sum, p) => sum + p.price * (quantities[p.code] ?? 0));
  List<String> get categories => const ['All', 'Samosa & Rolls', 'Kebabs', 'Dumplings', 'Chicken'];

  List<_OrderProduct> get visibleProducts {
    final q = search.text.trim().toLowerCase();
    return products.where((p) =>
      (category == 'All' || p.category == category) &&
      (q.isEmpty || p.name.toLowerCase().contains(q) || p.code.contains(q))
    ).toList();
  }

  @override
  void dispose() {
    search.dispose();
    super.dispose();
  }

  void changeQty(_OrderProduct p, int delta) {
    setState(() {
      final next = ((quantities[p.code] ?? 0) + delta).clamp(0, 999);
      if (next == 0) {
        quantities.remove(p.code);
      } else {
        quantities[p.code] = next;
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
      appBar: AppBar(
        backgroundColor: burgundy,
        foregroundColor: Colors.white,
        elevation: 0,
        toolbarHeight: 91,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_rounded),
          onPressed: () => Navigator.pop(context),
        ),
        titleSpacing: 0,
        title: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text('PRODUCT CATALOGUE', style: font.copyWith(fontSize: 11, fontWeight: FontWeight.w800, letterSpacing: .7, color: Colors.white)),
          Text(widget.effectiveStoreName, style: font.copyWith(fontSize: 18, fontWeight: FontWeight.w800, color: Colors.white)),
          Text(widget.effectiveStoreCode, style: font.copyWith(fontSize: 11, color: Colors.white)),
        ]),
      ),
      body: Stack(
        children: [
          Column(children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 15, 20, 5),
            child: Align(
              alignment: Alignment.centerLeft,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Catalogue',
                    style: font.copyWith(
                      color: Colors.black,
                      fontSize: 21,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    '${products.length} products',
                    style: font.copyWith(
                      color: Colors.black,
                      fontSize: 13,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ],
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(18, 8, 18, 8),
            child: TextField(
              controller: search,
              onChanged: (_) => setState(() {}),
              style: font.copyWith(color: Colors.black, fontSize: 14),
              decoration: InputDecoration(
                hintText: 'Search by name or code',
                hintStyle: font.copyWith(color: Colors.black54, fontSize: 14),
                prefixIcon: const Icon(Icons.search, color: Colors.black54),
                filled: true, fillColor: Colors.white,
                contentPadding: const EdgeInsets.symmetric(vertical: 13),
                enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(15), borderSide: const BorderSide(color: border)),
                focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(15), borderSide: const BorderSide(color: burgundy)),
              ),
            ),
          ),
          Expanded(
            child: visibleProducts.isEmpty
              ? Center(child: Text(
                  'No products found',
                  style: font.copyWith(color: Colors.black),
                ))
              : ListView.separated(
                  padding: const EdgeInsets.fromLTRB(18, 8, 18, 24),
                  itemCount: visibleProducts.length,
                  separatorBuilder: (_, _) => const SizedBox(height: 11),
                  itemBuilder: (_, i) => productCard(visibleProducts[i]),
                ),
          ),
          ]),
          Positioned(
            right: 12,
            bottom: 24,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                _quickActionButton(
                  icon: Icons.receipt_long_outlined,
                  label: 'INVOICE',
                  onTap: () {
                    Navigator.of(context).push(
                      MaterialPageRoute<void>(
                        builder: (_) => const ManagerClientInvoicesScreen(),
                      ),
                    );
                  },
                ),
                const SizedBox(height: 10),
                _quickActionButton(
                  icon: Icons.description_outlined,
                  label: 'STATEMENT',
                  onTap: () {
                    Navigator.of(context).push(
                      MaterialPageRoute<void>(
                        builder: (_) => const PlaceOrderStatementDetailsScreen(),
                      ),
                    );
                  },
                ),
                const SizedBox(height: 10),
                _quickActionButton(
                  icon: Icons.shopping_cart_checkout_rounded,
                  label: 'CART',
                  selected: true,
                  badgeCount: cartCount,
                  onTap: openCart,
                ),
              ],
            ),
          ),
        ],
      ),
      bottomNavigationBar: SafeArea(
        top: false,
        child: Container(
          padding: const EdgeInsets.fromLTRB(18, 9, 18, 10),
          decoration: const BoxDecoration(
            color: Colors.white,
            border: Border(top: BorderSide(color: border)),
          ),
          child: SizedBox(
            height: 50,
            width: double.infinity,
            child: ElevatedButton(
              onPressed: cartCount == 0 ? null : openCart,
              style: ElevatedButton.styleFrom(
                backgroundColor: navy,
                disabledBackgroundColor: navy.withValues(alpha: .45),
                foregroundColor: Colors.white,
                elevation: 0,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14),
                ),
              ),
              child: Text(
                'Review cart ($cartCount) · £${cartTotal.toStringAsFixed(2)}',
                style: font.copyWith(fontSize: 13, fontWeight: FontWeight.w800),
              ),
            ),
          ),
        ),
      ),
    );
  }


  Widget _quickActionButton({
    required IconData icon,
    required String label,
    required VoidCallback onTap,
    bool selected = false,
    int badgeCount = 0,
  }) {
    return Material(
      color: selected ? burgundy : Colors.white,
      elevation: 5,
      shadowColor: Colors.black.withValues(alpha: .18),
      borderRadius: BorderRadius.circular(19),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(19),
        child: SizedBox(
          width: 72,
          height: 88,
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Stack(
                clipBehavior: Clip.none,
                children: [
                  Icon(
                    icon,
                    color: selected ? Colors.white : burgundy,
                    size: 25,
                  ),
                  if (badgeCount > 0)
                    Positioned(
                      right: -13,
                      top: -9,
                      child: Container(
                        constraints: const BoxConstraints(
                          minWidth: 19,
                          minHeight: 19,
                        ),
                        padding: const EdgeInsets.symmetric(
                          horizontal: 5,
                          vertical: 2,
                        ),
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(20),
                          border: Border.all(
                            color: selected ? burgundy : Colors.white,
                            width: 1.2,
                          ),
                        ),
                        alignment: Alignment.center,
                        child: Text(
                          badgeCount > 99 ? '99+' : '$badgeCount',
                          style: font.copyWith(
                            color: burgundy,
                            fontSize: 9,
                            fontWeight: FontWeight.w900,
                          ),
                        ),
                      ),
                    ),
                ],
              ),
              const SizedBox(height: 7),
              Text(
                label,
                textAlign: TextAlign.center,
                style: font.copyWith(
                  color: selected ? Colors.white : burgundy,
                  fontSize: 9.5,
                  fontWeight: FontWeight.w800,
                  letterSpacing: .15,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget productCard(_OrderProduct p) {
    final qty = quantities[p.code] ?? 0;
    final tagColor = p.shortCode == 'KEB' ? const Color(0xFF946000)
      : p.shortCode == 'DUM' ? const Color(0xFF24477F)
      : p.shortCode == 'CHK' ? const Color(0xFF176B3B) : red;
    return Container(
      constraints: const BoxConstraints(minHeight: 126),
      padding: const EdgeInsets.all(11),
      decoration: BoxDecoration(color: Colors.white, border: Border.all(color: border), borderRadius: BorderRadius.circular(17)),
      child: Row(children: [
        ClipRRect(
          borderRadius: BorderRadius.circular(13),
          child: SizedBox(
            width: 82, height: 92,
            child: Image.network(p.imageUrl, fit: BoxFit.cover,
              loadingBuilder: (_, child, progress) => progress == null ? child : Container(
                color: const Color(0xFFF0ECEE), alignment: Alignment.center,
                child: const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2, color: burgundy))),
              errorBuilder: (_, _, _) => Container(
                color: tagColor, alignment: Alignment.center,
                child: Text(p.shortCode, style: font.copyWith(color: Colors.white, fontWeight: FontWeight.w800))),
            ),
          ),
        ),
        const SizedBox(width: 12),
        Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisAlignment: MainAxisAlignment.center, children: [
          Text(p.name, maxLines: 2, overflow: TextOverflow.ellipsis,
            style: font.copyWith(color: navy, fontSize: 13, fontWeight: FontWeight.w800, height: 1.25)),
          Text('${p.code} · ${p.category}', style: font.copyWith(color: Colors.black, fontSize: 10.5)),
          Text('£${p.price.toStringAsFixed(2)}', style: font.copyWith(color: red, fontSize: 15, fontWeight: FontWeight.w800)),
          const SizedBox(height: 6),
          Row(children: [
            quantityButton(Icons.remove, qty > 0, () => changeQty(p, -1), true),
            Container(width: 42, height: 39, alignment: Alignment.center,
              decoration: const BoxDecoration(color: Colors.white, border: Border.symmetric(horizontal: BorderSide(color: border))),
              child: Text('$qty', style: font.copyWith(color: navy, fontSize: 14, fontWeight: FontWeight.w800))),
            quantityButton(Icons.add, true, () => changeQty(p, 1), false),
          ]),
        ])),
      ]),
    );
  }

  Widget quantityButton(IconData icon, bool enabled, VoidCallback action, bool outlined) {
    return SizedBox(
      width: 43, height: 39,
      child: Material(
        color: outlined ? Colors.white : red,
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
            child: Icon(icon, color: outlined ? red : Colors.white, size: 19),
          ),
        ),
      ),
    );
  }


  void openCart() {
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
          storeName: widget.effectiveStoreName,
          storeCode: widget.effectiveStoreCode,
          storeAddress: widget.effectiveStoreAddress,
          storeDistance: widget.effectiveStoreDistance,
          isAtStore: widget.isAtStore,
          entryFlow: widget.entryFlow,
          verifyStoreLocation: widget.verifyStoreLocation,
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
  const PlaceOrderStatementDetailsScreen({super.key});

  @override
  State<PlaceOrderStatementDetailsScreen> createState() =>
      _PlaceOrderStatementDetailsScreenState();
}

class _PlaceOrderStatementDetailsScreenState
    extends State<PlaceOrderStatementDetailsScreen> {
  static const burgundy = Color(0xFFB00041);
  static const navy = Color(0xFF1B2A4A);
  static const red = Color(0xFFB00041);
  static const green = Color(0xFF176B3B);
  static const background = Color(0xFFFBF7F8);
  static const border = Color(0xFFECE3E6);

  TextStyle get font => GoogleFonts.plusJakartaSans();

  List<_PlaceOrderStatementInvoice> get invoices => _SharedStatementData.invoices;

  double get balanceDue =>
      invoices.fold(0, (sum, invoice) => sum + invoice.balance);
  int get unpaidCount => invoices.where((invoice) => invoice.balance > 0).length;

  void _updateInvoice(_PlaceOrderStatementInvoice updated) {
    setState(() {
      final index = invoices.indexWhere((item) => item.number == updated.number);
      if (index != -1) invoices[index] = updated;
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: background,
      appBar: AppBar(
        backgroundColor: burgundy,
        foregroundColor: Colors.white,
        elevation: 0,
        toolbarHeight: 82,
        leading: IconButton(
          onPressed: () => Navigator.pop(context),
          icon: const Icon(Icons.arrow_back_rounded),
        ),
        titleSpacing: 0,
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('CLIENT STATEMENT', style: font.copyWith(color: Colors.white.withValues(alpha: .9), fontSize: 10, fontWeight: FontWeight.w800, letterSpacing: .5)),
            Text('Customer Statement', style: font.copyWith(color: Colors.white, fontSize: 17, fontWeight: FontWeight.w800)),
            Text('Customer Statement', style: font.copyWith(color: Colors.white.withValues(alpha: .9), fontSize: 10)),
          ],
        ),
      ),
      body: LayoutBuilder(
        builder: (context, constraints) {
          final compact = constraints.maxWidth < 390;
          return ListView(
            padding: EdgeInsets.fromLTRB(compact ? 15 : 20, compact ? 14 : 18, compact ? 15 : 20, 25),
            children: [
              Row(
                children: [
                  Text('Statement', style: font.copyWith(color: navy, fontSize: compact ? 17 : 19, fontWeight: FontWeight.w800)),
                  const Spacer(),
                  Text('01–27 Nov 2026', style: font.copyWith(color: navy, fontSize: compact ? 11 : 12)),
                ],
              ),
              const SizedBox(height: 10),
              Container(
                padding: EdgeInsets.all(compact ? 14 : 17),
                decoration: BoxDecoration(color: navy, borderRadius: BorderRadius.circular(17)),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('BALANCE DUE', style: font.copyWith(color: Colors.white.withValues(alpha: .82), fontSize: 11, fontWeight: FontWeight.w800, letterSpacing: .4)),
                    Text('£${balanceDue.toStringAsFixed(2)}', style: font.copyWith(color: Colors.white, fontSize: compact ? 27 : 30, fontWeight: FontWeight.w800, height: 1.12)),
                    Text('$unpaidCount unpaid invoice${unpaidCount == 1 ? '' : 's'} · tap an invoice to open it', style: font.copyWith(color: Colors.white.withValues(alpha: .9), fontSize: compact ? 10 : 11)),
                  ],
                ),
              ),
              const SizedBox(height: 12),
              ...invoices.map((invoice) => Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: _statementCard(context, invoice, compact),
              )),
            ],
          );
        },
      ),
    );
  }

  Widget _statementCard(BuildContext context, _PlaceOrderStatementInvoice invoice, bool compact) {
    final paid = invoice.balance <= 0;
    final statusColor = paid ? green : red;
    final statusBg = paid ? const Color(0xFFE2F4EA) : const Color(0xFFFCE5EB);
    return Material(
      color: Colors.white,
      borderRadius: BorderRadius.circular(15),
      child: InkWell(
        onTap: () => Navigator.push(
          context,
          MaterialPageRoute(
            builder: (_) => _PlaceOrderInvoiceDetailScreen(
              invoice: invoice,
              onUpdated: _updateInvoice,
            ),
          ),
        ),
        borderRadius: BorderRadius.circular(15),
        child: Container(
          padding: EdgeInsets.all(compact ? 11 : 13),
          decoration: BoxDecoration(border: Border.all(color: border), borderRadius: BorderRadius.circular(15)),
          child: Column(
            children: [
              Row(children: [
                Expanded(child: Text(invoice.number, style: font.copyWith(color: red, fontSize: compact ? 12 : 13, fontWeight: FontWeight.w800, decoration: TextDecoration.underline))),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                  decoration: BoxDecoration(color: statusBg, borderRadius: BorderRadius.circular(20)),
                  child: Text(paid ? 'Paid' : 'Unpaid', style: font.copyWith(color: statusColor, fontSize: compact ? 9 : 10, fontWeight: FontWeight.w800)),
                ),
              ]),
              const SizedBox(height: 5),
              Row(children: [
                Expanded(child: Text('${invoice.date.substring(0, 6)}· Due ${invoice.due}', style: font.copyWith(color: navy, fontSize: compact ? 10 : 11))),
                Text('Total £${invoice.total.toStringAsFixed(2)}', style: font.copyWith(color: navy, fontSize: compact ? 10 : 11)),
              ]),
              const SizedBox(height: 4),
              Row(children: [
                Expanded(child: Text('Paid £${invoice.paid.toStringAsFixed(2)}', style: font.copyWith(color: navy, fontSize: compact ? 10 : 11))),
                Text('Balance £${invoice.balance.toStringAsFixed(2)}', style: font.copyWith(color: navy, fontSize: compact ? 10 : 11, fontWeight: FontWeight.w800)),
              ]),
            ],
          ),
        ),
      ),
    );
  }
}


class CollectPaymentScreen extends StatefulWidget {
  const CollectPaymentScreen({super.key});

  @override
  State<CollectPaymentScreen> createState() => _CollectPaymentScreenState();
}

class _CollectPaymentScreenState extends State<CollectPaymentScreen> {
  static const burgundy = Color(0xFFB00041);
  static const red = Color(0xFFB00041);
  static const navy = Color(0xFF1B2A4A);
  static const green = Color(0xFF176B3B);
  static const background = Color(0xFFFBF7F8);
  static const border = Color(0xFFECE3E6);

  TextStyle get font => GoogleFonts.plusJakartaSans();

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
      appBar: AppBar(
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

class _PlaceOrderInvoiceDetailScreen extends StatelessWidget {
  const _PlaceOrderInvoiceDetailScreen({required this.invoice, required this.onUpdated});
  final _PlaceOrderStatementInvoice invoice;
  final ValueChanged<_PlaceOrderStatementInvoice> onUpdated;

  static const navy = Color(0xFF1B2A4A);
  static const red = Color(0xFFB00041);
  static const green = Color(0xFF176B3B);
  static const background = Color(0xFFFBF7F8);
  static const border = Color(0xFFECE3E6);
  TextStyle get font => GoogleFonts.plusJakartaSans();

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
            if (!isPaid) ...[
              const SizedBox(height: 12),
              SizedBox(
                height: 53,
                child: ElevatedButton(
                  onPressed: () async {
                    final updated = await Navigator.push<_PlaceOrderStatementInvoice>(
                      context,
                      MaterialPageRoute(builder: (_) => _PlaceOrderPaymentScreen(invoice: invoice)),
                    );
                    if (updated != null) {
                      onUpdated(updated);
                      if (context.mounted) {
                        Navigator.pushReplacement(
                          context,
                          MaterialPageRoute(
                            builder: (_) => _PlaceOrderPaymentSuccessScreen(
                              invoice: updated,
                              amountPaid: invoice.balance - updated.balance,
                              paymentMethod: updated.paymentMethod ?? 'Cash',
                            ),
                          ),
                        );
                      }
                    }
                  },
                  style: ElevatedButton.styleFrom(backgroundColor: red, foregroundColor: Colors.white, elevation: 0, shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14))),
                  child: Text('Take payment for this invoice', style: font.copyWith(fontSize: 14, fontWeight: FontWeight.w800)),
                ),
              ),
            ],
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
              Expanded(child: Text('${item.name} × ${item.quantity}', style: font.copyWith(color: navy, fontSize: 12))),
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
  static const red = Color(0xFFB00041);
  static const navy = Color(0xFF1B2A4A);
  static const green = Color(0xFF176B3B);
  static const background = Color(0xFFFBF7F8);
  TextStyle get font => GoogleFonts.plusJakartaSans();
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
                style: OutlinedButton.styleFrom(foregroundColor: navy, side: const BorderSide(color: Color(0xFFECE3E6)), shape: const StadiumBorder()),
                child: Text('Fill full balance', style: font.copyWith(fontSize: 12)),
              ),
              Text('or type a part payment', style: font.copyWith(color: navy, fontSize: 11)),
            ]),
            const SizedBox(height: 13),
            Text('Method', style: font.copyWith(color: navy, fontSize: 13, fontWeight: FontWeight.w700)),
            const SizedBox(height: 8),
            Wrap(spacing: 8, runSpacing: 8, children: ['Cash', 'Card', 'Cheque', 'Bank transfer'].map((method) {
              final selected = _method == method;
              return ChoiceChip(
                label: Text(method),
                selected: selected,
                onSelected: (_) => setState(() => _method = method),
                showCheckmark: false,
                backgroundColor: Colors.white,
                selectedColor: const Color(0xFFB00041),
                side: BorderSide(color: selected ? const Color(0xFFB00041) : const Color(0xFFECE3E6)),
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
    enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(13), borderSide: const BorderSide(color: Color(0xFFECE3E6))),
    focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(13), borderSide: const BorderSide(color: Color(0xFFB00041))),
  );
}


class _PlaceOrderPaymentSuccessScreen extends StatelessWidget {
  const _PlaceOrderPaymentSuccessScreen({
    required this.invoice,
    required this.amountPaid,
    required this.paymentMethod,
  });

  final _PlaceOrderStatementInvoice invoice;
  final double amountPaid;
  final String paymentMethod;

  static const navy = Color(0xFF1B2A4A);
  static const red = Color(0xFFB00041);
  static const green = Color(0xFF176B3B);
  static const background = Color(0xFFFBF7F8);
  static const border = Color(0xFFECE3E6);
  TextStyle get font => GoogleFonts.plusJakartaSans();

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
                      Expanded(child: Text('${item.name} × ${item.quantity}', style: font.copyWith(color: navy, fontSize: 12))),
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
  });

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
  final int quantity;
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
    required this.storeName,
    required this.storeCode,
    required this.storeAddress,
    required this.storeDistance,
    required this.isAtStore,
    required this.entryFlow,
    this.verifyStoreLocation,
    required this.onCartChanged,
  });
  final List<_CartLine> lines;
  final String storeName;
  final String storeCode;
  final String storeAddress;
  final String storeDistance;

  // Temporary frontend flag. Backend GPS validation will set this based on
  // the user's current coordinates and the selected store coordinates.
  final bool isAtStore;
  final OrderEntryFlow entryFlow;
  final Future<bool> Function()? verifyStoreLocation;
  final ValueChanged<Map<String, int>> onCartChanged;

  @override
  State<_CartReviewScreen> createState() => _CartReviewScreenState();
}

class _CartReviewScreenState extends State<_CartReviewScreen> {
  static const burgundy = Color(0xFFB00041);
  static const red = Color(0xFFB00041);
  static const navy = Color(0xFF1B2A4A);
  static const pageBackground = Color(0xFFFBF7F8);
  static const border = Color(0xFFECE3E6);

  final TextEditingController _remarkController = TextEditingController();
  final TextEditingController _promoController = TextEditingController();
  late List<_CartLine> _cartLines;
  bool _promoApplied = false;
  String? _promoMessage;
  TextStyle get font => GoogleFonts.plusJakartaSans();

  double get subtotal =>
      _cartLines.fold(0, (sum, line) => sum + line.lineTotal);
  int get totalItems =>
      _cartLines.fold<int>(0, (sum, line) => sum + line.quantity);

  @override
  void initState() {
    super.initState();
    _cartLines = List<_CartLine>.from(widget.lines);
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
  }

  void _removeLine(_CartLine line) {
    setState(() {
      _cartLines.removeWhere(
        (item) => item.product.code == line.product.code,
      );
      _syncCart();
    });
  }
  double get discount => _promoApplied && subtotal >= 999 ? subtotal * .20 : 0;
  double get orderTotal => subtotal - discount;

  void _applyPromo() {
    final code = _promoController.text.trim().toUpperCase();
    setState(() {
      if (code == 'WELCOME20' && subtotal >= 999) {
        _promoApplied = true;
        _promoMessage = 'WELCOME20 applied — 20% discount added.';
      } else if (code == 'WELCOME20') {
        _promoApplied = false;
        _promoMessage = 'Add £${(999 - subtotal).toStringAsFixed(2)} more to use WELCOME20.';
      } else {
        _promoApplied = false;
        _promoMessage = 'Invalid promo code.';
      }
    });
  }

  Future<void> _placeOrder() async {
    if (_cartLines.isEmpty) return;

    // If the user's current location matches the selected store, skip the
    // On-site / Off-site popup and place the order directly as On-site.
    bool atSelectedStore = widget.isAtStore;
    if (widget.verifyStoreLocation != null) {
      try {
        atSelectedStore = await widget.verifyStoreLocation!();
      } catch (_) {
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Unable to verify GPS location. Please try again.', style: font),
            backgroundColor: burgundy,
          ),
        );
        return;
      }
      if (!mounted) return;
    }

    if (atSelectedStore) {
      _confirmOrder('onsite');
      return;
    }

    // Only show the order-type popup when the current location is away from
    // the selected store. This flag is a frontend placeholder until backend
    // GPS verification is connected.
    final orderType = await showModalBottomSheet<String>(
      context: context,
      backgroundColor: Colors.transparent,
      isScrollControlled: false,
      builder: (sheetContext) {
        Widget option({
          required IconData icon,
          required String title,
          required String subtitle,
          required String value,
          required Color color,
        }) {
          return Material(
            color: Colors.white,
            borderRadius: BorderRadius.circular(16),
            child: InkWell(
              borderRadius: BorderRadius.circular(16),
              onTap: () => Navigator.pop(sheetContext, value),
              child: Padding(
                padding: const EdgeInsets.all(15),
                child: Row(
                  children: [
                    Container(
                      width: 46,
                      height: 46,
                      decoration: BoxDecoration(
                        color: color.withValues(alpha: .10),
                        borderRadius: BorderRadius.circular(13),
                      ),
                      child: Icon(icon, color: color, size: 24),
                    ),
                    const SizedBox(width: 13),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(title, style: font.copyWith(
                            color: navy,
                            fontSize: 14,
                            fontWeight: FontWeight.w800,
                          )),
                          const SizedBox(height: 3),
                          Text(subtitle, style: font.copyWith(
                            color: const Color(0xFF625D66),
                            fontSize: 11.5,
                          )),
                        ],
                      ),
                    ),
                    Icon(Icons.chevron_right_rounded, color: color),
                  ],
                ),
              ),
            ),
          );
        }

        return SafeArea(
          top: false,
          child: Container(
            padding: const EdgeInsets.fromLTRB(18, 12, 18, 20),
            decoration: const BoxDecoration(
              color: pageBackground,
              borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Center(
                  child: Container(
                    width: 38,
                    height: 4,
                    decoration: BoxDecoration(
                      color: const Color(0xFFD8CDD1),
                      borderRadius: BorderRadius.circular(10),
                    ),
                  ),
                ),
                const SizedBox(height: 17),
                Text('Location Mismatch', style: font.copyWith(
                  color: navy,
                  fontSize: 18,
                  fontWeight: FontWeight.w800,
                )),
                const SizedBox(height: 5),
                Text(
                  'Your GPS location is away from ${widget.storeName}. Choose how you want to place this order.',
                  style: font.copyWith(
                    color: const Color(0xFF625D66),
                    fontSize: 12,
                  ),
                ),
                const SizedBox(height: 15),
                option(
                  icon: Icons.storefront_rounded,
                  title: 'On-site Order',
                  subtitle: 'Requires you to be physically at ${widget.storeName}.',
                  value: 'onsite',
                  color: const Color(0xFF176B3B),
                ),
                const SizedBox(height: 10),
                option(
                  icon: Icons.location_off_outlined,
                  title: 'Off-site Order',
                  subtitle: 'Place this order while you are away from this store.',
                  value: 'offsite',
                  color: const Color(0xFF315A9B),
                ),
                const SizedBox(height: 8),
                Center(
                  child: TextButton(
                    onPressed: () => Navigator.pop(sheetContext),
                    child: Text(
                      'Cancel',
                      style: font.copyWith(color: const Color(0xFF625D66)),
                    ),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );

    if (!mounted || orderType == null) return;

    // Location is currently known to be away from the selected store.
    // Therefore an On-site order cannot proceed until GPS validation passes.
    if (orderType == 'onsite') {
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(
            content: Text(
              'Your GPS location is away from ${widget.storeName}. Please visit the store to place an on-site order.',
              style: font,
            ),
            backgroundColor: burgundy,
            behavior: SnackBarBehavior.floating,
          ),
        );
      return;
    }

    _confirmOrder('offsite');
  }

  void _confirmOrder(String orderType) {
    final placedItems = totalItems;
    final placedTotal = orderTotal;

    widget.onCartChanged({});

    Navigator.of(context).pushReplacement(
      MaterialPageRoute(
        builder: (_) => _OrderPlacedScreen(
          itemCount: placedItems,
          orderTotal: placedTotal,
          orderType: orderType,
          entryFlow: widget.entryFlow,
        ),
      ),
    );
  }

  @override
  void dispose() {
    _remarkController.dispose();
    _promoController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: pageBackground,
      appBar: AppBar(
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
              widget.storeName,
              style: font.copyWith(
                color: Colors.white,
                fontSize: 17,
                fontWeight: FontWeight.w800,
              ),
            ),
            Text(
              [(widget.storeCode), widget.storeAddress, widget.storeDistance].where((v) => v.trim().isNotEmpty).join(' · '),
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
                  Color(0xFF315FC1),
                  Color(0xFF244A9D),
                  Color(0xFF1B2F68),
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
                Text(
                  'PROMO CODE',
                  style: font.copyWith(
                    color: Colors.white,
                    fontSize: compact ? 11 : 13,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                SizedBox(height: compact ? 7 : 10),
                Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: _promoController,
                        textCapitalization: TextCapitalization.characters,
                        style: font.copyWith(color: Colors.white, fontSize: 15),
                        decoration: InputDecoration(
                          hintText: 'e.g. SPRING10',
                          hintStyle: font.copyWith(
                            color: Colors.white.withValues(alpha: .75),
                            fontSize: 15,
                          ),
                          filled: true,
                          fillColor: Colors.white.withValues(alpha: .12),
                          contentPadding: EdgeInsets.symmetric(
                            horizontal: compact ? 11 : 15,
                            vertical: compact ? 11 : 15,
                          ),
                          enabledBorder: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(15),
                            borderSide: BorderSide(
                              color: Colors.white.withValues(alpha: .45),
                            ),
                          ),
                          focusedBorder: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(15),
                            borderSide: const BorderSide(
                              color: Colors.white,
                              width: 1.4,
                            ),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 10),
                    OutlinedButton(
                      onPressed: _applyPromo,
                      style: OutlinedButton.styleFrom(
                        foregroundColor: Colors.white,
                        side: BorderSide(
                          color: Colors.white.withValues(alpha: .75),
                        ),
                        padding: EdgeInsets.symmetric(
                          horizontal: compact ? 13 : 19,
                          vertical: compact ? 12 : 16,
                        ),
                        shape: const StadiumBorder(),
                      ),
                      child: Text(
                        'Apply',
                        style: font.copyWith(
                          color: Colors.white,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  ],
                ),
                if (_promoMessage != null) ...[
                  const SizedBox(height: 8),
                  Text(
                    _promoMessage!,
                    style: font.copyWith(
                      color: Colors.white,
                      fontSize: 11,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
                SizedBox(height: compact ? 17 : 25),
                Divider(color: Colors.white.withValues(alpha: .35)),
                SizedBox(height: compact ? 12 : 19),
                _summaryLine('Items', '$totalItems'),
                SizedBox(height: compact ? 8 : 13),
                _summaryLine('Subtotal', '£${subtotal.toStringAsFixed(2)}'),
                if (discount > 0) ...[
                  SizedBox(height: compact ? 8 : 12),
                  _summaryLine(
                    'WELCOME20 discount',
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
                            ? 'WELCOME20 discount applied: 20% off your order.'
                            : 'Add £${(999 - subtotal).clamp(0, 999).toStringAsFixed(2)} more to get 20% off all products (WELCOME20).',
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
                    onPressed: _cartLines.isEmpty ? null : _placeOrder,
                    icon: const Icon(Icons.send_rounded, color: navy),
                    label: Text(
                      'Place order',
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

  static const burgundy = Color(0xFFB00041);
  static const navy = Color(0xFF1B2A4A);
  static const red = Color(0xFFB00041);
  static const pageBackground = Color(0xFFFBF7F8);

  TextStyle get _font => GoogleFonts.plusJakartaSans();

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
      appBar: AppBar(
        backgroundColor: burgundy,
        foregroundColor: Colors.white,
        elevation: 0,
        automaticallyImplyLeading: false,
        toolbarHeight: 32,
        title: Text(
          storeName,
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
    required this.entryFlow,
  });

  final int itemCount;
  final double orderTotal;
  final String orderType;
  final OrderEntryFlow entryFlow;


  static const burgundy = Color(0xFFB00041);
  static const green = Color(0xFF176B3B);
  static const background = Color(0xFFFBF7F8);

  TextStyle get font => GoogleFonts.plusJakartaSans();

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
                border: Border.all(color: const Color(0xFFECE3E6)),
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

  Widget _successDetail(String label, String value) => Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(label,
              style: font.copyWith(fontSize: 12, color: Colors.black)),
          Text(value,
              style: font.copyWith(
                  fontSize: 12,
                  color: Colors.black,
                  fontWeight: FontWeight.w700)),
        ],
      );
}
