
import 'package:zulekha_food_app_v2/common/app_loading.dart';
import 'package:zulekha_food_app_v2/common/app_bottom_nav.dart';
import 'package:zulekha_food_app_v2/common/app_refresh.dart';
import 'package:zulekha_food_app_v2/common/app_colour.dart';
import 'package:zulekha_food_app_v2/common/app_header.dart';
import 'package:zulekha_food_app_v2/common/app_font.dart';

import 'dart:convert';

import 'package:http/http.dart' as http;
import 'package:zulekha_food_app_v2/services/token_storage.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:zulekha_food_app_v2/login/login_screen.dart';
import 'package:zulekha_food_app_v2/client/place_order_screen.dart';
import 'package:zulekha_food_app_v2/client/ordersdetails.dart';
import 'package:zulekha_food_app_v2/client/client_invoice.dart';
import 'package:zulekha_food_app_v2/client/account_statement.dart';
import 'package:zulekha_food_app_v2/client/myoffere.dart';
import 'package:zulekha_food_app_v2/client/mydetails.dart';
import 'package:zulekha_food_app_v2/client/contact_support.dart';

import 'package:zulekha_food_app_v2/services/client_dashboard_service.dart';


class ClientDashboard extends StatefulWidget {
  const ClientDashboard({super.key, this.userName = 'Customer', this.customerId});
  final String userName;
  final int? customerId;
  static const Color burgundy = AppColors.primary;
  static const Color accent = AppColors.primary;
  static const Color pageBackground = AppColors.roseBackground;
  static const Color navy = AppColors.navy;
  static const Color muted = Color(0xFF374151);
  static const Color border = AppColors.border;
  static const Color paleRose = Color(0xFFF7E8ED);

  // Track the actual dashboard route, not the first route in the stack.
  static final _homeRoutes = Expando<ModalRoute<dynamic>>();
  static final _homeCustomerIds = Expando<int>();
  static final _homeNames = Expando<String>();

  static void goHome(BuildContext context, int? customerId) {
    final navigator = Navigator.of(context);
    if (customerId == null || customerId <= 0) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please sign in again to open your dashboard.')),
      );
      return;
    }
    final route = _homeRoutes[navigator];
    final sameCustomer = _homeCustomerIds[navigator] == customerId;
    if (sameCustomer && route != null && route.isActive &&
        identical(route.navigator, navigator)) {
      navigator.popUntil((candidate) => identical(candidate, route));
      return;
    }
    navigator.pushAndRemoveUntil(
      MaterialPageRoute<void>(builder: (_) => ClientDashboard(
        customerId: customerId,
        userName: sameCustomer ? (_homeNames[navigator] ?? 'Customer') : 'Customer',
      )),
      (_) => false,
    );
  }

  @override
  State<ClientDashboard> createState() => _ClientDashboardState();
}

class _ClientDashboardState extends State<ClientDashboard> {
  static const burgundy = ClientDashboard.burgundy;
  static const accent = ClientDashboard.accent;
  static const pageBackground = ClientDashboard.pageBackground;
  static const navy = ClientDashboard.navy;
  static const muted = ClientDashboard.muted;
  static const border = ClientDashboard.border;
  static const paleRose = ClientDashboard.paleRose;
  Map<String, dynamic>? _customer;
  List<Map<String, dynamic>>? _orders;
  double? _statementBalance;
  bool _statementLoading = true;
  bool _loading = true;
  bool _refreshing = false;
  bool _pullRefreshing = false;
  final _offersKey = GlobalKey<_DashboardOffersCardState>();

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final route = ModalRoute.of(context);
    final id = widget.customerId;
    if (route != null && id != null && id > 0) {
      final navigator = Navigator.of(context);
      ClientDashboard._homeRoutes[navigator] = route;
      ClientDashboard._homeCustomerIds[navigator] = id;
      ClientDashboard._homeNames[navigator] = widget.userName;
    }
  }

  Future<void> _load() async {
    if (_refreshing || !mounted) return;
    setState(() { _refreshing = true; });
    final statementLoad = _loadStatementBalance();
    final id = widget.customerId;
    if (id == null || id <= 0) {
      await statementLoad;
      debugPrint('Dashboard: authenticated customer ID missing');
      if (mounted) setState(() { _loading = false; _refreshing = false; });
      return;
    }
    Future<void> run<T>(String name, Future<T> Function() fetch,
        void Function(T) apply) async {
      try {
        final value = await fetch().timeout(const Duration(seconds: 30));
        if (mounted) setState(() => apply(value));
      } catch (e) {
        debugPrint('Dashboard $name failed: ${e is StateError ? e.message : e is FormatException ? e.message : e.runtimeType}');
      }
    }
    await Future.wait([
      run('Customer Details', () => ClientDashboardService.getCustomerDetails(id), (v) => _customer = v),
      run('Recent Orders', () => ClientDashboardService.getOrders(id), (v) {
        final sortedOrders = List<Map<String, dynamic>>.of(v);
        DateTime orderDate(Map<String, dynamic> order) =>
            DateTime.tryParse('${order['order_date'] ?? ''}') ??
            DateTime.fromMillisecondsSinceEpoch(0, isUtc: true);
        sortedOrders.sort((a, b) {
          final byDate = orderDate(b).compareTo(orderDate(a));
          if (byDate != 0) return byDate;
          final aId = int.tryParse('${a['id'] ?? ''}') ?? 0;
          final bId = int.tryParse('${b['id'] ?? ''}') ?? 0;
          return bId.compareTo(aId);
        });
        _orders = sortedOrders;
        debugPrint('Dashboard orders loaded: ${v.length}');
      }),
      statementLoad,
    ]);
    if (mounted) setState(() { _loading = false; _refreshing = false; });
  }

  String get _storeName => (_customer?['customer_name'] ?? '').toString().trim();

  String _displayName(String name) {
    final value = name.trim();
    if (value != value.toUpperCase()) return value;
    return value.toLowerCase().replaceAllMapped(
      RegExp(r'(^|[\s(\-])([a-z])'),
      (match) => '${match[1]}${match[2]!.toUpperCase()}',
    );
  }

  double? _number(dynamic v) => double.tryParse('$v');
  Future<void> _loadStatementBalance() async {
    if (!mounted) return;
    setState(() {
      _statementLoading = true;
    });
    try {
      final token = await TokenStorage.getToken();
      if (token == null || token.trim().isEmpty) {
        throw StateError('Login token unavailable');
      }
      final now = DateTime.now();
      String date(DateTime value) => value.toIso8601String().split('T').first;
      final uri = Uri.parse(
        'https://backend.rockcliffegrouperp.co.uk/api/client-portal/account-statement',
      ).replace(queryParameters: {
        'from_date': date(DateTime(now.year, now.month, 1)),
        'to_date': date(now),
      });
      final response = await http.get(uri, headers: {
        'Accept': 'application/json',
        'Authorization': 'Bearer $token',
      }).timeout(const Duration(seconds: 30));
      if (response.statusCode != 200) {
        throw StateError('Statement API failed (${response.statusCode})');
      }
      final decoded = jsonDecode(response.body);
      final statement = decoded is Map ? decoded['client_account_statement'] : null;
      final balance = statement is Map ? _number(statement['balance_due']) : null;
      if (balance == null || !balance.isFinite) {
        throw const FormatException('Statement balance unavailable');
      }
      if (mounted) setState(() => _statementBalance = balance);
    } catch (e) {
      debugPrint('Dashboard statement balance failed: ${e.runtimeType}');
    } finally {
      if (mounted) setState(() => _statementLoading = false);
    }
  }

  String get _balanceLabel {
    if (_statementLoading && _statementBalance == null) return 'Loading...';
    final balance = _statementBalance;
    return balance == null ? '—' : '£${balance.toStringAsFixed(2)}';
  }

  String get _balanceSubtitle => _statementLoading && _statementBalance == null
      ? 'Loading account statement...'
      : _statementBalance == null
          ? 'Account statement unavailable'
          : 'Account statement · Month to date';

  Future<void> _openStatement(BuildContext context) async {
    await Navigator.of(context).push(MaterialPageRoute<void>(
      builder: (_) => const AccountStatementScreen(),
    ));
    if (mounted) await _loadStatementBalance();
  }

  TextStyle get _font => AppFonts.jakarta(fontWeight: FontWeight.w500);

  Future<void> _refreshDashboard() async {
    if (_refreshing || _pullRefreshing || !mounted) return;
    _pullRefreshing = true;
    try {
      await Future.wait<void>([
        _load(),
        if (_offersKey.currentState != null)
          _offersKey.currentState!.refresh().catchError((Object error) {
            debugPrint('Dashboard promotions refresh failed: $error');
          }),
      ]);
    } finally {
      _pullRefreshing = false;
    }
  }

  Future<void> _openOrder(BuildContext context) async {
    await Navigator.of(context).push(MaterialPageRoute<void>(
      builder: (_) => PlaceOrderScreen(clientId: widget.customerId),
    ));
    if (mounted) await _refreshDashboard();
  }

  void _openPage(BuildContext context, Widget page) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(builder: (_) => page),
    );
  }

  // ignore: unused_element
  void _showMessage(BuildContext context, String message) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(message, style: _font),
          backgroundColor: burgundy,
          behavior: SnackBarBehavior.floating,
          margin: const EdgeInsets.all(16),
        ),
      );
  }

  Future<void> _confirmLogout(BuildContext context) async {
    final shouldLogout = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text('Logout?', style: _font.copyWith(fontWeight: FontWeight.w800)),
        content: Text(
          'Are you sure you want to logout?',
          style: _font.copyWith(color: muted),
        ),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: Text('Cancel', style: _font.copyWith(color: muted)),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: accent,
              foregroundColor: Colors.white,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(10),
              ),
            ),
            onPressed: () => Navigator.pop(dialogContext, true),
            child: Text('Logout', style: _font.copyWith(fontWeight: FontWeight.w700)),
          ),
        ],
      ),
    );

    if (shouldLogout != true || !context.mounted) return;

    await TokenStorage.deleteToken();
    if (!context.mounted) return;
    Navigator.of(context).pushAndRemoveUntil(
      MaterialPageRoute<void>(
        builder: (_) => const LoginScreen(),
      ),
      (route) => false,
    );
  }

  @override
  Widget build(BuildContext context) {
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: const SystemUiOverlayStyle(
        statusBarColor: Colors.transparent,
        statusBarIconBrightness: Brightness.light,
        statusBarBrightness: Brightness.dark,
      ),
      child: Scaffold(
        backgroundColor: pageBackground,
        bottomNavigationBar: _buildBottomNavigation(context),
        body: Column(
          children: [
            Container(
              height: MediaQuery.paddingOf(context).top,
              color: AppColors.header,
            ),
            Expanded(
              child: AppRefresh(
                color: accent,
                onRefresh: _refreshDashboard,
                child: ScrollConfiguration(
                behavior: ScrollConfiguration.of(context).copyWith(overscroll: false),
                child: SingleChildScrollView(
                physics: const AlwaysScrollableScrollPhysics(parent: ClampingScrollPhysics()),
                padding: const EdgeInsets.only(bottom: 28),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _buildHeader(context),
                    _buildWelcome(),
                    const SizedBox(height: 16),
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 17),
                      child: Column(
                        children: [
                          _buildBalanceCard(context),
                          const SizedBox(height: 17),
                          _buildActionGrid(context),
                          const SizedBox(height: 17),
                          _buildOffersCard(context),
                          const SizedBox(height: 17),
                          _buildRecentOrders(context),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildBottomNavigation(BuildContext context) {
    return AppBottomNav(

      currentIndex: 0,
      selectedItemColor: accent,
      unselectedItemColor: Colors.black,


      onTap: (index) {
        switch (index) {
          case 1:
            _openOrder(context);
            break;
          case 2:
            _openPage(context, ClientInvoicesScreen(customerId: widget.customerId));
            break;
          case 3:
            _openPage(context, MyOffersScreen(customerId: widget.customerId));
            break;
          case 4:
            _openPage(context, ContactSupportScreen(customerId: widget.customerId));
            break;
        }
      },
    );
  }

  Widget _buildHeader(BuildContext context) {
    return Container(
      width: double.infinity,
      height: 90,
      color: AppColors.header,
      padding: const EdgeInsets.symmetric(horizontal: 17),
      child: Row(
        children: [
          Image.asset(
            AppHeader.logoAsset,
            width: 150,
            height: 76,
            fit: BoxFit.contain,
            errorBuilder: (_, _, _) => const Icon(
              Icons.storefront_rounded, color: Colors.white, size: 32,
            ),
          ),
          const Spacer(),
          IconButton(
            tooltip: 'Notifications',
            onPressed: () => _showMessage(context, 'Notifications are not connected yet.'),
            icon: const Icon(Icons.notifications_none_rounded, color: Colors.white),
          ),
          IconButton(
            tooltip: 'Logout',
            onPressed: () => _confirmLogout(context),
            icon: const Icon(Icons.logout_rounded, color: Colors.white),
          ),
        ],
      ),
    );
  }

  Widget _buildWelcome() {
    final hour = DateTime.now().hour;
    final greeting = hour < 12 ? 'Good morning,' : hour < 17 ? 'Good afternoon,' : 'Good evening,';
    final name = widget.userName.trim();
    final store = _storeName;
    String normalized(String value) => value.toLowerCase().replaceAll(RegExp(r'\s+'), ' ').trim();
    final showName = name.isNotEmpty &&
        normalized(name) != 'customer' &&
        normalized(name) != normalized(store);
    return Container(
      width: double.infinity,
      color: Colors.white,
      padding: const EdgeInsets.fromLTRB(17, 14, 17, 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(greeting, style: _font.copyWith(color: Colors.black, fontSize: 13)),
          const SizedBox(height: 4),
          Text(showName ? 'Welcome, ${_displayName(name)}!' : 'Welcome!',
            style: _font.copyWith(color: navy, fontSize: 20, fontWeight: FontWeight.w800)),
          if (store.isNotEmpty || (_loading && _customer == null)) ...[
            const SizedBox(height: 7),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Icon(Icons.storefront_outlined, color: AppColors.header, size: 18),
                const SizedBox(width: 7),
                Expanded(child: store.isEmpty
                  ? const AppSkeleton(width: 180, height: 14)
                  : Text(_displayName(store), style: _font.copyWith(
                      color: Colors.black, fontSize: 14, fontWeight: FontWeight.w700))),
              ],
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildBalanceCard(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(20, 19, 20, 18),
      decoration: BoxDecoration(
        color: const Color(0xFFF5DCE5),
        borderRadius: BorderRadius.circular(20),
        boxShadow: [
          BoxShadow(
            color: AppColors.header.withValues(alpha: 0.08),
            blurRadius: 22,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'OUTSTANDING BALANCE',
            style: _font.copyWith(
              color: const Color(0xFF70213F),
              fontSize: 12,
              fontWeight: FontWeight.w800,
              letterSpacing: 1.0,
            ),
          ),
          const SizedBox(height: 7),
          if (_statementLoading && _statementBalance == null) const AppSkeleton(width: 145, height: 40) else Text(
            _balanceLabel,
            style: _font.copyWith(
              color: const Color(0xFF70213F),
              fontSize: 37,
              fontWeight: FontWeight.w800,
              height: 1.1,
              letterSpacing: -1.0,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            _balanceSubtitle,
            style: _font.copyWith(color: const Color(0xFF70213F), fontSize: 13.5, height: 1.4),
          ),
          const SizedBox(height: 14),
          SizedBox(
            width: double.infinity,
            height: 49,
            child: OutlinedButton(
              onPressed: () => _openStatement(context),
              style: OutlinedButton.styleFrom(
                foregroundColor: const Color(0xFF70213F),
                side: const BorderSide(color: AppColors.header, width: 1),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(15),
                ),
              ),
              child: Text(
                'Open account statement',
                style: _font.copyWith(fontSize: 14, fontWeight: FontWeight.w800),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildActionGrid(BuildContext context) {
    final actions = <_DashboardAction>[
      _DashboardAction(Icons.shopping_cart_outlined, 'Place Order',
          () => _openOrder(context)),
      _DashboardAction(Icons.description_outlined, 'My Invoices',
          () => _openPage(context, ClientInvoicesScreen(customerId: widget.customerId))),
      _DashboardAction(Icons.format_list_bulleted_rounded, 'Acc. Statement',
          () => _openStatement(context)),
      _DashboardAction(Icons.sell_outlined, 'My Offers',
          () => _openPage(context, MyOffersScreen(customerId: widget.customerId))),
      _DashboardAction(Icons.person_outline_rounded, 'My Details',
          () => _openPage(context, MyDetailsScreen(customerId: widget.customerId))),
      _DashboardAction(Icons.help_outline_rounded, 'Contact Support',
          () => _openPage(context, ContactSupportScreen(customerId: widget.customerId))),
    ];

    return GridView.builder(
      padding: EdgeInsets.zero,
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      itemCount: actions.length,
      gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: 3,
        crossAxisSpacing: 11,
        mainAxisSpacing: 11,
        // Reserve room for two-line labels, including larger system text.
        mainAxisExtent: 96 + MediaQuery.textScalerOf(context).scale(16) * 2,
      ),
      itemBuilder: (context, index) {
        final action = actions[index];
        return Material(
          color: Colors.white,
          borderRadius: BorderRadius.circular(17),
          child: InkWell(
            borderRadius: BorderRadius.circular(17),
            onTap: action.onTap,
            child: Container(
              decoration: BoxDecoration(
                border: Border.all(color: border),
                borderRadius: BorderRadius.circular(17),
              ),
              padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 12),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Container(
                    width: 52,
                    height: 52,
                    decoration: BoxDecoration(
                      color: paleRose,
                      borderRadius: BorderRadius.circular(15),
                    ),
                    child: Icon(action.icon, color: accent, size: 26),
                  ),
                  const SizedBox(height: 9),
                  Text(
                    action.label,
                    textAlign: TextAlign.center,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: _font.copyWith(
                      color: navy,
                      fontSize: 12.5,
                      fontWeight: FontWeight.w700,
                      height: 1.25,
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _buildOffersCard(BuildContext context) {
    return _DashboardOffersCard(
      key: _offersKey,
      customerId: widget.customerId,
      onTap: () => _openPage(context, MyOffersScreen(customerId: widget.customerId)),
    );
  }

  Future<void> _openOrderHistory(BuildContext context) async {
    await Navigator.of(context).push(MaterialPageRoute<void>(
      builder: (_) => _ClientOrderHistory(
        initialOrders: List.of(_orders ?? []),
        reload: () async {
          await _refreshDashboard();
          return List<Map<String, dynamic>>.of(_orders ?? []);
        },
        rowBuilder: (rowContext, order) => _orderRow(
          onTap: () => _openOrderDetails(rowContext, order),
          orderId: (order['order_number'] ?? '—').toString(),
          detail: [
            if (order['order_date'] != null) '${order['order_date']}',
            if (_number(order['total']) != null) '£${_number(order['total'])!.toStringAsFixed(2)}',
          ].join(' · '),
          status: (order['status'] ?? 'Status unavailable').toString(),
        ),
      ),
    ));
  }

  Widget _buildRecentOrders(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(17, 16, 17, 7),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: border),
      ),
      child: Column(
        children: [
          Row(
            children: [
              Text(
                'Recent Orders',
                style: _font.copyWith(
                  color: navy,
                  fontSize: 16,
                  fontWeight: FontWeight.w800,
                ),
              ),
              const Spacer(),
              TextButton(
                onPressed: _orders == null ? null : () => _openOrderHistory(context),
                style: TextButton.styleFrom(
                  foregroundColor: accent,
                  padding: EdgeInsets.zero,
                  minimumSize: Size.zero,
                  tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                ),
                child: Text(
                  'View All',
                  style: _font.copyWith(fontSize: 12.5, fontWeight: FontWeight.w800),
                ),
              ),
            ],
          ),
          const Divider(height: 15, color: border),
          if (_orders == null && _loading)
            const Column(children: [
              AppSkeleton(width: double.infinity, height: 42),
              SizedBox(height: 12),
              AppSkeleton(width: double.infinity, height: 42),
            ])
          else if (_orders == null)
            Text('Orders unavailable', style: _font)
          else if (_orders!.isEmpty)
            Text('No orders available', style: _font)
          else
            for (final order in _orders!.take(5)) ...[
              _orderRow(
                onTap: () => _openOrderDetails(context, order),
                orderId: (order['order_number'] ?? '—').toString(),
                detail: [
                  if (order['order_date'] != null) '${order['order_date']}',
                  if (_number(order['total']) != null) '£${_number(order['total'])!.toStringAsFixed(2)}',
                ].join(' · '),
                status: (order['status'] ?? 'Status unavailable').toString(),
              ),
              const Divider(height: 17, color: border),
            ],
          if (_orders != null && _orders!.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: Text('Showing ${_orders!.length > 5 ? 5 : _orders!.length} of ${_orders!.length} loaded orders',
                style: _font.copyWith(color: muted, fontSize: 12)),
            ),
        ],
      ),
    );
  }

  void _openOrderDetails(BuildContext context, Map<String, dynamic> order) {
    final id = int.tryParse('${order['id']}');
    final customerId = widget.customerId;
    if (id == null || id <= 0 || customerId == null || customerId <= 0 ||
        int.tryParse('${order['client_id']}') != customerId) {
      _showMessage(context, 'Order details unavailable.');
      return;
    }
    showDialog<void>(
      context: context,
      builder: (dialogContext) => Dialog(
        insetPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 24),
        clipBehavior: Clip.antiAlias,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
        child: SizedBox(
          width: 560,
          height: MediaQuery.sizeOf(dialogContext).height * 0.78,
          child: OrderDetailsScreen(
            orderId: order['order_number']?.toString(),
            numericOrderId: id,
            customerId: customerId,
            asPopup: true,
          ),
        ),
      ),
    );
  }

  Widget _orderRow({
    required VoidCallback onTap,
    required String orderId,
    required String detail,
    required String status,
  }) {
    Color statusColor = const Color(0xFFE6EDF9);
    Color statusTextColor = const Color(0xFF23477F);
    switch (status.trim().toLowerCase()) {
      case 'pending':
        statusColor = const Color(0xFFFFF0D5);
        statusTextColor = const Color(0xFF9A5700);
        break;
      case 'delivered':
        statusColor = const Color(0xFFDCFCE7);
        statusTextColor = const Color(0xFF15803D);
        break;
      case 'cancelled':
      case 'canceled':
        statusColor = const Color(0xFFFEE2E2);
        statusTextColor = const Color(0xFFB91C1C);
        break;
    }
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          InkWell(
            onTap: onTap,
            child: SizedBox(
            width: double.infinity,
            child: FittedBox(
              fit: BoxFit.scaleDown,
              alignment: Alignment.centerLeft,
              child: Text(
                orderId,
                maxLines: 1,
                style: _font.copyWith(
                  color: const Color(0xFF315FC0),
                  decorationColor: const Color(0xFF315FC0),
                  decoration: TextDecoration.underline,
                  fontSize: 14,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ),
          ),
          ),
          const SizedBox(height: 5),
          Row(
            children: [
              Expanded(
                child: Text(
                  detail,
                  style: _font.copyWith(color: muted, fontSize: 13),
                ),
              ),
              const SizedBox(width: 8),
              Flexible(
                child: Align(
                  alignment: Alignment.centerRight,
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 6),
                    decoration: BoxDecoration(
                      color: statusColor,
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: Text(
                      status,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: _font.copyWith(
                        color: statusTextColor,
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

}

class _DashboardAction {
  const _DashboardAction(this.icon, this.label, this.onTap);
  final IconData icon;
  final String label;
  final VoidCallback onTap;
}

class _DashboardOffersCard extends StatefulWidget {
  const _DashboardOffersCard({super.key, required this.onTap, required this.customerId});
  final int? customerId;
  final VoidCallback onTap;

  @override
  State<_DashboardOffersCard> createState() => _DashboardOffersCardState();
}

class _DashboardOffersCardState extends State<_DashboardOffersCard> {
  static const navy = ClientDashboard.navy;
  static const String _promotionsApiBase =
      'https://backend.rockcliffegrouperp.co.uk/api';
  TextStyle get _font => AppFonts.jakarta(fontWeight: FontWeight.w500);
  late Future<List<Map<String, dynamic>>> _offers;

  Future<void> refresh() async {
    if (!mounted) return;
    try {
      final data = await _loadPromotions();
      if (mounted) setState(() => _offers = Future.value(data));
    } catch (_) {
      rethrow;
    }
  }

  @override
  void initState() {
    super.initState();
    _offers = _loadPromotions();
  }

  bool _isTrue(dynamic value) =>
      value == true || value == 1 || value.toString() == '1';

  Future<List<Map<String, dynamic>>> _loadPromotions() async {
    final clientId = widget.customerId;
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
      }).timeout(const Duration(seconds: 30));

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

    return loaded.where((offer) =>
        _promotionIsCurrentlyValid(offer, clientId)).toList();
  }

  bool _promotionIsCurrentlyValid(Map<String, dynamic> promotion, Object? clientId) {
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
        (clientId == null ||
            !clientIds.contains(clientId.toString()))) {
      return false;
    }

    return true;
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<List<Map<String, dynamic>>>(
      future: _offers,
      builder: (context, snapshot) {
        if (snapshot.connectionState != ConnectionState.done && !snapshot.hasData) {
          return const AppSkeleton(width: double.infinity, height: 78);
        }
        if (snapshot.hasError) {
          return _buildCard(context, 'OFFERS', 'Offers unavailable');
        }
        final offers = snapshot.data ?? [];
        if (offers.isEmpty) {
          return _buildCard(context, 'OFFERS', 'No active offers available');
        }
        final offer = offers.first;
        final type = (offer['promo_type'] ?? '').toString().toLowerCase();
        final pct = double.tryParse('${offer['pct']}') ?? 0;
        final badge = (type == 'percentage' || type == 'percent') && pct > 0
            ? '${pct.toStringAsFixed(pct == pct.roundToDouble() ? 0 : 2)}% OFF'
            : 'OFFER';
        final code = (offer['code'] ?? '').toString();
        final description = (offer['description'] ?? offer['name'] ?? '').toString();
        final detail = [code, description].where((v) => v.trim().isNotEmpty).join(' · ');
        return _buildCard(context, badge,
            detail.isEmpty ? 'View available offers' : detail);
      },
    );
  }

  Widget _buildCard(BuildContext context, String badge, String detail) {
    return Material(
      color: navy,
      borderRadius: BorderRadius.circular(17),
      child: InkWell(
        borderRadius: BorderRadius.circular(17),
        onTap: () => widget.onTap(),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(14, 15, 13, 15),
          child: Row(
            children: [
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 8),
                decoration: BoxDecoration(
                  color: const Color(0xFFFFB928),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Text(
                  badge,
                  style: _font.copyWith(
                    color: navy,
                    fontSize: 12,
                    fontWeight: FontWeight.w900,
                  ),
                ),
              ),
              const SizedBox(width: 13),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Active Offers',
                      style: _font.copyWith(
                        color: Colors.white,
                        fontSize: 14,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      detail,
                      style: _font.copyWith(
                        color: Colors.white,
                        fontSize: 12,
                        height: 1.5,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 5),
              const Icon(Icons.chevron_right_rounded, color: Colors.white, size: 25),
            ],
          ),
        ),
      ),
    );
  }

}

class _ClientOrderHistory extends StatefulWidget {
  const _ClientOrderHistory({required this.initialOrders, required this.reload, required this.rowBuilder});
  final List<Map<String, dynamic>> initialOrders;
  final Future<List<Map<String, dynamic>>> Function() reload;
  final Widget Function(BuildContext, Map<String, dynamic>) rowBuilder;
  @override
  State<_ClientOrderHistory> createState() => _ClientOrderHistoryState();
}

class _ClientOrderHistoryState extends State<_ClientOrderHistory> {
  late List<Map<String, dynamic>> _orders;
  final ScrollController _scroll = ScrollController();
  int _limit = 10;
  @override
  void initState() {
    super.initState();
    _orders = widget.initialOrders;
    _scroll.addListener(_loadMore);
  }
  void _loadMore() {
    if (_scroll.hasClients && _scroll.position.extentAfter < 180 && _limit < _orders.length) {
      setState(() => _limit += 10);
    }
  }
  @override
  void dispose() { _scroll.dispose(); super.dispose(); }
  Future<void> _refresh() async {
    final orders = await widget.reload();
    if (mounted) setState(() => _orders = orders);
  }
  @override
  Widget build(BuildContext context) {
    final visible = _orders.take(_limit).toList();
    return Scaffold(
      backgroundColor: ClientDashboard.pageBackground,
      appBar: AppHeader(title: const Text('Order History'), backgroundColor: AppColors.header, foregroundColor: Colors.white),
      body: SafeArea(child: Column(children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 18, 16, 4),
          child: Text('Total Orders: ${_orders.length}',
            style: AppFonts.jakarta(
              color: ClientDashboard.muted, fontWeight: FontWeight.w500)),
        ),
        Expanded(child: AppRefresh(
          color: ClientDashboard.accent, onRefresh: _refresh,
          child: ScrollConfiguration(behavior: ScrollConfiguration.of(context).copyWith(overscroll: false),
            child: ListView.builder(controller: _scroll,
              physics: const AlwaysScrollableScrollPhysics(parent: ClampingScrollPhysics()),
              padding: const EdgeInsets.all(16),
              itemCount: visible.isEmpty ? 1 : visible.length + (_limit < _orders.length ? 1 : 0),
              itemBuilder: (context, index) {
                if (visible.isEmpty) return const Center(child: Text('No orders available'));
                if (index == visible.length) return TextButton(onPressed: () => setState(() => _limit += 10), child: const Text('Load more'));
                return Card(child: Padding(padding: const EdgeInsets.all(14), child: widget.rowBuilder(context, visible[index])));
              },
            ),
          ),
        )),
      ])),
    );
  }
}
