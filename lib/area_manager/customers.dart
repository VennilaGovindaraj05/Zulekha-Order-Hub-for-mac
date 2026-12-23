import 'package:zulekha_food_app_v2/common/app_colour.dart';
import 'package:zulekha_food_app_v2/common/app_header.dart';
import 'package:zulekha_food_app_v2/common/app_refresh.dart';
import 'package:zulekha_food_app_v2/common/app_sizes.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:geolocator/geolocator.dart';
import 'package:zulekha_food_app_v2/services/area_manager_customers_api.dart';
import 'package:zulekha_food_app_v2/area_manager/am_placeorder.dart';

class CustomerPage extends StatefulWidget {
  const CustomerPage({
    super.key,
    this.onEnterStore,
    this.onCheckIn,
    this.loggedInStoreCode,
    this.customers,
    this.verifyStoreLocation,
    this.onBack,
    this.dashboardSelectedTab = 1,
    this.onDashboardTabTap,
  });

  /// Legacy callback retained for compatibility.
  final ValueChanged<StoreCustomer>? onEnterStore;

  /// Logged-in store code.
  final String? loggedInStoreCode;

  /// Legacy customer list; assigned customers come from the API.
  final List<StoreCustomer>? customers;

  /// Optional GPS verifier retained for compatibility.
  final Future<bool> Function(StoreCustomer customer)? verifyStoreLocation;

  /// Returns to the dashboard when this page is hosted inside its tab stack.
  final VoidCallback? onBack;

  /// Dashboard tab navigation.
  final int dashboardSelectedTab;
  final ValueChanged<int>? onDashboardTabTap;

  /// Optional callback for the existing check-in flow.
  final ValueChanged<StoreCustomer>? onCheckIn;

  @override
  State<CustomerPage> createState() => _CustomerPageState();
}

class StoreCustomer {
  const StoreCustomer({
    required this.name,
    required this.address,
    required this.distance,
    required this.outstanding,
    required this.lastVisit,
    required this.code,
    this.customerId,
    this.plannedVisitDays = const [],
    this.latitude,
    this.longitude,
  });

  /// Registered coordinates for this customer store. Required for GPS check-in.
  final int? customerId;
  final List<String> plannedVisitDays;
  final double? latitude;
  final double? longitude;

  final String name;
  final String address;
  final String distance;
  final String outstanding;
  final String lastVisit;
  final String code;
}

class _CustomerPageState extends State<CustomerPage> {
  static const Color headerPink = AppColors.header;
  static const Color burgundy = AppColors.primary;
  static const Color red = AppColors.primary;
  static const Color navy = AppColors.navy;
  static const Color muted = Color(0xFF000000);
  static const Color pageBg = AppColors.roseBackground;
  static const Color line = AppColors.border;
  static const Color softPink = Color(0xFFF6E8ED);

  final TextEditingController _searchController = TextEditingController();

  // Only one customer store can be checked in at a time.
  final String? _activeCheckInStoreCode = null;
  final DateTime? _activeCheckInAt = null;
  final Map<String, String> _storeNotices = {};

  List<StoreCustomer> _customers = [];
  bool _loading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _loadCustomers();
  }

  Future<Position> _currentPosition() async {
    if (!await Geolocator.isLocationServiceEnabled()) {
      throw Exception('Please enable device location.');
    }
    var permission = await Geolocator.checkPermission();
    if (permission == LocationPermission.denied) {
      permission = await Geolocator.requestPermission();
    }
    if (permission != LocationPermission.whileInUse &&
        permission != LocationPermission.always) {
      throw Exception('Allow location permission in device settings.');
    }
    return Geolocator.getCurrentPosition().timeout(const Duration(seconds: 20));
  }

  String _text(dynamic value, [String fallback = '']) {
    final text = value?.toString().trim() ?? '';
    return text.isEmpty ? fallback : text;
  }

  double? _number(dynamic value) => double.tryParse(_text(value));

  StoreCustomer _fromApi(Map<String, dynamic> data) {
    final id = int.tryParse(_text(data['customer_id']));
    final distance = _number(data['distance_miles']);
    final amount = _number(data['outstanding_amount']);
    final currency = _text(data['currency'], 'GBP');
    final prefix = currency == 'GBP' ? '£' : '$currency ';
    final visit = _text(data['last_visit_date']);
    final days = data['planned_visit_days'];
    return StoreCustomer(
      customerId: id,
      name: _text(data['customer_name'], 'Unnamed customer'),
      code: _text(data['customer_code']),
      address: _text(data['address'], 'Address unavailable'),
      distance: distance == null ? 'Distance unavailable' : '${distance.toStringAsFixed(1)} mi',
      outstanding: amount == null ? 'Unavailable' : '$prefix${amount.toStringAsFixed(2)}',
      lastVisit: visit.isEmpty ? 'Last visit unavailable' : 'Last visit: $visit',
      latitude: _number(data['latitude']),
      longitude: _number(data['longitude']),
      plannedVisitDays: days is List ? days.whereType<String>().toList() : const [],
    );
  }

  Future<void> _loadCustomers() async {
    if (!mounted) return;
    setState(() { _loading = true; _error = null; });
    try {
      final position = await _currentPosition();
      if (!mounted) return;
      final records = await AreaManagerCustomersApi.fetchCustomers(
        latitude: position.latitude, longitude: position.longitude,
      );
      if (!mounted) return;
      setState(() {
        _customers = records.map(_fromApi).toList();
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _customers = [];
        _error = e.toString().replaceFirst('Exception: ', '');
        _loading = false;
      });
    }
  }

  List<StoreCustomer> get _filteredCustomers {
    final query = _searchController.text.trim().toLowerCase();
    final result = _customers.where((customer) {
      return query.isEmpty ||
          customer.name.toLowerCase().contains(query) ||
          customer.address.toLowerCase().contains(query) ||
          customer.code.toLowerCase().contains(query);
    }).toList();

    // Sort by distance.
    result.sort((a, b) => _distanceValue(a.distance)
        .compareTo(_distanceValue(b.distance)));
    return result;
  }

  double _distanceValue(String value) {
    return double.tryParse(value.replaceAll(RegExp(r'[^0-9.]'), '')) ?? 9999;
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  void _placeOrder(StoreCustomer customer) {
    if (customer.customerId == null || customer.customerId! <= 0 || customer.code.isEmpty) {
      _showMessage('Customer ID or code is unavailable.');
      return;
    }
    final isCheckedIn = _activeCheckInStoreCode != null &&
        _activeCheckInStoreCode.trim().toUpperCase() ==
            customer.code.trim().toUpperCase();

    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => PlaceOrderScreen(
          isAtStore: isCheckedIn,
          storeName: customer.name,
          storeCode: customer.code,
          customerId: customer.customerId,
          entryFlow: OrderEntryFlow.customer,
          initialStoreAddress: customer.address,
          initialStoreDistance: customer.distance,
          dashboardSelectedTab: widget.dashboardSelectedTab,
          onDashboardTabTap: widget.onDashboardTabTap,
        ),
      ),
    );
  }

  Future<void> _checkIn(StoreCustomer customer) async {
    _showMessage('Store check-in API is not connected yet.');
  }

  void _showMessage(String message) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(
            message,
            style: const TextStyle(color: Colors.black),
          ),
          behavior: SnackBarBehavior.floating,
          backgroundColor: Colors.white,
          elevation: 6,
        ),
      );
  }

  @override
  Widget build(BuildContext context) {
    final customers = _filteredCustomers;

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: const SystemUiOverlayStyle(
        statusBarColor: Colors.transparent,
        statusBarIconBrightness: Brightness.light,
        statusBarBrightness: Brightness.dark,
      ),
      child: Scaffold(
      backgroundColor: pageBg,
      body: _PageStatusBarArea(
        child: ColoredBox(
            color: pageBg,
        child: AppRefresh(
          color: burgundy,
          onRefresh: _loadCustomers,
          child: ListView(
          physics: const AlwaysScrollableScrollPhysics(parent: ClampingScrollPhysics()),
          padding: EdgeInsets.zero,
          children: [
            _header(),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 22),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  _searchBox(),
                  const SizedBox(height: 10),
                  const SizedBox(height: 12),
                  if (_loading)
                    const Center(child: Padding(padding: EdgeInsets.all(24), child: CircularProgressIndicator(color: burgundy)))
                  else if (_error != null)
                    Column(children: [Text(_error!, textAlign: TextAlign.center), TextButton(onPressed: _loadCustomers, child: const Text('Retry'))])
                  else if (customers.isEmpty)
                    _emptyState()
                  else
                    ...customers.map(_customerCard),
                ],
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

  Widget _header() {
    return Container(
      width: double.infinity,
      height: AppSizes.header,
      padding: const EdgeInsets.symmetric(horizontal: 12),
      decoration: const BoxDecoration(
        color: headerPink,
        borderRadius: BorderRadius.vertical(
          bottom: Radius.circular(0),
        ),
      ),
      child: Row(
        children: [
          IconButton(
            onPressed: widget.onBack ??
                () => Navigator.maybePop(context),
            icon: const Icon(Icons.arrow_back_ios_new_rounded,
                color: Colors.white, size: 19),
          ),
          const SizedBox(width: 2),
          const Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Customers',
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 19,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                SizedBox(height: 3),
              ],
            ),
          ),
          const SizedBox(width: 8),
          SizedBox(
            width: AppSizes.logoWidth,
            child: Image.asset(
              AppHeader.logoAsset,
              width: AppSizes.logoWidth,
              height: AppSizes.logoHeight,
              fit: BoxFit.contain,
              alignment: Alignment.centerRight,
              errorBuilder: (_, _, _) => const Icon(
                Icons.storefront, color: Colors.white,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _searchBox() {
    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(13),
        border: Border.all(color: line),
      ),
      child: TextField(
        controller: _searchController,
        onChanged: (_) => setState(() {}),
        style: const TextStyle(color: navy, fontSize: 14),
        decoration: InputDecoration(
          hintText: 'Search customer name, address or code',
          hintStyle: const TextStyle(color: muted, fontSize: 12.5),
          prefixIcon: const Icon(Icons.search_rounded,
              color: burgundy, size: 22),
          suffixIcon: _searchController.text.isEmpty
              ? null
              : IconButton(
                  onPressed: () {
                    _searchController.clear();
                    setState(() {});
                  },
                  icon: const Icon(Icons.close_rounded,
                      color: muted, size: 19),
                ),
          border: InputBorder.none,
          contentPadding:
              const EdgeInsets.symmetric(horizontal: 12, vertical: 14),
        ),
      ),
    );
  }

  Widget _customerCard(StoreCustomer customer) {
    return Container(
      margin: const EdgeInsets.only(bottom: 14),
      padding: const EdgeInsets.fromLTRB(18, 17, 18, 15),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(19),
        border: Border.all(color: line, width: 1),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 50,
                height: 50,
                decoration: BoxDecoration(
                  color: softPink,
                  borderRadius: BorderRadius.circular(15),
                ),
                child: const Icon(Icons.location_pin,
                    color: navy, size: 25),
              ),
              const SizedBox(width: 13),
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.only(top: 3),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        customer.name.split(' ').map((word) {
                          if (word.isEmpty) return word;
                          return word[0].toUpperCase() +
                              word.substring(1).toLowerCase();
                        }).join(' '),
                        style: const TextStyle(
                          color: navy,
                          fontSize: 15.5,
                          fontWeight: FontWeight.w800,
                          fontStyle: FontStyle.normal,
                        ),
                      ),
                      if (customer.plannedVisitDays.isNotEmpty) ...[
                        const SizedBox(height: 6),
                        Wrap(
                          spacing: 6,
                          runSpacing: 5,
                          children: customer.plannedVisitDays.map(
                            (day) => Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 7,
                                vertical: 4,
                              ),
                              decoration: BoxDecoration(
                                color: const Color(0xFFE7F6EE),
                                borderRadius: BorderRadius.circular(6),
                                border: Border.all(
                                  color: const Color(0xFF48A879),
                                ),
                              ),
                              child: Text(
                                day,
                                style: const TextStyle(
                                  color: AppColors.success,
                                  fontSize: 9.5,
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                            ),
                          ).toList(),
                        ),
                      ],
                      const SizedBox(height: 2),
                      Text(
                        '${customer.address} · ${customer.distance}',
                        style: const TextStyle(
                          color: muted,
                          fontSize: 12.5,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        customer.lastVisit,
                        style: const TextStyle(
                          color: muted,
                          fontSize: 12.5,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          const Divider(height: 1, color: line),
          const SizedBox(height: 10),
          Row(
            children: [
              const Text(
                'Outstanding',
                style: TextStyle(
                  color: navy,
                  fontSize: 14,
                  fontWeight: FontWeight.w500,
                ),
              ),
              const Spacer(),
              Text(
                customer.outstanding,
                style: const TextStyle(
                  color: red,
                  fontSize: 14,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ],
          ),
          const SizedBox(height: 13),
          if (_activeCheckInStoreCode == customer.code) ...[
            _checkInNotice(
              'You are checked in at this store. Check out before visiting another store.',
              success: true,
            ),
            const SizedBox(height: 9),
          ] else if (_storeNotices.containsKey(customer.code)) ...[
            _checkInNotice(_storeNotices[customer.code]!),
            const SizedBox(height: 9),
          ],
          const SizedBox(height: 4),
          Row(
            children: [
              Expanded(
                child: SizedBox(
                  height: 49,
                  child: OutlinedButton.icon(
                    onPressed: () => _checkIn(customer),
                    icon: Icon(
                      _activeCheckInStoreCode == customer.code
                          ? Icons.logout_rounded
                          : Icons.login_rounded,
                      size: 18,
                    ),
                    label: FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Text(
                        _activeCheckInStoreCode == customer.code
                            ? 'Check out / Leave store'
                            : 'Enter store / Check in',
                        maxLines: 1,
                      ),
                    ),
                    style: OutlinedButton.styleFrom(
                      backgroundColor: const Color(0xFF176B3B),
                      foregroundColor: Colors.white,
                      side: const BorderSide(color: Color(0xFF176B3B), width: 1),
                      elevation: 0,
                      padding: const EdgeInsets.symmetric(horizontal: 8),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                      textStyle: const TextStyle(fontSize: 13, fontWeight: FontWeight.w700),
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: SizedBox(
                  height: 49,
                  child: ElevatedButton.icon(
                    onPressed: () => _placeOrder(customer),
                    icon: const Icon(Icons.shopping_cart_outlined, size: 18),
                    label: const FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Text('Place Order', maxLines: 1),
                    ),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: burgundy,
                      foregroundColor: Colors.white,
                      elevation: 0,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                      textStyle: const TextStyle(fontSize: 13, fontWeight: FontWeight.w700),
                    ),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          if (_activeCheckInStoreCode == customer.code) ...[
            Row(
              children: [
                const Icon(Icons.check_circle, color: Color(0xFF176B3B), size: 15),
                const SizedBox(width: 5),
                Text(
                  'Checked in · ${TimeOfDay.fromDateTime(_activeCheckInAt!).format(context)}',
                  style: const TextStyle(
                    color: Color(0xFF176B3B),
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 7),
          ],
        ],
      ),
    );
  }

  Widget _checkInNotice(String message, {bool success = false}) {
    final foreground = success ? const Color(0xFF176B3B) : const Color(0xFFB4234D);
    final fill = success ? const Color(0xFFE8F5EC) : const Color(0xFFFFF0F3);
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 9),
      decoration: BoxDecoration(
        color: fill,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: foreground.withValues(alpha: .18)),
      ),
      child: Text(
        message,
        style: TextStyle(
          color: foreground,
          fontSize: 11.5,
          height: 1.35,
          fontWeight: FontWeight.w700,
        ),
      ),
    );
  }

  Widget _emptyState() {
    return Container(
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: line),
      ),
      child: Column(
        children: [
          const Icon(Icons.person_search_rounded, color: muted, size: 32),
          SizedBox(height: 8),
          Text(
            _customers.isEmpty ? 'No assigned customers' : 'No customers found',
            style: TextStyle(
              color: navy,
              fontSize: 14,
              fontWeight: FontWeight.w700,
            ),
          ),
          SizedBox(height: 4),
          Text(
            _customers.isEmpty ? 'Assigned customers will appear here.' : 'Try another customer name, address or code.',
            textAlign: TextAlign.center,
            style: TextStyle(color: muted, fontSize: 12),
          ),
        ],
      ),
    );
  }
}

// Top status bar background.
class _PageStatusBarArea extends StatelessWidget {
  const _PageStatusBarArea({required this.child}) : bottom = true;
  final Widget child;
  final bool bottom;

  @override
  Widget build(BuildContext context) {
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: const SystemUiOverlayStyle(
        statusBarColor: Colors.transparent,
        statusBarIconBrightness: Brightness.light,
        statusBarBrightness: Brightness.dark,
      ),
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
