import 'package:zulekha_food_app_v2/common/app_colour.dart';
import 'package:zulekha_food_app_v2/common/app_font.dart';
import 'package:zulekha_food_app_v2/common/app_refresh.dart';
import 'package:zulekha_food_app_v2/common/am_bottom_nav.dart';

import 'dart:async';
import 'dart:ui' show PointerDeviceKind;
import 'dart:convert';
import 'package:http/http.dart' as http;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:geolocator/geolocator.dart';
import 'package:zulekha_food_app_v2/services/area_manager_customers_api.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';
import 'package:zulekha_food_app_v2/area_manager/areamanager_invoice.dart';
import 'package:zulekha_food_app_v2/services/order_api_service.dart';
import 'package:zulekha_food_app_v2/services/am_product_api.dart';
import 'package:zulekha_food_app_v2/services/token_storage.dart';
import 'package:zulekha_food_app_v2/services/am_account_statement_api.dart';


/// Reuses the same assigned-customer service as the Customers page.
class AreaManagerCustomerApi {
  static Future<List<Map<String, dynamic>>> fetchAll() async {
    if (!await Geolocator.isLocationServiceEnabled()) {
      throw Exception('Please enable GPS to load assigned customers.');
    }
    var permission = await Geolocator.checkPermission();
    if (permission == LocationPermission.denied) {
      permission = await Geolocator.requestPermission();
    }
    if (permission != LocationPermission.whileInUse &&
        permission != LocationPermission.always) {
      throw Exception('Location permission is required to load customers.');
    }
    final position = await Geolocator.getCurrentPosition(
      locationSettings: const LocationSettings(
        accuracy: LocationAccuracy.high,
        timeLimit: Duration(seconds: 20),
      ),
    );
    final rows = await AreaManagerCustomersApi.fetchCustomers(
      latitude: position.latitude,
      longitude: position.longitude,
    );
    return rows.where((row) {
      final id = int.tryParse('${row['customer_id'] ?? row['id'] ?? ''}');
      return id != null && id > 0 && customerName(row).trim().isNotEmpty;
    }).toList();
  }

  static int customerId(Map<String, dynamic> row) =>
      int.parse('${row['customer_id'] ?? row['id']}');
  static String customerName(Map<String, dynamic> row) =>
      (row['customer_name'] ?? row['name'] ?? '').toString();
  static String customerCode(Map<String, dynamic> row) =>
      (row['customer_code'] ?? row['code'] ?? row['customer_id'] ?? row['id']).toString();
  static String customerAddress(Map<String, dynamic> row) =>
      (row['address'] ?? row['address1'] ?? '').toString();
}

class ManagerStoreSelectionScreen extends StatefulWidget {
  const ManagerStoreSelectionScreen({
    super.key,
    this.loggedInStoreCode = 'ALN001',
    this.dashboardSelectedTab = 0,
    this.onDashboardTabTap,
    this.initialStoreName,
    this.initialStoreCode,
    this.initialCustomerId,
    this.initialStoreAddress,
    this.initialStoreDistance,
    this.initiallyCheckedIn = false,
    this.statementStoreName,
    this.statementStoreCode,
    this.entryFlow = OrderEntryFlow.dashboard,
    this.onReturnToCustomerPage,
  });

  final String loggedInStoreCode;
  final int dashboardSelectedTab;
  final ValueChanged<int>? onDashboardTabTap;
  final String? initialStoreName;
  final String? initialStoreCode;
  final int? initialCustomerId;
  final String? initialStoreAddress;
  final String? initialStoreDistance;
  final bool initiallyCheckedIn;

  /// Check-in store used only for statement/invoice context from CustomerPage.
  /// Null preserves the dashboard's original all-stores screens.
  final String? statementStoreName;
  final String? statementStoreCode;
  final OrderEntryFlow entryFlow;
  final VoidCallback? onReturnToCustomerPage;

  @override
  State<ManagerStoreSelectionScreen> createState() =>
      _ManagerStoreSelectionScreenState();
}

class _ManagerStoreSelectionScreenState
    extends State<ManagerStoreSelectionScreen> {
  static const burgundy = AppColors.primary;
  static const navy = AppColors.navy;
  static const background = AppColors.roseBackground;
  static const border = AppColors.border;
  static const green = Color(0xFF176B3B);
  static const muted = Color(0xFF625D66);

  TextStyle get font => AppFonts.jakarta();

  final TextEditingController _searchController = TextEditingController();
  List<_ManagerOrderStore> _stores = [];
  bool _storesLoading = true;
  String? _storesError;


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
  void initState() {
    super.initState();
    final code = widget.initialStoreCode?.trim();
    if (code != null && code.isNotEmpty) {
      _selectedStore = _ManagerOrderStore(
        id: widget.initialCustomerId ?? 0,
        name: widget.initialStoreName ?? 'Customer Store',
        code: code,
        address: widget.initialStoreAddress ?? '',
        distance: widget.initialStoreDistance ?? '',
      );
      _checkedIn = widget.initiallyCheckedIn;
      if (_checkedIn) _checkedInAt = DateTime.now();
    }

    _loadCustomerStores();
    // Dashboard entry keeps its original direct-to-catalogue behaviour.
    if (widget.entryFlow == OrderEntryFlow.dashboard) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        Navigator.of(context).pushReplacement(
          MaterialPageRoute<void>(
            builder: (_) => PlaceOrderScreen(
              entryFlow: OrderEntryFlow.dashboard,
              isAtStore: true,
              dashboardSelectedTab: widget.dashboardSelectedTab,
              onDashboardTabTap: widget.onDashboardTabTap,
            ),
          ),
        );
      });
    }
  }

  Future<void> _loadCustomerStores() async {
    try {
      final rows = await AreaManagerCustomerApi.fetchAll();
      final stores = rows.map((row) => _ManagerOrderStore(
        id: AreaManagerCustomerApi.customerId(row),
        name: AreaManagerCustomerApi.customerName(row),
        code: AreaManagerCustomerApi.customerCode(row),
        address: AreaManagerCustomerApi.customerAddress(row),
        distance: '',
      )).toList();
      if (!mounted) return;
      setState(() {
        _stores = stores;
        _storesLoading = false;
        _storesError = null;
        final code = widget.initialStoreCode?.trim().toUpperCase();
        if (_selectedStore == null && code != null && code.isNotEmpty) {
          for (final store in stores) {
            if (store.code.toUpperCase() == code) {
              _selectedStore = store;
              break;
            }
          }
        }
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _storesLoading = false;
        _storesError = error.toString().replaceFirst('Exception: ', '');
      });
    }
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _chooseStore() async {
    final chosen = await showDialog<_ManagerOrderStore>(
      context: context,
      barrierDismissible: true,
      builder: (dialogContext) {
        return StatefulBuilder(
          builder: (context, setDialogState) {
            final results = _filteredStores;

            return Dialog(
              backgroundColor: background,
              insetPadding: const EdgeInsets.symmetric(horizontal: 22, vertical: 24),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(22),
              ),
              child: SizedBox(
                height: MediaQuery.sizeOf(context).height * .68,
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(18, 18, 18, 14),
                  child: Column(
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              'SELECT CUSTOMER STORE',
                              style: font.copyWith(
                                color: navy,
                                fontSize: 13,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                          ),
                          IconButton(
                            tooltip: 'Close',
                            onPressed: () => Navigator.pop(dialogContext),
                            icon: const Icon(Icons.close_rounded, color: muted),
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      TextField(
                        controller: _searchController,
                        onChanged: (_) => setDialogState(() {}),
                        decoration: InputDecoration(
                          hintText: 'Search store name or code',
                          prefixIcon: const Icon(Icons.search, color: burgundy),
                          filled: true,
                          fillColor: Colors.white,
                          contentPadding: const EdgeInsets.symmetric(vertical: 13),
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(14),
                            borderSide: const BorderSide(color: border),
                          ),
                          enabledBorder: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(14),
                            borderSide: const BorderSide(color: border),
                          ),
                          focusedBorder: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(14),
                            borderSide: const BorderSide(color: burgundy),
                          ),
                        ),
                      ),
                      const SizedBox(height: 12),
                      Expanded(
                        child: _storesLoading
                          ? const Center(child: CircularProgressIndicator())
                          : _storesError != null
                            ? Center(child: Text(_storesError!, textAlign: TextAlign.center))
                            : results.isEmpty
                          ? Center(
                              child: Text(
                                'No stores found',
                                style: font.copyWith(color: muted),
                              ),
                            )
                          : ListView.separated(
                              itemCount: results.length,
                              separatorBuilder: (_, _) => const Divider(height: 1),
                              itemBuilder: (_, index) {
                                final store = results[index];
                                return ListTile(
                                  contentPadding: const EdgeInsets.symmetric(horizontal: 4),
                                  leading: const CircleAvatar(
                                    backgroundColor: Color(0xFFF7E8ED),
                                    child: Icon(Icons.storefront_rounded, color: burgundy),
                                  ),
                                  title: Text(
                                    store.name,
                                    style: font.copyWith(
                                      color: navy,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                  subtitle: Text(
                                    '${store.code} · ${store.address}',
                                    style: font.copyWith(color: muted, fontSize: 11),
                                  ),
                                  onTap: () => Navigator.pop(dialogContext, store),
                                );
                              },
                            ),
                      ),
                    ],
                  ),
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
        entryFlow: widget.entryFlow,
        onReturnToCustomerPage: widget.onReturnToCustomerPage,
        storeName: store.name,
        storeCode: store.code,
        customerId: store.id,
        initialStoreName: store.name,
        initialStoreCode: store.code,
        // initialCustomerId: store.id,
        initialStoreAddress: store.address,
        initialStoreDistance: store.distance,
        statementStoreName: widget.statementStoreName,
        statementStoreCode: widget.statementStoreCode,
        dashboardSelectedTab: widget.dashboardSelectedTab,
        onDashboardTabTap: widget.onDashboardTabTap,
        // This is only the current frontend login-store comparison.
        // Real GPS verification will be wired with the backend.
        isAtStore: store.code.toUpperCase() ==
            widget.loggedInStoreCode.toUpperCase(),
      ),
    ));
  }

  void _openStatement() {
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
      builder: (_) => PlaceOrderStatementDetailsScreen(
        storeName: store.name,
        storeCode: store.code,
                          customerId: store.id,
        showCartIcon: widget.entryFlow == OrderEntryFlow.customer,
        cartBadgeCount: _PlaceOrderScreenState.allStoreCartCount,
        onCartTap: _openCatalogue,
        dashboardSelectedTab: widget.dashboardSelectedTab,
        onDashboardTabTap: widget.onDashboardTabTap,
      ),
    ));
  }

  void _openInvoice() {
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
      builder: (_) => ManagerClientInvoicesScreen(
        initialStoreName: store.name,
        initialStoreCode: store.code,
        showCartIcon: widget.entryFlow == OrderEntryFlow.customer,
        cartBadgeCount: _PlaceOrderScreenState.allStoreCartCount,
        onCartTap: _openCatalogue,
        dashboardSelectedTab: widget.dashboardSelectedTab,
        onDashboardTabTap: widget.onDashboardTabTap,
      ),
    ));
  }

  @override
  Widget build(BuildContext context) {
    final selected = _selectedStore;
    return Scaffold(
      backgroundColor: background,
      appBar: AppBar(
        systemOverlayStyle: _orderStatusBarStyle,
        flexibleSpace: const _OrderStatusBarBackground(),
        backgroundColor: AppColors.header,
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
                      Expanded(
                        child: Text(
                          'Selected: ${selected.name} · ${selected.code}',
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: font.copyWith(
                            color: green,
                            fontSize: 11.5,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      TextButton(
                        onPressed: _chooseStore,
                        style: TextButton.styleFrom(
                          foregroundColor: burgundy,
                          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                          minimumSize: Size.zero,
                          tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                        ),
                        child: Text(
                          'Change',
                          style: font.copyWith(
                            color: burgundy,
                            fontSize: 11.5,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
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
                  color: navy,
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
    required this.id,
    required this.name,
    required this.code,
    required this.address,
    required this.distance,
  });
  final int id;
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
    this.customerId,
    this.initialStoreAddress,
    this.initialStoreDistance,
    this.statementStoreName,
    this.statementStoreCode,
    this.onPlanToVisitTap,
    this.onReturnToCustomerPage,
    this.dashboardSelectedTab = 0,
    this.onDashboardTabTap,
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
  final int? customerId;
  final String? initialStoreAddress;
  final String? initialStoreDistance;
  final String? statementStoreName;
  final String? statementStoreCode;
  final VoidCallback? onPlanToVisitTap;

  // Customer flow only: returns to the exact CustomerPage route that opened
  // this catalogue. Dashboard flow leaves this null and keeps its old behavior.
  final VoidCallback? onReturnToCustomerPage;
  final int dashboardSelectedTab;
  final ValueChanged<int>? onDashboardTabTap;

  String get effectiveStoreName => initialStoreName ?? storeName;
  String get effectiveStoreCode => initialStoreCode ?? storeCode;
  String get effectiveStoreAddress => initialStoreAddress ?? '';
  String get effectiveStoreDistance => initialStoreDistance ?? '';

  @override
  State<PlaceOrderScreen> createState() => _PlaceOrderScreenState();
}

class _OrderStoreOption {
  const _OrderStoreOption({
    required this.id,
    required this.name,
    required this.code,
    required this.address,
    required this.distance,
  });

  final int id;
  final String name;
  final String code;
  final String address;
  final String distance;
}

class _CustomerPickerDialog extends StatefulWidget {
  const _CustomerPickerDialog({
    required this.stores,
    required this.selectedStoreId,
  });

  final List<_OrderStoreOption> stores;
  final int? selectedStoreId;

  @override
  State<_CustomerPickerDialog> createState() => _CustomerPickerDialogState();
}

class _CustomerPickerDialogState extends State<_CustomerPickerDialog> {
  static const navy = AppColors.navy;
  static const pink = AppColors.primary;
  static const border = Color(0xFFDCE3EF);
  final TextEditingController _searchController = TextEditingController();

  TextStyle get font => AppFonts.jakarta();

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final query = _searchController.text.trim().toLowerCase();
    final filteredStores = widget.stores.where((store) =>
      store.name.toLowerCase().contains(query) ||
      store.code.toLowerCase().contains(query) ||
      store.address.toLowerCase().contains(query)
    ).toList();
    final availableHeight = MediaQuery.sizeOf(context).height;

    return Dialog(
      backgroundColor: Colors.white,
      insetPadding: const EdgeInsets.symmetric(horizontal: 18, vertical: 20),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(22)),
      child: SizedBox(
        width: double.maxFinite,
        height: (availableHeight * .70).clamp(280.0, 620.0),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 12),
          child: Column(
            children: [
              Row(
                children: [
                  Container(
                    width: 40,
                    height: 40,
                    decoration: BoxDecoration(
                      color: const Color(0xFFFCEAF0),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: const Icon(Icons.storefront_rounded, color: pink),
                  ),
                  const SizedBox(width: 11),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('Select customer', style: font.copyWith(
                          color: navy, fontSize: 16, fontWeight: FontWeight.w800,
                        )),
                        Text('${widget.stores.length} customers available',
                          style: font.copyWith(color: Colors.black54, fontSize: 11)),
                      ],
                    ),
                  ),
                  IconButton(
                    onPressed: () => Navigator.of(context).pop(),
                    icon: const Icon(Icons.close_rounded, color: navy),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              TextField(
                controller: _searchController,
                onChanged: (_) => setState(() {}),
                style: font.copyWith(color: navy, fontSize: 13),
                decoration: InputDecoration(
                  hintText: 'Search customer name, code or address',
                  hintStyle: font.copyWith(color: Colors.black45, fontSize: 12),
                  prefixIcon: const Icon(Icons.search_rounded, color: pink),
                  suffixIcon: _searchController.text.isEmpty ? null : IconButton(
                    onPressed: () {
                      _searchController.clear();
                      setState(() {});
                    },
                    icon: const Icon(Icons.close_rounded, size: 18),
                  ),
                  filled: true,
                  fillColor: const Color(0xFFF6F7FA),
                  contentPadding: const EdgeInsets.symmetric(vertical: 13),
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(14),
                    borderSide: const BorderSide(color: border),
                  ),
                  enabledBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(14),
                    borderSide: const BorderSide(color: border),
                  ),
                  focusedBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(14),
                    borderSide: const BorderSide(color: pink, width: 1.4),
                  ),
                ),
              ),
              const SizedBox(height: 10),
              Expanded(
                child: filteredStores.isEmpty
                  ? Center(child: Text('No customers found',
                      style: font.copyWith(color: Colors.black54, fontSize: 13)))
                  : ListView.separated(
                      keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
                      itemCount: filteredStores.length,
                      separatorBuilder: (_, _) => const SizedBox(height: 7),
                      itemBuilder: (context, index) {
                        final store = filteredStores[index];
                        final isSelected = widget.selectedStoreId == store.id;
                        return Material(
                          color: isSelected ? const Color(0xFFFFF0F4) : const Color(0xFFF8F9FC),
                          borderRadius: BorderRadius.circular(13),
                          child: InkWell(
                            borderRadius: BorderRadius.circular(13),
                            onTap: () => Navigator.of(context).pop(store),
                            child: Container(
                              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
                              decoration: BoxDecoration(
                                borderRadius: BorderRadius.circular(13),
                                border: Border.all(
                                  color: isSelected ? pink : const Color(0xFFE7EAF0),
                                  width: isSelected ? 1.5 : 1,
                                ),
                              ),
                              child: Row(children: [
                                Container(
                                  width: 38, height: 38,
                                  decoration: BoxDecoration(
                                    color: isSelected ? pink : const Color(0xFFE9EDF5),
                                    borderRadius: BorderRadius.circular(11),
                                  ),
                                  child: Icon(Icons.store_rounded,
                                    color: isSelected ? Colors.white : navy, size: 19),
                                ),
                                const SizedBox(width: 11),
                                Expanded(child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(store.name, maxLines: 2, overflow: TextOverflow.ellipsis,
                                      style: font.copyWith(color: navy, fontSize: 13,
                                        fontWeight: FontWeight.w700)),
                                    if (store.code.isNotEmpty) ...[
                                      const SizedBox(height: 3),
                                      Text(store.code, style: font.copyWith(
                                        color: Colors.black54, fontSize: 10.5,
                                        fontWeight: FontWeight.w500)),
                                    ],
                                  ],
                                )),
                                const SizedBox(width: 8),
                                Icon(isSelected ? Icons.check_circle_rounded : Icons.radio_button_unchecked_rounded,
                                  color: isSelected ? pink : Colors.black26, size: 21),
                              ]),
                            ),
                          ),
                        );
                      },
                    ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _PlaceOrderScreenState extends State<PlaceOrderScreen> {
  static const burgundy = AppColors.navy;
  static const red = AppColors.navy;
  static const navy = AppColors.navy;
  static const pink = AppColors.primary;
  static const pageBackground = Color(0xFFF5F7FB);
  static const border = Color(0xFFDCE3EF);
  TextStyle get font => AppFonts.jakarta();

  List<_OrderStoreOption> _availableStores = [];
  bool _customerStoresLoading = false;
  String? _customerStoresError;

  _OrderStoreOption? _selectedStore;

  // Keep an in-memory cart per customer store so navigating away from the
  // catalogue and opening it again restores the exact quantities.
  static final Map<String, Map<String, int>> _cartByStore = {};

  static int get allStoreCartCount => _cartByStore.values.fold<int>(
        0,
        (total, storeCart) => total +
            storeCart.values.fold<int>(0, (sum, qty) => sum + qty),
      );

  String get _selectedStoreName => _selectedStore?.name ?? 'Select a store';
  String get _selectedStoreCode => _selectedStore?.code ?? '';
  String get _selectedStoreAddress => _selectedStore?.address ?? '';
  String get _selectedStoreDistance => _selectedStore?.distance ?? '';

  final search = TextEditingController();
  String category = 'All';
  bool useGridView = true;
  final bool _showInCartOnly = false;
  final Map<String, int> quantities = {};
  final Map<String, TextEditingController> _quantityControllers = {};



  List<_OrderProduct> products = [];
  bool _productsLoading = true;
  bool _hasMoreProducts = true;
  String? _productsError;
  int _totalProductCount = 0;
  int _currentProductPage = 1;
  int _lastProductPage = 1;
  static const int _cataloguePageSize = 15;

  int get _filteredProductCount => visibleProducts.length;
  List<_OrderProduct> get paginatedProducts {
    final start = (_currentProductPage - 1) * _cataloguePageSize;
    if (start >= _filteredProductCount) return [];
    final end = (start + _cataloguePageSize).clamp(0, _filteredProductCount).toInt();
    return visibleProducts.sublist(start, end);
  }

  void _syncCataloguePagination() {
    _lastProductPage = (_filteredProductCount / _cataloguePageSize).ceil().clamp(1, 999999).toInt();
    _currentProductPage = 1;
    _hasMoreProducts = _currentProductPage < _lastProductPage;
  }

  String _shortCodeForCategory(String value) {
    final category = value.toLowerCase();
    if (category.contains('kebab')) return 'KEB';
    if (category.contains('dumpling')) return 'DUM';
    if (category.contains('chicken')) return 'CHK';
    if (category.contains('samosa') || category.contains('roll')) return 'SMR';
    return 'PRD';
  }

  String _stringValue(dynamic value, [String fallback = '']) {
    if (value == null) return fallback;
    return value.toString();
  }

  double _priceValue(dynamic value) {
    if (value is num) return value.toDouble();
    return double.tryParse(value?.toString().replaceAll(',', '') ?? '') ?? 0;
  }

  List<_OrderProduct> _mapApiProducts(List<Map<String, dynamic>> rows) {
    return rows.map((item) {
      final name = _stringValue(item['product_name'] ?? item['name'], 'Unnamed product');
      final code = _stringValue(item['product_code'] ?? item['code'] ?? item['id']);
      final rawCategory = _stringValue(item['category'] ?? item['category_name'], 'Other');
      final image = _stringValue(item['image'] ?? item['image_url']);
      return _OrderProduct(
        name,
        code,
        rawCategory,
        _priceValue(item['standard_price'] ?? item['price']),
        _shortCodeForCategory(rawCategory),
        image.startsWith('http://') || image.startsWith('https://') ? image : '',
      );
    }).where((product) => product.code.isNotEmpty).toList();
  }

  bool _productRequestActive = false;

  Future<void> _loadProducts({bool refresh = false}) async {
    if (_productRequestActive || !mounted) return;
    _productRequestActive = true;
    setState(() {
      _productsLoading = true;
      _productsError = null;
    });

    try {
      // Fetch every API page on the first load. The API is paginated, so
      // loading only page 1 hides categories/products that exist on later pages.
      final allProducts = <_OrderProduct>[];
      final seenCodes = <String>{};
      var page = 1;
      var hasMore = true;

      while (hasMore) {
        final result = await ProductApiService.fetchPage(page);
        if (!mounted) return;

        for (final product in _mapApiProducts(result.products)) {
          if (!product.price.isFinite || product.price <= 0) continue;
          if (seenCodes.add(product.code.trim().toUpperCase())) {
            allProducts.add(product);
          }
        }

        // API pagination is authoritative via lastPage; some responses report
        // hasMore=false too early, so do not stop until every page is fetched.
        hasMore = result.currentPage < result.lastPage;
        page = result.currentPage + 1;


      }

      if (!mounted) return;
      setState(() {
        products = allProducts;
        if (!categories.contains(category)) category = 'All';
        _totalProductCount = allProducts.length;
        _productsLoading = false;
        _syncCataloguePagination();
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _productsLoading = false;
        if (products.isEmpty) {
          _productsError = error.toString().replaceFirst('Exception: ', '');
        }
      });
    } finally {
      _productRequestActive = false;
    }
  }

  void _loadNextProducts() {
    if (_currentProductPage >= _lastProductPage) return;
    setState(() {
      _currentProductPage++;
      _hasMoreProducts = _currentProductPage < _lastProductPage;
    });
  }

  void _loadPreviousProducts() {
    if (_currentProductPage <= 1) return;
    setState(() {
      _currentProductPage--;
      _hasMoreProducts = _currentProductPage < _lastProductPage;
    });
  }

  // Global badge count: keep showing every quantity added across all stores
  // while the manager moves between catalogue pages/searches/stores.
  int get cartCount => _cartByStore.values.fold<int>(
        0,
        (total, storeCart) => total +
            storeCart.values.fold<int>(0, (sum, qty) => sum + qty),
      );

  // Badge count belongs only to the currently selected customer.
  // Ignore zero/negative values so an empty cart never displays a number.
  int get _currentStoreCartCount => quantities.values
      .where((qty) => qty > 0)
      .fold<int>(0, (sum, qty) => sum + qty);
  double get cartTotal => products.fold(0, (sum, p) => sum + p.price * (quantities[p.code] ?? 0));
  // Categories are derived only from the products returned by the API.
  // No category names are maintained in the Flutter code.
  int categoryCount(String name) {
    if (name.trim().toLowerCase() == 'all') {
      return products.length;
    }

    final key = name.trim().toLowerCase();
    return products.where(
      (product) => product.category.trim().toLowerCase() == key,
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
                  selectedColor: pink,
                  leading: Icon(selected ? Icons.check_circle : Icons.radio_button_unchecked,
                    color: selected ? pink : navy),
                  title: Text(item == 'All' ? 'All Products' : item,
                    style: font.copyWith(color: selected ? pink : navy,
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
              color: pink, fontWeight: FontWeight.w700))),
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
                        color: category == item ? pink : navy,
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

  List<_OrderProduct> get visibleProducts {
    final q = search.text.trim().toLowerCase();
    final selectedCategory = category.trim().toLowerCase();
    return products.where((p) {
      final productCategory = p.category.trim().toLowerCase();
      final matchesCategory = selectedCategory == 'all' ||
          productCategory == selectedCategory;
      final matchesCart = !_showInCartOnly || (quantities[p.code] ?? 0) > 0;
      return matchesCategory && matchesCart &&
          (q.isEmpty ||
              p.name.toLowerCase().contains(q) ||
              p.code.toLowerCase().contains(q));
    }).toList();
  }

  @override
  void initState() {
    super.initState();
    _loadProducts();
    if (widget.entryFlow == OrderEntryFlow.dashboard) {
      _loadCustomerOptions();
    }
    // Dashboard flow starts with an empty store selector. Customer flow
    // keeps the store that was selected on the Customers page.
    if (widget.entryFlow == OrderEntryFlow.customer) {
      final requestedCode = widget.effectiveStoreCode.toUpperCase();
      // Never silently fall back to Al-Noor for an unknown store code.
      // Keep the name/code passed by Plan My Day so its cart remains isolated.
      _selectedStore = _availableStores.firstWhere(
        (store) => store.code.toUpperCase() == requestedCode,
        orElse: () => _OrderStoreOption(
          id: widget.customerId ?? 0,
          name: widget.effectiveStoreName,
          code: widget.effectiveStoreCode,
          address: widget.effectiveStoreAddress,
          distance: widget.effectiveStoreDistance,
        ),
      );
      _restoreCartForSelectedStore();
    }
    // The app-wide badge must refresh when this screen is opened again.
    // Cart contents are held in the static store map for this app session.
  }

  Future<void> _loadCustomerOptions() async {
    if (mounted) {
      setState(() {
      _customerStoresLoading = true;
      _customerStoresError = null;
    });
    }
    try {
      final rows = await AreaManagerCustomerApi.fetchAll();
      final stores = rows.map((row) => _OrderStoreOption(
        id: AreaManagerCustomerApi.customerId(row),
        name: AreaManagerCustomerApi.customerName(row),
        code: AreaManagerCustomerApi.customerCode(row),
        address: AreaManagerCustomerApi.customerAddress(row),
        distance: '',
      )).toList();
      if (!mounted) return;
      setState(() {
        _availableStores = stores;
        _customerStoresLoading = false;
        _customerStoresError = null;
        final requestedId = widget.customerId;
        if (_selectedStore == null && requestedId != null) {
          for (final store in stores) {
            if (store.id == requestedId) {
              _selectedStore = store;
              break;
            }
          }
        }
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _customerStoresLoading = false;
        _customerStoresError = error.toString().replaceFirst('Exception: ', '');
      });
    }
  }

  Future<void> _showCustomerPicker() async {
    if (_customerStoresLoading || _availableStores.isEmpty) return;

    final selected = await showDialog<_OrderStoreOption>(
      context: context,
      barrierDismissible: true,
      builder: (_) => _CustomerPickerDialog(
        stores: _availableStores,
        selectedStoreId: _selectedStore?.id,
      ),
    );

    if (selected == null || !mounted) return;
    setState(() {
      _selectedStore = selected;
      // Keep each customer's cart separate when changing the selected store.
      _restoreCartForSelectedStore();
    });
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

  String _cartKey(String storeCode) => storeCode.trim().toUpperCase();

  void _saveCartForSelectedStore() {
    final code = _selectedStoreCode;
    if (code.isEmpty) return;
    final key = _cartKey(code);
    if (quantities.isEmpty) {
      _cartByStore.remove(key);
    } else {
      _cartByStore[key] = Map<String, int>.from(quantities);
    }
  }

  void _restoreCartForSelectedStore() {
    quantities
      ..clear()
      ..addAll(_cartByStore[_cartKey(_selectedStoreCode)] ?? const <String, int>{});
    for (final entry in _quantityControllers.entries) {
      final value = quantities[entry.key] ?? 0;
      entry.value.value = TextEditingValue(
        text: '$value',
        selection: TextSelection.collapsed(offset: '$value'.length),
      );
    }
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
      _saveCartForSelectedStore();
    });
  }

  void changeQty(_OrderProduct p, int delta) {
    setState(() {
      final next = ((quantities[p.code] ?? 0) + delta).clamp(0, 999);
      if (next == 0) {
        quantities.remove(p.code);
      } else {
        quantities[p.code] = next;
      }
      final controller = _quantityControllers[p.code];
      if (controller != null) {
        controller.value = TextEditingValue(
          text: '$next',
          selection: TextSelection.collapsed(offset: '$next'.length),
        );
      }
      _saveCartForSelectedStore();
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
      // Keep the catalogue header inside the page scroll so it moves away
      // together with the customer selector, filters and product list.
      body: _OrderStatusBarArea(
        bottom: false,
        child: Stack(
          children: [
            ScrollConfiguration(
              behavior: ScrollConfiguration.of(context).copyWith(overscroll: false),
              child: AppRefresh(
                color: pink,
                onRefresh: () => _loadProducts(refresh: true),
                child: SingleChildScrollView(
                  physics: const AlwaysScrollableScrollPhysics(parent: ClampingScrollPhysics()),
                  child: Column(children: [
                Container(
                  width: double.infinity,
                  height: 91,
                  color: AppColors.header,
                  child: Row(
                    children: [
                      SizedBox(
                        width: 56,
                        child: IconButton(
                          icon: const Icon(Icons.arrow_back_rounded, color: Colors.white),
                          onPressed: () => Navigator.pop(context),
                        ),
                      ),
                      Expanded(
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text('PRODUCT CATALOGUE', style: font.copyWith(fontSize: 11, fontWeight: FontWeight.w800, letterSpacing: .7, color: Colors.white)),
                            Text(_selectedStoreName, style: font.copyWith(fontSize: 18, fontWeight: FontWeight.w800, color: Colors.white)),
                            Text(
                              _selectedStoreCode.isEmpty
                                  ? 'Choose a customer store to view products'
                                  : 'Customer: $_selectedStoreName · $_selectedStoreCode',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: font.copyWith(fontSize: 11, color: Colors.white),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
          if (widget.entryFlow == OrderEntryFlow.dashboard)
            Padding(
              padding: const EdgeInsets.fromLTRB(18, 12, 18, 2),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'SELECT CUSTOMER STORE',
                    style: font.copyWith(
                      color: navy,
                      fontSize: 11,
                      fontWeight: FontWeight.w800,
                      letterSpacing: .35,
                    ),
                  ),
                  const SizedBox(height: 7),
                  InkWell(
                    onTap: _customerStoresLoading || _customerStoresError != null
                        ? null
                        : _showCustomerPicker,
                    borderRadius: BorderRadius.circular(14),
                    child: Container(
                      width: double.infinity,
                      constraints: const BoxConstraints(minHeight: 58),
                      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                      decoration: BoxDecoration(
                        color: _selectedStore == null ? Colors.white : const Color(0xFFFFF0F4),
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(
                          color: _selectedStore == null ? border : pink,
                          width: _selectedStore == null ? 1 : 1.5,
                        ),
                      ),
                      child: Row(
                        children: [
                          Icon(
                            Icons.storefront_outlined,
                            color: _selectedStore == null ? burgundy : pink,
                          ),
                          const SizedBox(width: 11),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                Text(
                                  _selectedStore?.name ?? 'Select customer store',
                                  maxLines: 2,
                                  overflow: TextOverflow.ellipsis,
                                  style: font.copyWith(
                                    color: navy,
                                    fontSize: 13,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                                if (_selectedStore != null && _selectedStoreCode.isNotEmpty)
                                  Text(
                                    _selectedStoreCode,
                                    style: font.copyWith(color: Colors.black54, fontSize: 10.5),
                                  ),
                              ],
                            ),
                          ),
                          const SizedBox(width: 8),
                          Icon(
                            Icons.keyboard_arrow_down_rounded,
                            color: _selectedStore == null ? navy : pink,
                          ),
                        ],
                      ),
                    ),
                  ),
                  if (_customerStoresLoading)
                    const Padding(
                      padding: EdgeInsets.only(top: 8),
                      child: LinearProgressIndicator(minHeight: 2),
                    ),
                  if (_customerStoresError != null)
                    Padding(
                      padding: const EdgeInsets.only(top: 7),
                      child: Row(children: [
                        Expanded(child: Text(_customerStoresError!, style: font.copyWith(color: Colors.red, fontSize: 11))),
                        TextButton(onPressed: _loadCustomerOptions, child: const Text('Retry')),
                      ]),
                    ),
                ],
              ),
            ),
          Padding(
            padding: const EdgeInsets.fromLTRB(18, 10, 18, 5),
            child: Row(
              children: [
                Expanded(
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
                        _selectedStore == null
                            ? '${_totalProductCount > 0 ? _totalProductCount : products.length} products available'
                            : '${visibleProducts.length} products for ${_selectedStore!.name}',
                        style: font.copyWith(
                          color: Colors.black,
                          fontSize: 13,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                _catalogueActionIcon(
                  icon: Icons.receipt_long_outlined,
                  tooltip: 'Invoice',
                  onTap: () {
                    final store = _selectedStore;
                    if (store == null) {
                      message('Please select a customer store first.');
                      return;
                    }
                    Navigator.of(context).push(
                      MaterialPageRoute<void>(
                        builder: (_) => ManagerClientInvoicesScreen(
                          initialStoreName: store.name,
                          initialStoreCode: store.code,
                          showCartIcon: true,
                          cartBadgeCount: _currentStoreCartCount,
                          onCartTap: _openCatalogueFromLinkedPage,
                          dashboardSelectedTab: widget.dashboardSelectedTab,
                          onDashboardTabTap: widget.onDashboardTabTap,
                        ),
                      ),
                    );
                  },
                ),
                const SizedBox(width: 7),
                _catalogueActionIcon(
                  icon: Icons.description_outlined,
                  tooltip: 'Statement',
                  onTap: () {
                    final store = _selectedStore;
                    if (store == null) {
                      message('Please select a customer store first.');
                      return;
                    }
                    Navigator.of(context).push(
                      MaterialPageRoute<void>(
                        builder: (_) => PlaceOrderStatementDetailsScreen(
                          storeName: store.name,
                          storeCode: store.code,
                          customerId: store.id,
                          showCartIcon: true,
                          cartBadgeCount: _currentStoreCartCount,
                          onCartTap: _openCatalogueFromLinkedPage,
                          dashboardSelectedTab: widget.dashboardSelectedTab,
                          onDashboardTabTap: widget.onDashboardTabTap,
                        ),
                      ),
                    );
                  },
                ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(18, 8, 18, 8),
            child: TextField(
              controller: search,
              onChanged: (_) => setState(() { _syncCataloguePagination(); }),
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
          Padding(
            padding: const EdgeInsets.fromLTRB(18, 2, 18, 7),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.end,
              children: [
                _catalogueViewButton(Icons.grid_view_rounded, useGridView,
                    () => setState(() => useGridView = true)),
                const SizedBox(width: 5),
                _catalogueViewButton(Icons.view_list_rounded, !useGridView,
                    () => setState(() => useGridView = false)),
              ],
            ),
          ),
          _buildCategoryStrip(),
          Padding(
            padding: const EdgeInsets.fromLTRB(18, 4, 18, 4),
            child: Align(alignment: Alignment.centerLeft,
              child: Text(category == 'All' ? 'All Products' : category,
                style: font.copyWith(color: navy, fontWeight: FontWeight.w600))),
          ),
          if (_productsLoading && products.isEmpty)
            _catalogueSkeleton()
          else if (_productsError != null)
            Padding(
              padding: const EdgeInsets.fromLTRB(18, 24, 18, 24),
              child: Column(
                children: [
                  Text(_productsError!, textAlign: TextAlign.center,
                    style: font.copyWith(color: Colors.red)),
                  const SizedBox(height: 10),
                  OutlinedButton.icon(
                    onPressed: _loadProducts,
                    icon: const Icon(Icons.refresh),
                    label: const Text('Retry'),
                  ),
                ],
              ),
            )
          else if (paginatedProducts.isEmpty)
            Padding(
              padding: const EdgeInsets.fromLTRB(18, 24, 18, 24),
              child: Center(child: Text(
                products.isEmpty ? 'No active products available' : 'No products found',
                style: font.copyWith(color: Colors.black),
              )),
            )
          else if (useGridView)
            Padding(
              padding: const EdgeInsets.fromLTRB(18, 8, 18, 24),
              child: GridView.builder(
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                itemCount: paginatedProducts.length,
                gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                  crossAxisCount: 2,
                  crossAxisSpacing: 11,
                  mainAxisSpacing: 11,
                  childAspectRatio: .69,
                ),
                itemBuilder: (_, i) => productGridCard(paginatedProducts[i]),
              ),
            )
          else
            ListView.separated(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              padding: const EdgeInsets.fromLTRB(18, 8, 18, 24),
              itemCount: paginatedProducts.length,
              separatorBuilder: (_, _) => const SizedBox(height: 11),
              itemBuilder: (_, i) => productCard(paginatedProducts[i]),
            ),
          if (products.isNotEmpty)
            Padding(
              padding: const EdgeInsets.fromLTRB(18, 8, 18, 24),
              child: Column(
                children: [
                  Text(
                    'Page $_currentProductPage of $_lastProductPage',
                    style: font.copyWith(color: Colors.black54, fontSize: 12),
                  ),
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      Expanded(
                        child: OutlinedButton(
                          onPressed: _currentProductPage > 1 ? _loadPreviousProducts : null,
                          child: const Text('Previous'),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: ElevatedButton(
                          onPressed: _currentProductPage < _lastProductPage ? _loadNextProducts : null,
                          style: ElevatedButton.styleFrom(
                            backgroundColor: burgundy,
                            foregroundColor: Colors.white,
                          ),
                          child: const Text('Next'),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  Text(
                    'Showing ${paginatedProducts.length} of $_filteredProductCount products',
                    style: font.copyWith(color: Colors.black54, fontSize: 12),
                  ),
                ],
              ),
            ),
              ]),
            ),
            ),
            ),
          ],
        ),
      ),
      bottomNavigationBar: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          SafeArea(
            top: false,
            bottom: false,
            child: Container(
              padding: const EdgeInsets.fromLTRB(18, 9, 18, 10),
              decoration: const BoxDecoration(
                color: Colors.white,
                border: Border(top: BorderSide(color: border)),
              ),
              child: Row(
                children: [
                  Expanded(
                    child: SizedBox(
                height: 50,
                width: double.infinity,
                child: ElevatedButton(
                  onPressed: _currentStoreCartCount == 0 ? null : openCart,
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
                    'Review cart ($_currentStoreCartCount) · £${cartTotal.toStringAsFixed(2)}',
                    style: font.copyWith(fontSize: 13, fontWeight: FontWeight.w800),
                    textAlign: TextAlign.center,
                  ),
                ),
              ),
                  ),
                  const SizedBox(width: 12),
                  _reviewCartIcon(),
                ],
              ),
            ),
          ),
          _dashboardBottomNavigation(),
        ],
      ),
    );
  }

  Widget _reviewCartIcon() {
    final count = _currentStoreCartCount;
    return SizedBox(
      width: 62,
      height: 62,
      child: Stack(
        alignment: Alignment.center,
        children: [
          Material(
            color: pink,
            elevation: 4,
            shape: const CircleBorder(),
            child: InkWell(
              customBorder: const CircleBorder(),
              onTap: openCart,
              child: const SizedBox(
                width: 54,
                height: 54,
                child: Icon(Icons.shopping_cart_checkout_rounded,
                    color: Colors.white, size: 27),
              ),
            ),
          ),
          if (count > 0)
            Positioned(
              top: 0,
              right: 0,
              child: IgnorePointer(
                child: Container(
                  constraints: const BoxConstraints(minWidth: 21, minHeight: 21),
                  padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 3),
                  decoration: BoxDecoration(
                    color: const Color(0xFFFFC533),
                    borderRadius: BorderRadius.circular(20),
                  ),
                  alignment: Alignment.center,
                  child: Text(count > 99 ? '99+' : '$count',
                    style: font.copyWith(color: navy, fontSize: 10,
                        fontWeight: FontWeight.w800)),
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget _catalogueActionIcon({
    required IconData icon,
    required String tooltip,
    required VoidCallback onTap,
    int badgeCount = 0,
    bool showCartIndicator = false,
  }) {
    return Tooltip(
      message: tooltip,
      child: Material(
        color: const Color(0xFFE8EEF8),
        shape: const CircleBorder(),
        child: InkWell(
          onTap: onTap,
          customBorder: const CircleBorder(),
          child: Container(
            width: 39,
            height: 39,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: const Color(0xFFE8EEF8),
              border: Border.all(color: const Color(0xFFD8E1EF)),
            ),
            child: Stack(
              clipBehavior: Clip.none,
              alignment: Alignment.center,
              children: [
                Icon(icon, color: const Color(0xFF172B4D), size: 20),
                if (showCartIndicator)
                  Positioned(
                  right: -5,
                  top: -5,
                  child: badgeCount > 0
                      ? Container(
                          constraints: const BoxConstraints(
                            minWidth: 17,
                            minHeight: 17,
                          ),
                          padding: const EdgeInsets.symmetric(
                            horizontal: 4,
                            vertical: 1,
                          ),
                          decoration: const BoxDecoration(
                            color: Color(0xFFFFC533),
                            shape: BoxShape.circle,
                          ),
                          alignment: Alignment.center,
                          child: Text(
                            badgeCount > 99 ? '99+' : '$badgeCount',
                            style: font.copyWith(
                              color: navy,
                              fontSize: 9,
                              fontWeight: FontWeight.w900,
                            ),
                          ),
                        )
                      : Container(
                          width: 10,
                          height: 10,
                          decoration: const BoxDecoration(
                            color: Color(0xFFFFC533),
                            shape: BoxShape.circle,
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

  Widget _dashboardBottomNavigation() => AreaManagerBottomNav(currentIndex: widget.dashboardSelectedTab, onTap: widget.onDashboardTabTap);

  // ignore: unused_element
  Widget _catalogueModeButton({required String label, required bool selected, required int count, required VoidCallback onTap}) {
    return Expanded(
      child: Material(
        color: selected ? burgundy : Colors.white,
        borderRadius: BorderRadius.circular(20),
        child: InkWell(
          borderRadius: BorderRadius.circular(20), onTap: onTap,
          child: Container(
            height: 35,
            alignment: Alignment.center,
            decoration: BoxDecoration(borderRadius: BorderRadius.circular(20), border: Border.all(color: selected ? burgundy : border)),
            child: Text('$label  $count', maxLines: 1, overflow: TextOverflow.ellipsis,
              style: font.copyWith(color: selected ? Colors.white : navy, fontSize: 11.5, fontWeight: FontWeight.w700)),
          ),
        ),
      ),
    );
  }

  Widget _catalogueViewButton(IconData icon, bool selected, VoidCallback onTap) {
    return Material(
      color: selected ? burgundy : Colors.white,
      borderRadius: BorderRadius.circular(9),
      child: InkWell(onTap: onTap, borderRadius: BorderRadius.circular(9),
        child: Container(width: 34, height: 35, alignment: Alignment.center,
          decoration: BoxDecoration(borderRadius: BorderRadius.circular(9), border: Border.all(color: selected ? burgundy : border)),
          child: Icon(icon, size: 18, color: selected ? Colors.white : navy)),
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
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
            ClipRRect(borderRadius: BorderRadius.circular(12), child: SizedBox(height: 175, width: double.infinity,
              child: p.imageUrl.isEmpty
                ? Container(color: pink, alignment: Alignment.center, child: Text(p.shortCode, style: font.copyWith(color: Colors.white, fontWeight: FontWeight.w800, fontSize: 22)))
                : Image.network(p.imageUrl, fit: BoxFit.contain, errorBuilder: (_, _, _) => Container(color: pink, alignment: Alignment.center, child: Text(p.shortCode, style: font.copyWith(color: Colors.white, fontWeight: FontWeight.w800)))))),
            const SizedBox(height: 13),
            Text(p.name, style: font.copyWith(fontSize: 17, fontWeight: FontWeight.w800, color: navy)),
            const SizedBox(height: 7),
            _detailLine('Product code', p.code),
            _detailLine('Category', p.category),
            _detailLine('Price', '£${p.price.toStringAsFixed(2)}'),
            _detailLine('Quantity in cart', '${quantities[p.code] ?? 0}'),
            const SizedBox(height: 13),
            SizedBox(width: double.infinity, child: ElevatedButton(
              style: ElevatedButton.styleFrom(backgroundColor: burgundy, foregroundColor: Colors.white),
              onPressed: () => Navigator.pop(dialogContext), child: const Text('Close'))),
          ]),
        ),
      ),
    );
  }

  Widget _detailLine(String label, String value) => Padding(
    padding: const EdgeInsets.only(top: 5),
    child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
      SizedBox(width: 112, child: Text(label, style: font.copyWith(color: Colors.black54, fontSize: 12))),
      Expanded(child: Text(value, style: font.copyWith(color: navy, fontSize: 12, fontWeight: FontWeight.w700))),
    ]),
  );

  Widget productGridCard(_OrderProduct p) {
    final qty = quantities[p.code] ?? 0;
    final tagColor = pink;
    return Container(
      padding: const EdgeInsets.all(9),
      decoration: BoxDecoration(color: Colors.white, border: Border.all(color: border), borderRadius: BorderRadius.circular(15)),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Expanded(child: Stack(children: [
          Positioned.fill(child: InkWell(onTap: () => _showProductDetails(p), borderRadius: BorderRadius.circular(11),
            child: ClipRRect(borderRadius: BorderRadius.circular(11), child: p.imageUrl.isEmpty
              ? Container(color: tagColor, alignment: Alignment.center, child: Text(p.shortCode, style: font.copyWith(color: Colors.white, fontWeight: FontWeight.w800, fontSize: 18)))
              : Image.network(p.imageUrl, fit: BoxFit.cover, errorBuilder: (_, _, _) => Container(color: tagColor, alignment: Alignment.center, child: Text(p.shortCode, style: font.copyWith(color: Colors.white, fontWeight: FontWeight.w800))))))),
        ])),
        const SizedBox(height: 7),
        Text(p.name, maxLines: 2, overflow: TextOverflow.ellipsis, style: font.copyWith(color: navy, fontSize: 11.5, fontWeight: FontWeight.w800, height: 1.2)),
        Text('${p.code} · ${p.category}', maxLines: 1, overflow: TextOverflow.ellipsis, style: font.copyWith(color: const Color(0xFF4B5563), fontSize: 9, fontWeight: FontWeight.w500)),
        const SizedBox(height: 3),
        Row(children: [
          Expanded(child: Text('£${p.price.toStringAsFixed(2)}', style: font.copyWith(color: red, fontSize: 13, fontWeight: FontWeight.w800))),
          TextButton(onPressed: () => _showProductDetails(p), style: TextButton.styleFrom(padding: EdgeInsets.zero, minimumSize: const Size(0, 25), tapTargetSize: MaterialTapTargetSize.shrinkWrap), child: Text('View details', style: font.copyWith(color: burgundy, fontSize: 9.5, fontWeight: FontWeight.w700))),
        ]),
        Row(children: [
          quantityButton(Icons.remove, qty > 0, () => changeQty(p, -1), true),
          Expanded(child: Container(height: 32, alignment: Alignment.center, decoration: const BoxDecoration(border: Border.symmetric(horizontal: BorderSide(color: border))), child: Text('$qty', style: font.copyWith(color: navy, fontSize: 12, fontWeight: FontWeight.w800)))),
          quantityButton(Icons.add, true, () => changeQty(p, 1), false),
        ]),
      ]),
    );
  }

  Widget productCard(_OrderProduct p) {
    final qty = quantities[p.code] ?? 0;
    const tagColor = pink;
    return Container(
      constraints: const BoxConstraints(minHeight: 126),
      padding: const EdgeInsets.all(11),
      decoration: BoxDecoration(color: Colors.white, border: Border.all(color: border), borderRadius: BorderRadius.circular(17)),
      child: Row(children: [
        ClipRRect(
          borderRadius: BorderRadius.circular(13),
          child: SizedBox(
            width: 82, height: 92,
            child: p.imageUrl.isEmpty
                ? Container(
                    color: tagColor,
                    alignment: Alignment.center,
                    child: Text(p.shortCode, style: font.copyWith(
                      color: Colors.white, fontWeight: FontWeight.w800)),
                  )
                : Image.network(p.imageUrl, fit: BoxFit.cover,
                    loadingBuilder: (_, child, progress) => progress == null ? child : Container(
                      color: const Color(0xFFF0ECEE), alignment: Alignment.center,
                      child: const SizedBox(width: 20, height: 20,
                        child: CircularProgressIndicator(strokeWidth: 2, color: burgundy))),
                    errorBuilder: (_, _, _) => Container(
                      color: tagColor, alignment: Alignment.center,
                      child: Text(p.shortCode, style: font.copyWith(
                        color: Colors.white, fontWeight: FontWeight.w800))),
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
            Container(
              width: 52,
              height: 39,
              alignment: Alignment.center,
              decoration: const BoxDecoration(
                color: Colors.white,
                border: Border.symmetric(horizontal: BorderSide(color: border)),
              ),
              child: TextField(
                key: ValueKey('product-qty-${p.code}'),
                controller: _quantityController(p, qty),
                textAlign: TextAlign.center,
                showCursor: false,
                keyboardType: TextInputType.number,
                inputFormatters: [FilteringTextInputFormatter.digitsOnly, LengthLimitingTextInputFormatter(5)],
                style: font.copyWith(color: navy, fontSize: 14, fontWeight: FontWeight.w800),
                decoration: const InputDecoration(
                  border: InputBorder.none,
                  contentPadding: EdgeInsets.zero,
                  isDense: true,
                ),
                textInputAction: TextInputAction.done,
                onTap: () {
                  // Replace the default 0 when the manager starts typing a quantity.
                  final controller = _quantityController(p, qty);
                  controller.selection = TextSelection(
                    baseOffset: 0,
                    extentOffset: controller.text.length,
                  );
                },
                onChanged: (value) {
                  final parsed = int.tryParse(value);
                  if (value.isEmpty) {
                    quantities.remove(p.code);
                    _saveCartForSelectedStore();
                    setState(() {});
                  } else if (parsed != null && parsed >= 0 && parsed <= 99999) {
                    if (parsed == 0) {
                      quantities.remove(p.code);
                    } else {
                      quantities[p.code] = parsed;
                    }
                    _saveCartForSelectedStore();
                    setState(() {});
                  }
                },
                onSubmitted: (value) {
                  _setProductQuantity(p, value);
                  FocusScope.of(context).unfocus();
                },
              ),
            ),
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


  void _openCatalogueFromLinkedPage() {
    final store = _selectedStore;
    if (store == null) return;
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => PlaceOrderScreen(
          entryFlow: widget.entryFlow,
          isAtStore: widget.isAtStore,
          storeName: store.name,
          storeCode: store.code,
          customerId: store.id,
          initialStoreName: store.name,
          initialStoreCode: store.code,
          initialStoreAddress: store.address,
          initialStoreDistance: store.distance,
          statementStoreName: widget.statementStoreName ?? store.name,
          statementStoreCode: widget.statementStoreCode ?? store.code,
          onReturnToCustomerPage: widget.onReturnToCustomerPage,
          dashboardSelectedTab: widget.dashboardSelectedTab,
          onDashboardTabTap: widget.onDashboardTabTap,
        ),
      ),
    );
  }

  void openCart() {
    if (_selectedStore == null) {
      message('Please select a customer store first.');
      return;
    }
    if (_currentStoreCartCount == 0) {
      message('Please add products to this store cart first.');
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
          storeName: _selectedStoreName,
          storeCode: _selectedStoreCode,
          storeAddress: _selectedStoreAddress,
          storeDistance: _selectedStoreDistance,
          customerId: _selectedStore?.id ?? widget.customerId,
          isAtStore: widget.entryFlow == OrderEntryFlow.dashboard
              ? _selectedStoreCode.toUpperCase() == widget.storeCode.toUpperCase()
              : widget.isAtStore,
          entryFlow: widget.entryFlow,
          verifyStoreLocation: widget.verifyStoreLocation,
          onReturnToCustomerPage: widget.onReturnToCustomerPage,
          onCartChanged: (updated) {
            if (!mounted) return;
            setState(() {
              quantities
                ..clear()
                ..addAll(updated);
              _saveCartForSelectedStore();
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
      customerName: 'Al-Noor Superstore',
      customerStoreCode: 'ALN001',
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
      customerName: 'Al-Noor Superstore',
      customerStoreCode: 'ALN001',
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
      customerName: 'Al-Noor Superstore',
      customerStoreCode: 'ALN001',
      items: const [],
    ),

    // Pak Continental Grocers demo statement.
    _PlaceOrderStatementInvoice(
      number: 'INV-1140',
      date: '26 Nov 2026',
      due: '10 Dec 2026',
      orderNumber: 'ORD-1020',
      total: 835.00,
      paid: 0,
      balance: 835.00,
      status: 'Unpaid',
      customerName: 'Pak Continental Grocers',
      customerStoreCode: 'PAK002',
      items: const [],
    ),
    _PlaceOrderStatementInvoice(
      number: 'INV-1138',
      date: '20 Nov 2026',
      due: '04 Dec 2026',
      orderNumber: 'ORD-1018',
      total: 420.50,
      paid: 420.50,
      balance: 0,
      status: 'Paid',
      customerName: 'Pak Continental Grocers',
      customerStoreCode: 'PAK002',
      items: const [],
    ),
    _PlaceOrderStatementInvoice(
      number: 'INV-1135',
      date: '14 Nov 2026',
      due: '28 Nov 2026',
      orderNumber: 'ORD-1015',
      total: 414.50,
      paid: 200.00,
      balance: 214.50,
      status: 'Partially paid',
      customerName: 'Pak Continental Grocers',
      customerStoreCode: 'PAK002',
      items: const [],
    ),

    // Madina Halal Meat demo statement.
    _PlaceOrderStatementInvoice(
      number: 'INV-1143',
      date: '27 Nov 2026',
      due: '11 Dec 2026',
      orderNumber: 'ORD-1023',
      total: 1530.40,
      paid: 0,
      balance: 1530.40,
      status: 'Unpaid',
      customerName: 'Madina Halal Meat',
      customerStoreCode: 'MAD003',
      items: const [],
    ),
    _PlaceOrderStatementInvoice(
      number: 'INV-1139',
      date: '21 Nov 2026',
      due: '05 Dec 2026',
      orderNumber: 'ORD-1019',
      total: 680.00,
      paid: 680.00,
      balance: 0,
      status: 'Paid',
      customerName: 'Madina Halal Meat',
      customerStoreCode: 'MAD003',
      items: const [],
    ),
    _PlaceOrderStatementInvoice(
      number: 'INV-1136',
      date: '15 Nov 2026',
      due: '29 Nov 2026',
      orderNumber: 'ORD-1016',
      total: 850.40,
      paid: 350.00,
      balance: 500.40,
      status: 'Partially paid',
      customerName: 'Madina Halal Meat',
      customerStoreCode: 'MAD003',
      items: const [],
    ),

    // Bismillah Cash and Carry demo statement.
    _PlaceOrderStatementInvoice(
      number: 'INV-1146',
      date: '27 Nov 2026',
      due: '11 Dec 2026',
      orderNumber: 'ORD-1026',
      total: 2310.00,
      paid: 0,
      balance: 2310.00,
      status: 'Unpaid',
      customerName: 'Bismillah Cash and Carry',
      customerStoreCode: 'BIS004',
      items: const [],
    ),
    _PlaceOrderStatementInvoice(
      number: 'INV-1142',
      date: '22 Nov 2026',
      due: '06 Dec 2026',
      orderNumber: 'ORD-1022',
      total: 1110.00,
      paid: 1110.00,
      balance: 0,
      status: 'Paid',
      customerName: 'Bismillah Cash and Carry',
      customerStoreCode: 'BIS004',
      items: const [],
    ),
    _PlaceOrderStatementInvoice(
      number: 'INV-1137',
      date: '16 Nov 2026',
      due: '30 Nov 2026',
      orderNumber: 'ORD-1017',
      total: 1200.00,
      paid: 500.00,
      balance: 700.00,
      status: 'Partially paid',
      customerName: 'Bismillah Cash and Carry',
      customerStoreCode: 'BIS004',
      items: const [],
    ),
    // Plan My Day stores: store-specific demo statement and invoice history.
    _PlaceOrderStatementInvoice(
      number: 'INV-1202',
      date: '28 Nov 2026',
      due: '12 Dec 2026',
      orderNumber: 'ORD-1302',
      total: 207.35,
      paid: 0.00,
      balance: 207.35,
      status: 'Unpaid',
      customerName: 'Ladypool Fresh Meat',
      customerStoreCode: 'PLAN001',
      items: const [
        _StatementLineItem(name: 'Chicken Breast Fillet', quantity: 3, total: 124.41),
        _StatementLineItem(name: 'Frozen Samosa Pack', quantity: 2, total: 82.94),
      ],
    ),
    _PlaceOrderStatementInvoice(
      number: 'INV-1203',
      date: '20 Nov 2026',
      due: '04 Dec 2026',
      orderNumber: 'ORD-1303',
      total: 107.50,
      paid: 107.50,
      balance: 0.00,
      status: 'Paid',
      paymentMethod: 'Cash',
      customerName: 'Ladypool Fresh Meat',
      customerStoreCode: 'PLAN001',
      items: const [
        _StatementLineItem(name: 'Chicken Wings', quantity: 2, total: 107.50),
      ],
    ),
    _PlaceOrderStatementInvoice(
      number: 'INV-1204',
      date: '28 Nov 2026',
      due: '12 Dec 2026',
      orderNumber: 'ORD-1304',
      total: 234.70,
      paid: 0.00,
      balance: 234.70,
      status: 'Unpaid',
      customerName: 'Sparkbrook Spice House',
      customerStoreCode: 'PLAN002',
      items: const [
        _StatementLineItem(name: 'Chicken Breast Fillet', quantity: 3, total: 140.82),
        _StatementLineItem(name: 'Frozen Samosa Pack', quantity: 2, total: 93.88),
      ],
    ),
    _PlaceOrderStatementInvoice(
      number: 'INV-1205',
      date: '20 Nov 2026',
      due: '04 Dec 2026',
      orderNumber: 'ORD-1305',
      total: 120.00,
      paid: 120.00,
      balance: 0.00,
      status: 'Paid',
      paymentMethod: 'Cash',
      customerName: 'Sparkbrook Spice House',
      customerStoreCode: 'PLAN002',
      items: const [
        _StatementLineItem(name: 'Chicken Wings', quantity: 2, total: 120.00),
      ],
    ),
    _PlaceOrderStatementInvoice(
      number: 'INV-1206',
      date: '28 Nov 2026',
      due: '12 Dec 2026',
      orderNumber: 'ORD-1306',
      total: 262.05,
      paid: 65.51,
      balance: 196.54,
      status: 'Partially paid',
      customerName: 'Balsall Heath Mini Market',
      customerStoreCode: 'PLAN003',
      items: const [
        _StatementLineItem(name: 'Chicken Breast Fillet', quantity: 3, total: 157.23),
        _StatementLineItem(name: 'Frozen Samosa Pack', quantity: 2, total: 104.82),
      ],
    ),
    _PlaceOrderStatementInvoice(
      number: 'INV-1207',
      date: '20 Nov 2026',
      due: '04 Dec 2026',
      orderNumber: 'ORD-1307',
      total: 132.50,
      paid: 132.50,
      balance: 0.00,
      status: 'Paid',
      paymentMethod: 'Cash',
      customerName: 'Balsall Heath Mini Market',
      customerStoreCode: 'PLAN003',
      items: const [
        _StatementLineItem(name: 'Chicken Wings', quantity: 2, total: 132.50),
      ],
    ),
    _PlaceOrderStatementInvoice(
      number: 'INV-1208',
      date: '28 Nov 2026',
      due: '12 Dec 2026',
      orderNumber: 'ORD-1308',
      total: 289.40,
      paid: 0.00,
      balance: 289.40,
      status: 'Unpaid',
      customerName: 'Pak Continental Grocers',
      customerStoreCode: 'PLAN004',
      items: const [
        _StatementLineItem(name: 'Chicken Breast Fillet', quantity: 3, total: 173.64),
        _StatementLineItem(name: 'Frozen Samosa Pack', quantity: 2, total: 115.76),
      ],
    ),
    _PlaceOrderStatementInvoice(
      number: 'INV-1209',
      date: '20 Nov 2026',
      due: '04 Dec 2026',
      orderNumber: 'ORD-1309',
      total: 145.00,
      paid: 145.00,
      balance: 0.00,
      status: 'Paid',
      paymentMethod: 'Cash',
      customerName: 'Pak Continental Grocers',
      customerStoreCode: 'PLAN004',
      items: const [
        _StatementLineItem(name: 'Chicken Wings', quantity: 2, total: 145.00),
      ],
    ),
    _PlaceOrderStatementInvoice(
      number: 'INV-1210',
      date: '28 Nov 2026',
      due: '12 Dec 2026',
      orderNumber: 'ORD-1310',
      total: 316.75,
      paid: 0.00,
      balance: 316.75,
      status: 'Unpaid',
      customerName: 'Sparkhill Halal Butchers',
      customerStoreCode: 'PLAN005',
      items: const [
        _StatementLineItem(name: 'Chicken Breast Fillet', quantity: 3, total: 190.05),
        _StatementLineItem(name: 'Frozen Samosa Pack', quantity: 2, total: 126.70),
      ],
    ),
    _PlaceOrderStatementInvoice(
      number: 'INV-1211',
      date: '20 Nov 2026',
      due: '04 Dec 2026',
      orderNumber: 'ORD-1311',
      total: 157.50,
      paid: 157.50,
      balance: 0.00,
      status: 'Paid',
      paymentMethod: 'Cash',
      customerName: 'Sparkhill Halal Butchers',
      customerStoreCode: 'PLAN005',
      items: const [
        _StatementLineItem(name: 'Chicken Wings', quantity: 2, total: 157.50),
      ],
    ),
    _PlaceOrderStatementInvoice(
      number: 'INV-1212',
      date: '28 Nov 2026',
      due: '12 Dec 2026',
      orderNumber: 'ORD-1312',
      total: 344.10,
      paid: 86.03,
      balance: 258.07,
      status: 'Partially paid',
      customerName: 'Stratford Road Sweets',
      customerStoreCode: 'PLAN006',
      items: const [
        _StatementLineItem(name: 'Chicken Breast Fillet', quantity: 3, total: 206.46),
        _StatementLineItem(name: 'Frozen Samosa Pack', quantity: 2, total: 137.64),
      ],
    ),
    _PlaceOrderStatementInvoice(
      number: 'INV-1213',
      date: '20 Nov 2026',
      due: '04 Dec 2026',
      orderNumber: 'ORD-1313',
      total: 170.00,
      paid: 170.00,
      balance: 0.00,
      status: 'Paid',
      paymentMethod: 'Cash',
      customerName: 'Stratford Road Sweets',
      customerStoreCode: 'PLAN006',
      items: const [
        _StatementLineItem(name: 'Chicken Wings', quantity: 2, total: 170.00),
      ],
    ),
    _PlaceOrderStatementInvoice(
      number: 'INV-1214',
      date: '28 Nov 2026',
      due: '12 Dec 2026',
      orderNumber: 'ORD-1314',
      total: 371.45,
      paid: 0.00,
      balance: 371.45,
      status: 'Unpaid',
      customerName: 'Madina Halal Meat',
      customerStoreCode: 'PLAN007',
      items: const [
        _StatementLineItem(name: 'Chicken Breast Fillet', quantity: 3, total: 222.87),
        _StatementLineItem(name: 'Frozen Samosa Pack', quantity: 2, total: 148.58),
      ],
    ),
    _PlaceOrderStatementInvoice(
      number: 'INV-1215',
      date: '20 Nov 2026',
      due: '04 Dec 2026',
      orderNumber: 'ORD-1315',
      total: 182.50,
      paid: 182.50,
      balance: 0.00,
      status: 'Paid',
      paymentMethod: 'Cash',
      customerName: 'Madina Halal Meat',
      customerStoreCode: 'PLAN007',
      items: const [
        _StatementLineItem(name: 'Chicken Wings', quantity: 2, total: 182.50),
      ],
    ),
    _PlaceOrderStatementInvoice(
      number: 'INV-1216',
      date: '28 Nov 2026',
      due: '12 Dec 2026',
      orderNumber: 'ORD-1316',
      total: 398.80,
      paid: 0.00,
      balance: 398.80,
      status: 'Unpaid',
      customerName: 'Coventry Road Superstore',
      customerStoreCode: 'PLAN008',
      items: const [
        _StatementLineItem(name: 'Chicken Breast Fillet', quantity: 3, total: 239.28),
        _StatementLineItem(name: 'Frozen Samosa Pack', quantity: 2, total: 159.52),
      ],
    ),
    _PlaceOrderStatementInvoice(
      number: 'INV-1217',
      date: '20 Nov 2026',
      due: '04 Dec 2026',
      orderNumber: 'ORD-1317',
      total: 195.00,
      paid: 195.00,
      balance: 0.00,
      status: 'Paid',
      paymentMethod: 'Cash',
      customerName: 'Coventry Road Superstore',
      customerStoreCode: 'PLAN008',
      items: const [
        _StatementLineItem(name: 'Chicken Wings', quantity: 2, total: 195.00),
      ],
    ),
    _PlaceOrderStatementInvoice(
      number: 'INV-1218',
      date: '28 Nov 2026',
      due: '12 Dec 2026',
      orderNumber: 'ORD-1318',
      total: 426.15,
      paid: 106.54,
      balance: 319.61,
      status: 'Partially paid',
      customerName: 'Small Heath Food Centre',
      customerStoreCode: 'PLAN009',
      items: const [
        _StatementLineItem(name: 'Chicken Breast Fillet', quantity: 3, total: 255.69),
        _StatementLineItem(name: 'Frozen Samosa Pack', quantity: 2, total: 170.46),
      ],
    ),
    _PlaceOrderStatementInvoice(
      number: 'INV-1219',
      date: '20 Nov 2026',
      due: '04 Dec 2026',
      orderNumber: 'ORD-1319',
      total: 207.50,
      paid: 207.50,
      balance: 0.00,
      status: 'Paid',
      paymentMethod: 'Cash',
      customerName: 'Small Heath Food Centre',
      customerStoreCode: 'PLAN009',
      items: const [
        _StatementLineItem(name: 'Chicken Wings', quantity: 2, total: 207.50),
      ],
    ),
    _PlaceOrderStatementInvoice(
      number: 'INV-1220',
      date: '28 Nov 2026',
      due: '12 Dec 2026',
      orderNumber: 'ORD-1320',
      total: 453.50,
      paid: 0.00,
      balance: 453.50,
      status: 'Unpaid',
      customerName: 'Bismillah Cash and Carry',
      customerStoreCode: 'PLAN010',
      items: const [
        _StatementLineItem(name: 'Chicken Breast Fillet', quantity: 3, total: 272.10),
        _StatementLineItem(name: 'Frozen Samosa Pack', quantity: 2, total: 181.40),
      ],
    ),
    _PlaceOrderStatementInvoice(
      number: 'INV-1221',
      date: '20 Nov 2026',
      due: '04 Dec 2026',
      orderNumber: 'ORD-1321',
      total: 220.00,
      paid: 220.00,
      balance: 0.00,
      status: 'Paid',
      paymentMethod: 'Cash',
      customerName: 'Bismillah Cash and Carry',
      customerStoreCode: 'PLAN010',
      items: const [
        _StatementLineItem(name: 'Chicken Wings', quantity: 2, total: 220.00),
      ],
    ),
    _PlaceOrderStatementInvoice(
      number: 'INV-1222',
      date: '28 Nov 2026',
      due: '12 Dec 2026',
      orderNumber: 'ORD-1322',
      total: 480.85,
      paid: 0.00,
      balance: 480.85,
      status: 'Unpaid',
      customerName: 'Soho Road Bazaar',
      customerStoreCode: 'PLAN011',
      items: const [
        _StatementLineItem(name: 'Chicken Breast Fillet', quantity: 3, total: 288.51),
        _StatementLineItem(name: 'Frozen Samosa Pack', quantity: 2, total: 192.34),
      ],
    ),
    _PlaceOrderStatementInvoice(
      number: 'INV-1223',
      date: '20 Nov 2026',
      due: '04 Dec 2026',
      orderNumber: 'ORD-1323',
      total: 232.50,
      paid: 232.50,
      balance: 0.00,
      status: 'Paid',
      paymentMethod: 'Cash',
      customerName: 'Soho Road Bazaar',
      customerStoreCode: 'PLAN011',
      items: const [
        _StatementLineItem(name: 'Chicken Wings', quantity: 2, total: 232.50),
      ],
    ),
    _PlaceOrderStatementInvoice(
      number: 'INV-1224',
      date: '28 Nov 2026',
      due: '12 Dec 2026',
      orderNumber: 'ORD-1324',
      total: 508.20,
      paid: 127.05,
      balance: 381.15,
      status: 'Partially paid',
      customerName: 'Handsworth Kebab House',
      customerStoreCode: 'PLAN012',
      items: const [
        _StatementLineItem(name: 'Chicken Breast Fillet', quantity: 3, total: 304.92),
        _StatementLineItem(name: 'Frozen Samosa Pack', quantity: 2, total: 203.28),
      ],
    ),
    _PlaceOrderStatementInvoice(
      number: 'INV-1225',
      date: '20 Nov 2026',
      due: '04 Dec 2026',
      orderNumber: 'ORD-1325',
      total: 245.00,
      paid: 245.00,
      balance: 0.00,
      status: 'Paid',
      paymentMethod: 'Cash',
      customerName: 'Handsworth Kebab House',
      customerStoreCode: 'PLAN012',
      items: const [
        _StatementLineItem(name: 'Chicken Wings', quantity: 2, total: 245.00),
      ],
    ),
    _PlaceOrderStatementInvoice(
      number: 'INV-1226',
      date: '28 Nov 2026',
      due: '12 Dec 2026',
      orderNumber: 'ORD-1326',
      total: 535.55,
      paid: 0.00,
      balance: 535.55,
      status: 'Unpaid',
      customerName: 'Noor Supermarket',
      customerStoreCode: 'PLAN013',
      items: const [
        _StatementLineItem(name: 'Chicken Breast Fillet', quantity: 3, total: 321.33),
        _StatementLineItem(name: 'Frozen Samosa Pack', quantity: 2, total: 214.22),
      ],
    ),
    _PlaceOrderStatementInvoice(
      number: 'INV-1227',
      date: '20 Nov 2026',
      due: '04 Dec 2026',
      orderNumber: 'ORD-1327',
      total: 257.50,
      paid: 257.50,
      balance: 0.00,
      status: 'Paid',
      paymentMethod: 'Cash',
      customerName: 'Noor Supermarket',
      customerStoreCode: 'PLAN013',
      items: const [
        _StatementLineItem(name: 'Chicken Wings', quantity: 2, total: 257.50),
      ],
    ),
    _PlaceOrderStatementInvoice(
      number: 'INV-1228',
      date: '28 Nov 2026',
      due: '12 Dec 2026',
      orderNumber: 'ORD-1328',
      total: 562.90,
      paid: 0.00,
      balance: 562.90,
      status: 'Unpaid',
      customerName: 'Alum Rock Cash and Carry',
      customerStoreCode: 'PLAN014',
      items: const [
        _StatementLineItem(name: 'Chicken Breast Fillet', quantity: 3, total: 337.74),
        _StatementLineItem(name: 'Frozen Samosa Pack', quantity: 2, total: 225.16),
      ],
    ),
    _PlaceOrderStatementInvoice(
      number: 'INV-1229',
      date: '20 Nov 2026',
      due: '04 Dec 2026',
      orderNumber: 'ORD-1329',
      total: 270.00,
      paid: 270.00,
      balance: 0.00,
      status: 'Paid',
      paymentMethod: 'Cash',
      customerName: 'Alum Rock Cash and Carry',
      customerStoreCode: 'PLAN014',
      items: const [
        _StatementLineItem(name: 'Chicken Wings', quantity: 2, total: 270.00),
      ],
    ),
    _PlaceOrderStatementInvoice(
      number: 'INV-1230',
      date: '28 Nov 2026',
      due: '12 Dec 2026',
      orderNumber: 'ORD-1330',
      total: 590.25,
      paid: 147.56,
      balance: 442.69,
      status: 'Partially paid',
      customerName: 'Saltley Desi Foods',
      customerStoreCode: 'PLAN015',
      items: const [
        _StatementLineItem(name: 'Chicken Breast Fillet', quantity: 3, total: 354.15),
        _StatementLineItem(name: 'Frozen Samosa Pack', quantity: 2, total: 236.10),
      ],
    ),
    _PlaceOrderStatementInvoice(
      number: 'INV-1231',
      date: '20 Nov 2026',
      due: '04 Dec 2026',
      orderNumber: 'ORD-1331',
      total: 282.50,
      paid: 282.50,
      balance: 0.00,
      status: 'Paid',
      paymentMethod: 'Cash',
      customerName: 'Saltley Desi Foods',
      customerStoreCode: 'PLAN015',
      items: const [
        _StatementLineItem(name: 'Chicken Wings', quantity: 2, total: 282.50),
      ],
    ),
  ];
}

class PlaceOrderStatementDetailsScreen extends StatefulWidget {
  const PlaceOrderStatementDetailsScreen({
    super.key,
    this.storeName,
    this.storeCode,
    this.customerId,
    this.showCartIcon = false,
    this.cartBadgeCount = 0,
    this.onCartTap,
    this.dashboardSelectedTab = 1,
    this.onDashboardTabTap,
  });

  /// Optional customer context. Null preserves the dashboard's original
  /// all-store statement view.
  final String? storeName;
  final String? storeCode;
  final int? customerId;
  final bool showCartIcon;
  final int cartBadgeCount;
  final VoidCallback? onCartTap;
  final int dashboardSelectedTab;
  final ValueChanged<int>? onDashboardTabTap;

  @override
  State<PlaceOrderStatementDetailsScreen> createState() =>
      _PlaceOrderStatementDetailsScreenState();
}

class _PlaceOrderStatementDetailsScreenState
    extends State<PlaceOrderStatementDetailsScreen> {
  // static const burgundy = AppColors.primary;
  static const navy = AppColors.navy;
  static const red = AppColors.cancelled;
  static const green = Color(0xFF176B3B);
  static const background = AppColors.background;
  static const border = AppColors.border;

  TextStyle get font => AppFonts.jakarta();

  List<_PlaceOrderStatementInvoice> _apiInvoices = [];
  bool _loading = true;
  String? _error;
  List<_PlaceOrderStatementInvoice> get invoices => _apiInvoices.where((i) => i.balance > 0).toList();

  @override
  void initState() {
    super.initState();
    _loadStatement();
  }

  Future<void> _loadStatement() async {
    setState(() { _loading = true; _error = null; });
    try {
      int? id = widget.customerId;
      if (id == null || id <= 0) {
        id = null;
        if ((widget.storeCode ?? '').trim().isNotEmpty) {
          id = await AreaManagerAccountStatementApi.resolveClientId(widget.storeCode!);
        } else if ((widget.storeName ?? '').trim().isNotEmpty) {
          throw Exception('Customer ID is required. Please select the customer again.');
        }
      }
      final data = await AreaManagerAccountStatementApi.fetch(clientId: id);
      final clients = id == null ? data['clients'] as List : [data];
      final rows = <_PlaceOrderStatementInvoice>[];
      for (final client in clients) {
        for (final i in client['invoices'] as List) {
          rows.add(_PlaceOrderStatementInvoice(
            number: '${i['invoice_number']}',
            date: AreaManagerAccountStatementApi.date(i['invoice_date']),
            due: AreaManagerAccountStatementApi.date(i['due_date']),
            orderNumber: '${i['order_number'] ?? 'Not available'}',
            total: AreaManagerAccountStatementApi.amount(i['total_amount'] ?? i['invoice_amount']),
            paid: AreaManagerAccountStatementApi.amount(i['paid_amount']),
            balance: AreaManagerAccountStatementApi.amount(i['balance_due']),
            status: '${i['payment_status']}',
            customerName: '${client['client_name']}',
            customerStoreCode: '${client['client_code']}',
            items: (i['items'] as List).map((item) => _StatementLineItem(
              name: '${item['name']}', quantity: int.parse('${item['quantity']}'),
              total: AreaManagerAccountStatementApi.amount(item['total']),
            )).toList(),
          ));
        }
      }
      if (!mounted) return;
      setState(() { _apiInvoices = rows; _loading = false; });
    } catch (e) {
      if (!mounted) return;
      setState(() { _error = e.toString(); _loading = false; });
    }
  }

  double get balanceDue =>
      invoices.fold(0, (sum, invoice) => sum + invoice.balance);
  int get unpaidCount => invoices.where((invoice) => invoice.balance > 0).length;

  void _updateInvoice(_PlaceOrderStatementInvoice updated) {
    _loadStatement();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: background,
      appBar: AppBar(
        systemOverlayStyle: _orderStatusBarStyle,
        flexibleSpace: const _OrderStatusBarBackground(),
        backgroundColor: AppColors.header,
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
            Text('Customer Statement', style: font.copyWith(color: Colors.white, fontSize: 20, fontWeight: FontWeight.w800)),
            Text(
              widget.storeName == null || widget.storeName!.trim().isEmpty
                  ? 'All customer stores'
                  : '${widget.storeName}${widget.storeCode == null || widget.storeCode!.trim().isEmpty ? '' : ' · ${widget.storeCode}'}',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: font.copyWith(color: Colors.white.withValues(alpha: .9), fontSize: 12),
            ),
          ],
        ),
        actions: const [],
      ),
      body: _loading ? const Center(child: CircularProgressIndicator()) : _error != null ? Center(child: Column(mainAxisSize: MainAxisSize.min, children: [Text(_error!, textAlign: TextAlign.center), TextButton(onPressed: _loadStatement, child: const Text('Retry'))])) : LayoutBuilder(
        builder: (context, constraints) {
          final compact = constraints.maxWidth < 390;
          // Statement should show only invoices that still have an outstanding balance.
          // Fully paid invoices remain in shared data/history, but their cards are hidden here.
          final visibleInvoices = invoices;
          return AppRefresh(
            onRefresh: _loadStatement,
            child: ListView(
            physics: const AlwaysScrollableScrollPhysics(parent: ClampingScrollPhysics()),
            padding: EdgeInsets.fromLTRB(compact ? 15 : 20, compact ? 14 : 18, compact ? 15 : 20, 25),
            children: [
              Row(
                children: [
                  Text('Statement', style: font.copyWith(color: navy, fontSize: compact ? 17 : 19, fontWeight: FontWeight.w800)),
                  const Spacer(),
                  Text('All dates', style: font.copyWith(color: navy, fontSize: compact ? 11 : 12)),
                ],
              ),
              const SizedBox(height: 10),
              Container(
                padding: EdgeInsets.all(compact ? 14 : 17),
                decoration: BoxDecoration(color: AppColors.balance, border: Border.all(color: const Color(0xFFEBD8B5)), borderRadius: BorderRadius.circular(16)),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('BALANCE DUE', style: font.copyWith(color: const Color(0xFF95601F), fontSize: 12, fontWeight: FontWeight.w800, letterSpacing: .4)),
                    Text('£${balanceDue.toStringAsFixed(2)}', style: font.copyWith(color: const Color(0xFF704718), fontSize: 22, fontWeight: FontWeight.w800, height: 1.12)),
                    Text(
                      '$unpaidCount invoice${unpaidCount == 1 ? '' : 's'} with balance due',
                      style: font.copyWith(color: const Color(0xFF95601F), fontSize: 12),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 12),
              SizedBox(width: double.infinity, child: ElevatedButton.icon(
                onPressed: _printStatement,
                icon: const Icon(Icons.print_outlined),
                label: Text('Print Statement', style: font.copyWith(fontSize: 13, fontWeight: FontWeight.w700)),
                style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFF526B43), foregroundColor: Colors.white, elevation: 0, padding: const EdgeInsets.symmetric(vertical: 14), shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12))),
              )),
              const SizedBox(height: 16),
              Text('Outstanding Invoices', style: font.copyWith(color: navy, fontSize: 16, fontWeight: FontWeight.w800)),
              const SizedBox(height: 10),
              if (visibleInvoices.isEmpty)
                Container(
                  padding: const EdgeInsets.all(18),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(15),
                    border: Border.all(color: border),
                  ),
                  child: Text(
                    'No invoices found for ${widget.storeName ?? widget.storeCode ?? 'this customer'}.',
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
      floatingActionButton: (widget.showCartIcon && widget.onCartTap != null)
          ? _linkedCartButton(
              count: widget.cartBadgeCount,
              onTap: widget.onCartTap!,
            )
          : null,
      floatingActionButtonLocation: FloatingActionButtonLocation.endFloat,
      bottomNavigationBar: widget.showCartIcon ? _statementBottomNavigation() : null,
    );
  }

  Future<void> _printStatement() async {
    final rows = List<_PlaceOrderStatementInvoice>.of(invoices);
    final pdf = pw.Document();
    pdf.addPage(pw.MultiPage(build: (_) => [
      pw.Text('Customer Statement', style: pw.TextStyle(fontSize: 22, fontWeight: pw.FontWeight.bold)),
      pw.Text(widget.storeName ?? 'All customer stores'),
      pw.Text(widget.storeCode ?? ''),
      pw.Text('All dates - Outstanding invoices'),
      pw.SizedBox(height: 16),
      pw.TableHelper.fromTextArray(headers: ['Customer', 'Invoice', 'Date', 'Due', 'Total GBP', 'Paid GBP', 'Balance GBP'], data: rows.map((i) => [i.customerName, i.number, i.date, i.due, i.total.toStringAsFixed(2), i.paid.toStringAsFixed(2), i.balance.toStringAsFixed(2)]).toList()),
      pw.SizedBox(height: 12),
      pw.Text('Balance due: GBP ${balanceDue.toStringAsFixed(2)}'),
    ]));
    try {
      await Printing.layoutPdf(onLayout: (_) => pdf.save());
    } catch (_) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Unable to print statement.')));
    }
  }

  Widget _statementBottomNavigation() => AreaManagerBottomNav(currentIndex: widget.dashboardSelectedTab, onTap: widget.onDashboardTabTap);

  Widget _linkedCartButton({
    required int count,
    required VoidCallback onTap,
  }) {
    return Tooltip(
      message: 'Open product cart',
      child: Material(
        color: const Color(0xFFE8EEF8),
        shape: const CircleBorder(),
        child: InkWell(
          onTap: onTap,
          customBorder: const CircleBorder(),
          child: SizedBox(
            width: 48,
            height: 48,
            child: Stack(
              clipBehavior: Clip.none,
              alignment: Alignment.center,
              children: [
                const Icon(
                  Icons.shopping_cart_checkout_rounded,
                  color: Color(0xFF172B4D),
                  size: 23,
                ),
                if (count > 0)
                  Positioned(
                    right: -4,
                    top: -4,
                    child: Container(
                      constraints: const BoxConstraints(
                        minWidth: 18,
                        minHeight: 18,
                      ),
                      padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 1),
                      decoration: const BoxDecoration(
                        color: Color(0xFFFFC533),
                        shape: BoxShape.circle,
                      ),
                      alignment: Alignment.center,
                      child: Text(
                        count > 99 ? '99+' : '$count',
                        style: font.copyWith(
                          color: navy,
                          fontSize: 9,
                          fontWeight: FontWeight.w900,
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

  Widget _statementAmount(String label, double amount, Color color) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [Text(label, style: font.copyWith(fontSize: 12, color: navy)),
      FittedBox(fit: BoxFit.scaleDown, alignment: Alignment.centerLeft, child: Text('£${amount.toStringAsFixed(2)}', style: font.copyWith(color: color, fontSize: 14, fontWeight: FontWeight.w800)))],
  );

  Widget _statementCard(BuildContext context, _PlaceOrderStatementInvoice invoice, bool compact) {
    final paid = invoice.balance <= 0;
    final partiallyPaid = invoice.paid > 0 && invoice.balance > 0;
    final statusLabel = paid ? 'Paid' : (partiallyPaid ? 'Partially paid' : 'Unpaid');
    final statusColor = paid ? green : (partiallyPaid ? navy : red);
    final statusBg = paid
        ? const Color(0xFFE2F4EA)
        : (partiallyPaid ? const Color(0xFFEAF0FA) : const Color(0xFFFCE8E5));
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
                Expanded(child: Text(invoice.number, style: font.copyWith(color: navy, fontSize: 14, fontWeight: FontWeight.w800))),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                  decoration: BoxDecoration(color: statusBg, borderRadius: BorderRadius.circular(20)),
                  child: Text(statusLabel, style: font.copyWith(color: statusColor, fontSize: compact ? 9 : 10, fontWeight: FontWeight.w800)),
                ),
              ]),
              const SizedBox(height: 8),
              Text('${invoice.date} · Due ${invoice.due}', style: font.copyWith(color: navy, fontSize: 12)),
              const Divider(height: 20),
              Row(children: [
                Expanded(child: _statementAmount('Total', invoice.total, navy)),
                Expanded(child: _statementAmount('Paid', invoice.paid, green)),
                Expanded(child: _statementAmount('Balance', invoice.balance, red)),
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
      appBar: AppBar(
        systemOverlayStyle: _orderStatusBarStyle,
        flexibleSpace: const _OrderStatusBarBackground(),
        backgroundColor: AppColors.header,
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
                  Text('${invoice.date} · ${invoice.paymentMethod ?? 'Method not specified'}',
                      style: font.copyWith(color: Colors.black, fontSize: 10)),
                ],
              ),
            ),
            Column(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Text('Invoice ID',
                    style: font.copyWith(color: Colors.black54, fontSize: 9, fontWeight: FontWeight.w600)),
                const SizedBox(height: 3),
                Text(invoice.number,
                    style: font.copyWith(color: navy, fontSize: 11, fontWeight: FontWeight.w800)),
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
                Expanded(child: Text(
                    'Paid £${invoice.paid.toStringAsFixed(2)}',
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
      body: _OrderStatusBarArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(17, 12, 17, 24),
          children: [
            Row(
              children: [
                Expanded(
                  child: TextButton(
                    onPressed: () => Navigator.pop(context),
                    style: TextButton.styleFrom(
                      alignment: Alignment.centerLeft,
                      padding: EdgeInsets.zero,
                    ),
                    child: Text(
                      '← Back to statement',
                      style: font.copyWith(
                        color: red,
                        fontSize: 13,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ),
                Material(
                  color: const Color(0xFFFCE5EB),
                  borderRadius: BorderRadius.circular(12),
                  child: IconButton(
                    tooltip: 'Print invoice',
                    onPressed: () => _printInvoice(context),
                    icon: const Icon(Icons.print_rounded, color: red),
                  ),
                ),
              ],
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

  Future<void> _printInvoice(BuildContext context) async {
    final pdf = pw.Document();
    final isPaid = invoice.balance <= 0;
    final rows = <pw.TableRow>[
      pw.TableRow(children: [
        _pdfCell('Description', bold: true),
        _pdfCell('Amount', bold: true, align: pw.TextAlign.right),
      ]),
      ...invoice.items.map((item) => pw.TableRow(children: [
        _pdfCell('${item.name} x ${item.quantity}'),
        _pdfCell('GBP ${item.total.toStringAsFixed(2)}', align: pw.TextAlign.right),
      ])),
      pw.TableRow(children: [
        _pdfCell('Net + VAT'),
        _pdfCell('GBP ${invoice.total.toStringAsFixed(2)}', align: pw.TextAlign.right),
      ]),
      pw.TableRow(children: [
        _pdfCell('Paid so far'),
        _pdfCell('GBP ${invoice.paid.toStringAsFixed(2)}', align: pw.TextAlign.right),
      ]),
      pw.TableRow(children: [
        _pdfCell('Balance due', bold: true),
        _pdfCell('GBP ${invoice.balance.toStringAsFixed(2)}', bold: true, align: pw.TextAlign.right),
      ]),
    ];

    pdf.addPage(
      pw.Page(
        pageFormat: PdfPageFormat.a4,
        margin: const pw.EdgeInsets.all(36),
        build: (pdfContext) => pw.Column(
          crossAxisAlignment: pw.CrossAxisAlignment.start,
          children: [
            pw.Text('INVOICE', style: pw.TextStyle(fontSize: 23, fontWeight: pw.FontWeight.bold)),
            pw.SizedBox(height: 6),
            pw.Text(invoice.number, style: const pw.TextStyle(fontSize: 16)),
            pw.SizedBox(height: 18),
            pw.Container(
              padding: const pw.EdgeInsets.all(12),
              decoration: pw.BoxDecoration(
                border: pw.Border.all(color: PdfColors.grey400),
                borderRadius: pw.BorderRadius.circular(8),
              ),
              child: pw.Column(
                crossAxisAlignment: pw.CrossAxisAlignment.start,
                children: [
                  if (invoice.customerName != null) pw.Text('Customer: ${invoice.customerName}'),
                  if (invoice.customerStoreCode != null) pw.Text('Customer code: ${invoice.customerStoreCode}'),
                  pw.Text('Invoice date: ${invoice.date}'),
                  pw.Text('Due date: ${invoice.due}'),
                  pw.Text('Order number: ${invoice.orderNumber}'),
                  pw.Text('Status: ${isPaid ? 'Paid' : invoice.status}'),
                ],
              ),
            ),
            pw.SizedBox(height: 22),
            pw.Table(
              border: pw.TableBorder(
                horizontalInside: const pw.BorderSide(color: PdfColors.grey300),
                bottom: const pw.BorderSide(color: PdfColors.grey500),
              ),
              columnWidths: const {0: pw.FlexColumnWidth(3), 1: pw.FlexColumnWidth(1)},
              children: rows,
            ),
            pw.Spacer(),
            pw.Divider(color: PdfColors.grey400),
            pw.Text('Generated from Zulekha Order Hub', style: const pw.TextStyle(fontSize: 9, color: PdfColors.grey700)),
          ],
        ),
      ),
    );

    await Printing.layoutPdf(
      onLayout: (format) async => pdf.save(),
      name: 'Invoice-${invoice.number}.pdf',
    );
  }

  pw.Widget _pdfCell(String value, {bool bold = false, pw.TextAlign align = pw.TextAlign.left}) {
    return pw.Padding(
      padding: const pw.EdgeInsets.symmetric(vertical: 9, horizontal: 6),
      child: pw.Text(
        value,
        textAlign: align,
        style: pw.TextStyle(
          fontSize: 10,
          fontWeight: bold ? pw.FontWeight.bold : pw.FontWeight.normal,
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
      body: _OrderStatusBarArea(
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
              TextButton(
                onPressed: _showPartPaymentDialog,
                style: TextButton.styleFrom(
                  padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 7),
                  foregroundColor: red,
                  minimumSize: Size.zero,
                  tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                ),
                child: Text('or type a part payment', style: font.copyWith(
                  color: red, fontSize: 11, fontWeight: FontWeight.w700,
                  decoration: TextDecoration.underline,
                )),
              ),
            ]),
            const SizedBox(height: 13),
            Text('Method', style: font.copyWith(color: navy, fontSize: 13, fontWeight: FontWeight.w700)),
            const SizedBox(height: 8),
            Wrap(spacing: 8, runSpacing: 8, children: ['Cash', 'Card', 'Cheque', 'Bank transfer', 'Apple Pay'].map((method) {
              final selected = _method == method;
              return ChoiceChip(
                label: Row(mainAxisSize: MainAxisSize.min, children: [
                  if (method == 'Apple Pay') ...[
                    const Icon(Icons.phone_iphone_rounded, size: 14),
                    const SizedBox(width: 4),
                  ],
                  Text(method),
                ]),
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
                    ? _confirmPayment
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

  Future<void> _showPartPaymentDialog() async {
    final partController = TextEditingController(
      text: _amountController.text == widget.invoice.balance.toStringAsFixed(2)
          ? ''
          : _amountController.text,
    );
    final value = await showDialog<double>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        backgroundColor: Colors.white,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
        title: Text('Enter part payment', style: font.copyWith(
          color: navy, fontSize: 17, fontWeight: FontWeight.w800,
        )),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Balance due £${widget.invoice.balance.toStringAsFixed(2)}',
              style: font.copyWith(color: red, fontSize: 12, fontWeight: FontWeight.w700)),
            const SizedBox(height: 12),
            TextField(
              controller: partController,
              autofocus: true,
              keyboardType: const TextInputType.numberWithOptions(decimal: true),
              decoration: _paymentFieldDecoration('Amount (£)'),
            ),
          ],
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(dialogContext), child: const Text('Cancel')),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: green, foregroundColor: Colors.white),
            onPressed: () {
              final parsed = double.tryParse(partController.text.trim());
              if (parsed == null || parsed <= 0 || parsed >= widget.invoice.balance + 0.001) {
                ScaffoldMessenger.of(context).showSnackBar(SnackBar(
                  content: Text('Enter an amount greater than £0 and less than the balance due.', style: font),
                  backgroundColor: red,
                ));
                return;
              }
              Navigator.pop(dialogContext, parsed);
            },
            child: const Text('Apply amount'),
          ),
        ],
      ),
    );
    partController.dispose();
    if (value != null && mounted) {
      setState(() => _amountController.text = value.toStringAsFixed(2));
    }
  }

  Future<void> _confirmPayment() async {
    final amount = double.tryParse(_amountController.text.trim()) ?? 0;
    if (amount <= 0 || amount > widget.invoice.balance || _paidByController.text.trim().isEmpty) return;

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        backgroundColor: Colors.white,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: Text('Confirm payment?', style: font.copyWith(
          color: navy, fontSize: 18, fontWeight: FontWeight.w800,
        )),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Please review the payment details before recording.',
              style: font.copyWith(color: const Color(0xFF625D66), fontSize: 12)),
            const SizedBox(height: 14),
            _confirmationRow('Invoice', widget.invoice.number),
            _confirmationRow('Amount', '£${amount.toStringAsFixed(2)}'),
            _confirmationRow('Method', _method),
            _confirmationRow('Paid by', _paidByController.text.trim()),
            const Divider(height: 20),
            _confirmationRow('Remaining balance',
              '£${(widget.invoice.balance - amount).clamp(0.0, widget.invoice.balance).toStringAsFixed(2)}'),
          ],
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(dialogContext, false), child: const Text('Cancel')),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: green, foregroundColor: Colors.white),
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text('Confirm payment'),
          ),
        ],
      ),
    );

    if (confirmed != true || !mounted) return;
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

  Widget _confirmationRow(String label, String value) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 4),
    child: Row(children: [
      Expanded(child: Text(label, style: font.copyWith(color: const Color(0xFF625D66), fontSize: 12))),
      const SizedBox(width: 8),
      Flexible(child: Text(value, textAlign: TextAlign.right, style: font.copyWith(
        color: navy, fontSize: 12, fontWeight: FontWeight.w800,
      ))),
    ]),
  );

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
      body: _OrderStatusBarArea(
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
    this.customerName,
    this.customerStoreCode,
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
  final String? customerName;
  final String? customerStoreCode;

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
    customerName: customerName ?? customerName,
    customerStoreCode: customerStoreCode ?? customerStoreCode,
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
    required this.customerId,
    required this.isAtStore,
    required this.entryFlow,
    this.verifyStoreLocation,
    this.onReturnToCustomerPage,
    required this.onCartChanged,
  });
  final List<_CartLine> lines;
  final String storeName;
  final String storeCode;
  final String storeAddress;
  final String storeDistance;
  final int? customerId;

  // Temporary frontend flag. Backend GPS validation will set this based on
  // the user's current coordinates and the selected store coordinates.
  final bool isAtStore;
  final OrderEntryFlow entryFlow;
  final Future<bool> Function()? verifyStoreLocation;
  final VoidCallback? onReturnToCustomerPage;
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

  static const String _promotionsApiBase = 'https://backend.rockcliffegrouperp.co.uk/api';

  final TextEditingController _remarkController = TextEditingController();
  final List<Map<String, dynamic>> _promotions = [];
  Map<String, dynamic>? _appliedPromotion;
  bool _isLoadingPromotions = false;
  bool _promotionsLoaded = false;
  String? _promoMessage;
  bool _isPlacing = false;

  late List<_CartLine> _cartLines;
  TextStyle get font => AppFonts.jakarta();

  double get subtotal =>
      _cartLines.fold(0, (sum, line) => sum + line.lineTotal);
  int get totalItems =>
      _cartLines.fold<int>(0, (sum, line) => sum + line.quantity);

  @override
  void initState() {
    super.initState();
    _cartLines = List<_CartLine>.from(widget.lines);
    _loadPromotions();
  }

  double _number(dynamic value) {
    if (value is num) return value.toDouble();
    return double.tryParse(value?.toString().replaceAll(',', '') ?? '') ?? 0;
  }

  bool _isTrue(dynamic value) =>
      value == true || value == 1 || value.toString().toLowerCase() == 'true' || value.toString() == '1';

  Future<void> _loadPromotions() async {
    if (_isLoadingPromotions) return;
    setState(() => _isLoadingPromotions = true);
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
        if (decoded is! Map) throw Exception('Invalid promotions API response.');
        dynamic payload = decoded['data'] ?? decoded;
        if (payload is Map) {
          final rows = payload['data'] ?? payload['items'] ?? payload['promotions'];
          if (rows is List) {
            loaded.addAll(rows.whereType<Map>().map((row) => Map<String, dynamic>.from(row)));
          }
          lastPage = int.tryParse('${payload['last_page'] ?? 1}') ?? 1;
        } else if (payload is List) {
          loaded.addAll(payload.whereType<Map>().map((row) => Map<String, dynamic>.from(row)));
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
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _isLoadingPromotions = false;
        _promoMessage = error.toString().replaceFirst('Exception: ', '');
      });
    }
  }

  bool _promotionIsCurrentlyValid(Map<String, dynamic> promotion) {
    if (!_isTrue(promotion['is_active'])) return false;
    final today = DateTime.now();
    final startRaw = (promotion['start_date'] ?? '').toString();
    final endRaw = (promotion['end_date'] ?? '').toString();
    final start = startRaw.isEmpty ? null : DateTime.tryParse(startRaw);
    final end = endRaw.isEmpty ? null : DateTime.tryParse(endRaw);
    if (start != null && today.isBefore(DateTime(start.year, start.month, start.day))) return false;
    if (end != null && today.isAfter(DateTime(end.year, end.month, end.day, 23, 59, 59))) return false;

    final allClients = _isTrue(promotion['all_clients']);
    final rawClientIds = promotion['client_ids'];
    final clientIds = rawClientIds is List
        ? rawClientIds.map((v) => v.toString()).toSet()
        : <String>{};
    if (!allClients && (widget.customerId == null ||
        !clientIds.contains(widget.customerId.toString()))) {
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
    final codes = rawCodes is List
        ? rawCodes.map((v) => v.toString().trim().toUpperCase()).toSet()
        : <String>{};
    final eligibleLines = _cartLines.where((line) =>
        codes.isEmpty || codes.contains(line.product.code.trim().toUpperCase()));
    final eligibleSubtotal = eligibleLines.fold<double>(0, (sum, line) => sum + line.lineTotal);
    final eligibleQty = eligibleLines.fold<int>(0, (sum, line) => sum + line.quantity);
    final minOrder = _number(promotion['min_order']);
    final minQty = int.tryParse('${promotion['min_qty'] ?? 0}') ?? 0;
    if (eligibleSubtotal <= 0 || subtotal < minOrder || eligibleQty < minQty) return 0;

    final type = (promotion['promo_type'] ?? '').toString().toLowerCase();
    if (type == 'percentage' || type == 'percent') {
      final pct = _number(promotion['pct']);
      if (pct <= 0) return 0;
      return (eligibleSubtotal * pct / 100).clamp(0, eligibleSubtotal).toDouble();
    }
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



  bool get _promoApplied => _appliedPromotion != null && discount > 0;
  String get _appliedPromoCode => (_appliedPromotion?['code'] ?? '').toString();
  double get discount => _appliedPromotion == null ? 0 : _discountFor(_appliedPromotion!);
  double get orderTotal => (subtotal - discount).clamp(0, subtotal).toDouble();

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

  void _setCartLineQuantity(_CartLine line, String rawValue) {
    final value = int.tryParse(rawValue.trim());
    if (value == null || value < 0 || value > 99999) return;
    setState(() {
      final index = _cartLines.indexWhere(
        (item) => item.product.code == line.product.code,
      );
      if (index < 0) return;
      if (value == 0) {
        _cartLines.removeAt(index);
      } else {
        _cartLines[index] = _CartLine(product: line.product, quantity: value);
      }
      _syncCart();
    });
    _refreshPromotionForCart();
  }

  String _createdOrderReference = 'Not returned by server';

  String _orderReference(Map<String, dynamic> response) {
    final data = response['data'];
    final candidates = [response['order'], if (data is Map) data['order'], data, response];
    for (final candidate in candidates) {
      if (candidate is! Map) continue;
      final number = candidate['order_number']?.toString().trim() ?? '';
      if (number.isNotEmpty) return number;
    }
    for (final candidate in candidates) {
      if (candidate is! Map) continue;
      final id = (candidate['order_id'] ?? candidate['id'])?.toString().trim() ?? '';
      if ((int.tryParse(id) ?? 0) > 0) return id;
    }
    return 'Not returned by server';
  }

  Future<String?> _submitOrderToApi(String visitType) async {
    try {
      if (_cartLines.isEmpty) {
        return 'Your cart is empty.';
      }

      final lines = _cartLines.map((line) => <String, dynamic>{
        'code': line.product.code,
        'qty': line.quantity,
        'price': line.product.price,
      }).toList();

      final clientId = widget.customerId;
      if (clientId == null || clientId <= 0) {
        return 'Selected customer ID is missing. Please select a customer again.';
      }
      final placedBy = await TokenStorage.getUserId();
      if (placedBy == null || placedBy <= 0) {
        return 'Logged-in user ID not found. Please login again.';
      }

      final response = await OrderApiService.createOrder(
        clientId: clientId,
        placedBy: placedBy,
        orderDate: DateTime.now().toIso8601String().substring(0, 10),
        status: 'Pending',
        promoCode: _promoApplied ? _appliedPromoCode : '',
        clientRemark: _remarkController.text.trim(),
        visitType: visitType, // API values used by this app: onsite / offsite
        lines: lines,
      );
      _createdOrderReference = _orderReference(response);
      return null;
    } catch (e) {
      return e.toString().replaceFirst('Exception: ', '');
    }
  }

  Future<void> _placeOrder() async {
    if (_cartLines.isEmpty || _isPlacing || _isLoadingPromotions) return;
    if (!_promotionsLoaded) {
      await _loadPromotions();
      if (!mounted || !_promotionsLoaded) return;
    }
    _refreshPromotionForCart();

    bool atSelectedStore = widget.isAtStore;
    if (widget.verifyStoreLocation != null) {
      try {
        atSelectedStore = await widget.verifyStoreLocation!();
      } catch (_) {
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              'Unable to verify GPS location. Please try again.',
              style: font,
            ),
            backgroundColor: burgundy,
          ),
        );
        return;
      }
      if (!mounted) return;
    }

    // Dashboard and on-site customer orders are submitted immediately.
    if (widget.entryFlow == OrderEntryFlow.dashboard || atSelectedStore) {
      setState(() => _isPlacing = true);
      final error = await _submitOrderToApi(
        widget.entryFlow == OrderEntryFlow.dashboard
            ? (atSelectedStore ? 'onsite' : 'offsite')
            : 'onsite',
      );
      if (!mounted) return;
      setState(() => _isPlacing = false);

      if (error != null) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(error, style: font),
            backgroundColor: burgundy,
            behavior: SnackBarBehavior.floating,
          ),
        );
        return;
      }

      _confirmOrder(
        widget.entryFlow == OrderEntryFlow.dashboard
            ? (atSelectedStore ? 'onsite' : 'offsite')
            : 'onsite',
      );
      return;
    }

    // Customer Page off-site orders retain the existing confirmation screen.
    final placedItems = totalItems;
    final placedTotal = orderTotal;
    final orderNavigator = Navigator.of(context);
    final messenger = ScaffoldMessenger.of(context);

    orderNavigator.pushReplacement(
      MaterialPageRoute(
        builder: (_) => _OffsiteOrderConfirmationScreen(
          itemCount: placedItems,
          orderTotal: placedTotal,
          storeName: widget.storeName,
          storeDistance: widget.storeDistance,
          onGoBack: () {
            final returnToCustomer = widget.onReturnToCustomerPage;
            if (returnToCustomer != null) {
              returnToCustomer();
            } else if (orderNavigator.mounted && orderNavigator.canPop()) {
              orderNavigator.pop();
            }
          },
          verifyStoreLocation: widget.verifyStoreLocation,
          onConfirm: () async {
            final error = await _submitOrderToApi('offsite');
            if (error != null) {
              messenger.showSnackBar(
                SnackBar(
                  content: Text(error, style: font),
                  backgroundColor: burgundy,
                  behavior: SnackBarBehavior.floating,
                ),
              );
              return;
            }

            widget.onCartChanged({});
            orderNavigator.pushReplacement(
              MaterialPageRoute(
                builder: (_) => _OrderPlacedScreen(
                  itemCount: placedItems,
                  orderTotal: placedTotal,
                  orderType: 'offsite',
                  orderReference: _createdOrderReference,
                  storeName: widget.storeName,
                  entryFlow: widget.entryFlow,
                ),
              ),
            );
          },
        ),
      ),
    );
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
          orderReference: _createdOrderReference,
          storeName: widget.storeName,
          entryFlow: widget.entryFlow,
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
      appBar: AppBar(
        systemOverlayStyle: _orderStatusBarStyle,
        flexibleSpace: const _OrderStatusBarBackground(),
        backgroundColor: AppColors.header,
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
                  'AUTOMATIC OFFER',
                  style: font.copyWith(
                    color: Colors.white,
                    fontSize: compact ? 11 : 13,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                SizedBox(height: compact ? 7 : 10),
                Container(
                  width: double.infinity,
                  padding: EdgeInsets.all(compact ? 11 : 14),
                  decoration: BoxDecoration(
                    color: Colors.white.withValues(alpha: .12),
                    borderRadius: BorderRadius.circular(15),
                    border: Border.all(color: Colors.white.withValues(alpha: .4)),
                  ),
                  child: Row(
                    children: [
                      const Icon(Icons.local_offer_rounded, color: Colors.white),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          _isLoadingPromotions
                              ? 'Loading available offers...'
                              : (_promoMessage ?? 'No active offers available for this store.'),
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
                    '${_appliedPromoCode.isEmpty ? 'Offer' : _appliedPromoCode} discount',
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
                            ? '$_appliedPromoCode offer discount applied.'
                            : 'Available offers are checked automatically for this customer and cart.', 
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
                    onPressed: (_cartLines.isEmpty || _isPlacing)
                        ? null
                        : _placeOrder,
                    icon: _isPlacing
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
                      _isPlacing ? 'Placing order...' : 'Place order',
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
                      width: compact ? 45 : 52,
                      height: 38,
                      child: Center(
                        child: TextFormField(
                          key: ValueKey('cart-qty-${line.product.code}'),
                          initialValue: '${line.quantity}',
                          textAlign: TextAlign.center,
                          showCursor: false,
                          keyboardType: TextInputType.number,
                          inputFormatters: [FilteringTextInputFormatter.digitsOnly, LengthLimitingTextInputFormatter(5)],
                          style: font.copyWith(
                            color: navy,
                            fontSize: compact ? 12 : 13,
                            fontWeight: FontWeight.w800,
                          ),
                          decoration: const InputDecoration(
                            border: InputBorder.none,
                            contentPadding: EdgeInsets.zero,
                            isDense: true,
                          ),
                          textInputAction: TextInputAction.done,
                          onChanged: (value) {
                            final parsed = int.tryParse(value);
                            if (parsed == null || parsed < 0 || parsed > 99999) return;
                            final index = _cartLines.indexWhere(
                              (item) => item.product.code == line.product.code,
                            );
                            if (index >= 0) {
                              _cartLines[index] = _CartLine(
                                product: line.product,
                                quantity: parsed,
                              );
                              _syncCart();
                              setState(() {});
                            }
                          },
                          onFieldSubmitted: (value) {
                            _setCartLineQuantity(line, value);
                            FocusScope.of(context).unfocus();
                          },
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
      appBar: AppBar(
        systemOverlayStyle: _orderStatusBarStyle,
        flexibleSpace: const _OrderStatusBarBackground(),
        backgroundColor: AppColors.header,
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



class _OffsiteOrderConfirmationScreen extends StatefulWidget {
  const _OffsiteOrderConfirmationScreen({
    required this.itemCount,
    required this.orderTotal,
    required this.storeName,
    required this.storeDistance,
    required this.onGoBack,
    required this.onConfirm,
    required this.verifyStoreLocation,
  });

  final int itemCount;
  final double orderTotal;
  final String storeName;
  final String storeDistance;
  final VoidCallback onGoBack;
  final Future<void> Function() onConfirm;
  final Future<bool> Function()? verifyStoreLocation;

  @override
  State<_OffsiteOrderConfirmationScreen> createState() =>
      _OffsiteOrderConfirmationScreenState();
}

class _OffsiteOrderConfirmationScreenState
    extends State<_OffsiteOrderConfirmationScreen> {
  static const navy = AppColors.navy;
  static const burgundy = AppColors.primary;
  static const background = AppColors.roseBackground;

  bool _checkingLocation = false;

  TextStyle get font => AppFonts.jakarta();

  Future<void> _confirmOffsiteOrder() async {
    if (_checkingLocation) return;
    // Mode: the customer distance is sample data, not a live GPS reading.
    setState(() => _checkingLocation = true);
    try {
      await widget.onConfirm();
    } finally {
      if (mounted) setState(() => _checkingLocation = false);
    }
  }

  Widget _detailRow(IconData icon, String label, String value,
      {Color valueColor = navy}) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 11),
      child: Row(
        children: [
          Icon(icon, size: 19, color: const Color(0xFF7791B8)),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              label,
              style: font.copyWith(
                color: const Color(0xFF7D8797),
                fontSize: 13,
                fontWeight: FontWeight.w500,
              ),
            ),
          ),
          const SizedBox(width: 10),
          Flexible(
            child: Text(
              value,
              textAlign: TextAlign.right,
              style: font.copyWith(
                color: valueColor,
                fontSize: 13,
                fontWeight: FontWeight.w800,
              ),
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final distanceText = widget.storeDistance.trim().isEmpty
        ? 'Not available'
        : widget.storeDistance;

    return Scaffold(
      backgroundColor: background,
      body: _OrderStatusBarArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(20),
            child: Container(
              width: double.infinity,
              padding: const EdgeInsets.fromLTRB(22, 24, 22, 20),
              decoration: BoxDecoration(
                color: const Color(0xFFFFFEFC),
                borderRadius: BorderRadius.circular(24),
                border: Border.all(color: const Color(0xFFECE5DC)),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withValues(alpha: .06),
                    blurRadius: 22,
                    offset: const Offset(0, 8),
                  ),
                ],
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    width: 76,
                    height: 76,
                    decoration: BoxDecoration(
                      color: const Color(0xFFFFF0DF),
                      borderRadius: BorderRadius.circular(22),
                    ),
                    child: const Icon(
                      Icons.location_off_rounded,
                      color: Color(0xFFC66A08),
                      size: 39,
                    ),
                  ),
                  const SizedBox(height: 17),
                  Text(
                    'You are not at the store',
                    textAlign: TextAlign.center,
                    style: font.copyWith(
                      color: navy,
                      fontSize: 20,
                      fontWeight: FontWeight.w900,
                    ),
                  ),
                  const SizedBox(height: 9),
                  Text(
                    'This order will be saved as OFFSITE because the selected customer is different from your login store.',
                    textAlign: TextAlign.center,
                    style: font.copyWith(
                      color: const Color(0xFF71809A),
                      fontSize: 12.5,
                      height: 1.5,
                    ),
                  ),
                  const SizedBox(height: 12),
                  Text(
                    'Location: $distanceText away from ${widget.storeName}. This is sample distance data, not live GPS.',
                    textAlign: TextAlign.center,
                    style: font.copyWith(
                      color: const Color(0xFF8A5A20),
                      fontSize: 11.5,
                      height: 1.45,
                    ),
                  ),
                  const SizedBox(height: 18),
                  _detailRow(
                    Icons.storefront_rounded,
                    'Client',
                    widget.storeName,
                  ),
                  _detailRow(
                    Icons.route_rounded,
                    'Distance from store',
                    distanceText,
                    valueColor: const Color(0xFFC07818),
                  ),
                  _detailRow(
                    Icons.currency_pound_rounded,
                    'Order total',
                    '£${widget.orderTotal.toStringAsFixed(2)}',
                  ),
                  _detailRow(
                    Icons.sell_outlined,
                    'Visit type',
                    'OFFSITE',
                    valueColor: const Color(0xFFC07818),
                  ),
                  const SizedBox(height: 18),
                  Row(
                    children: [
                      Expanded(
                        child: TextButton.icon(
                          onPressed: widget.onGoBack,
                          icon: const Icon(Icons.arrow_back_rounded, size: 18),
                          label: const Text('Go back'),
                          style: TextButton.styleFrom(
                            foregroundColor: navy,
                            padding: const EdgeInsets.symmetric(vertical: 14),
                          ),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        flex: 2,
                        child: SizedBox(
                          height: 50,
                          child: ElevatedButton.icon(
                            onPressed: _checkingLocation ? null : _confirmOffsiteOrder,
                            icon: _checkingLocation
                                ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                                : const Icon(Icons.check_rounded, size: 18),
                            label: Text(
                              _checkingLocation ? 'Placing order...' : 'Place as OFFSITE',
                              maxLines: 1,
                              style: font.copyWith(
                                fontSize: 12,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                            style: ElevatedButton.styleFrom(
                              backgroundColor: burgundy,
                              foregroundColor: Colors.white,
                              elevation: 0,
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(13),
                              ),
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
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
    required this.storeName,
    required this.entryFlow,
  });

  final int itemCount;
  final double orderTotal;
  final String orderType;
  final String orderReference;
  final String storeName;
  final OrderEntryFlow entryFlow;


  static const burgundy = AppColors.primary;
  static const green = Color(0xFF176B3B);
  static const background = AppColors.roseBackground;

  TextStyle get font => AppFonts.jakarta();

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: background,
      body: _OrderStatusBarArea(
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
                        _successDetail('Order ID', orderReference, color: const Color(0xFF2456A6)),
                        const SizedBox(height: 9),
                        _successDetail('Store', storeName),
                        const SizedBox(height: 9),
                        _successDetail('Order type', orderType == 'offsite' ? 'OFFSITE ORDER' : 'ON-SITE ORDER'),
                        const SizedBox(height: 9),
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
          Flexible(child: Text(value,
              textAlign: TextAlign.right,
              style: font.copyWith(
                  fontSize: 12,
                  color: color,
                  fontWeight: FontWeight.w700))),
        ],
      );
}




const _orderStatusBarStyle = SystemUiOverlayStyle(
  statusBarColor: Colors.transparent,
  statusBarIconBrightness: Brightness.light,
  statusBarBrightness: Brightness.dark,
);

class _OrderStatusBarArea extends StatelessWidget {
  const _OrderStatusBarArea({required this.child, this.bottom = true});
  final Widget child;
  final bool bottom;

  @override
  Widget build(BuildContext context) {
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: _orderStatusBarStyle,
      child: Stack(
        fit: StackFit.expand,
        children: [
          Positioned(
            top: 0, left: 0, right: 0,
            height: MediaQuery.paddingOf(context).top,
            child: const ColoredBox(color: AppColors.header),
          ),
          SafeArea(bottom: bottom, child: child),
        ],
      ),
    );
  }
}

class _OrderStatusBarBackground extends StatelessWidget {
  const _OrderStatusBarBackground();

  @override
  Widget build(BuildContext context) {
    return Align(
      alignment: Alignment.topCenter,
      child: SizedBox(
        width: double.infinity,
        height: MediaQuery.paddingOf(context).top,
        child: const ColoredBox(color: AppColors.header),
      ),
    );
  }
}
