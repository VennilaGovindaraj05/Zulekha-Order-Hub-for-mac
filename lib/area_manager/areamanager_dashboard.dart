import 'package:zulekha_food_app_v2/common/app_colour.dart';
import 'package:zulekha_food_app_v2/common/app_font.dart';
import 'package:zulekha_food_app_v2/common/app_header.dart';
import 'package:zulekha_food_app_v2/common/app_loading.dart';
import 'package:zulekha_food_app_v2/common/app_refresh.dart';
import 'package:zulekha_food_app_v2/common/app_sizes.dart';
import 'package:zulekha_food_app_v2/common/am_bottom_nav.dart';
import 'dart:async';
import 'package:geolocator/geolocator.dart';
import 'dart:convert';
import 'package:http/http.dart' as http;
import 'package:zulekha_food_app_v2/services/token_storage.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'am_notification.dart';
import 'package:zulekha_food_app_v2/login/login_screen.dart';
import 'package:zulekha_food_app_v2/area_manager/credit_aging.dart';
import 'package:zulekha_food_app_v2/area_manager/areamanager_invoice.dart';
import 'package:zulekha_food_app_v2/area_manager/manager_report.dart';
import 'customers.dart' as customer_pages;
import 'package:zulekha_food_app_v2/area_manager/am_placeorder.dart';
import 'package:zulekha_food_app_v2/area_manager/plan_to_visit.dart';
import 'package:zulekha_food_app_v2/services/area_manager_dashboard_api.dart';

class AreaManagerDashboard extends StatefulWidget {
  const AreaManagerDashboard({super.key, this.userName = 'Manager'});

  final String userName;

  @override
  State<AreaManagerDashboard> createState() => _AreaManagerDashboardState();
}

class _AreaManagerDashboardState extends State<AreaManagerDashboard> with WidgetsBindingObserver {
  static const burgundy = AppColors.primary;
  static const accent = AppColors.primary;
  static const navy = AppColors.navy;
  static const background = AppColors.roseBackground;
  static const border = AppColors.border;
  static const muted = Color(0xFF000000);
  static const gold = Color(0xFFFFBE32);
  static const headerPink = AppColors.header;
  static const salesColor = Color(0xFFF5D5E2);
  static const collectionColor = Color(0xFFD3EDE3);

  int _selectedTab = 0;

  Map<String, dynamic> _dashboardData = {};
  bool _isDashboardLoading = true;
  bool _hasDashboardData = false;
  bool _dashboardRequestRunning = false;
  String? _dashboardError;

  @override
  void initState() {
    super.initState();
    _loadDashboard();
    WidgetsBinding.instance.addObserver(this);
    _locationSubscription = Geolocator.getServiceStatusStream().listen(
      (_) => unawaited(_checkLocation()),
      onError: (Object error) => unawaited(_checkLocation()),
    );
    _locationTimer = Timer.periodic(const Duration(seconds: 3), (_) {
      if (WidgetsBinding.instance.lifecycleState == AppLifecycleState.resumed) {
        unawaited(_checkLocation());
      }
    });
    unawaited(_checkLocation());
  }

  StreamSubscription<ServiceStatus>? _locationSubscription;
  Timer? _locationTimer;
  bool _checkingLocation = false;
  bool _locationReady = false;
  bool _locationChecked = false;
  bool _gpsEnabled = false;

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) unawaited(_checkLocation());
  }

  Future<void> _checkLocation() async {
    if (!mounted || _checkingLocation) return;
    _checkingLocation = true;
    try {
      final enabled = await Geolocator.isLocationServiceEnabled();
      final permission = await Geolocator.checkPermission();
      if (!mounted) return;
      final ready = enabled && (permission == LocationPermission.whileInUse ||
          permission == LocationPermission.always);
      if (!_locationChecked || ready != _locationReady || enabled != _gpsEnabled) {
        setState(() {
          _locationChecked = true;
          _locationReady = ready;
          _gpsEnabled = enabled;
        });
      }
    } catch (_) {
      if (mounted) setState(() { _locationChecked = true; _locationReady = false; });
    } finally {
      _checkingLocation = false;
    }
  }

  Future<void> _enableLocation() async {
    try {
      if (!_gpsEnabled) {
        await Geolocator.openLocationSettings();
      } else {
        await Geolocator.openAppSettings();
      }
      await _checkLocation();
    } catch (_) {
      await _checkLocation();
    }
  }

  Widget _locationGate() => Center(
    child: Padding(
      padding: const EdgeInsets.all(24),
      child: Column(mainAxisSize: MainAxisSize.min, children: [
        const Icon(Icons.location_off_outlined, color: accent, size: 48),
        const SizedBox(height: 16),
        Text('Enable Location', style: font.copyWith(fontSize: 20, fontWeight: FontWeight.w800)),
        const SizedBox(height: 12),
        const Text('Location is required for nearby stores, distances and store visits. Please enable GPS and allow location while using the app.', textAlign: TextAlign.center),
        const SizedBox(height: 16),
        ElevatedButton(onPressed: _enableLocation, child: const Text('Enable Location')),
        TextButton(onPressed: _checkLocation, child: const Text('Retry')),
        TextButton(onPressed: _confirmLogout, child: const Text('Logout')),
      ]),
    ),
  );

  Future<void> _loadDashboard() async {
    if (!mounted || _dashboardRequestRunning) return;
    _dashboardRequestRunning = true;
    setState(() {
      _isDashboardLoading = true;
      _dashboardError = null;
    });
    try {
      final data = await AreaManagerDashboardApi.fetchDashboard();
      if (!mounted) return;
      setState(() {
        _dashboardData = data;
        _hasDashboardData = true;
      });
    } catch (e) {
      if (mounted && !_hasDashboardData) {
        setState(() => _dashboardError = e.toString());
      }
    } finally {
      _dashboardRequestRunning = false;
      if (mounted) setState(() => _isDashboardLoading = false);
    }
  }

  final _notifications = ValueNotifier<List<ManagerNotification>>([]);

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _locationTimer?.cancel();
    _locationSubscription?.cancel();
    _notifications.dispose();
    super.dispose();
  }

  Widget _notificationButton() {
    return ValueListenableBuilder<List<ManagerNotification>>(
      valueListenable: _notifications,
      builder: (context, items, _) {
        final count = items.where((item) => !item.isRead).length;
        return IconButton(
          tooltip: 'Notifications ($count unread)',
          onPressed: () => Navigator.of(context).push(MaterialPageRoute<void>(
            builder: (_) => ManagerNotificationScreen(notifications: _notifications),
          )),
          icon: Badge(
            isLabelVisible: count > 0,
            backgroundColor: gold,
            textColor: navy,
            label: Text(count > 99 ? '99+' : '$count'),
            child: const Icon(Icons.notifications_none_rounded, color: Colors.white),
          ),
        );
      },
    );
  }

  TextStyle get font => AppFonts.jakarta();

  Map<String, dynamic> _map(dynamic value) {
    if (value is Map) {
      return Map<String, dynamic>.from(value);
    }
    return {};
  }

  Map<String, dynamic> _section(String key) {
    return _map(_dashboardData[key]);
  }

  List<Map<String, dynamic>> _rows(dynamic value) {
    final rows = <Map<String, dynamic>>[];
    if (value is List) {
      for (final item in value) {
        if (item is Map) {
          rows.add(Map<String, dynamic>.from(item));
        }
      }
    }
    return rows;
  }

  String _text(dynamic value, [String fallback = '']) {
    final text = value?.toString().trim() ?? '';
    if (text.isEmpty) {
      return fallback;
    }
    return text;
  }

  String _titleCase(String value) => value.split(RegExp(r'\s+')).map((word) {
    if (word.isEmpty) return word;
    return word[0].toUpperCase() + word.substring(1).toLowerCase();
  }).join(' ');

  double _number(dynamic value) {
    final number = double.tryParse(value?.toString() ?? '') ?? 0;
    if (!number.isFinite) {
      return 0;
    }
    return number;
  }

  String _percent(dynamic value) {
    return '${_number(value).toStringAsFixed(0)}%';
  }

  String _month(dynamic value) {
    final period = _text(value);
    final date = DateTime.tryParse('$period-01');
    const months = [
      'January', 'February', 'March', 'April', 'May', 'June',
      'July', 'August', 'September', 'October', 'November', 'December',
    ];
    if (date == null) {
      return period;
    }
    return months[date.month - 1];
  }

  String get _areaLabel {
    final profile = _section('manager_profile');
    final area = _text(profile['area_name']);
    final region = _text(profile['region_name']);
    if (area.isEmpty && region.isEmpty) {
      return 'Area not assigned';
    }
    if (area.isEmpty) return region;
    if (region.isEmpty) return area;
    return '$area · $region';
  }

  Map<String, dynamic> get _sales => _section('sales_achievement');
  Map<String, dynamic> get _collection => _section('collection_achievement');

  Map<String, dynamic> _stat(String key) {
    return _map(_section('dashboard_statistics')[key]);
  }

  List<_ManagerClient> get _clients {
    final data = _section('outstanding_by_client');
    final clients = <_ManagerClient>[];
    for (final row in _rows(data['clients'])) {
      final amount = _number(row['outstanding_amount']);
      final progress = _number(row['outstanding_percentage']) / 100;
      clients.add(_ManagerClient(
        _titleCase(_text(row['customer_name'])),
        _money(amount),
        progress.clamp(0.0, 1.0).toDouble(),
        amount > 0,
      ));
    }
    return clients;
  }

  Widget _empty(String message) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 12),
    child: Text(message, style: font.copyWith(color: muted, fontSize: 12)),
  );

  Future<void> _confirmLogout() async {
    final shouldLogout = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text('Logout?', style: font.copyWith(fontWeight: FontWeight.w800)),
        content: Text(
          'Are you sure you want to logout?',
          style: font.copyWith(color: muted),
        ),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: Text('Cancel', style: font.copyWith(color: muted)),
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
            child: Text('Logout', style: font.copyWith(fontWeight: FontWeight.w700)),
          ),
        ],
      ),
    );

    if (shouldLogout != true || !mounted) return;

    Navigator.of(context).pushAndRemoveUntil(
      MaterialPageRoute<void>(
        builder: (_) => const LoginScreen(),
      ),
      (route) => false,
    );
  }

  void _navigateDashboardTab(int index) {
    final dashboardRoute = ModalRoute.of(context);
    if (dashboardRoute == null) return;
    Navigator.of(context).popUntil((route) => identical(route, dashboardRoute));
    if (!mounted) return;
    setState(() => _selectedTab = index);
  }

  void _openFeature(String title) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text('$title screen will be connected next.', style: font),
          backgroundColor: burgundy,
          behavior: SnackBarBehavior.floating,
        ),
      );
  }

  @override
  Widget build(BuildContext context) {
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: const SystemUiOverlayStyle(
        statusBarColor: Colors.transparent,
        statusBarIconBrightness: Brightness.light,
        statusBarBrightness: Brightness.dark,
        systemNavigationBarColor: Colors.white,
        systemNavigationBarIconBrightness: Brightness.dark,
      ),
      child: Scaffold(
      backgroundColor: background,
      body: Stack(children: [
        AbsorbPointer(absorbing: !_locationReady, child: Column(
        children: [
          Container(
            height: MediaQuery.viewPaddingOf(context).top,
            color: headerPink,
          ),
          Expanded(
            child: MediaQuery.removeViewPadding(
              context: context,
              removeTop: true,
              removeBottom: true,
              child: SafeArea(
        top: false,
        bottom: false,
        child: IndexedStack(
          index: _selectedTab,
          children: [
            _homeContent(),
            customer_pages.CustomerPage(
              loggedInStoreCode: 'ALN001',
              dashboardSelectedTab: 1,
              onDashboardTabTap: _navigateDashboardTab,
              onBack: () {
                if (mounted) setState(() => _selectedTab = 0);
              },
              onEnterStore: (store) {
                Navigator.of(context).push(
                  MaterialPageRoute<void>(
                    builder: (_) => PlaceOrderScreen(
                      isAtStore: true,
                      storeName: store.name,
                      storeCode: store.code,
                      dashboardSelectedTab: 1,
                      onDashboardTabTap: _navigateDashboardTab,
                    ),
                  ),
                );
              },
            ),
            CreditAgingScreen(onBack: () => setState(() => _selectedTab = 0)),
            PlanToVisitPage(
              showBottomNav: false,
              onNavigateTab: (index) {
                if (mounted) setState(() => _selectedTab = index);
              },
            ),
            ManagerReportScreen(onBack: () => setState(() => _selectedTab = 0)),
          ],
        ),
      ),
          ),
          ),
        ],
      )),
        if (!_locationReady)
          Positioned.fill(child: ColoredBox(color: background,
            child: SafeArea(child: _locationChecked ? _locationGate() : const Center(child: CircularProgressIndicator())))),
      ]),
      bottomNavigationBar: _locationReady ? _bottomNavigation() : null,
      ),
    );
  }

  Widget _dashboardSkeleton() {
    Widget block(double height) => Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: AppSkeleton(width: double.infinity, height: height),
    );
    return Padding(
      padding: const EdgeInsets.all(16),
      child: Column(children: [
        block(78), block(45), block(105), block(105),
        Row(children: List.generate(3, (i) => Expanded(
          child: Padding(padding: const EdgeInsets.symmetric(horizontal: 4), child: block(91)),
        ))),
        block(220), block(120),
      ]),
    );
  }

  Widget _homeContent() {
    return ScrollConfiguration(
      behavior: ScrollConfiguration.of(context).copyWith(overscroll: false),
      child: AppRefresh(
        color: accent,
        onRefresh: _loadDashboard,
        child: CustomScrollView(
          physics: const AlwaysScrollableScrollPhysics(parent: ClampingScrollPhysics()),
          slivers: [
            if (_isDashboardLoading && !_hasDashboardData)
              SliverToBoxAdapter(child: _dashboardSkeleton())
            else if (_dashboardError != null && !_hasDashboardData)
              SliverFillRemaining(hasScrollBody: false, child: Center(child: Padding(
                padding: const EdgeInsets.all(24),
                child: Column(mainAxisSize: MainAxisSize.min, children: [
                  Text('Unable to load dashboard. Please try again.', style: font),
                  TextButton(onPressed: _loadDashboard, child: const Text('Retry')),
                  TextButton(onPressed: _confirmLogout, child: const Text('Logout')),
                ]),
              )))
            else ...[
              SliverToBoxAdapter(child: _header()),
              SliverPadding(
                padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
                sliver: SliverList(delegate: SliverChildListDelegate([
                  _statsRow(), const SizedBox(height: 16),
                  _actionGrid(), const SizedBox(height: 16),
                  _outstandingCard(),
                ])),
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _header() {
    final hour = DateTime.now().hour;
    String greeting;
    if (hour < 12) {
      greeting = 'Good morning,';
    } else if (hour < 17) {
      greeting = 'Good afternoon,';
    } else {
      greeting = 'Good evening,';
    }
    return Container(
      width: double.infinity,
      decoration: const BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.only(
          bottomLeft: Radius.circular(27),
          bottomRight: Radius.circular(27),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: double.infinity,
            height: AppSizes.header,
            padding: const EdgeInsets.symmetric(horizontal: 18),
            color: headerPink,
            child: Row(
              children: [
                Expanded(
                  child: Align(
                    alignment: Alignment.centerLeft,
                    child: Image.asset(
                    AppHeader.logoAsset,
                    width: AppSizes.logoWidth,
                    height: AppSizes.logoHeight,
                    fit: BoxFit.contain,
                    alignment: Alignment.centerLeft,
                    errorBuilder: (_, _, _) => const Icon(
                      Icons.storefront_rounded,
                      color: Colors.white,
                      size: 29,
                    ),
                    ),
                  ),
                ),
                _notificationButton(),
                IconButton(
                  tooltip: 'Logout',
                  onPressed: _confirmLogout,
                  icon: const Icon(Icons.logout_rounded, color: Colors.white),
                ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(18, 14, 18, 21),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  greeting,
                  style: font.copyWith(
                    color: const Color(0xFF55515A),
                    fontSize: 13,
                    fontWeight: FontWeight.w500,
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  "Welcome, ${_titleCase(_text(_section('manager_profile')['manager_name'], widget.userName))}",
                  style: font.copyWith(
                    color: navy,
                    fontSize: 22,
                    fontWeight: FontWeight.w800,
                    height: 1.2,
                  ),
                ),
                const SizedBox(height: 8),
                Row(
                  children: [
                    Icon(Icons.location_on_outlined,
                        size: 16, color: burgundy),
                    const SizedBox(width: 5),
                    Expanded(
                      child: Text(
                        _areaLabel,
                        style: font.copyWith(
                          color: const Color(0xFF55515A),
                          fontSize: 11,
                          fontWeight: FontWeight.w700,
                          letterSpacing: .8,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 18),
                _targetCard(
                  title: "SALES ACHIEVED · ${_month(_sales['period'])}",
                  percent: _percent(_sales['achievement_percentage']),
                  achieved: _money(_number(_sales['achieved_amount'])),
                  target: "of ${_money(_number(_sales['target_amount']))} target",
                  progress: _number(_sales['achievement_percentage']) / 100,
                  hasAmount: _number(_sales['achieved_amount']) > 0,
                  cardColor: salesColor,
                  textColor: Colors.black,
                  cardIcon: Icons.trending_up_rounded,
                  progressColor: const Color(0xFFD49AB1),
                  onTap: _showSalesDetails,
                ),
                const SizedBox(height: 12),
                _targetCard(
                  title: "COLLECTION ACHIEVED · ${_month(_collection['period'])}",
                  percent: _percent(_collection['achievement_percentage']),
                  achieved: _money(_number(_collection['collected_amount'])),
                  target: "of ${_money(_number(_collection['target_amount']))} collection target",
                  progress: _number(_collection['achievement_percentage']) / 100,
                  hasAmount: _number(_collection['collected_amount']) > 0,
                  cardColor: collectionColor,
                  textColor: Colors.black,
                  cardIcon: Icons.currency_pound,
                  progressColor: const Color(0xFF8DBFA9),
                  onTap: _showCollectionDetails,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _targetCard({
    required String title,
    required String percent,
    required String achieved,
    required String target,
    required double progress,
    required bool hasAmount,
    required Color cardColor,
    required IconData cardIcon,
    required Color progressColor,
    required VoidCallback onTap,
    Color textColor = Colors.black,
  }) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(17),
        child: Container(
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(14, 13, 14, 13),
      decoration: BoxDecoration(
        color: cardColor,
        borderRadius: BorderRadius.circular(17),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: font.copyWith(
                    color: textColor,
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
              Text(
                '$percent ›',
                style: font.copyWith(
                  color: textColor,
                  fontSize: 13,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ],
          ),
          const SizedBox(height: 3),
          Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              Text(
                achieved,
                style: font.copyWith(
                  color: textColor,
                  fontSize: 27,
                  fontWeight: FontWeight.w800,
                  height: 1.1,
                ),
              ),
              const SizedBox(width: 5),
              Expanded(
                child: Text(
                  target,
                  style: font.copyWith(
                    color: textColor,
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
              const SizedBox(width: 6),
              _AchievementDrawingIcon(
                isCollection: cardIcon == Icons.currency_pound,
                color: textColor,
              ),
            ],
          ),
          const SizedBox(height: 9),
          ClipRRect(
            borderRadius: BorderRadius.circular(20),
            child: LinearProgressIndicator(
              value: progress.clamp(0.0, 1.0).toDouble(),
              minHeight: 8,
              backgroundColor: hasAmount
                  ? progressColor.withValues(alpha: .30)
                  : Colors.white.withValues(alpha: .27),
              valueColor: AlwaysStoppedAnimation<Color>(progressColor),
            ),
          ),
        ],
      ),
        ),
      ),
    );
  }

  List<_AchievementRow> _achievementRows(
    Map<String, dynamic> data,
    String amountKey,
  ) {
    final rows = <_AchievementRow>[];
    for (final client in _rows(data['clients'])) {
      final amount = _number(client[amountKey]);
      rows.add(_AchievementRow(
        _titleCase(_text(client['customer_name'])),
        _money(amount),
        _money(_number(client['target_amount'])),
        "${_money(_number(client['remaining_amount']))} to go",
        _number(client['achievement_percentage']).round(),
        amount > 0,
      ));
    }
    return rows;
  }

  void _showSalesDetails() {
    final sales = _sales;
    final clients = _rows(sales['clients'])
      ..sort((a, b) => _number(b['achieved_amount'])
          .compareTo(_number(a['achieved_amount'])));
    final total = _money(_number(sales['achieved_amount']));
    final manager = _titleCase(_text(_section('manager_profile')['manager_name'], widget.userName));
    final count = int.tryParse(_text(sales['clients_count'])) ?? clients.length;
    Widget summary(String label, String value) => Expanded(
      child: Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(color: const Color(0xFFE8EDF5), borderRadius: BorderRadius.circular(12)),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(label, style: font.copyWith(color: navy, fontSize: 12)),
          FittedBox(fit: BoxFit.scaleDown, child: Text(value, style: font.copyWith(color: navy, fontSize: 21, fontWeight: FontWeight.w800))),
        ]),
      ),
    );
    showDialog<void>(context: context, builder: (dialogContext) => Dialog(
      insetPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 24),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      clipBehavior: Clip.antiAlias,
      child: ConstrainedBox(
        constraints: BoxConstraints(maxHeight: MediaQuery.sizeOf(dialogContext).height * .82),
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          Container(color: navy, padding: const EdgeInsets.all(14), child: Row(children: [
            const Icon(Icons.currency_pound, color: Colors.white),
            const SizedBox(width: 10),
            Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text('Total Sale Value', style: font.copyWith(color: Colors.white, fontSize: 19, fontWeight: FontWeight.w800)),
              Text('$manager · Area Manager', style: font.copyWith(color: Colors.white70, fontSize: 12)),
            ])),
            IconButton(onPressed: () => Navigator.pop(dialogContext), icon: const Icon(Icons.close, color: Colors.white)),
          ])),
          Flexible(child: SingleChildScrollView(physics: const ClampingScrollPhysics(), padding: const EdgeInsets.all(14), child: Column(children: [
            Row(children: [summary('Total sales', total), const SizedBox(width: 10), summary('Clients', '$count')]),
            const SizedBox(height: 14),
            Row(children: [Expanded(child: Text('Client name', style: font.copyWith(fontSize: 11))), Text('Orders', style: font.copyWith(fontSize: 11)), const SizedBox(width: 12), SizedBox(width: 82, child: Text('Sales', textAlign: TextAlign.end, style: font.copyWith(fontSize: 11)))]),
            const SizedBox(height: 8),
            if (clients.isEmpty) _empty('No client sales details available'),
            for (final client in clients)
              Container(margin: const EdgeInsets.only(bottom: 8), padding: const EdgeInsets.all(10), decoration: BoxDecoration(color: background, borderRadius: BorderRadius.circular(12), border: Border.all(color: border)), child: Row(children: [
                Expanded(child: Text(_titleCase(_text(client['customer_name'], 'Client')), style: font.copyWith(color: navy, fontSize: 12, fontWeight: FontWeight.w700))),
                const SizedBox(width: 6),
                SizedBox(width: 38, child: Text(_text(client['orders_count'] ?? client['order_count'], '—'), textAlign: TextAlign.center, style: font.copyWith(fontSize: 12))),
                const SizedBox(width: 6),
                SizedBox(width: 82, child: Text(_money(_number(client['achieved_amount'])), textAlign: TextAlign.end, style: font.copyWith(color: burgundy, fontSize: 12, fontWeight: FontWeight.w800))),
              ])),
            if (clients.isNotEmpty) Align(alignment: Alignment.centerLeft, child: Text('Showing ${clients.length} of $count clients (highest sales first). Total includes all clients.', style: font.copyWith(color: navy, fontSize: 11))),
            const SizedBox(height: 10),
            Container(padding: const EdgeInsets.all(14), decoration: BoxDecoration(gradient: const LinearGradient(colors: [navy, burgundy]), borderRadius: BorderRadius.circular(12)), child: Row(children: [
              Text('Total', style: font.copyWith(color: Colors.white, fontWeight: FontWeight.w700)),
              const SizedBox(width: 10),
              Expanded(child: Text(total, textAlign: TextAlign.end, style: font.copyWith(color: Colors.white, fontSize: 20, fontWeight: FontWeight.w800))),
            ])),
          ]))),
        ]),
      ),
    ));
  }

  void _showCollectionDetails() {
    _showAchievementSheet(
      title: "Collection achieved · ${_month(_collection['period'])}",
      subtitle: "${_money(_number(_collection['collected_amount']))} of ${_money(_number(_collection['target_amount']))} collection target · ${_percent(_collection['achievement_percentage'])}",
      progressColor: collectionColor,
      rows: _achievementRows(_collection, 'collected_amount'),
      showPayments: true,
      payments: _rows(_collection['recent_payments']).map((r) => _RecentPayment(
        _titleCase(_text(r['customer_name'])),
        [_text(r['payment_date']), _text(r['invoice_number']), _text(r['payment_method'])].where((v) => v.isNotEmpty).join(' · '),
        _money(_number(r['amount'])),
      )).toList(),
    );
  }

  void _showAchievementSheet({
    required String title,
    required String subtitle,
    required Color progressColor,
    required List<_AchievementRow> rows,
    List<_RecentPayment> payments = const [],
    bool showPayments = false,
  }) {
    showDialog<void>(
      context: context,
      barrierDismissible: true,
      barrierColor: Colors.black.withValues(alpha: .42),
      builder: (dialogContext) => Dialog(
        backgroundColor: Colors.transparent,
        elevation: 0,
        insetPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 24),
        child: ConstrainedBox(
          constraints: BoxConstraints(
            maxHeight: MediaQuery.sizeOf(dialogContext).height *
                (payments.isEmpty ? .72 : .88),
          ),
          child: Container(
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(24),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withValues(alpha: .08),
                  blurRadius: 18,
                  offset: const Offset(0, 5),
                ),
              ],
            ),
            clipBehavior: Clip.antiAlias,
            child: Column(
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(20, 19, 16, 13),
                  child: Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(title, style: font.copyWith(color: navy, fontSize: 18, fontWeight: FontWeight.w700)),
                            Text(subtitle, style: font.copyWith(color: muted, fontSize: 12)),
                          ],
                        ),
                      ),
                      const SizedBox(width: 8),
                      InkWell(
                        onTap: () => Navigator.pop(dialogContext),
                        borderRadius: BorderRadius.circular(14),
                        child: Container(
                          width: 48,
                          height: 48,
                          decoration: BoxDecoration(color: const Color(0xFFF7E8ED), borderRadius: BorderRadius.circular(14)),
                          child: const Icon(Icons.close_rounded, color: accent, size: 23),
                        ),
                      ),
                    ],
                  ),
                ),
                const Divider(height: 1, color: border),
                Expanded(
                  child: ListView(
                    physics: const ClampingScrollPhysics(),
                    padding: const EdgeInsets.fromLTRB(20, 17, 20, 24),
                    children: [
                      Text('BY CLIENT', style: font.copyWith(color: muted, fontSize: 11, fontWeight: FontWeight.w700, letterSpacing: .8)),
                      const SizedBox(height: 12),
                      if (rows.isEmpty) _empty('No client data available'),
                      ...rows.map((row) => _achievementRow(row, progressColor)),
                      if (showPayments) ...[
                        const SizedBox(height: 3),
                        const Divider(height: 20, color: border),
                        Text('RECENT PAYMENTS', style: font.copyWith(color: muted, fontSize: 11, fontWeight: FontWeight.w700, letterSpacing: .8)),
                        const SizedBox(height: 4),
                        if (payments.isEmpty) _empty('No recent payments'),
                        ...payments.map(_recentPaymentRow),
                      ],
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _achievementRow(_AchievementRow row, Color progressColor) {
    return Container(
      padding: const EdgeInsets.only(bottom: 10, top: 2),
      margin: const EdgeInsets.only(bottom: 9),
      decoration: const BoxDecoration(
        border: Border(bottom: BorderSide(color: border)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  row.client,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: font.copyWith(color: navy, fontSize: 14, fontWeight: FontWeight.w700),
                ),
              ),
              const SizedBox(width: 8),
              Text('${row.percent}%', style: font.copyWith(color: navy, fontSize: 14, fontWeight: FontWeight.w700)),
            ],
          ),
          const SizedBox(height: 2),
          Row(
            children: [
              Expanded(
                child: Text(
                  '${row.achieved} of ${row.target}',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: font.copyWith(color: muted, fontSize: 12),
                ),
              ),
              const SizedBox(width: 6),
              Flexible(
                child: Text(
                  row.remaining,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  textAlign: TextAlign.right,
                  style: font.copyWith(color: muted, fontSize: 12),
                ),
              ),
            ],
          ),
          const SizedBox(height: 7),
          ClipRRect(
            borderRadius: BorderRadius.circular(20),
            child: LinearProgressIndicator(
              value: (row.percent / 100).clamp(0.0, 1.0).toDouble(),
              minHeight: 8,
              backgroundColor: row.hasAmount
                  ? progressColor.withValues(alpha: .25)
                  : const Color(0xFFF0E6E9),
              valueColor: AlwaysStoppedAnimation<Color>(progressColor),
            ),
          ),
        ],
      ),
    );
  }

  Widget _recentPaymentRow(_RecentPayment payment) {
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 10),
      decoration: const BoxDecoration(border: Border(bottom: BorderSide(color: border))),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(payment.client, maxLines: 2, overflow: TextOverflow.ellipsis,
                    style: font.copyWith(color: navy, fontSize: 13)),
                Text(payment.details, maxLines: 2, overflow: TextOverflow.ellipsis,
                    style: font.copyWith(color: muted, fontSize: 11)),
              ],
            ),
          ),
          const SizedBox(width: 8),
          Text(payment.amount, style: font.copyWith(color: const Color(0xFF176B3B), fontSize: 14, fontWeight: FontWeight.w700)),
        ],
      ),
    );
  }

  String _money(double value) => '£${value.toStringAsFixed(2).replaceAllMapped(
        RegExp(r'(\d)(?=(\d{3})+\.)'),
        (match) => '${match[1]},',
      )}';

  Widget _statsRow() {
    return Row(
      children: [
        Expanded(child: _statCard('ORDERS', _number(_stat('orders')['count']).toInt().toString(), _text(_stat('orders')['period'], 'this month'), _showOrders)),
        const SizedBox(width: 10),
        Expanded(child: _statCard('VISITS', _number(_stat('visits')['count']).toInt().toString(), _text(_stat('visits')['period'], 'this week'), _showVisits)),
        const SizedBox(width: 10),
        Expanded(child: _statCard('NEW CLIENTS', _number(_stat('new_clients')['count']).toInt().toString(), _text(_stat('new_clients')['period'], 'unique clients'), _showNewClients)),
      ],
    );
  }

  Color _orderStatusColor(String status) {
    final value = status.trim().toLowerCase();
    if (value == 'delivered' || value == 'completed') return const Color(0xFF176B3B);
    if (value.contains('pending') || value.contains('processing')) return const Color(0xFF9A5700);
    if (value.contains('cancel')) return AppColors.primary;
    return navy;
  }

  _DetailListRow _orderRow(Map<String, dynamic> r) => _DetailListRow(
    title: "${_text(r['order_number'])} · ${_titleCase(_text(r['customer_name']))}",
    subtitle: _text(r['order_date']), value: _money(_number(r['total'])),
    status: _text(r['order_status'], _text(r['status'])),
    statusColor: _orderStatusColor(_text(r['order_status'], _text(r['status']))),
    orderNumber: _text(r['order_number']),
    onTap: () => _showOrderDetails(r),
  );

  Future<Map<String, dynamic>> _fetchOrderDetails(Map<String, dynamic> row) async {
    final id = int.tryParse(_text(row['order_id'], _text(row['id'])));
    if (id == null || id <= 0) throw Exception('Order ID unavailable.');
    final token = await TokenStorage.getToken();
    if (token == null || token.trim().isEmpty) throw Exception('Please login again.');
    final response = await http.get(
      Uri.https('backend.rockcliffegrouperp.co.uk', '/api/orders/$id'),
      headers: {'Accept': 'application/json', 'Authorization': 'Bearer $token'},
    ).timeout(const Duration(seconds: 30));
    if (response.statusCode != 200) throw Exception('Unable to load order (${response.statusCode}).');
    final root = _map(jsonDecode(response.body));
    final order = _map(root['order']);
    if (int.tryParse(_text(order['id'])) != id || root['lines'] is! List) {
      throw Exception('Invalid order details.');
    }
    final clientId = _text(row['customer_id'], _text(row['client_id']));
    if (clientId.isNotEmpty && clientId != _text(order['client_id'])) {
      throw Exception('Order customer mismatch.');
    }
    if (_rows(root['lines']).any((line) => _text(line['order_id']) != '$id')) {
      throw Exception('Order items mismatch.');
    }
    return root;
  }

  void _showOrderDetails(Map<String, dynamic> row) {
    var request = _fetchOrderDetails(row);
    showDialog<void>(context: context, builder: (dialogContext) => StatefulBuilder(
      builder: (context, refresh) => Dialog(
        insetPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 24),
        clipBehavior: Clip.antiAlias,
        child: ConstrainedBox(
          constraints: BoxConstraints(maxHeight: MediaQuery.sizeOf(context).height * .85, maxWidth: 520),
          child: FutureBuilder<Map<String, dynamic>>(
            future: request,
            builder: (context, snapshot) {
              final order = _map(snapshot.data?['order']);
              final lines = _rows(snapshot.data?['lines']);
              final status = _text(order['status'], _text(row['order_status'], _text(row['status'])));
              Widget info(String label, String value) => Container(
                width: double.infinity, margin: const EdgeInsets.only(bottom: 8),
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(color: const Color(0xFFF0F2F7), borderRadius: BorderRadius.circular(10)),
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(label, style: font.copyWith(fontSize: 11, color: navy)),
                  Text(value, style: font.copyWith(fontSize: 13, fontWeight: FontWeight.w700, color: navy)),
                ]),
              );
              Widget amount(String label, dynamic value) => Padding(
                padding: const EdgeInsets.symmetric(vertical: 5),
                child: Row(children: [Expanded(child: Text(label, style: font)), Text(value == null ? '—' : _money(_number(value)), style: font.copyWith(fontWeight: FontWeight.w700))]),
              );
              return Column(mainAxisSize: MainAxisSize.min, children: [
                Container(color: navy, padding: const EdgeInsets.all(14), child: Row(children: [
                  const Icon(Icons.shopping_bag_outlined, color: Colors.white), const SizedBox(width: 8),
                  Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text('ORDER', style: font.copyWith(color: Colors.white70, fontSize: 10)),
                    Text(_text(order['order_number'], _text(row['order_number'], 'Order details')), style: font.copyWith(color: Colors.white, fontWeight: FontWeight.w700, fontSize: 14)),
                  ])),
                  if (status.isNotEmpty) Flexible(child: Text(status, style: font.copyWith(color: gold, fontSize: 11))),
                  IconButton(onPressed: () => Navigator.of(dialogContext).pop(), icon: const Icon(Icons.close, color: Colors.white)),
                ])),
                if (snapshot.connectionState != ConnectionState.done)
                  const Padding(padding: EdgeInsets.all(32), child: CircularProgressIndicator(color: accent))
                else if (snapshot.hasError)
                  Padding(padding: const EdgeInsets.all(20), child: Column(mainAxisSize: MainAxisSize.min, children: [
                    Text(snapshot.error.toString().replaceFirst('Exception: ', ''), textAlign: TextAlign.center),
                    TextButton(onPressed: () => refresh(() { request = _fetchOrderDetails(row); }), child: const Text('Retry')),
                  ]))
                else Flexible(child: SingleChildScrollView(physics: const ClampingScrollPhysics(), padding: const EdgeInsets.all(14), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  info('Client', _text(order['customer_name'], _text(row['customer_name'], _text(row['client_name'], 'Client ID: ${_text(order['client_id'])}')))),
                  info('Date', _text(order['order_date'], '—')),
                  info('Delivery address', _text(order['delivery_address'], 'Not provided')),
                  info('Remark', _text(order['client_remark'], _text(order['manager_remark'], 'No remark'))),
                  Text('Items · ${lines.length} products', style: font.copyWith(fontWeight: FontWeight.w700, color: navy)),
                  const SizedBox(height: 8),
                  if (lines.isEmpty) const Text('No items available'),
                  Table(columnWidths: const {0: FlexColumnWidth(2.4), 1: FlexColumnWidth(.7), 2: FlexColumnWidth(1), 3: FlexColumnWidth(1)}, children: [
                    TableRow(children: ['ITEM', 'QTY', 'PRICE', 'TOTAL'].map((v) => Padding(padding: const EdgeInsets.symmetric(vertical: 8), child: Text(v, style: font.copyWith(fontSize: 10, fontWeight: FontWeight.w700)))).toList()),
                    for (final line in lines) TableRow(children: [
                      Padding(padding: const EdgeInsets.symmetric(vertical: 8), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text(_text(line['product_name'], '—'), style: font.copyWith(fontSize: 11, fontWeight: FontWeight.w700)), Text(_text(line['product_code']), style: font.copyWith(fontSize: 10))])),
                      Text(_text(line['qty'], '—'), style: font.copyWith(fontSize: 10)),
                      Text(_money(_number(line['price'])), style: font.copyWith(fontSize: 10)),
                      Text(_money(_number(line['line_total'])), style: font.copyWith(fontSize: 10)),
                    ]),
                  ]),
                  const Divider(),
                  amount('Subtotal', order['subtotal']),
                  amount('Discount', order['discount']),
                  if (order['total'] != null && order['subtotal'] != null && order['discount'] != null && (_number(order['total']) - _number(order['subtotal']) + _number(order['discount'])).abs() > .005)
                    amount('Other adjustments', _number(order['total']) - _number(order['subtotal']) + _number(order['discount'])),
                  Container(padding: const EdgeInsets.all(12), decoration: BoxDecoration(color: const Color(0xFFF7E8ED), borderRadius: BorderRadius.circular(10)), child: amount('Order total', order['total'])),
                ]))),
              ]);
            },
          ),
        ),
      ),
    ));
  }

  void _showOrders() {
    final orders = _rows(_section('orders_details')['orders']);
    double total = 0;
    for (final order in orders) {
      total += _number(order['total']);
    }
    _showOrderListSheet(title: "Orders · ${_text(_stat('orders')['period'])}",
      subtitle: '${orders.length} ${orders.length == 1 ? 'order' : 'orders'} · ${_money(total)}',
      rows: orders.map(_orderRow).toList());
  }

  void _showPendingOrders() {
    final data = _section('pending_orders');
    _showOrderListSheet(title: 'Pending Orders',
      subtitle: "${_number(data['orders_count']).toInt()} orders awaiting completion",
      rows: _rows(data['orders']).map(_orderRow).toList());
  }

  void _showVisits() {
    final visits = _rows(_section('store_visit_details')['visits']);
    _showSimpleListSheet(title: "Store Visits · ${_text(_stat('visits')['period'])}",
      subtitle: '${visits.length} visits',
      rows: visits.map((r) => _DetailListRow(
        title: _titleCase(_text(r['store_name'])),
        subtitle: [_text(r['visit_date']), _text(r['check_in_at'])].where((v) => v.isNotEmpty).join(' · '),
        value: _text(r['visit_duration']), status: _text(r['visit_status']),
        statusColor: const Color(0xFF176B3B),
      )).toList());
  }

  void _showNewClients() {
    final clients = _rows(_section('new_clients_details')['clients']);
    _showSimpleListSheet(title: 'New clients', subtitle: '${clients.length} clients',
      rows: clients.map((r) => _DetailListRow(
        title: _titleCase(_text(r['customer_name'])),
        subtitle: [_text(r['address']), _text(r['distance'])].where((v) => v.isNotEmpty).join(' · '),
        value: '', status: _text(r['visit_status'], _text(r['last_visit_date'])), statusColor: navy,
      )).toList());
  }

  void _showOrderListSheet({
    required String title,
    required String subtitle,
    required List<_DetailListRow> rows,
  }) {
    showDialog<void>(
      context: context,
      barrierColor: Colors.black.withValues(alpha: .42),
      builder: (dialogContext) => Dialog(
        backgroundColor: Colors.white,
        surfaceTintColor: Colors.transparent,
        insetPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 24),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
        clipBehavior: Clip.antiAlias,
        child: ConstrainedBox(
          constraints: BoxConstraints(
            maxHeight: MediaQuery.sizeOf(dialogContext).height * .75,
            maxWidth: 520,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 18, 16, 14),
                child: Row(children: [
                  Expanded(child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(title, style: font.copyWith(color: navy, fontSize: 18, fontWeight: FontWeight.w700)),
                      Text(subtitle, style: font.copyWith(color: Colors.black, fontSize: 12)),
                    ],
                  )),
                  const SizedBox(width: 8),
                  Material(
                    color: const Color(0xFFF9E4ED),
                    borderRadius: BorderRadius.circular(14),
                    child: IconButton(
                      tooltip: 'Close',
                      onPressed: () => Navigator.pop(dialogContext),
                      icon: const Icon(Icons.close_rounded, color: accent),
                    ),
                  ),
                ]),
              ),
              const Divider(height: 1, color: border),
              Flexible(
                child: ScrollConfiguration(
                  behavior: ScrollConfiguration.of(dialogContext).copyWith(overscroll: false),
                  child: ListView.separated(
                    shrinkWrap: true,
                    physics: const ClampingScrollPhysics(),
                    padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 8),
                    itemCount: rows.isEmpty ? 1 : rows.length,
                    separatorBuilder: (_, _) => const Divider(height: 1, color: border),
                    itemBuilder: (_, index) {
                      if (rows.isEmpty) return _empty('No records available');
                      final row = rows[index];
                      final storeName = row.orderNumber.isEmpty
                          ? row.title
                          : row.title.substring(row.orderNumber.length).replaceFirst(RegExp(r'^\s*·\s*'), '');
                      return Padding(
                        padding: const EdgeInsets.symmetric(vertical: 12),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            if (row.orderNumber.isNotEmpty) ...[
                              InkWell(
                                onTap: row.onTap,
                                child: Text(row.orderNumber, style: font.copyWith(
                                  color: const Color(0xFF315FC0), fontSize: 13,
                                  fontWeight: FontWeight.w700,
                                  decoration: TextDecoration.underline,
                                  decorationColor: const Color(0xFF315FC0),
                                )),
                              ),
                              const SizedBox(height: 8),
                            ],
                            Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Expanded(child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(storeName, style: font.copyWith(color: Colors.black, fontSize: 13, fontWeight: FontWeight.w600)),
                                    const SizedBox(height: 4),
                                    Text(row.subtitle, style: font.copyWith(color: Colors.black, fontSize: 12)),
                                  ],
                                )),
                                const SizedBox(width: 12),
                                Flexible(child: Align(alignment: Alignment.topRight, child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.end,
                                  children: [
                                    Text(row.value, textAlign: TextAlign.right, style: font.copyWith(color: burgundy, fontSize: 14, fontWeight: FontWeight.w800)),
                                    const SizedBox(height: 4),
                                    Text(row.status, textAlign: TextAlign.right, style: font.copyWith(color: row.statusColor, fontSize: 11, fontWeight: FontWeight.w700)),
                                  ],
                                ))),
                              ],
                            ),
                          ],
                        ),
                      );
                    },
                  ),
                ),
              ),
              if (rows.isNotEmpty) ...[
                const Divider(height: 1, color: border),
                Padding(
                  padding: const EdgeInsets.all(12),
                  child: Text('Showing ${rows.length} loaded ${rows.length == 1 ? 'order' : 'orders'}',
                    style: font.copyWith(color: Colors.black, fontSize: 11)),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }

  void _showSimpleListSheet({
    required String title,
    required String subtitle,
    required List<_DetailListRow> rows,
  }) {
    showDialog<void>(
      context: context,
      barrierDismissible: true,
      barrierColor: Colors.black.withValues(alpha: .42),
      builder: (dialogContext) => Dialog(
        backgroundColor: Colors.transparent,
        elevation: 0,
        insetPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 24),
        child: SizedBox(
          height: (112.0 + rows.length * 67.0)
              .clamp(190.0, MediaQuery.sizeOf(dialogContext).height * .82)
              .toDouble(),
          child: Container(
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(24),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withValues(alpha: .08),
                  blurRadius: 18,
                  offset: const Offset(0, 5),
                ),
              ],
            ),
            clipBehavior: Clip.antiAlias,
            child: Column(
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(20, 19, 16, 13),
                  child: Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(title, style: font.copyWith(color: navy, fontSize: 18, fontWeight: FontWeight.w700)),
                            Text(subtitle, style: font.copyWith(color: muted, fontSize: 12)),
                          ],
                        ),
                      ),
                      InkWell(
                        onTap: () => Navigator.pop(dialogContext),
                        borderRadius: BorderRadius.circular(14),
                        child: Container(
                          width: 48,
                          height: 48,
                          decoration: BoxDecoration(color: const Color(0xFFF7E8ED), borderRadius: BorderRadius.circular(14)),
                          child: const Icon(Icons.close_rounded, color: accent, size: 23),
                        ),
                      ),
                    ],
                  ),
                ),
                const Divider(height: 1, color: border),
                Expanded(
                  child: rows.isEmpty ? Center(child: _empty('No records available')) : ListView.separated(
                    physics: const ClampingScrollPhysics(),
                    padding: const EdgeInsets.fromLTRB(20, 10, 20, 24),
                    itemCount: rows.length,
                    separatorBuilder: (_, _) => const Divider(height: 1, color: border),
                    itemBuilder: (_, index) {
                      final row = rows[index];
                      return InkWell(
                        onTap: row.onTap,
                        child: Padding(
                        padding: const EdgeInsets.symmetric(vertical: 13),
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text.rich(
                                    TextSpan(children: [
                                      if (row.orderNumber.isNotEmpty) ...[
                                        TextSpan(text: row.orderNumber, style: const TextStyle(color: Color(0xFF2456A6), decoration: TextDecoration.underline, decorationColor: Color(0xFF2456A6))),
                                        TextSpan(text: row.title.substring(row.orderNumber.length)),
                                      ] else TextSpan(text: row.title),
                                    ]),
                                    maxLines: 2, overflow: TextOverflow.ellipsis,
                                    style: font.copyWith(color: navy, fontSize: 13, fontWeight: FontWeight.w700),
                                  ),
                                  const SizedBox(height: 3),
                                  Text(row.subtitle, maxLines: 2, overflow: TextOverflow.ellipsis,
                                      style: font.copyWith(color: muted, fontSize: 11)),
                                ],
                              ),
                            ),
                            const SizedBox(width: 10),
                            Column(
                              crossAxisAlignment: CrossAxisAlignment.end,
                              children: [
                                if (row.value.isNotEmpty) Text(row.value, maxLines: 1, style: font.copyWith(color: row.onTap != null && row.orderNumber.isNotEmpty ? AppColors.primary : navy, fontSize: 13, fontWeight: FontWeight.w700)),
                                if (row.value.isNotEmpty) const SizedBox(height: 3),
                                ConstrainedBox(
                                  constraints: const BoxConstraints(maxWidth: 112),
                                  child: Text(row.status, maxLines: 2, overflow: TextOverflow.ellipsis,
                                      textAlign: TextAlign.right,
                                      style: font.copyWith(color: row.statusColor, fontSize: 10, fontWeight: FontWeight.w700)),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ));
                    },
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _statCard(String title, String value, String caption, VoidCallback onTap) {
    final Color cardColor;
    final Color strongColor;
    switch (title) {
      case 'ORDERS':
        cardColor = const Color(0xFFFFE0EA);
        strongColor = AppColors.primary;
        break;
      case 'VISITS':
        cardColor = const Color(0xFFDDF3E6);
        strongColor = const Color(0xFF176B3B);
        break;
      default:
        cardColor = const Color(0xFFDFE9FF);
        strongColor = const Color(0xFF315A9B);
    }

    return Material(
      color: cardColor,
      borderRadius: BorderRadius.circular(17),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(17),
        child: Container(
          constraints: const BoxConstraints(minHeight: 91),
          padding: const EdgeInsets.fromLTRB(11, 12, 8, 10),
          decoration: BoxDecoration(
            color: cardColor,
            border: Border.all(color: strongColor.withValues(alpha: .32), width: 1.1),
            borderRadius: BorderRadius.circular(17),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                '$title ›',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: font.copyWith(
                  color: strongColor,
                  fontSize: 10,
                  fontWeight: FontWeight.w700,
                  letterSpacing: .25,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                value,
                style: font.copyWith(
                  color: strongColor,
                  fontSize: 23,
                  fontWeight: FontWeight.w800,
                  height: 1.05,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                caption,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: font.copyWith(color: muted, fontSize: 10),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _actionGrid() {
    final actions = <_ManagerAction>[
      _ManagerAction(Icons.pending_actions_rounded, 'Pending Orders'),
      _ManagerAction(Icons.shopping_cart_outlined, 'Place order for client'),
      _ManagerAction(Icons.description_outlined, 'Client Invoices'),
      _ManagerAction(Icons.schedule_rounded, 'Credit Aging'),
      _ManagerAction(Icons.location_on_outlined, 'Plan to Visit'),
      _ManagerAction(Icons.bar_chart_rounded, 'Manager Report'),
    ];

    return GridView.builder(
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      itemCount: actions.length,
      gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: 3,
        crossAxisSpacing: 10,
        mainAxisSpacing: 10,
        mainAxisExtent: 96 + MediaQuery.textScalerOf(context).scale(16) * 2,
      ),
      itemBuilder: (context, index) {
        final action = actions[index];
        return Material(
          color: Colors.white,
          borderRadius: BorderRadius.circular(17),
          child: InkWell(
            onTap: () {
              if (action.title == 'Credit Aging') {
                setState(() => _selectedTab = 2);
              } else if (action.title == 'Pending Orders') {
                _showPendingOrders();
              } else if (action.title == 'Client Invoices') {
                Navigator.of(context).push(
                  MaterialPageRoute(
                    builder: (_) => ManagerClientInvoicesScreen(
                      dashboardSelectedTab: _selectedTab,
                      onDashboardTabTap: _navigateDashboardTab,
                    ),
                  ),
                );
              } else if (action.title == 'Manager Report') {
                setState(() => _selectedTab = 4);
              } else if (action.title == 'Plan to Visit') {
                Navigator.of(context).push(
                  MaterialPageRoute<void>(
                    builder: (_) => PlanToVisitPage(
                      onNavigateTab: (index) {
                        Navigator.of(context).pop();
                        if (mounted) {
                          setState(() => _selectedTab = index);
                        }
                      },
                    ),
                  ),
                );
              } else if (action.title == 'Place order for client') {
                Navigator.of(context).push(
                  MaterialPageRoute<void>(
                    builder: (_) => PlaceOrderScreen(
                      storeName: 'Al-Noor Superstore',
                      storeCode: 'ALN001',
                      dashboardSelectedTab: _selectedTab,
                      onDashboardTabTap: _navigateDashboardTab,
                    ),
                  ),
                );
              } else {
                _openFeature(action.title);
              }
            },
            borderRadius: BorderRadius.circular(17),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 12),
              decoration: BoxDecoration(
                border: Border.all(color: border),
                borderRadius: BorderRadius.circular(17),
              ),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Container(
                    width: 48,
                    height: 48,
                    decoration: BoxDecoration(
                      color: const Color(0xFFF7E8ED),
                      borderRadius: BorderRadius.circular(14),
                    ),
                    child: Icon(action.icon, color: accent, size: 25),
                  ),
                  const SizedBox(height: 9),
                  Text(
                    action.title,
                    textAlign: TextAlign.center,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: font.copyWith(
                      color: navy,
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                      height: 1.2,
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

  Widget _outstandingCard() {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(15, 14, 15, 13),
      decoration: BoxDecoration(
        color: Colors.white,
        border: Border.all(color: border),
        borderRadius: BorderRadius.circular(18),
      ),
      child: Column(
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  'Outstanding by Client',
                  style: font.copyWith(
                    color: navy,
                    fontSize: 16,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              Text(
                _money(_number(_section('outstanding_by_client')['total_outstanding'])),
                style: font.copyWith(
                  color: accent,
                  fontSize: 18,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ],
          ),
          const SizedBox(height: 9),
          if (_clients.isEmpty) _empty('No outstanding client records'),
          ..._clients.map(_clientOutstandingRow),
        ],
      ),
    );
  }

  Widget _clientOutstandingRow(_ManagerClient client) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 9),
      child: Column(
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  client.name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: font.copyWith(
                    color: navy,
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                    letterSpacing: 0.1,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Text(
                client.balance,
                style: font.copyWith(
                  color: navy,
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ],
          ),
          const SizedBox(height: 5),
          ClipRRect(
            borderRadius: BorderRadius.circular(20),
            child: LinearProgressIndicator(
              value: client.progress,
              minHeight: 7,
              backgroundColor: client.hasAmount
                  ? accent.withValues(alpha: .20)
                  : const Color(0xFFF0E6E9),
              valueColor: const AlwaysStoppedAnimation<Color>(accent),
            ),
          ),
        ],
      ),
    );
  }

  // ignore: unused_element
  Widget _placeholderTab(String title, IconData icon) {
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 42, color: burgundy),
          const SizedBox(height: 10),
          Text(
            title,
            style: font.copyWith(
              color: navy,
              fontSize: 18,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 5),
          Text(
            '$title module will be connected next.',
            style: font.copyWith(color: muted, fontSize: 12),
          ),
        ],
      ),
    );
  }

  Widget _bottomNavigation() => AreaManagerBottomNav(currentIndex: _selectedTab, onTap: (index) => setState(() => _selectedTab = index));
}

class _ManagerAction {
  const _ManagerAction(this.icon, this.title);
  final IconData icon;
  final String title;
}

class _ManagerClient {
  const _ManagerClient(this.name, this.balance, this.progress, this.hasAmount);
  final bool hasAmount;
  final String name;
  final String balance;
  final double progress;
}

class _AchievementRow {
  const _AchievementRow(this.client, this.achieved, this.target, this.remaining, this.percent, this.hasAmount);
  final bool hasAmount;
  final String client;
  final String achieved;
  final String target;
  final String remaining;
  final int percent;
}

class _RecentPayment {
  const _RecentPayment(this.client, this.details, this.amount);
  final String client;
  final String details;
  final String amount;
}

class _DetailListRow {
  const _DetailListRow({
    required this.title,
    required this.subtitle,
    required this.value,
    required this.status,
    required this.statusColor,
    this.onTap,
    this.orderNumber = '',
  });
  final String orderNumber;
  final String title;
  final String subtitle;
  final String value;
  final String status;
  final Color statusColor;
  final VoidCallback? onTap;
}

class _AchievementDrawingIcon extends StatefulWidget {
  const _AchievementDrawingIcon({
    required this.isCollection,
    required this.color,
  });

  final bool isCollection;
  final Color color;

  @override
  State<_AchievementDrawingIcon> createState() =>
      _AchievementDrawingIconState();
}

class _AchievementDrawingIconState extends State<_AchievementDrawingIcon>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 2),
    );
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (MediaQuery.of(context).disableAnimations) {
      _controller.stop();
      _controller.value = 0.55;
    } else if (!_controller.isAnimating) {
      _controller.repeat();
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (widget.isCollection) {
      return SizedBox(
        width: 30,
        height: 30,
        child: AnimatedBuilder(
          animation: _controller,
          child: Icon(Icons.currency_pound, color: widget.color, size: 30),
          builder: (context, child) {
            final t = _controller.value;
            final phase = t <= 0.5 ? t * 2 : (1 - t) * 2;
            final offset = MediaQuery.of(context).disableAnimations
                ? 0.0
                : 3.0 - 8.0 * Curves.easeInOut.transform(phase);
            return Transform.translate(
              offset: Offset(0, offset),
              child: child,
            );
          },
        ),
      );
    }
    return SizedBox(
      width: 30,
      height: 30,
      child: CustomPaint(
        painter: _AchievementDrawingPainter(
          animation: _controller,
          isCollection: widget.isCollection,
          color: widget.color,
        ),
      ),
    );
  }
}

class _AchievementDrawingPainter extends CustomPainter {
  _AchievementDrawingPainter({
    required this.animation,
    required this.isCollection,
    required this.color,
  }) : super(repaint: animation);

  final Animation<double> animation;
  final bool isCollection;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final t = animation.value;
    final mainProgress = (t / 0.40).clamp(0.0, 1.0).toDouble();
    final endProgress = ((t - 0.40) / 0.15).clamp(0.0, 1.0).toDouble();
    final opacity = t <= 0.90
        ? 1.0
        : ((0.97 - t) / 0.07).clamp(0.0, 1.0).toDouble();
    final paint = Paint()
      ..color = color.withValues(alpha: opacity)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.7
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;

    final main = Path();
    final end = Path();
    if (isCollection) {
      main.moveTo(30, 9);
      main.cubicTo(26, 0, 12, 3, 12, 13);
      main.lineTo(15, 23);
      main.quadraticBezierTo(16, 30, 8, 34);
      main.lineTo(32, 34);
      end.moveTo(6, 21);
      end.lineTo(25, 21);
    } else {
      main.moveTo(3, 33);
      main.lineTo(15, 21);
      main.lineTo(23, 26);
      main.lineTo(36, 8);
      end.moveTo(26, 8);
      end.lineTo(36, 8);
      end.lineTo(36, 18);
    }

    canvas.save();
    canvas.scale(size.width / 40, size.height / 40);
    _drawPath(canvas, main, paint, mainProgress);
    _drawPath(canvas, end, paint, endProgress);
    canvas.restore();
  }

  void _drawPath(Canvas canvas, Path path, Paint paint, double progress) {
    if (progress <= 0) return;
    for (final metric in path.computeMetrics()) {
      canvas.drawPath(
        metric.extractPath(0, metric.length * progress),
        paint,
      );
    }
  }

  @override
  bool shouldRepaint(covariant _AchievementDrawingPainter oldDelegate) {
    return oldDelegate.animation != animation ||
        oldDelegate.isCollection != isCollection ||
        oldDelegate.color != color;
  }
}
