import 'package:zulekha_food_app_v2/common/app_colour.dart';
import 'package:zulekha_food_app_v2/common/app_font.dart';
import 'package:zulekha_food_app_v2/common/app_header.dart';
import 'package:zulekha_food_app_v2/common/app_refresh.dart';
import 'package:zulekha_food_app_v2/common/app_sizes.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../services/area_manager_report_api.dart';

class ManagerReportScreen extends StatefulWidget {
  const ManagerReportScreen({super.key, required this.onBack});
  final VoidCallback onBack;

  @override
  State<ManagerReportScreen> createState() => _ManagerReportScreenState();
}

class _ManagerReportScreenState extends State<ManagerReportScreen> {
  static const burgundy = AppColors.primary;
  static const red = AppColors.primary;
  static const navy = Color(0xFF24477F);
  static const green = Color(0xFF176B3B);
  static const gold = Color(0xFFC98200);
  static const page = AppColors.roseBackground;
  static const border = AppColors.border;
  static const muted = Color(0xFF000000);

  String _period = 'This month';
  DateTimeRange? _customRange;

  DateTimeRange get _thisWeekRange {
    final today = DateTime.now();
    final start = DateTime(today.year, today.month, today.day)
        .subtract(Duration(days: today.weekday - 1));
    final end = start.add(const Duration(days: 6));
    return DateTimeRange(start: start, end: end);
  }

  String _formatDate(DateTime date) =>
      '${date.day.toString().padLeft(2, '0')}/${date.month.toString().padLeft(2, '0')}/${date.year}';

  String get _periodDescription {
    if (_period == 'This week') {
      final range = _thisWeekRange;
      return 'Week: ${_formatDate(range.start)} – ${_formatDate(range.end)}';
    }
    if (_period == 'Custom' && _customRange != null) {
      return 'Custom: ${_formatDate(_customRange!.start)} – ${_formatDate(_customRange!.end)}';
    }
    return 'Showing this month’s performance';
  }
  int _selectedDay = -1;
  bool _showOnsite = true;

  TextStyle get font => AppFonts.jakarta();

  Map<String, dynamic> _report = {};
  bool _loading = true;
  String? _error;
  int _request = 0;

  Map<String, dynamic> _map(dynamic value) =>
      value is Map<String, dynamic> ? value : <String, dynamic>{};
  List<Map<String, dynamic>> _rows(dynamic value) => value is List
      ? value.whereType<Map<String, dynamic>>().toList() : [];
  Map<String, dynamic> _section(String key) => _map(_report[key]);
  num _number(dynamic value) => value is num ? value : num.tryParse('$value') ?? 0;
  String _str(dynamic value) => value?.toString() ?? '';
  String _money(num value) => '£${value.toStringAsFixed(2).replaceAllMapped(RegExp(r'\B(?=(\d{3})+(?!\d))'), (_) => ',')}';
  List<Map<String, dynamic>> get _clients => _rows(_section('sales_by_client')['clients']);
  static const _weekdayNames = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];
  List<Map<String, dynamic>> get _days {
    final rows = _rows(_section('orders_and_visits_by_weekday')['weekday_stats']);
    if (_period == 'Custom') return rows;
    final grouped = List.generate(7, (i) => <String, dynamic>{
      'day': _weekdayNames[i], 'weekday': i + 1,
      'orders_count': 0, 'visits_count': 0,
    });
    for (final row in rows) {
      final date = DateTime.tryParse(_date(row['date']));
      final label = _str(row['day']).toLowerCase();
      final index = date != null ? date.weekday - 1 :
          _weekdayNames.indexWhere((name) => label.startsWith(name.toLowerCase()));
      if (index < 0 || index >= 7) continue;
      final group = grouped[index];
      group['orders_count'] = _number(group['orders_count']) + _number(row['orders_count']);
      group['visits_count'] = _number(group['visits_count']) + _number(row['visits_count']);
    }
    return grouped;
  }
  Map<String, dynamic> _ordersSection(bool onsite) => _section(onsite ? 'onsite_orders' : 'offsite_orders');
  Map<String, dynamic> _holding(bool cash) => _section(cash ? 'cash_holding' : 'cheque_holding');
  List<Map<String, dynamic>> get _allOrders => [..._rows(_ordersSection(true)['orders']), ..._rows(_ordersSection(false)['orders'])];
  String _name(Map<String, dynamic> row) => _str(row['customer_name'] ?? row['client_name'] ?? row['store_name']);
  num _sales(Map<String, dynamic> row) => _number(row['sales_amount'] ?? row['total_sales'] ?? row['amount']);
  num _total(Map<String, dynamic> row) => _number(row['total'] ?? row['total_amount'] ?? row['amount']);
  String _date(dynamic value) => _str(value).split('T').first.split(' ').first;
  @override
  void initState() {
    super.initState();
    _loadReport();
  }
  Future<void> _loadReport() async {
    final request = ++_request;
    setState(() { _loading = true; _error = null; _report = {}; _selectedDay = -1; });
    final now = DateTime.now();
    final monthRange = DateTimeRange(
      start: DateTime(now.year, now.month, 1),
      end: DateTime(now.year, now.month + 1, 0),
    );
    final range = _period == 'This week'
        ? _thisWeekRange
        : _period == 'Custom'
            ? _customRange
            : monthRange;
    try {
      final report = await AreaManagerReportApi.fetchReport(startDate: range?.start, endDate: range?.end);
      if (!mounted || request != _request) return;
      setState(() { _report = report; _loading = false; });
    } catch (_) {
      if (!mounted || request != _request) return;
      setState(() { _error = 'Unable to load manager report. Please try again.'; _loading = false; });
    }
  }
  Widget _empty(String message) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 12),
    child: Center(child: Text(message, style: font.copyWith(color: muted, fontSize: 12))),
  );

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: page,
      body: _PageStatusBarArea(child: AppRefresh(onRefresh: _loadReport, child: ListView(physics: const AlwaysScrollableScrollPhysics(parent: ClampingScrollPhysics()), padding: EdgeInsets.zero, children: [
          _header(),
          Padding(
            padding: const EdgeInsets.fromLTRB(21, 18, 21, 24),
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Text('Narrow your area performance by date', style: font.copyWith(color: muted, fontSize: 14)),
          const SizedBox(height: 16),
          _periodSelector(),
          const SizedBox(height: 19),
          if (_loading)
            const Center(child: CircularProgressIndicator(color: burgundy))
          else if (_error != null) ...[
            _empty(_error!),
            TextButton(onPressed: _loadReport, child: const Text('Retry')),
          ] else ...[
            _salesCard(),
            const SizedBox(height: 18),
            _weekdayCard(),
            const SizedBox(height: 18),
            _onsiteCard(),
            const SizedBox(height: 18),
            _cashCard(),
            const SizedBox(height: 18),
            _printButton(),
          ],
            ]),
          ),
      ]))),
    );
  }

  Widget _header() => Container(
    height: AppSizes.header,
    padding: const EdgeInsets.fromLTRB(17, 0, 12, 0),
    decoration: const BoxDecoration(color: AppColors.header),
    child: Row(children: [
      IconButton(onPressed: widget.onBack, icon: const Icon(Icons.arrow_back_ios_new_rounded, color: Colors.white, size: 21)),
      const SizedBox(width: 8),
      Expanded(child: Column(mainAxisAlignment: MainAxisAlignment.center, crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text('Manager Report', style: font.copyWith(color: Colors.white, fontSize: 17, fontWeight: FontWeight.w800)),
      ])),
      const SizedBox(width: 8),
      Image.asset(
        AppHeader.logoAsset,
        width: AppSizes.logoWidth,
        height: AppSizes.logoHeight,
        fit: BoxFit.contain,
        alignment: Alignment.centerRight,
        errorBuilder: (_, _, _) => const Icon(Icons.storefront, color: Colors.white),
      ),
    ]),
  );

  Widget _periodSelector() {
    const periods = <String>['This month', 'This week', 'Custom'];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: List.generate(periods.length, (index) {
            final period = periods[index];
            return Expanded(
              child: Padding(
                padding: EdgeInsets.only(right: index == periods.length - 1 ? 0 : 9),
                child: InkWell(
                  borderRadius: BorderRadius.circular(28),
                  onTap: () async {
                    if (period == 'Custom') {
                      final range = await showDateRangePicker(
                        context: context,
                        firstDate: DateTime(2024),
                        lastDate: DateTime(2030),
                        initialDateRange: _customRange,
                        helpText: 'SELECT REPORT DATE RANGE',
                        saveText: 'APPLY RANGE',
                        builder: (context, child) => Theme(
                          data: Theme.of(context).copyWith(
                            colorScheme: Theme.of(context).colorScheme.copyWith(
                              primary: burgundy,
                              onPrimary: Colors.white,
                              surface: Colors.white,
                              onSurface: navy,
                            ),
                          ),
                          child: child!,
                        ),
                      );
                      if (!mounted || range == null) return;
                      setState(() {
                        _customRange = range;
                        _period = 'Custom';
                      });
                    } else {
                      setState(() => _period = period);
                    }
                    await _loadReport();
                  },
                  child: Container(
                    height: 47,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: _period == period ? burgundy : Colors.white,
                      border: Border.all(color: _period == period ? burgundy : border),
                      borderRadius: BorderRadius.circular(28),
                    ),
                    child: Text(
                      period,
                      style: font.copyWith(
                        color: _period == period ? Colors.white : navy,
                        fontSize: 13,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ),
              ),
            );
          }),
        ),
        const SizedBox(height: 10),
        Container(
          width: double.infinity,
          padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 11),
          decoration: BoxDecoration(
            color: Colors.white,
            border: Border.all(color: border),
            borderRadius: BorderRadius.circular(12),
          ),
          child: Row(
            children: [
              const Icon(Icons.calendar_month_outlined, size: 17, color: burgundy),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  _periodDescription,
                  style: font.copyWith(color: muted, fontSize: 12, fontWeight: FontWeight.w600),
                ),
              ),
              if (_period == 'Custom')
                InkWell(
                  onTap: () async {
                    final range = await showDateRangePicker(
                      context: context,
                      firstDate: DateTime(2024),
                      lastDate: DateTime(2030),
                      initialDateRange: _customRange,
                      helpText: 'CHANGE REPORT DATE RANGE',
                      saveText: 'APPLY RANGE',
                    );
                    if (!mounted || range == null) return;
                    setState(() => _customRange = range);
                    await _loadReport();
                  },
                  child: Text('Change', style: font.copyWith(color: burgundy, fontSize: 12, fontWeight: FontWeight.w800)),
                ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _typePill(String text, bool onsite) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
    decoration: BoxDecoration(
      color: onsite ? const Color(0xFFF4E7EC) : const Color(0xFFE7EDF8),
      borderRadius: BorderRadius.circular(18),
    ),
    child: Text(text, style: font.copyWith(
      color: onsite ? red : navy, fontSize: 11, fontWeight: FontWeight.w700,
    )),
  );

  void _showMetricDialog({
    required Color color,
    required String title,
    required String subtitle,
    required Widget child,
  }) {
    showDialog<void>(
      context: context,
      barrierColor: Colors.black.withValues(alpha: .42),
      builder: (dialogContext) => Dialog(
        backgroundColor: Colors.transparent,
        insetPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 24),
        child: ConstrainedBox(
          constraints: BoxConstraints(
            maxHeight: MediaQuery.sizeOf(dialogContext).height * .96,
            maxWidth: 520,
          ),
          child: Container(
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(22),
            ),
            clipBehavior: Clip.antiAlias,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(18, 15, 16, 12),
                child: Row(children: [
                  Container(width: 18, height: 18,
                    decoration: BoxDecoration(color: color, shape: BoxShape.circle)),
                  const SizedBox(width: 13),
                  Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text(title, style: font.copyWith(color: navy, fontSize: 17, fontWeight: FontWeight.w800)),
                    Text(subtitle, style: font.copyWith(color: muted, fontSize: 12)),
                  ])),
                  InkWell(
                    onTap: () => Navigator.pop(dialogContext),
                    borderRadius: BorderRadius.circular(14),
                    child: Container(
                      width: 52, height: 52,
                      decoration: BoxDecoration(color: const Color(0xFFF7E8ED), borderRadius: BorderRadius.circular(14)),
                      child: const Icon(Icons.close_rounded, color: red, size: 23),
                    ),
                  ),
                ]),
              ),
              const Divider(height: 1, color: border),
              Flexible(
                fit: FlexFit.loose,
                child: SingleChildScrollView(
                  padding: const EdgeInsets.symmetric(horizontal: 19, vertical: 5),
                  child: child,
                ),
              ),
            ]),
          ),
        ),
      ),
    );
  }


  Widget _card({required String title, required Widget child, String? trailing}) => Container(padding: const EdgeInsets.fromLTRB(17, 16, 17, 16), decoration: BoxDecoration(color: Colors.white, border: Border.all(color: border), borderRadius: BorderRadius.circular(19)), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Row(children: [Expanded(child: Text(title, style: font.copyWith(color: navy, fontSize: 16, fontWeight: FontWeight.w800))), if (trailing != null) Text(trailing, style: font.copyWith(color: muted, fontSize: 12))]), const SizedBox(height: 13), child]));


  Widget _orderRows(List<Map<String, dynamic>> orders) => orders.isEmpty
      ? _empty('No order records')
      : Column(children: orders.map((order) {
          final type = _str(order['visit_type'] ?? order['order_type']);
          return Container(
            padding: const EdgeInsets.symmetric(vertical: 11),
            decoration: const BoxDecoration(border: Border(bottom: BorderSide(color: border))),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Row(children: [Expanded(child: Text(_str(order['order_number']), style: font.copyWith(color: navy, fontSize: 15, fontWeight: FontWeight.w800))), if (type.isNotEmpty) _typePill(type, type.toLowerCase() == 'onsite')]),
              Text(_name(order), style: font.copyWith(color: navy, fontSize: 13.5)),
              Row(children: [Expanded(child: Text(_date(order['order_date']), style: font.copyWith(color: muted, fontSize: 12))), Text(_money(_total(order)), style: font.copyWith(color: navy, fontSize: 14, fontWeight: FontWeight.w800))]),
            ]),
          );
        }).toList());
  void _showClientSalesDetails(Map<String, dynamic> client) {
    final id = client['customer_id'];
    final details = _rows(_report['customer_sales_details']);
    final matching = details.where((r) => id != null ? '${r['customer_id']}' == '$id' : _name(r) == _name(client));
    final orders = matching.expand((r) => _rows(r['orders'])).toList();
    final records = orders.isNotEmpty ? orders : _allOrders.where((r) => id != null ? '${r['customer_id']}' == '$id' : _name(r) == _name(client)).toList();
    _showMetricDialog(color: burgundy, title: _name(client), subtitle: '${records.length} orders · ${_money(_sales(client))} sales', child: _orderRows(records));
  }
  double get _maxSales => _clients.fold<double>(1, (a, r) => _sales(r) > a ? _sales(r).toDouble() : a);

  Widget _salesCard() => _card(
    title: 'Sales by Client',
    child: _clients.isEmpty ? _empty('No client sales records') : Column(
      children: _clients.map((c) => Padding(
        padding: const EdgeInsets.only(bottom: 10),
        child: InkWell(
          onTap: () => _showClientSalesDetails(c),
          borderRadius: BorderRadius.circular(10),
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 3),
            child: Column(
              children: [
                Row(children: [
                  Expanded(child: Text(_name(c), style: font.copyWith(
                    color: navy, fontSize: 12.5,
                  ))),
                  Text(_money(_sales(c)), style: font.copyWith(
                    color: navy, fontSize: 13, fontWeight: FontWeight.w800,
                  )),
                  const SizedBox(width: 4),
                  const Icon(Icons.chevron_right_rounded,
                      color: muted, size: 18),
                ]),
                const SizedBox(height: 4),
                ClipRRect(
                  borderRadius: BorderRadius.circular(20),
                  child: LinearProgressIndicator(
                    value: (_sales(c) / _maxSales).clamp(0.0, 1.0).toDouble(),
                    minHeight: 9,
                    backgroundColor: const Color(0xFFF0E6E9),
                    valueColor: const AlwaysStoppedAnimation(burgundy),
                  ),
                ),
              ],
            ),
          ),
        ),
      )).toList(),
    ),
  );


  void _showDayDetails(int dayIndex) {
    final day = _days[dayIndex];
    final date = _date(day['date']);
    bool matches(dynamic value) {
      if (_period == 'Custom') return _date(value) == date;
      return DateTime.tryParse(_date(value))?.weekday == day['weekday'];
    }
    final orders = _allOrders.where((r) => matches(r['order_date'])).toList();
    final visits = _rows(_section('store_visit_details')['visits']).where((r) => matches(r['visit_date'] ?? r['check_in_at'])).toList();
    final title = _period == 'Custom' ? '${day['day']} $date' : '${day['day']}';
    _showMetricDialog(color: red, title: title, subtitle: '${day['orders_count']} orders · ${day['visits_count']} visits', child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Text('ORDERS', style: font.copyWith(fontWeight: FontWeight.w800)),
      _orderRows(orders),
      const SizedBox(height: 14),
      Text('STORE VISITS', style: font.copyWith(fontWeight: FontWeight.w800)),
      if (visits.isEmpty) _empty('No visit records'),
      ...visits.map((v) => ListTile(contentPadding: EdgeInsets.zero, title: Text(_name(v), style: font.copyWith(color: navy)), subtitle: Text(_str(v['check_in_at']), style: font), trailing: Text(_str(v['visit_duration']), style: font.copyWith(color: green)))),
    ]));
  }
  double get _maxDay => _days.fold<double>(1, (a, d) {
    final o = _number(d['orders_count']).toDouble();
    final v = _number(d['visits_count']).toDouble();
    return o > a ? (o > v ? o : v) : (v > a ? v : a);
  });

  Widget _weekdayCard() {
    return _card(
      title: 'Orders and visits by weekday',
      child: Column(
        children: [
          Row(
            children: [
              _legend(red, 'Orders'),
              const SizedBox(width: 15),
              _legend(navy, 'Visits'),
            ],
          ),
          const SizedBox(height: 12),
          if (_days.isEmpty) _empty('No daily records') else SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: SizedBox(
            width: _days.length * 52.0,
            height: 148,
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: List.generate(_days.length, (i) {
                final d = _days[i];
                return Expanded(
                  child: InkWell(
                    onTap: () {
                      setState(() {
                        _selectedDay = i;
                      });
                      _showDayDetails(i);
                    },
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.end,
                      children: [
                        Expanded(
                          child: Row(
                            crossAxisAlignment: CrossAxisAlignment.end,
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              _bar(red, (_number(d['orders_count']) / _maxDay).clamp(0.0, 1.0).toDouble()),
                              const SizedBox(width: 4),
                              _bar(navy, (_number(d['visits_count']) / _maxDay).clamp(0.0, 1.0).toDouble()),
                            ],
                          ),
                        ),
                        const SizedBox(height: 5),
                        Text(
                          _period == 'Custom'
                              ? '${d['day']} ${_date(d['date']).split('-').last}'
                              : '${d['day']}',
                          style: font.copyWith(
                            color: _selectedDay == i ? red : muted,
                            fontSize: 11.5,
                            fontWeight: FontWeight.w700,
                            decoration: TextDecoration.underline,
                            decorationColor: red,
                          ),
                        ),
                      ],
                    ),
                  ),
                );
              }),
            ),
          ),
          ),
          const SizedBox(height: 7),
          Align(
            alignment: Alignment.centerLeft,
            child: Text(
              'Tap a day to see its orders and visits',
              style: font.copyWith(color: muted, fontSize: 11.5),
            ),
          ),
        ],
      ),
    );
  }
  Widget _bar(Color color, double value) => Container(width: 15, height: 112 * value, decoration: BoxDecoration(color: color, borderRadius: const BorderRadius.vertical(top: Radius.circular(4))));
  Widget _legend(Color color, String label) => Row(children: [Container(width: 11, height: 11, decoration: BoxDecoration(color: color, borderRadius: BorderRadius.circular(3))), const SizedBox(width: 5), Text(label, style: font.copyWith(color: muted, fontSize: 11))]);


  void _showOnsiteOffsiteOrders(bool onsite) {
    final section = _ordersSection(onsite);
    final records = _rows(section['orders']);
    _showMetricDialog(color: burgundy, title: onsite ? 'Onsite orders' : 'Offsite orders', subtitle: '${section['orders_count']} orders · ${_money(records.fold<num>(0, (sum, r) => sum + _total(r)))}', child: _orderRows(records));
  }

  Widget _onsiteCard() => _card(
        title: 'Onsite vs Offsite orders you placed',
        child: Column(
          children: [
            ClipRRect(
              borderRadius: BorderRadius.circular(13),
              child: Row(
                children: [
                  Expanded(
                    child: InkWell(
                      onTap: () {
                        setState(() => _showOnsite = true);
                        _showOnsiteOffsiteOrders(true);
                      },
                      child: Container(
                        height: 54,
                        alignment: Alignment.centerLeft,
                        padding: const EdgeInsets.symmetric(horizontal: 13),
                        color: _showOnsite
                            ? burgundy
                            : AppColors.border,
                        child: Text(
                          'Onsite ${_ordersSection(true)['orders_count'] ?? 0} ›',
                          style: font.copyWith(
                            color: _showOnsite ? Colors.white : navy,
                            fontSize: 14,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ),
                    ),
                  ),
                  Expanded(
                    child: InkWell(
                      onTap: () {
                        setState(() => _showOnsite = false);
                        _showOnsiteOffsiteOrders(false);
                      },
                      child: Container(
                        height: 54,
                        alignment: Alignment.centerLeft,
                        padding: const EdgeInsets.symmetric(horizontal: 13),
                        color: !_showOnsite ? burgundy : navy,
                        child: Text(
                          'Offsite ${_ordersSection(false)['orders_count'] ?? 0} ›',
                          style: font.copyWith(
                            color: Colors.white,
                            fontSize: 14,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 8),
            Align(
              alignment: Alignment.centerLeft,
              child: Text(
                'Tap Onsite or Offsite to see the orders',
                style: font.copyWith(color: muted, fontSize: 11.5),
              ),
            ),
          ],
        ),
      );


  Widget _cashCard() => _card(title: 'My cash holding · ${_str(_holding(true)['manager_name'])}', trailing: _str(_holding(true)['banked_status']), child: Column(children: [Row(children: [Expanded(child: _holdingBox('CASH ›', _money(_number(_holding(true)['amount'])), '${_holding(true)['payments_count'] ?? 0} payments', green, true)), const SizedBox(width: 10), Expanded(child: _holdingBox('CHEQUES ›', _money(_number(_holding(false)['amount'])), '${_holding(false)['cheques_count'] ?? 0} cheques', navy, false))]), const SizedBox(height: 9), Align(alignment: Alignment.centerLeft, child: Text('Tap Cash or Cheques to see what you are holding', style: font.copyWith(color: muted, fontSize: 11.5)))]));
  void _showHoldingDetails(bool cash) {
    final holding = _holding(cash);
    final records = _rows(holding['payments']);
    _showMetricDialog(color: cash ? green : navy, title: cash ? 'My cash held' : 'My cheques held', subtitle: '${holding[cash ? 'payments_count' : 'cheques_count']} · ${_money(_number(holding['amount']))} · ${_str(holding['banked_status'])}', child: records.isEmpty ? _empty('No payment records') : Column(children: records.map((r) => Padding(padding: const EdgeInsets.symmetric(vertical: 11), child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [Icon(cash ? Icons.payments_outlined : Icons.receipt_long_outlined, color: cash ? green : navy, size: 19), const SizedBox(width: 10), Expanded(child: Text('${_date(r['payment_date'])} · ${_name(r)} · ${_str(r['invoice_number'])} · ${_money(_number(r['amount']))}', style: font.copyWith(color: navy, fontSize: 12.5, height: 1.45)))]))).toList()));
  }

  Widget _holdingBox(
    String title,
    String amount,
    String count,
    Color color,
    bool cash,
  ) => InkWell(
    onTap: () => _showHoldingDetails(cash),
    borderRadius: BorderRadius.circular(16),
    child: Container(
      height: 98,
      padding: const EdgeInsets.all(13),
      decoration: BoxDecoration(color: color, borderRadius: BorderRadius.circular(16)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(title, style: font.copyWith(
            color: Colors.white.withValues(alpha: .85),
            fontSize: 12, fontWeight: FontWeight.w800,
          )),
          Text(amount, style: font.copyWith(
            color: Colors.white, fontSize: 22, fontWeight: FontWeight.w800,
          )),
          Text(count, style: font.copyWith(color: Colors.white, fontSize: 12)),
        ],
      ),
    ),
  );

  Widget _printButton() => OutlinedButton.icon(onPressed: () => ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Print integration can be enabled with the printing package.', style: font), behavior: SnackBarBehavior.floating)), icon: const Icon(Icons.print_outlined), label: Text('Print report', style: font.copyWith(fontWeight: FontWeight.w800)), style: OutlinedButton.styleFrom(foregroundColor: red, side: const BorderSide(color: red), minimumSize: const Size.fromHeight(57), shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16))));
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
