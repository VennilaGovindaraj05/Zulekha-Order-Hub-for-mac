import 'package:zulekha_food_app_v2/common/app_colour.dart';
import 'package:zulekha_food_app_v2/common/app_font.dart';
import 'package:zulekha_food_app_v2/common/app_header.dart';
import 'package:zulekha_food_app_v2/common/app_refresh.dart';
import 'package:zulekha_food_app_v2/common/app_sizes.dart';
import 'package:zulekha_food_app_v2/common/am_bottom_nav.dart';
import 'dart:async';
import 'dart:math' as math;
import 'package:geolocator/geolocator.dart';
import 'package:zulekha_food_app_v2/services/plan_to_visit_service.dart';
import 'dart:convert';
import 'package:http/http.dart' as http;
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:flutter/services.dart';
import 'package:zulekha_food_app_v2/area_manager/am_placeorder.dart';
import 'package:zulekha_food_app_v2/services/token_storage.dart';

/// Area Manager - Plan to Visit page for Zulekha Order Hub.
class PlanToVisitPage extends StatefulWidget {
  const PlanToVisitPage({
    super.key,
    this.onNavigateTab,
    this.showBottomNav = true,
  });

  /// Dashboard tab indexes: Home 0, Customers 1, Credit 2, Visits 3, Reports 4.
  final ValueChanged<int>? onNavigateTab;
  final bool showBottomNav;

  @override
  State<PlanToVisitPage> createState() => _PlanToVisitPageState();
}

class _PlanToVisitPageState extends State<PlanToVisitPage> with WidgetsBindingObserver {
  static const Color burgundy = AppColors.primary;
  static const Color navy = AppColors.navy;
  static const Color green = AppColors.success;
  static const Color muted = Color(0xFF000000);
  static const Color border = Color(0xFFE4E6EE);
  static const Color pageBg = AppColors.background;

  String _storeSearchQuery = '';
  String? _selectedPlace;
  bool _isStorePickerOpen = false;
  final TextEditingController _storeSearchController = TextEditingController();
  // ignore: unused_field
  int _tab = 0; // 0 plan, 1 route, 2 new leads
  final Map<int, bool> _selected = {};
  final Map<int, bool> _visited = {};
  final Set<int> _plannedStoreIds = {};
  final Map<int, String> _storeRemarks = {};
  final Map<int, _LeadVisit> _leadVisits = {};
  final Set<int> _expandedLeads = {};
  final Map<int, String> _leadOutcome = {};
  final Map<int, DateTime?> _followUpDate = {};
  final Set<int> _showLeadDetails = {};
  final Map<int, Map<String, String>> _leadDetails = {};
  final Map<int, Set<String>> _invoiceChannels = {};
  final Map<int, Set<String>> _deliveryDays = {};
  bool _showEndDay = false;
  bool _isSavingLead = false;

  static const String _customerCreateUrl =
      'https://backend.rockcliffegrouperp.co.uk/api/customer_create';

  final List<_VisitStore> _stores = [];
  final List<_NewLead> _leads = [];
  final Map<int, int> _planIds = {};
  bool _loading = true;
  bool _hasLoaded = false;
  bool _manualRefreshing = false;
  bool _busy = false;
  String? _error;
  Position? _managerPosition;
  bool _autoAreaAllowed = true;
  StreamSubscription<Position>? _positionSubscription;
  StreamSubscription<ServiceStatus>? _gpsServiceSubscription;
  bool _gpsStarting = false;
  bool _gpsForeground = true;
  int _gpsGeneration = 0;
  Timer? _gpsRetry;
  Timer? _refreshTimer;
  bool _refreshInFlight = false;
  int _dataGeneration = 0;

  void _startAutoRefresh() {
    _refreshTimer?.cancel();
    _refreshTimer = Timer.periodic(const Duration(seconds: 10), (_) {
      unawaited(_refreshSilently());
    });
  }

  Future<void> _refreshSilently() async {
    if (!mounted || !_gpsForeground || _loading || _busy ||
        _isSavingLead || _refreshInFlight || _manualRefreshing) {
      return;
    }
    // Refresh only on the active page.
    if (ModalRoute.of(context)?.isCurrent != true) return;
    _refreshInFlight = true;
    try {
      await _load(silent: true);
    } finally {
      _refreshInFlight = false;
    }
  }

  static const _days = ['Mon','Tue','Wed','Thu','Fri','Sat','Sun'];

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _load();
    _startAutoRefresh();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      _gpsServiceSubscription = Geolocator.getServiceStatusStream().listen(
        (status) {
          if (status == ServiceStatus.enabled) {
            _startGpsTracking();
          } else {
            _stopGpsTracking();
          }
        },
        onError: (Object error) => debugPrint('GPS service error: $error'),
      );
      _startGpsTracking();
    });
  }

  Future<void> _load({bool silent = false}) async {
    if (!mounted) return;
    final generation = ++_dataGeneration;
    if (!silent) setState(() { _loading = !_hasLoaded; _error = null; });
    try {
      final stores = await PlanToVisitService.getStores();
      final plans = await PlanToVisitService.getPlannedStores();
      final leads = await PlanToVisitService.getLeads();
      final visits = await PlanToVisitService.getLeadVisits();
      if (!silent) await PlanToVisitService.getEndOfDay();
      if (!mounted || generation != _dataGeneration ||
          (silent && (!_gpsForeground || _busy || _isSavingLead ||
              ModalRoute.of(context)?.isCurrent != true))) {
        return;
      }
      setState(() {
        _hasLoaded = true;
        _error = null;
        _stores..clear()..addAll(stores.map(_VisitStore.fromJson));
        _plannedStoreIds.clear(); _planIds.clear(); _visited.clear();

        for (final p in plans) {
          final id = int.parse('${p['store_id']}');
          if (!_stores.any((s) => s.id == id)) _stores.add(_VisitStore.fromJson(p));
          _plannedStoreIds.add(id);
          _planIds[id] = int.parse('${p['id']}');
          _visited[id] = p['is_visited'] == true || '${p['is_visited']}' == '1';
          _storeRemarks[id] = '${p['remarks'] ?? ''}';
        }
        _leads..clear()..addAll(leads.map((l) => _NewLead(int.parse('${l['id']}'), '${l['name'] ?? ''}', '${l['company'] ?? ''}', '${l['address'] ?? 'Address unavailable'}', double.nan)));
        final previousLeadVisits = Map<int, _LeadVisit>.of(_leadVisits);
        _leadVisits.clear();
        for (final v in visits) {
          final id = int.tryParse('${v['lead_id']}');
          if (id == null) continue;
          final outcome = '${v['visit_outcome'] ?? ''}';
          final previous = previousLeadVisits[id];
          _leadVisits[id] = _LeadVisit(outcome, '${v['follow_up_date'] ?? ''}',
              '${v['remarks'] ?? ''}',
              previous != null && previous.outcome == outcome ? previous.details : {});
        }
        if (!_availablePlaces.contains(_selectedPlace)) _selectedPlace = null;
        _suggestNearestArea();
      });
    } catch (e) {
      if (mounted && generation == _dataGeneration) {
        if (silent || _hasLoaded) {
          debugPrint('Plan to Visit refresh failed: $e');
        } else {
          setState(() => _error = e.toString());
        }
      }
    } finally {
      if (mounted && !silent && generation == _dataGeneration) setState(() => _loading = false);
    }
  }

  Future<Position> _gps() async {
    if (!await Geolocator.isLocationServiceEnabled()) throw Exception('Enable GPS first.');
    var permission = await Geolocator.checkPermission();
    if (permission == LocationPermission.denied) permission = await Geolocator.requestPermission();
    if (permission == LocationPermission.denied || permission == LocationPermission.deniedForever) throw Exception('Location permission required.');
    final p = await Geolocator.getCurrentPosition();
    return p;
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      _gpsForeground = true;
      _startAutoRefresh();
      unawaited(_refreshSilently());
      _startGpsTracking(requestPermission: false);
    } else if (state == AppLifecycleState.paused ||
        state == AppLifecycleState.detached ||
        state == AppLifecycleState.hidden) {
      _gpsForeground = false;
      _refreshTimer?.cancel();
      _stopGpsTracking();
    }
  }

  void _stopGpsTracking() {
    _gpsGeneration++;
    _gpsRetry?.cancel();
    _gpsRetry = null;
    final subscription = _positionSubscription;
    _positionSubscription = null;
    if (subscription != null) unawaited(subscription.cancel());
    _managerPosition = null;
    if (mounted && _gpsForeground) setState(() {});
  }

  void _scheduleGpsRetry() {
    if (!mounted || !_gpsForeground) return;
    _gpsRetry?.cancel();
    _gpsRetry = Timer(const Duration(seconds: 5), () {
      _gpsRetry = null;
      _startGpsTracking(requestPermission: false);
    });
  }

  Future<void> _startGpsTracking({bool requestPermission = true}) async {
    if (!mounted || !_gpsForeground || _gpsStarting ||
        _positionSubscription != null) {
      return;
    }
    _gpsStarting = true;
    final generation = _gpsGeneration;
    try {
      if (!await Geolocator.isLocationServiceEnabled()) return;
      var permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied && requestPermission) {
        permission = await Geolocator.requestPermission();
      }
      if (!mounted || !_gpsForeground || generation != _gpsGeneration) return;
      if (permission != LocationPermission.always &&
          permission != LocationPermission.whileInUse) {
        debugPrint('GPS location permission required.');
        return;
      }
      _positionSubscription = Geolocator.getPositionStream(
        locationSettings: const LocationSettings(
          accuracy: LocationAccuracy.high,
          distanceFilter: 0,
        ),
      ).listen(
        (position) {
          if (!mounted || !_gpsForeground || generation != _gpsGeneration) return;
          final firstFix = _managerPosition == null;
          setState(() {
            _managerPosition = position;
            _suggestNearestArea();
          });
          if (firstFix) debugPrint('Manager GPS tracking active.');
        },
        onError: (Object error) {
          if (generation != _gpsGeneration) return;
          debugPrint('GPS stream error: $error');
          _stopGpsTracking();
          _scheduleGpsRetry();
        },
        onDone: () {
          if (generation != _gpsGeneration) return;
          _stopGpsTracking();
          _scheduleGpsRetry();
        },
      );
    } catch (error) {
      debugPrint('GPS tracking could not start: $error');
      _scheduleGpsRetry();
    } finally {
      _gpsStarting = false;
      if (generation != _gpsGeneration && mounted && _gpsForeground) {
        _scheduleGpsRetry();
      }
    }
  }

  Future<void> _action(Future<void> Function() action) async {
    if (_busy || _loading || _manualRefreshing) return;
    _dataGeneration++;
    setState(() => _busy = true);
    try { await action(); await _load(); }
    catch (e) { if (mounted) _message(e.toString()); }
    finally { if (mounted) setState(() => _busy = false); }
  }

  // The API does not provide area centres. Use the mean of the valid
  // assigned store coordinates as an approximate reference for that area.
  List<double>? get _referencePoint {
    final points = _stores.where((s) => s.area == _selectedPlace &&
        s.latitude.isFinite && s.longitude.isFinite).toList();
    if (points.isEmpty) return null;
    return [points.fold<double>(0, (v, s) => v + s.latitude) / points.length,
      points.fold<double>(0, (v, s) => v + s.longitude) / points.length];
  }

  double _distance(double latitude, double longitude) {
    final origin = _referencePoint;
    if (origin == null || !latitude.isFinite || !longitude.isFinite) {
      return double.nan;
    }
    return _haversineMiles(origin[0], origin[1], latitude, longitude);
  }
  String _mi(double value) => value.isFinite ? '${value.toStringAsFixed(1)} mi' : 'Distance unavailable';
  bool _suggested(_VisitStore store) =>
      store.lastVisitDays == null || store.lastVisitDays! >= 14;

  bool _isSelected(_VisitStore store) {
    if (_selected.containsKey(store.id)) return _selected[store.id]!;
    return _suggested(store) && store.note.isEmpty;
  }

  double _liveDistance(_VisitStore store) {
    final p = _managerPosition;
    if (p == null || !store.latitude.isFinite || !store.longitude.isFinite ||
        store.latitude.abs() > 90 || store.longitude.abs() > 180) {
      return double.infinity;
    }
    return _haversineMiles(p.latitude, p.longitude, store.latitude, store.longitude);
  }

  String _liveMilesLabel(_VisitStore store) {
    final miles = _liveDistance(store);
    if (!miles.isFinite) return 'Distance unavailable';
    if (miles > 0 && miles < 0.05) return '<0.1 mi';
    return _mi(miles);
  }

  double _areaGpsDistance(String area) {
    return _stores.where((s) => s.area == area).fold<double>(
      double.infinity, (best, s) => math.min(best, _liveDistance(s)));
  }

  List<String> get _availablePlaces {
    final places = _stores.map((s) => s.area).where((a) => a.isNotEmpty).toSet().toList();
    places.sort((a, b) {
      final comparison = _areaGpsDistance(a).compareTo(_areaGpsDistance(b));
      return comparison == 0 ? a.compareTo(b) : comparison;
    });
    return places;
  }

  void _suggestNearestArea() {
    if (!_autoAreaAllowed || _selectedPlace != null || _managerPosition == null) return;
    final places = _availablePlaces;
    if (places.isEmpty || !_areaGpsDistance(places.first).isFinite) return;
    // Skip distant areas.
    if (_areaGpsDistance(places.first) > 25) return;
    _selectedPlace = places.first;
    _autoAreaAllowed = false;
  }

  List<_VisitStore> get _areaStores {
    if (_selectedPlace == null) return <_VisitStore>[];
    final list = _stores
        .where((store) => store.area == _selectedPlace)
        .where((store) => !_plannedStoreIds.contains(store.id))
        .toList();
    // GPS-based suggestions: nearest first; unknown coordinates last.
    list.sort((a, b) => _liveDistance(a).compareTo(_liveDistance(b)));
    return list;
  }

  List<_VisitStore> get _visibleAreaStores => _areaStores;

  List<_VisitStore> get _routeStores {
    final route = _stores
        .where((store) => _plannedStoreIds.contains(store.id))
        .toList();
    // Route is ordered nearest-first from the selected reference point.
    route.sort((a, b) =>
        _distance(a.latitude, a.longitude).compareTo(
          _distance(b.latitude, b.longitude),
        ));
    return route;
  }

  double _haversineMiles(double lat1d, double lng1d, double lat2d, double lng2d) {
    const radius = 3958.7613;
    final lat1 = lat1d * math.pi / 180;
    final lat2 = lat2d * math.pi / 180;
    final dLat = (lat2d - lat1d) * math.pi / 180;
    final dLng = (lng2d - lng1d) * math.pi / 180;
    final h = math.pow(math.sin(dLat / 2), 2) +
        math.cos(lat1) * math.cos(lat2) * math.pow(math.sin(dLng / 2), 2);
    return radius * 2 * math.atan2(math.sqrt(h), math.sqrt(1 - h));
  }

  // Total = sum of each store's original area-reference distance.
  // Example: 1.1 mi + 2.1 mi + 0.8 mi = 4.0 mi.
  double _milesForRoute(List<_VisitStore> route) {
    return route.fold<double>(
      0.0,
      (total, store) =>
          total + _distance(store.latitude, store.longitude),
    );
  }

  double get _routeMiles => _milesForRoute(_routeStores);

    int get _visitedCount => _visited.values.where((v) => v).length;

  @override
  void dispose() {
    _refreshTimer?.cancel();
    WidgetsBinding.instance.removeObserver(this);
    _gpsForeground = false;
    _stopGpsTracking();
    final serviceSubscription = _gpsServiceSubscription;
    if (serviceSubscription != null) unawaited(serviceSubscription.cancel());
    _storeSearchController.dispose();
    super.dispose();
  }

  Future<void> _refreshPage() async {
    if (_manualRefreshing || _refreshInFlight || _busy || _isSavingLead || _loading) return;
    setState(() => _manualRefreshing = true);
    try {
      await _load();
    } finally {
      if (mounted) setState(() => _manualRefreshing = false);
    }
  }

  Widget _loadingCards() => Column(
    children: List.generate(3, (index) => Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(color: Colors.white,
        border: Border.all(color: border), borderRadius: BorderRadius.circular(16)),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Container(height: 16, width: 140, color: border),
        const SizedBox(height: 12),
        Container(height: 12, width: double.infinity, color: border),
        const SizedBox(height: 12),
        Container(height: 40, width: double.infinity, color: border),
      ]),
    )),
  );

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Theme(
      data: theme.copyWith(
        textTheme: GoogleFonts.plusJakartaSansTextTheme(theme.textTheme).apply(
          bodyColor: Colors.black,
          displayColor: Colors.black,
        ),
        elevatedButtonTheme: ElevatedButtonThemeData(style: ElevatedButton.styleFrom(
          minimumSize: const Size(0, 48), textStyle: AppFonts.jakarta(fontSize: 13, fontWeight: FontWeight.w700))),
        outlinedButtonTheme: OutlinedButtonThemeData(style: OutlinedButton.styleFrom(
          minimumSize: const Size(0, 48), textStyle: AppFonts.jakarta(fontSize: 13, fontWeight: FontWeight.w700))),
        textButtonTheme: TextButtonThemeData(style: TextButton.styleFrom(
          textStyle: AppFonts.jakarta(fontSize: 13, fontWeight: FontWeight.w700))),
      ),
      child: Scaffold(
        backgroundColor: pageBg,
        body: _PageStatusBarArea(child: Column(children: [
          _header(),
          Expanded(child: AppRefresh(
            color: burgundy,
            onRefresh: _refreshPage,
            child: ScrollConfiguration(
              behavior: ScrollConfiguration.of(context).copyWith(overscroll: false),
              child: ListView(
                physics: const AlwaysScrollableScrollPhysics(parent: ClampingScrollPhysics()),
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 22),
                children: [
                  _hero(),
                  const SizedBox(height: 12),
                  if (_loading && !_hasLoaded) _loadingCards()
                  else if (_error != null && !_hasLoaded)
                    TextButton(onPressed: _refreshPage, child: const Text('Unable to load. Tap to retry.'))
                  else ...[
                    _suggestedStoresCard(),
                    if (_plannedStoreIds.isNotEmpty) ...[
                      const SizedBox(height: 12), _planMyDayCard(),
                    ],
                    const SizedBox(height: 12), _newClientsCard(),
                    const SizedBox(height: 12), _savedVisitsCard(),
                  ],
                ],
              ),
            ),
          )),
          if (widget.showBottomNav) _bottomNav(),
        ])),
      ),
    );
  }

  Widget _header() => Container(
        height: AppSizes.header,
        padding: const EdgeInsets.fromLTRB(17, 0, 12, 0),
        decoration: const BoxDecoration(color: AppColors.header),
        child: Row(children: [
          IconButton(
            onPressed: () => Navigator.of(context).maybePop(),
            icon: const Icon(Icons.arrow_back_ios_new_rounded,
                color: Colors.white, size: 21),
          ),
          const SizedBox(width: 8),
          Expanded(child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('Plan to Visit', style: AppFonts.jakarta(
                  color: Colors.white, fontSize: 18, fontWeight: FontWeight.w800,
                  letterSpacing: 0)),
            ],
          )),
          const SizedBox(width: 8),
          Image.asset(
            AppHeader.logoAsset,
            width: AppSizes.logoWidth,
            height: AppSizes.logoHeight,
            fit: BoxFit.contain,
            alignment: Alignment.centerRight,
            errorBuilder: (_, _, _) =>
                const Icon(Icons.storefront, color: Colors.white),
          ),
        ]),
      );

  Widget _hero() => Container(
        padding: const EdgeInsets.all(18),
        decoration: BoxDecoration(
          color: AppColors.navy,
          borderRadius: BorderRadius.circular(16),
          boxShadow: [
            BoxShadow(
                color: navy.withValues(alpha: .12),
                blurRadius: 18,
                offset: const Offset(0, 7))
          ],
        ),
        child: Row(
          children: [
            Container(
              width: 58,
              height: 58,
              decoration: BoxDecoration(
                color: Colors.white.withValues(alpha: .13),
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: Colors.white24),
              ),
              child: const Icon(Icons.location_on_rounded,
                  color: Colors.white, size: 31),
            ),
            const SizedBox(width: 13),
            const Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('AREA MANAGER',
                      style: TextStyle(
                          color: Colors.white,
                          fontSize: 10,
                          letterSpacing: 2,
                          fontWeight: FontWeight.w800)),
                  SizedBox(height: 4),
                  Text('Store Visits',
                      style: TextStyle(
                          color: Colors.white,
                          fontSize: 23,
                          fontWeight: FontWeight.w800)),
                  SizedBox(height: 4),
                  Text('Plan, track and manage client visits',
                      style: TextStyle(color: Colors.white, fontSize: 12)),
                ],
              ),
            ),
          ],
        ),
      );

  // ignore: unused_element
  Widget _visitPlannerCard() => _panel(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text('Store Visit (Check in / Check out)',
                style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800)),
            const SizedBox(height: 12),
            Row(
              children: ['M', 'T', 'W', 'T', 'F', 'S', 'S']
                  .asMap()
                  .entries
                  .map((e) {
                final active = [0, 2, 5].contains(e.key);
                return Expanded(
                  child: Container(
                    height: 39,
                    margin: const EdgeInsets.only(right: 4),
                    decoration: BoxDecoration(
                      color: active ? const Color(0xFFE7F6EE) : Colors.white,
                      borderRadius: BorderRadius.circular(9),
                      border: Border.all(
                          color: active ? const Color(0xFF48A879) : border,
                          width: active ? 1.5 : 1),
                    ),
                    alignment: Alignment.center,
                    child: Text(e.value,
                        style: TextStyle(
                            color: active ? green : muted,
                            fontWeight: FontWeight.w800,
                            fontSize: 11)),
                  ),
                );
              }).toList(),
            ),
            const SizedBox(height: 13),
            SizedBox(
              height: 48,
              width: double.infinity,
              child: ElevatedButton.icon(
                onPressed: () => setState(() => _tab = 1),
                icon: const Icon(Icons.storefront_outlined),
                label: const Text('Enter store (Check in)'),
                style: ElevatedButton.styleFrom(
                  backgroundColor: burgundy,
                  foregroundColor: Colors.white,
                  elevation: 0,
                  shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(13)),
                  textStyle: const TextStyle(
                      fontSize: 14, fontWeight: FontWeight.w800),
                ),
              ),
            ),
            const SizedBox(height: 9),
            const Text('Select a store and enter a remark to record your visit.',
                style: TextStyle(color: muted, fontSize: 11)),
            const SizedBox(height: 16),
            const Text("Today's visits",
                style: TextStyle(fontSize: 14, fontWeight: FontWeight.w800)),
            const SizedBox(height: 7),
            Text(_visitedCount == 0
                ? 'No visits yet today.'
                : '$_visitedCount store visit(s) recorded today.',
                style: const TextStyle(color: muted, fontSize: 12)),
          ],
        ),
      );

  void _toggleStorePicker() {
    if (_isStorePickerOpen) FocusScope.of(context).unfocus();
    setState(() {
      _isStorePickerOpen = !_isStorePickerOpen;
      if (!_isStorePickerOpen) {
        _storeSearchController.clear();
        _storeSearchQuery = '';
      }
    });
  }

  void _selectPlace(String place) {
    FocusScope.of(context).unfocus();
    setState(() {
      _autoAreaAllowed = false;
      _selectedPlace = place;
      _isStorePickerOpen = false;
      _storeSearchController.clear();
      _storeSearchQuery = '';
    });
  }

  void _clearPlaceSelection() {
    setState(() {
      _autoAreaAllowed = false;
      _selectedPlace = null;
      _isStorePickerOpen = false;
      _storeSearchController.clear();
      _storeSearchQuery = '';
    });
  }

  Widget _storePickerDropdown() {
    final query = _storeSearchQuery.trim().toLowerCase();
    final filteredPlaces = _availablePlaces
        .where((place) => place.toLowerCase().contains(query))
        .toList();

    return Container(
      margin: const EdgeInsets.only(top: 8),
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: Colors.white,
        border: Border.all(color: border),
        borderRadius: BorderRadius.circular(13),
      ),
      child: Column(
        children: [
          if (filteredPlaces.isEmpty)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 16),
              child: Text('No places found.',
                  style: TextStyle(color: muted, fontSize: 12)),
            )
          else
            ConstrainedBox(
              constraints: const BoxConstraints(maxHeight: 220),
              child: ListView.separated(
                 physics: const ClampingScrollPhysics(),
                shrinkWrap: true,
                padding: EdgeInsets.zero,
                itemCount: filteredPlaces.length,
                separatorBuilder: (_, _) => const Divider(height: 1),
                itemBuilder: (context, index) {
                  final place = filteredPlaces[index];
                  return Material(
                    color: Colors.transparent,
                    child: ListTile(
                    dense: true,
                    contentPadding: const EdgeInsets.symmetric(horizontal: 4),
                    leading: const Icon(Icons.location_on_outlined,
                        color: burgundy, size: 20),
                    title: Text(place,
                        style: const TextStyle(
                            color: navy,
                            fontWeight: FontWeight.w700,
                            fontSize: 13)),
                    trailing: _selectedPlace == place
                        ? const Icon(Icons.check_circle, color: green, size: 19)
                        : null,
                    onTap: () => _selectPlace(place),
                  ),
                  );
                },
              ),
            ),
        ],
      ),
    );
  }

  Widget _suggestedStoresCard() => _panel(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            SizedBox(
              height: 48,
              child: TextField(
                controller: _storeSearchController,
                onTap: () {
                  if (!_isStorePickerOpen) _toggleStorePicker();
                },
                onChanged: (value) => setState(() {
                  _storeSearchQuery = value;
                  _isStorePickerOpen = true;
                }),
                style: const TextStyle(color: navy, fontSize: 13,
                    fontWeight: FontWeight.w600),
                decoration: InputDecoration(
                  hintText: _selectedPlace ?? 'Search / Select a place',
                  hintStyle: TextStyle(color: _selectedPlace == null ? muted : navy,
                      fontSize: 13, fontWeight: FontWeight.w600),
                  prefixIcon: const Icon(Icons.search, color: burgundy),
                  suffixIcon: IconButton(
                    icon: Icon(_isStorePickerOpen ? Icons.keyboard_arrow_up
                        : Icons.keyboard_arrow_down, color: navy),
                    onPressed: _toggleStorePicker,
                  ),
                  filled: true,
                  fillColor: const Color(0xFFFBFCFE),
                  contentPadding: const EdgeInsets.symmetric(vertical: 16),
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                    borderSide: const BorderSide(color: border),
                  ),
                  enabledBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                    borderSide: const BorderSide(color: border),
                  ),
                ),
              ),
            ),
            if (_isStorePickerOpen) _storePickerDropdown(),
            if (_selectedPlace != null)
              Align(
                alignment: Alignment.centerRight,
                child: TextButton.icon(
                  onPressed: _clearPlaceSelection,
                  icon: const Icon(Icons.close, size: 16),
                  label: const Text('Clear place'),
                ),
              ),
            const SizedBox(height: 8),
            _sectionTitle('Suggested Store Visits${_selectedPlace == null ? '' : ' · $_selectedPlace'}',
                trailing: _countPill('${_visibleAreaStores.length} stores',
                    const Color(0xFFEEF3FF), const Color(0xFF3868B1))),
            const SizedBox(height: 6),
            const Text('Search and select a place. Stores in that place will appear nearest first.',
                style: TextStyle(color: muted, fontSize: 12)),
            const SizedBox(height: 9),
            if (_selectedPlace == null)
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 18),
                child: Center(
                  child: Text('Search and select a place to view its stores.',
                      textAlign: TextAlign.center,
                      style: TextStyle(color: muted, fontSize: 12)),
                ),
              )
            else if (_visibleAreaStores.isEmpty)
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 18),
                child: Center(
                  child: Text('No stores found in this place.',
                      style: TextStyle(color: muted, fontSize: 12)),
                ),
              )
            else
              ..._visibleAreaStores.map(_storeCard),
            // Show the route after Visit.
          ],
        ),
      );

  Widget _storeCard(_VisitStore store) {
    final selected = _isSelected(store);
    final note = _storeRemarks[store.id] ?? store.note;
    final visitText = store.lastVisitDays == null
        ? 'Never visited · new in this area'
        : 'Last visit ${store.lastVisitDays} days ago · '
            '${store.lastVisitDays! >= 14 ? 'suggested' : 'visited recently'}';
    return Container(
      margin: const EdgeInsets.only(top: 8),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: const Color(0xFFFBFCFE),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
            color: selected ? const Color(0xFF1B9A5B) : border,
            width: selected ? 1.5 : 1),
      ),
      child: Column(
        children: [
          Row(
            children: [
              CircleAvatar(
                radius: 21,
                backgroundColor: const Color(0xFFEDF1FA),
                child: Text(_initials(store.name),
                    style: const TextStyle(
                        color: navy, fontWeight: FontWeight.w800, fontSize: 11)),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(_displayName(store.name),
                        style: const TextStyle(
                            fontSize: 14, fontWeight: FontWeight.w800)),
                    const SizedBox(height: 5),
                    _storeWeekdayStrip(store.id),
                    const SizedBox(height: 4),
                    Text(store.area,
                        style: const TextStyle(color: muted, fontSize: 11)),
                    Text(_liveMilesLabel(store),
                        style: const TextStyle(
                            color: Color(0xFF3868B1),
                            fontSize: 11,
                            fontWeight: FontWeight.w800)),
                  ],
                ),
              ),
              IconButton(
                tooltip: 'Add visit note',
                onPressed: () => _editStoreNote(store),
                icon: Icon(Icons.sticky_note_2_outlined,
                    color: note.isNotEmpty ? burgundy : muted),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Align(
            alignment: Alignment.centerLeft,
            child: Text(visitText,
                style: TextStyle(
                    color: _suggested(store) ? green : const Color(0xFF8A5A00),
                    fontSize: 11,
                    fontWeight: FontWeight.w600)),
          ),
          if (note.isNotEmpty) ...[
            const SizedBox(height: 5),
            Align(
              alignment: Alignment.centerLeft,
              child: Text('“$note”',
                  style: const TextStyle(
                      color: AppColors.primary,
                      fontSize: 11,
                      fontStyle: FontStyle.italic)),
            ),
          ],
          const SizedBox(height: 9),
          Row(
            children: [
              Expanded(
                child: _choiceButton(
                  label: '✓  Visit',
                  selected: selected,
                  color: green,
                  onTap: () => _action(() async {
                    await PlanToVisitService.addPlannedStore(storeId: store.id, visitDate: DateTime.now(), remarks: _storeRemarks[store.id] ?? store.note, routeOrder: _plannedStoreIds.length + 1);
                    if (mounted) setState(() { _selected[store.id] = true; _showEndDay = false; });
                  }),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: _choiceButton(
                  label: '×  Skip',
                  selected: !selected,
                  color: AppColors.primary,
                  onTap: () => setState(() {
                    _selected[store.id] = false;
                    _showEndDay = false;
                  }),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  // Compact weekday indicators shown with every suggested store.
  // Uses the same active weekdays as the planner row above: Monday, Wednesday,
  // and Saturday.
  Widget _storeWeekdayStrip(int storeId) {
    const days = ['M', 'T', 'W', 'T', 'F', 'S', 'S'];

    final weekdays = _stores.firstWhere((s) => s.id == storeId).weekdays;
    final activeDays = {for (int i = 0; i < _days.length; i++) if (weekdays.contains(_days[i])) i};

    return Wrap(
      children: List.generate(days.length, (index) {
        final active = activeDays.contains(index);
        return Container(
          width: 19,
          height: 20,
          margin: EdgeInsets.only(right: index == days.length - 1 ? 0 : 3),
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: active ? const Color(0xFFE7F6EE) : Colors.white,
            borderRadius: BorderRadius.circular(5),
            border: Border.all(
              color: active ? const Color(0xFF48A879) : border,
              width: active ? 1.1 : .8,
            ),
          ),
          child: Text(
            days[index],
            style: TextStyle(
              color: active ? green : muted,
              fontSize: 9,
              fontWeight: FontWeight.w800,
            ),
          ),
        );
      }),
    );
  }

  Future<void> _editStoreNote(_VisitStore store) async {
    final controller =
        TextEditingController(text: _storeRemarks[store.id] ?? store.note);
    final value = await showDialog<String>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(_displayName(store.name)),
        content: TextField(
          controller: controller,
          maxLines: 3,
          decoration: const InputDecoration(
              hintText: 'Optional visit note',
              border: OutlineInputBorder()),
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('Cancel')),
          ElevatedButton(
              onPressed: () => Navigator.pop(context, controller.text.trim()),
              child: const Text('Save')),
        ],
      ),
    );
    controller.dispose();
    if (value != null && mounted) {
      await _action(() async {
        if (!store.latitude.isFinite || !store.longitude.isFinite) {
          // Send remarks when planning or checking in.
          return;
        }
        await PlanToVisitService.saveStoreLocation(storeId: store.id, latitude: store.latitude, longitude: store.longitude, weekdays: store.weekdays, storeNote: value);
      });
      if (mounted) setState(() => _storeRemarks[store.id] = value);
    }
  }

  // Plan My Day displays only the route timeline and end-of-day controls.
  // Store summary cards and the separate route show/hide control are omitted.
  Widget _planMyDayCard() => _panel(
        child: _todayRouteSection(),
      );

  Widget _todayRouteSection() {
    final route = _routeStores;
    final visited = route.where((store) => _visited[store.id] == true).length;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Container(
          padding: const EdgeInsets.all(15),
          decoration: BoxDecoration(
            color: navy,
            borderRadius: BorderRadius.circular(16),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text("TODAY'S ROUTE · NEAREST FIRST", style: TextStyle(
                color: Colors.white, fontSize: 11,
                fontWeight: FontWeight.w800, letterSpacing: .8)),
              const SizedBox(height: 4),
              Text('${route.length} stops · ${_mi(_routeMiles)}', style: const TextStyle(
                color: Colors.white, fontSize: 22, fontWeight: FontWeight.w800)),
              Text('Starting from your selected area · $visited visited',
                style: const TextStyle(color: Colors.white, fontSize: 12)),
            ],
          ),
        ),
        const SizedBox(height: 12),
        Row(children: const [
          Icon(Icons.location_on_outlined, color: Color(0xFF3868B1)),
          SizedBox(width: 7),
          Text('Starting point', style: TextStyle(color: muted, fontSize: 12)),
        ]),
        const SizedBox(height: 8),
        if (route.isEmpty)
          const Padding(
            padding: EdgeInsets.symmetric(vertical: 16),
            child: Text('Add stores using Visit in Suggested Store Visits to build your route.',
              textAlign: TextAlign.center, style: TextStyle(color: muted, fontSize: 12)),
          )
        else
          ...List.generate(route.length, (index) => _routeStopCard(route[index], index)),
        const SizedBox(height: 10),
        SizedBox(
          height: 48,
          child: ElevatedButton(
            onPressed: route.isEmpty ? null : _saveDay,
            style: ElevatedButton.styleFrom(
              backgroundColor: green, foregroundColor: Colors.white,
              disabledBackgroundColor: border, elevation: 0,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12))),
            child: const Text('End my day · miles driven',
              style: TextStyle(fontWeight: FontWeight.w800)),
          ),
        ),
        if (_showEndDay) ...[
          const SizedBox(height: 12),
          _endDayCard(),
          const SizedBox(height: 10),
          OutlinedButton(
            onPressed: () => setState(() { _showEndDay = false; }),
            style: OutlinedButton.styleFrom(foregroundColor: burgundy,
              side: const BorderSide(color: burgundy),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12))),
            child: const Text('Next: new customer leads nearby'),
          ),
        ],
      ],
    );
  }

  Future<void> _openStoreProducts(_VisitStore store) async {
    // Must match the PLAN001-PLAN015 entries in am_placeorder.dart.
    // Replace these demo codes with backend store codes when the API is ready.
    final storeCode = store.id.toString();
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => PlaceOrderScreen(
          isAtStore: true,
          storeName: store.name,
          storeCode: storeCode,
        ),
      ),
    );
  }

  Widget _routeStopCard(_VisitStore store, int index) {
    final isVisited = _visited[store.id] == true;
    final liveDistance = _liveMilesLabel(store);
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 30, height: 30,
            decoration: BoxDecoration(shape: BoxShape.circle,
              color: isVisited ? green : burgundy),
            alignment: Alignment.center,
            child: Text('${index + 1}', style: const TextStyle(
              color: Colors.white, fontWeight: FontWeight.w800)),
          ),
          const SizedBox(width: 9),
          Expanded(
            child: Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(color: Colors.white,
                border: Border.all(color: border),
                borderRadius: BorderRadius.circular(13)),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(liveDistance == 'Distance unavailable'
                    ? liveDistance : '$liveDistance from current location',
                  style: const TextStyle(color: muted, fontSize: 10)),
                const SizedBox(height: 3),
                Text(_displayName(store.name), style: const TextStyle(
                  color: navy, fontSize: 14, fontWeight: FontWeight.w800)),
                Text(store.area, style: const TextStyle(color: muted, fontSize: 11)),
                const SizedBox(height: 9),
                Wrap(spacing: 8, runSpacing: 6, children: [
                  if (isVisited)
                    _statusPill('✓ Visited', green)
                  else
                    ElevatedButton(
                      onPressed: () => _action(() async {
                        if (!mounted) return;
                        final p = await _gps();
                        if (!mounted) return;
                        await PlanToVisitService.checkIn(plannedVisitId: _planIds[store.id]!, latitude: p.latitude, longitude: p.longitude, remarks: _storeRemarks[store.id] ?? '');
                        if (mounted) setState(() => _showEndDay = false);
                      }),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: burgundy, foregroundColor: Colors.white,
                        elevation: 0, padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 11),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10))),
                      child: const Text('Check in', style: TextStyle(fontWeight: FontWeight.w800)),
                    ),
                  if (isVisited)
                    ElevatedButton(
                      onPressed: () => _openStoreProducts(store),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: navy, foregroundColor: Colors.white,
                        elevation: 0, padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 11),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10))),
                      child: const Text('Open store ›', style: TextStyle(fontWeight: FontWeight.w800)),
                    ),
                ]),
              ]),
            ),
          ),
        ],
      ),
    );
  }

  Widget _newClientsCard() => _panel(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _sectionTitle('New Clients',
                trailing: _countPill('${_leads.length} clients',
                    const Color(0xFFE8F7F0), green)),
            const SizedBox(height: 6),
            const Text('Client name, address and nearby distance. Mark the visit status.',
                style: TextStyle(color: muted, fontSize: 12)),
            const SizedBox(height: 9),
            if (_leads.isEmpty)
              const Text('No new clients available.', style: TextStyle(color: muted, fontSize: 13))
            else ..._leads.map(_leadCard),
          ],
        ),
      );

  Widget _leadCard(_NewLead lead) {
    final expanded = _expandedLeads.contains(lead.id);
    final saved = _leadVisits[lead.id];
    return Container(
      margin: const EdgeInsets.only(top: 8),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: const Color(0xFFFBFCFE),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: border),
      ),
      child: Column(children: [
        InkWell(
          onTap: () => setState(() {
            if (expanded) {
              _expandedLeads.remove(lead.id);
      _showLeadDetails.remove(lead.id);
            } else {
              _expandedLeads.add(lead.id);
            }
          }),
          child: Row(children: [
            CircleAvatar(
              radius: 21,
              backgroundColor: const Color(0xFFE8F7F0),
              child: Text(_initials(lead.name),
                  style: const TextStyle(color: green, fontSize: 11,
                      fontWeight: FontWeight.w800)),
            ),
            const SizedBox(width: 10),
            Expanded(child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(_displayName(lead.name), style: const TextStyle(
                    fontSize: 14, fontWeight: FontWeight.w800)),
                Text('${lead.type} · ${lead.address}',
                    style: const TextStyle(color: muted, fontSize: 11)),
                Text(saved == null
                    ? '${_mi(lead.distance)} · Not visited yet'
                    : saved.outcome == 'Not interested' ? saved.outcome : '${saved.outcome} · follow up ${saved.dateLabel}',
                    style: TextStyle(color: saved == null ? green : navy,
                        fontSize: 11, fontWeight: FontWeight.w700)),
              ],
            )),
            Icon(expanded ? Icons.keyboard_arrow_up : Icons.chevron_right,
                color: muted),
          ]),
        ),
        if (expanded) ...[
          const Divider(height: 18),
          const Align(alignment: Alignment.centerLeft,
            child: Text('Visit outcome', style: TextStyle(color: navy,
                fontSize: 12, fontWeight: FontWeight.w800))),
          const SizedBox(height: 8),
          Row(children: [
            _outcomeChip(lead.id, 'Not interested', AppColors.primary),
            const SizedBox(width: 5),
            _outcomeChip(lead.id, 'Come back later', const Color(0xFF8A5A00)),
            const SizedBox(width: 5),
            _outcomeChip(lead.id, 'Interested', green),
          ]),
          if (_leadOutcome[lead.id] == 'Interested') ...[
            const SizedBox(height: 12),
            _followUpControl(lead.id),
            const SizedBox(height: 10),
            SizedBox(
              width: double.infinity,
              child: ElevatedButton.icon(
                onPressed: _isSavingLead ? null : () => _showLeadDetailsDialog(lead),
                icon: const Icon(Icons.person_add_alt_1_outlined),
                label: const Text('Add Details'),
                style: ElevatedButton.styleFrom(
                  backgroundColor: burgundy, foregroundColor: Colors.white,
                  elevation: 0, minimumSize: const Size(0, 48),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                ),
              ),
            ),
          ] else if (_leadOutcome[lead.id] == 'Come back later') ...[
            const SizedBox(height: 10),
            _followUpControl(lead.id),
            const SizedBox(height: 8),
            _leadTextField(lead.id, 'Remarks',
                hint: 'Why should the manager revisit this client?', maxLines: 2),
            const SizedBox(height: 8),
            _saveLeadButton(lead),
          ] else if (_leadOutcome[lead.id] == 'Not interested') ...[
            const SizedBox(height: 10),
            _leadTextField(lead.id, 'Remarks',
                hint: 'Reason for not interested', maxLines: 2),
            const SizedBox(height: 8),
            _saveLeadButton(lead),
          ],
        ],
      ]),
    );
  }

  Widget _followUpControl(int id) => SizedBox(
    width: double.infinity,
    child: OutlinedButton.icon(
      onPressed: _isSavingLead ? null : () => _pickFollowUpDate(id),
      icon: const Icon(Icons.calendar_month_outlined, size: 20),
      label: Text(_followUpDate[id] == null
          ? 'Choose follow-up date' : _dateLabel(_followUpDate[id]!)),
      style: OutlinedButton.styleFrom(
        foregroundColor: navy, backgroundColor: Colors.white,
        minimumSize: const Size(0, 50),
        side: const BorderSide(color: border),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      ),
    ),
  );

  Future<void> _showLeadDetailsDialog(_NewLead lead) async {
    var saving = false;
    await showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (dialogContext) => StatefulBuilder(
        builder: (context, refreshDialog) => PopScope(
          canPop: !saving,
          child: Dialog(
        insetPadding: const EdgeInsets.symmetric(horizontal: 18, vertical: 22),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        child: ConstrainedBox(
          constraints: BoxConstraints(
            maxHeight: MediaQuery.of(dialogContext).size.height * .86,
            maxWidth: 560,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                padding: const EdgeInsets.fromLTRB(18, 16, 12, 16),
                decoration: const BoxDecoration(
                  gradient: LinearGradient(
                    colors: [Color(0xFF172443), AppColors.primary],
                  ),
                  borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
                ),
                child: Row(
                  children: [
                    const Icon(Icons.person_add_alt_1, color: Colors.white, size: 25),
                    const SizedBox(width: 11),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text('NEW CUSTOMER DETAILS',
                            style: TextStyle(color: Colors.white,
                              fontSize: 9, letterSpacing: 1.4,
                              fontWeight: FontWeight.w800)),
                          const SizedBox(height: 3),
                          Text(_displayName(lead.name), style: const TextStyle(
                            color: Colors.white, fontSize: 18,
                            fontWeight: FontWeight.w800)),
                          const SizedBox(height: 2),
                          const Text('Add customer information and preferences',
                            style: TextStyle(color: Colors.white, fontSize: 12)),
                        ],
                      ),
                    ),
                    IconButton(
                      onPressed: saving ? null : () => Navigator.pop(dialogContext),
                      icon: const Icon(Icons.close, color: Colors.white),
                    ),
                  ],
                ),
              ),
              Flexible(
                child: ScrollConfiguration(
                   behavior: ScrollConfiguration.of(context).copyWith(overscroll: false),
                   child: SingleChildScrollView(
                   physics: const ClampingScrollPhysics(),
                  padding: const EdgeInsets.all(16),
                  child: _leadDetailsForm(lead, inDialog: true,
                    refreshDialog: refreshDialog, saving: saving,
                    onSubmit: () async {
                      refreshDialog(() => saving = true);
                      try {
                        await _saveLead(lead, closeDialog: true);
                      } finally {
                        if (dialogContext.mounted) refreshDialog(() => saving = false);
                      }
                    }),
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

  Widget _leadDetailsForm(_NewLead lead, {bool inDialog = false, StateSetter? refreshDialog, bool saving = false, VoidCallback? onSubmit}) {
    final id = lead.id;
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Row(children: [
        const Expanded(child: Text('Add Details', style: TextStyle(
            color: navy, fontSize: 14, fontWeight: FontWeight.w800))),
        _countPill('INTERESTED', const Color(0xFFE8F7F0), green),
      ]),
      const SizedBox(height: 4),
      const Text('Complete customer information and follow-up plan.',
          style: TextStyle(color: muted, fontSize: 11)),
      const SizedBox(height: 10),
      Text(
        _followUpDate[id] == null
            ? 'Follow-up date not selected'
            : 'Follow-up: ${_dateLabel(_followUpDate[id]!)}',
        style: const TextStyle(color: navy, fontWeight: FontWeight.w700),
      ),
      const SizedBox(height: 12),
      _leadTextField(id, 'Company Name', hint: 'Company / business name'),
      _leadTextField(id, 'Contact Person', hint: 'Customer / contact full name'),
      _leadTextField(id, 'Work Phone', hint: '+91 98765 43210',
          keyboard: TextInputType.phone),
      _leadTextField(id, 'Email', hint: 'name@company.com',
          keyboard: TextInputType.emailAddress),
      _leadTextField(id, 'Address', hint: 'Street, city, state, postal code, country',
          maxLines: 2),
      _leadTextField(id, 'Pincode', hint: 'Enter postal / ZIP code',
          keyboard: TextInputType.number),
      _leadTextField(id, 'Country', hint: 'e.g. United Kingdom'),
      _leadTextField(id, 'Country Code', hint: 'e.g. GB'),
      _leadTextField(id, 'Product Interest', hint: 'Products / categories interested in'),
      _leadTextField(id, 'Expected Order Value', hint: 'Enter expected value',
          keyboard: const TextInputType.numberWithOptions(decimal: true)),
      const SizedBox(height: 8),
      const Text('Share invoices via', style: TextStyle(color: burgundy,
          fontSize: 14, fontWeight: FontWeight.w800)),
      const SizedBox(height: 8),
      Wrap(spacing: 8, runSpacing: 8, children: ['Email', 'WhatsApp', 'SMS', 'Post'].map((v) {
        final color = v == 'WhatsApp' ? green : v == 'SMS' ? const Color(0xFFB66A20) : const Color(0xFF2563EB);
        final icon = v == 'Email' ? Icons.email_outlined : v == 'WhatsApp' ? Icons.chat_outlined : v == 'SMS' ? Icons.sms_outlined : Icons.local_post_office_outlined;
        return _preferenceChip(v, color, (_invoiceChannels[id] ?? {}).contains(v),
          saving ? null : () => (refreshDialog ?? setState)(() {
            final values = _invoiceChannels.putIfAbsent(id, () => <String>{});
            if (!values.add(v)) values.remove(v);
          }), icon: icon);
      }).toList()),
      const SizedBox(height: 16),
      _leadTextField(id, 'Send invoices to',
          hint: 'Email / WhatsApp number / mobile number'),
      const SizedBox(height: 12),
      const Text('Delivery days (when to deliver)', style: TextStyle(color: navy,
          fontSize: 14, fontWeight: FontWeight.w800)),
      const SizedBox(height: 8),
      Wrap(spacing: 8, runSpacing: 8,
        children: ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'].map((v) =>
          _preferenceChip(v, const Color(0xFF2563EB), (_deliveryDays[id] ?? {}).contains(v),
            saving ? null : () => (refreshDialog ?? setState)(() {
              final values = _deliveryDays.putIfAbsent(id, () => <String>{});
              if (!values.add(v)) values.remove(v);
            }))).toList()),
      const SizedBox(height: 16),
      _leadTextField(id, 'Receivables', hint: '0.00',
          keyboard: const TextInputType.numberWithOptions(decimal: true)),
      _leadTextField(id, 'Unused Credits', hint: '0.00',
          keyboard: const TextInputType.numberWithOptions(decimal: true)),
      _leadTextField(id, 'Remarks', hint: 'Meeting notes, requirements and next steps',
          maxLines: 3),
      const SizedBox(height: 8),
      if (inDialog)
        SizedBox(
          width: double.infinity,
          height: 48,
          child: ElevatedButton(
            onPressed: saving || _isSavingLead ? null : onSubmit,
            style: ElevatedButton.styleFrom(
              backgroundColor: burgundy,
              foregroundColor: Colors.white,
              elevation: 0,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(11)),
            ),
            child: Text(saving || _isSavingLead ? 'Saving customer...' : 'Save visit & customer details',
              style: const TextStyle(fontWeight: FontWeight.w800)),
          ),
        )
      else
        _saveLeadButton(lead),
    ]);
  }

  Widget _preferenceChip(String label, Color color, bool selected,
      VoidCallback? onTap, {IconData? icon}) {
    return Semantics(button: true, selected: selected, enabled: onTap != null,
      child: Material(
        color: selected ? color.withValues(alpha: .09) : const Color(0xFFF8FAFC),
        shape: StadiumBorder(side: BorderSide(color: selected ? color : border)),
        child: InkWell(
          customBorder: const StadiumBorder(), onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 11),
            child: Row(mainAxisSize: MainAxisSize.min, children: [
              Icon(selected ? Icons.check_rounded : Icons.circle, size: selected ? 16 : 8, color: color),
              const SizedBox(width: 6),
              if (icon != null) ...[Icon(icon, size: 16, color: selected ? color : navy), const SizedBox(width: 5)],
              Text(label, style: TextStyle(color: selected ? color : navy, fontSize: 12, fontWeight: FontWeight.w700)),
            ]),
          ),
        ),
      ),
    );
  }

  Widget _leadTextField(int id, String label, {required String hint,
      int maxLines = 1, TextInputType? keyboard}) {
    final current = _leadDetails.putIfAbsent(id, () => <String, String>{})[label] ?? '';
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: TextFormField(
        key: ValueKey('lead-$id-$label'),
        initialValue: current,
        maxLines: maxLines,
        keyboardType: keyboard,
        onChanged: (value) =>
            _leadDetails.putIfAbsent(id, () => <String, String>{})[label] = value,
        decoration: InputDecoration(
          labelText: label, hintText: hint, isDense: true, filled: true,
          fillColor: Colors.white,
          border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
          contentPadding: const EdgeInsets.symmetric(horizontal: 11, vertical: 12),
        ),
      ),
    );
  }

  Widget _saveLeadButton(_NewLead lead) => SizedBox(
    width: double.infinity, height: 48,
    child: ElevatedButton(
      onPressed: _isSavingLead ? null : () => _saveLead(lead),
      style: ElevatedButton.styleFrom(backgroundColor: burgundy,
          foregroundColor: Colors.white, elevation: 0),
      child: const Text('Save visit & customer details',
          style: TextStyle(fontWeight: FontWeight.w800)),
    ),
  );

  Widget _outcomeChip(int id, String value, Color color) {
    final selected = _leadOutcome[id] == value;
    return Expanded(
      child: InkWell(
        onTap: () => setState(() {
          _leadOutcome[id] = value;
          if (value == 'Not interested') _followUpDate[id] = null;
        }),
        child: Container(
          height: 48,
          alignment: Alignment.center,
          padding: const EdgeInsets.symmetric(horizontal: 3),
          decoration: BoxDecoration(
            color: selected ? color : Colors.white,
            border: Border.all(color: color, width: 1.3),
            borderRadius: BorderRadius.circular(10),
          ),
          child: Text(value,
              textAlign: TextAlign.center,
              style: TextStyle(
                  color: selected ? Colors.white : color,
                  fontSize: 9.5,
                  fontWeight: FontWeight.w800)),
        ),
      ),
    );
  }

  Future<void> _pickFollowUpDate(int id) async {
    final now = DateTime.now();
    final picked = await showDatePicker(
      context: context,
      initialDate: _followUpDate[id] ?? now.add(const Duration(days: 1)),
      firstDate: DateTime(now.year, now.month, now.day + 1),
      lastDate: DateTime(now.year + 3),
    );
    if (mounted && picked != null) setState(() => _followUpDate[id] = picked);
  }

  Future<void> _saveLead(_NewLead lead, {bool closeDialog = false}) async {
    if (_isSavingLead || _manualRefreshing) return;
    _dataGeneration++;

    final outcome = _leadOutcome[lead.id];
    if (outcome == null) {
      _message('Choose a visit outcome first.');
      return;
    }
    if ((outcome == 'Interested' || outcome == 'Come back later') &&
        _followUpDate[lead.id] == null) {
      _message('Please choose a follow-up date.');
      return;
    }

    final details = Map<String, String>.from(
        _leadDetails[lead.id] ?? <String, String>{});

    if (outcome == 'Interested' && _leadVisits[lead.id]?.outcome == 'Interested') {
      _message('Customer already created for this lead.');
      return;
    }
    if (outcome == 'Interested') {
      final requiredFields = <String>[
        'Company Name',
        'Contact Person',
        'Work Phone',
        'Country',
        'Country Code',
      ];
      final missing = requiredFields
          .where((field) => (details[field] ?? '').trim().isEmpty)
          .toList();
      if (missing.isNotEmpty) {
        _message('Please enter: ${missing.join(', ')}.');
        return;
      }
    }

    final date = _followUpDate[lead.id] ??
        DateTime.now().add(const Duration(days: 365));
    details['Invoice Channels'] = (_invoiceChannels[lead.id] ?? {}).join(', ');
    details['Delivery Days'] = (_deliveryDays[lead.id] ?? {}).join(', ');

    if (outcome == 'Interested') {
      setState(() => _isSavingLead = true);
      try {
        final token = await TokenStorage.getToken();
        if (token == null || token.trim().isEmpty) {
          throw Exception('Login token not found. Please login again.');
        }

        final payload = <String, dynamic>{
          'customer_name': details['Company Name']!.trim(),
          'contact_name': details['Contact Person']!.trim(),
          'phone': details['Work Phone']!.trim(),
          'email': (details['Email'] ?? '').trim(),
          'address1': (details['Address'] ?? '').trim(),
          'address2': '',
          'address3': '',
          'postcode': (details['Pincode'] ?? '').trim(),
          'country': details['Country']!.trim(),
          'country_code': details['Country Code']!.trim().toUpperCase(),
        };

        final response = await http.post(
          Uri.parse(_customerCreateUrl),
          headers: {
            'Accept': 'application/json',
            'Content-Type': 'application/json',
            'Authorization': 'Bearer $token',
          },
          body: jsonEncode(payload),
        ).timeout(const Duration(seconds: 20));

        dynamic decoded;
        try {
          decoded = jsonDecode(response.body);
        } catch (_) {
          throw Exception('Customer API returned an invalid response.');
        }

        if (response.statusCode != 200 && response.statusCode != 201) {
          final message =
              decoded is Map ? decoded['message']?.toString() : null;
          throw Exception(message ??
              'Customer creation failed (${response.statusCode}).');
        }
        if (decoded is! Map || decoded['status'] != true) {
          final message =
              decoded is Map ? decoded['message']?.toString() : null;
          throw Exception(message ?? 'Customer could not be created.');
        }

        final apiData = decoded['data'];
        if (apiData is Map) {
          details['MEG Customer ID'] =
              (apiData['meg_customer_id'] ?? '').toString();
          details['Sage Customer ID'] =
              (apiData['sage_customer_id'] ?? '').toString();
          details['Sync Status'] = (apiData['sync_status'] ?? '').toString();
        }
      } catch (e) {
        if (mounted) {
          _message(e.toString().replaceFirst('Exception: ', ''));
        }
        return;
      } finally {
        if (mounted) setState(() => _isSavingLead = false);
      }
    }

    if (!mounted) return;
    setState(() => _isSavingLead = true);
    try {
      await PlanToVisitService.saveLeadVisit(leadId: lead.id, visitOutcome: outcome, followUpDate: date, remarks: details['Remarks'] ?? '');
    } catch (e) {
      if (mounted) _message(e.toString());
      return;
    } finally { if (mounted) setState(() => _isSavingLead = false); }
    if (!mounted) return;
    setState(() {
      _leadVisits[lead.id] = _LeadVisit(
        outcome, _dateLabel(date), details['Remarks'] ?? '', details);
      _expandedLeads.remove(lead.id);
      _showLeadDetails.remove(lead.id);
    });

    if (outcome == 'Interested') {
      final customerId = details['MEG Customer ID'] ?? '';
      _message(customerId.isEmpty
          ? 'Customer created successfully.'
          : 'Customer created successfully. MEG ID: $customerId');
    } else {
      _message('Visit details saved in Plan to Visit.');
    }

    if (closeDialog && mounted) {
      Navigator.of(context).pop();
    }
  }

  Widget _savedVisitsCard() => _panel(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _sectionTitle('Plan to Visit',
                trailing: _countPill('${_leadVisits.length} saved',
                    const Color(0xFFEEF0F6), Colors.black)),
            const SizedBox(height: 6),
            const Text('Stores and new clients you marked for a visit',
                style: TextStyle(color: muted, fontSize: 12)),
            const SizedBox(height: 10),
            if (_plannedStoreIds.isEmpty && _leadVisits.isEmpty)
              const Text('No stores or new-client visits planned yet.',
                  style: TextStyle(color: muted, fontSize: 12))
            else ...[
              ..._stores
                  .where((store) => _plannedStoreIds.contains(store.id))
                  .map(_plannedStoreCard),
              ..._leads
                  .where((lead) => _leadVisits.containsKey(lead.id))
                  .map((lead) => _savedLeadCard(lead, _leadVisits[lead.id]!)),
            ],
          ],
        ),
      );

  Widget _plannedStoreCard(_VisitStore store) => Container(
        margin: const EdgeInsets.only(bottom: 8),
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          border: Border.all(color: const Color(0xFFB9DEC9)),
          borderRadius: BorderRadius.circular(13),
          color: const Color(0xFFFBFEFC),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(_displayName(store.name),
                      style: const TextStyle(
                          fontSize: 14, fontWeight: FontWeight.w800)),
                ),
                _countPill('STORE VISIT', const Color(0xFFE8F7F0), green),
                IconButton(
                  tooltip: 'Remove from Plan to Visit',
                  onPressed: () => _action(() async {
                    await PlanToVisitService.removePlannedStore(plannedVisitId: _planIds[store.id]!);
                    if (mounted) setState(() => _selected[store.id] = false);
                  }),
                  icon: const Icon(Icons.delete_outline,
                      color: burgundy, size: 20),
                ),
              ],
            ),
            const Divider(height: 14),
            _detailRow('Store', store.name),
            _detailRow('Area', store.area),
            _detailRow('Distance', _liveMilesLabel(store)),
            _detailRow('Last Visit', store.lastVisitDays == null
                ? 'Never visited'
                : '${store.lastVisitDays} days ago'),
            if ((_storeRemarks[store.id] ?? store.note).isNotEmpty)
              _detailRow('Remarks', _storeRemarks[store.id] ?? store.note),
          ],
        ),
      );

  Widget _savedLeadCard(_NewLead lead, _LeadVisit visit) => Container(
        margin: const EdgeInsets.only(bottom: 8),
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
            border: Border.all(color: border),
            borderRadius: BorderRadius.circular(13)),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                    child: Text(_displayName(lead.name),
                        style: const TextStyle(
                            fontSize: 14, fontWeight: FontWeight.w800))),
                _countPill('NEW LEAD', const Color(0xFFE8F7F0), green),
                IconButton(
                    onPressed: null,
                    icon: const Icon(Icons.delete_outline,
                        color: burgundy, size: 20)),
              ],
            ),
            const Divider(height: 14),
            _detailRow('Address', lead.address),
          ],
        ),
      );

  Future<void> _saveDay() async {
    if (_busy || _loading || _manualRefreshing) return;
    final route = _routeStores.where((s) => _visited[s.id] == true).toList();
    final area = _selectedPlace;
    if (route.isEmpty || area == null) {
      _message('Select starting area and check in first.');
      return;
    }
    final miles = _milesForRoute(route);
    if (!miles.isFinite) {
      _message('Distance unavailable. Store coordinates are required.');
      return;
    }
    await _action(() async {
      await PlanToVisitService.saveEndOfDay(
        visitDate: DateTime.now(), startingArea: area,
        totalMilesDriven: miles, lastVisitedStoreName: route.last.name,
      );
      if (mounted) setState(() => _showEndDay = true);
    });
  }

  Widget _endDayCard() {
    final route = _routeStores.where((store) => _visited[store.id] == true).toList();
    final miles = _milesForRoute(route);
    double suggestedStoreMiles(int index) {
      final store = route[index];
      // Preserve the original area-reference estimate for the day summary.
      // The overall total is the sum of these displayed store distances.
      return _distance(store.latitude, store.longitude);
    }
    return Container(
      padding: const EdgeInsets.all(15),
      decoration: BoxDecoration(
        color: Colors.white,
        border: Border.all(color: green, width: 1.5),
        borderRadius: BorderRadius.circular(16),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text('END OF DAY · VISIT SUMMARY', style: TextStyle(
            color: green, fontSize: 11, fontWeight: FontWeight.w800, letterSpacing: 1)),
          const SizedBox(height: 7),
          const Text('Estimated miles for store visits',
            style: TextStyle(color: muted, fontSize: 12)),
          Text(_mi(miles), style: const TextStyle(
            color: navy, fontSize: 30, fontWeight: FontWeight.w800)),
          if (route.isNotEmpty) ...[
            Text('From start location to ${route.last.name} (last store)',
              style: const TextStyle(color: muted, fontSize: 11)),
            const Divider(height: 18),
            ...route.asMap().entries.map((entry) => _detailRow(
              'From starting area',
              '${entry.value.name}  ·  ${_mi(suggestedStoreMiles(entry.key))}',
            )),
          ],
          const SizedBox(height: 8),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(11),
            decoration: BoxDecoration(color: const Color(0xFFE3F4EA),
              borderRadius: BorderRadius.circular(10)),
            child: Text('STORE VISITS  ${route.length}', style: const TextStyle(
              color: green, fontWeight: FontWeight.w800)),
          ),
          const SizedBox(height: 12),
          Center(child: TextButton(
            onPressed: () => setState(() => _showEndDay = false),
            child: const Text('Close summary', style: TextStyle(
              color: burgundy, fontWeight: FontWeight.w800)),
          )),
        ],
      ),
    );
  }

  Widget _bottomNav() => AreaManagerBottomNav(currentIndex: 3, onTap: (index) {
    if (index == 3) return;
    final callback = widget.onNavigateTab;
    if (callback != null) { callback(index); } else { Navigator.of(context).maybePop(); }
  });

  Widget _panel({required Widget child}) => Container(
        padding: const EdgeInsets.all(15),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: border),
          boxShadow: [
            BoxShadow(
                color: navy.withValues(alpha: .025),
                blurRadius: 8,
                offset: const Offset(0, 2))
          ],
        ),
        child: child,
      );

  Widget _sectionTitle(String title, {Widget? trailing}) => Row(
        children: [
          Expanded(
              child: Text(title,
                  style: const TextStyle(
                      color: navy, fontSize: 16, fontWeight: FontWeight.w800))),
          ?trailing,
        ],
      );

  Widget _countPill(String text, Color bg, Color fg) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
        decoration:
            BoxDecoration(color: bg, borderRadius: BorderRadius.circular(16)),
        child: Text(text,
            style: TextStyle(
                color: fg, fontSize: 10, fontWeight: FontWeight.w800)),
      );

  Widget _choiceButton({
    required String label,
    required bool selected,
    required Color color,
    required VoidCallback onTap,
  }) =>
      SizedBox(
        height: 48,
        child: OutlinedButton(
          onPressed: onTap,
          style: OutlinedButton.styleFrom(
            backgroundColor: selected ? color : Colors.white,
            foregroundColor: selected ? Colors.white : color,
            side: BorderSide(color: color, width: 1.3),
            shape:
                RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
            padding: const EdgeInsets.symmetric(horizontal: 5),
          ),
          child: Text(label,
              style:
                  const TextStyle(fontSize: 12, fontWeight: FontWeight.w800)),
        ),
      );

  Widget _detailRow(String label, String value) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 3),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            SizedBox(
                width: 76,
                child: Text(label,
                    style: const TextStyle(
                        color: muted,
                        fontSize: 11,
                        fontWeight: FontWeight.w600))),
            Expanded(
                child: Text(value,
                    style: const TextStyle(
                        color: navy,
                        fontSize: 11,
                        fontWeight: FontWeight.w700))),
          ],
        ),
      );

  Widget _statusPill(String label, Color color) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
        decoration: BoxDecoration(
            color: color.withValues(alpha: .08),
            border: Border.all(color: color.withValues(alpha: .35)),
            borderRadius: BorderRadius.circular(9)),
        child: Text(label,
            style: TextStyle(
                color: color, fontSize: 10, fontWeight: FontWeight.w800)),
      );

  String _displayName(String value) => value.trim().split(RegExp(r'\s+'))
      .map((word) => word.isEmpty ? word : word[0].toUpperCase() + word.substring(1).toLowerCase()).join(' ');

  String _initials(String value) {
    final parts = value.split(' ');
    return parts.take(2).map((e) => e.isNotEmpty ? e[0].toUpperCase() : '').join();
  }

  String _dateLabel(DateTime date) =>
      '${_weekday(date.weekday)}, ${date.day} ${_month(date.month)} ${date.year}';

  String _weekday(int d) =>
      const ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'][d - 1];

  String _month(int m) => const [
        'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun',
        'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'
      ][m - 1];

  void _message(String value) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(value)));
  }
}

class _VisitStore {
  final int id;
  final String name;
  final String area;
  final double latitude;
  final double longitude;
  final int? lastVisitDays;
  final String note;
  final List<String> weekdays;

  const _VisitStore(this.id, this.name, this.area, this.latitude, this.longitude,
      this.lastVisitDays, {this.note = '', this.weekdays = const []});
  factory _VisitStore.fromJson(Map<String,dynamic> j) => _VisitStore(
    int.parse('${j['store_id']}'), '${j['store_name'] ?? ''}', '${j['area'] ?? ''}',
    double.tryParse('${j['latitude']}') ?? double.nan, double.tryParse('${j['longitude']}') ?? double.nan,
    int.tryParse('${j['last_visit_days']}'), note: '${j['store_note'] ?? ''}',
    weekdays: (j['weekdays'] is List ? j['weekdays'] as List : []).map((v) => v.toString()).toList());

}

class _NewLead {
  final int id;
  final String name;
  final String type;
  final String address;
  final double distance;

  const _NewLead(
      this.id, this.name, this.type, this.address, this.distance);
}

class _LeadVisit {
  final String outcome;
  final String dateLabel;
  final String remark;
  final Map<String, String> details;

  const _LeadVisit(this.outcome, this.dateLabel, this.remark, this.details);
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
