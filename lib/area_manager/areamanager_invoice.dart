import 'package:zulekha_food_app_v2/common/app_colour.dart';
import 'package:zulekha_food_app_v2/common/app_font.dart';
import 'package:zulekha_food_app_v2/common/app_header.dart';
import 'package:zulekha_food_app_v2/common/app_refresh.dart';
import 'package:zulekha_food_app_v2/common/app_sizes.dart';
import 'package:zulekha_food_app_v2/common/am_bottom_nav.dart';
import 'package:flutter/material.dart';
import 'areamanager_invoicedetail.dart';
import 'package:geolocator/geolocator.dart';
import '../services/area_manager_customers_api.dart';
import '../services/area_manager_invoice_api.dart';

// Shared Area Manager invoice models used by the invoice list and detail screen.
class InvoiceLineItem {
  const InvoiceLineItem({
    required this.name,
    required this.category,
    required this.quantityLabel,
    required this.unitPrice,
    required this.total,
  });

  final String name;
  final String category;
  final String quantityLabel;
  final double unitPrice;
  final double total;
}

class InvoiceData {
  const InvoiceData(
    this.number,
    this.date,
    this.dueDate,
    this.amount,
    this.balance,
    this.status, {
    this.invoiceId,
    this.items = const [],
    this.netAmount,
    this.vatAmount,
    this.orderNumber,
    this.customerName,
    this.customerId,
    this.customerOrderNumber,
    this.paidAmount,
    this.paymentDate,
    this.paymentMethod,
    this.paidBy,
  });

  final int? invoiceId;
  final String number;
  final String date;
  final String dueDate;
  final double amount;
  final double balance;
  final String status;
  final List<InvoiceLineItem> items;
  final double? netAmount;
  final double? vatAmount;
  final String? orderNumber;
  final String? customerName;
  final String? customerId;
  final String? customerOrderNumber;
  final double? paidAmount;
  final String? paymentDate;
  final String? paymentMethod;
  final String? paidBy;
}


class ManagerClientInvoicesScreen extends StatefulWidget {
  const ManagerClientInvoicesScreen({
    super.key,
    this.dashboardSelectedTab = 1,
    this.onDashboardTabTap,
    this.showCartIcon = false,
    this.cartBadgeCount = 0,
    this.onCartTap,
    this.initialStoreName,
    this.initialStoreCode,
  });

  final int dashboardSelectedTab;
  final ValueChanged<int>? onDashboardTabTap;
  final bool showCartIcon;
  final int cartBadgeCount;
  final VoidCallback? onCartTap;
  final String? initialStoreName;
  final String? initialStoreCode;

  @override
  State<ManagerClientInvoicesScreen> createState() =>
      _ManagerClientInvoicesScreenState();
}

class _ManagerClientInvoicesScreenState
    extends State<ManagerClientInvoicesScreen> {
  static const Color burgundy = AppColors.primary;
  static const Color accent = AppColors.primary;
  static const Color page = AppColors.background;
  static const Color navy = AppColors.navy;
  static const Color muted = Color(0xFF625D66);
  static const Color border = Color(0xFFE2E5ED);
  

  final TextEditingController _searchController = TextEditingController();
  String _filter = 'All';
  String _selectedStore = 'All stores';
  String _quickDate = '';
  bool _dateExpanded = false;
  bool _hasLoaded = false;
  DateTime? _fromDate;
  DateTime? _toDate;
  String _month = 'All months';
  String _year = 'All years';

  TextStyle get _font => AppFonts.jakarta();

  bool _loading = true;
  String? _error;
  final List<InvoiceData> _invoices = [];
  final Map<String, String> _storeNames = {};
  String get _storeLabel => _storeNames[_selectedStore] ?? 'All stores';
  List<String> get _stores => ['All stores', ..._storeNames.keys];

  @override
  void initState() {
    super.initState();
    _loadInvoices();
  }

  String _dateLabel(dynamic value) {
    final date = DateTime.tryParse(value?.toString() ?? '');
    if (date == null) return '—';
    const months = ['Jan','Feb','Mar','Apr','May','Jun','Jul','Aug','Sep','Oct','Nov','Dec'];
    return '${date.day} ${months[date.month - 1]} ${date.year}';
  }

  double _amount(dynamic value) {
    final amount = double.tryParse(value?.toString() ?? '');
    if (amount == null || !amount.isFinite) {
      throw const FormatException('Invalid invoice amount');
    }
    return amount;
  }

  Future<void> _loadInvoices() async {
    if (_requestRunning) return;
    _requestRunning = true;
    try {
      await _fetchInvoices().timeout(const Duration(seconds: 45));
    } catch (_) {
      if (mounted) {
        setState(() {
        _generation++;
        _loading = false;
        _error = 'Loading timed out. Please try again.';
      });
      }
    } finally {
      _requestRunning = false;
    }
  }

  bool _requestRunning = false;
  int _generation = 0;

  Future<void> _fetchInvoices() async {
    final generation = ++_generation;
    setState(() {
      _loading = true;
      _error = null;

    });
    try {
      if (!await Geolocator.isLocationServiceEnabled()) {
        throw Exception('Please enable location services.');
      }
      var permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied) {
        permission = await Geolocator.requestPermission();
      }
      if (permission == LocationPermission.denied ||
          permission == LocationPermission.deniedForever) {
        throw Exception('Location permission is required to load assigned stores.');
      }
      final position = await Geolocator.getLastKnownPosition() ?? await Geolocator.getCurrentPosition()
          .timeout(const Duration(seconds: 20));
      final customers = await AreaManagerCustomersApi.fetchCustomers(
        latitude: position.latitude, longitude: position.longitude,
      );
      final names = <String, String>{};
      final codes = <String, String>{};
      for (final customer in customers) {
        final id = int.tryParse(customer['customer_id'].toString());
        if (id == null || id <= 0) continue;
        names['$id'] = customer['customer_name']?.toString() ?? 'Customer $id';
        codes['$id'] = customer['customer_code']?.toString().trim() ?? '';
      }
      if (!mounted || generation != _generation) return;
      final ids = names.keys.map(int.parse).toList();
      final records = <Map<String, dynamic>>[];
      for (var i = 0; i < ids.length; i += 4) {
        if (!mounted || generation != _generation) return;
        final batch = await Future.wait(ids.skip(i).take(4).map(
          (id) => AreaManagerInvoiceApi.fetchInvoices(customerId: id),
        ));
        for (final rows in batch) {
          records.addAll(rows);
        }
      }
      records.sort((a, b) => (b['invoice_date']?.toString() ?? '').compareTo(a['invoice_date']?.toString() ?? ''));
      final invoices = <InvoiceData>[];
      for (final row in records) {
        final id = row['client_id'].toString();
        if (!names.containsKey(id)) continue;
        invoices.add(InvoiceData(
          row['invoice_number']?.toString() ?? '—',
          _dateLabel(row['invoice_date']), _dateLabel(row['due_date']),
          _amount(row['total']), _amount(row['balance_due']),
          row['status']?.toString() ?? 'Unknown',
          invoiceId: int.tryParse(row['id'].toString()),
          customerId: id, customerName: names[id],
          orderNumber: row['order_id']?.toString(),
          paidAmount: _amount(row['amount_paid']),
          paymentDate: row['paid_on'] == null ? null : _dateLabel(row['paid_on']),
          netAmount: _amount(row['subtotal']), vatAmount: _amount(row['tax_amount']),
        ));
      }
      final code = widget.initialStoreCode?.trim().toUpperCase() ?? '';
      final name = widget.initialStoreName?.trim() ?? '';
      final matches = names.keys.where((id) => code.isNotEmpty
          ? codes[id]!.toUpperCase() == code
          : name.isNotEmpty && names[id] == name).toList();
      if (!mounted || generation != _generation) return;
      setState(() {
        final previousStore = _selectedStore;
        _storeNames..clear()..addAll(names);
        _invoices..clear()..addAll(invoices);
        _selectedStore = _hasLoaded
            ? (names.containsKey(previousStore) ? previousStore : 'All stores')
            : (matches.length == 1 ? matches.single : 'All stores');
        _hasLoaded = true;
        _loading = false;
      });
    } catch (e) {
      if (!mounted || generation != _generation) return;
      setState(() { _loading = false; _error = e.toString(); });
    }
  }

  DateTime? _parseDate(String value) {
    try {
      final parts = value.split(' ');
      const months = {
        'Jan': 1, 'Feb': 2, 'Mar': 3, 'Apr': 4, 'May': 5, 'Jun': 6,
        'Jul': 7, 'Aug': 8, 'Sep': 9, 'Oct': 10, 'Nov': 11, 'Dec': 12,
      };
      return DateTime(int.parse(parts[2]), months[parts[1]]!, int.parse(parts[0]));
    } catch (_) {
      return null;
    }
  }

  List<InvoiceData> get _filteredInvoices {
    final query = _searchController.text.trim().toLowerCase();
    final now = DateTime.now();
    final startOfToday = DateTime(now.year, now.month, now.day);
    DateTime? quickStart;
    if (_quickDate == 'Today') quickStart = startOfToday;
    if (_quickDate == 'Last 7 days') quickStart = startOfToday.subtract(const Duration(days: 6));
    if (_quickDate == 'This month') quickStart = DateTime(now.year, now.month);
    if (_quickDate == 'Last month') quickStart = DateTime(now.year, now.month - 1);
    if (_quickDate == 'This year') quickStart = DateTime(now.year);

    return _invoices.where((invoice) {
      final invoiceDate = _parseDate(invoice.date);
      final searchText = '${invoice.number} ${invoice.customerName ?? ''} ${invoice.orderNumber ?? ''}'.toLowerCase();
      final matchesQuery = searchText.contains(query);
      final matchesStore = _selectedStore == 'All stores' || invoice.customerId == _selectedStore;
      final matchesStatus = _filter == 'All' ||
          (_filter == 'Paid' ? invoice.balance <= 0 : invoice.balance > 0);
      var matchesDate = true;
      if (quickStart != null && invoiceDate != null) {
        final end = _quickDate == 'Today'
            ? startOfToday.add(const Duration(days: 1))
            : _quickDate == 'Last 7 days'
                ? startOfToday.add(const Duration(days: 1))
                : _quickDate == 'This month'
                    ? DateTime(now.year, now.month + 1)
                    : _quickDate == 'Last month'
                        ? DateTime(now.year, now.month)
                        : DateTime(now.year + 1);
        matchesDate = !invoiceDate.isBefore(quickStart) && invoiceDate.isBefore(end);
      }
      if (_fromDate != null && invoiceDate != null) {
        matchesDate = matchesDate && !invoiceDate.isBefore(DateTime(_fromDate!.year, _fromDate!.month, _fromDate!.day));
      }
      if (_toDate != null && invoiceDate != null) {
        matchesDate = matchesDate && invoiceDate.isBefore(DateTime(_toDate!.year, _toDate!.month, _toDate!.day).add(const Duration(days: 1)));
      }
      if (_month != 'All months' && invoiceDate != null) {
        matchesDate = matchesDate && invoiceDate.month == int.parse(_month);
      }
      if (_year != 'All years' && invoiceDate != null) {
        matchesDate = matchesDate && invoiceDate.year == int.parse(_year);
      }
      return matchesQuery && matchesStore && matchesStatus && matchesDate;
    }).toList();
  }

  List<InvoiceData> get _storeInvoices => _selectedStore == 'All stores'
      ? _invoices
      : _invoices.where((e) => e.customerId == _selectedStore).toList();
  double get _totalOutstanding =>
      _storeInvoices.fold(0, (sum, invoice) => sum + invoice.balance);
  // ignore: unused_element
  double get _totalInvoiced =>
      _storeInvoices.fold(0, (sum, invoice) => sum + invoice.amount);

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  String _money(double value) => '£${value.toStringAsFixed(2)}';

  @override
  Widget build(BuildContext context) {
    final invoices = _filteredInvoices;
    return Scaffold(
      backgroundColor: page,
      appBar: AppHeader(
        backgroundColor: AppColors.primary,
        foregroundColor: Colors.white,
        elevation: 0,
        toolbarHeight: AppSizes.header,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_ios_new_rounded, size: 20),
          onPressed: () => Navigator.pop(context),
        ),
        titleSpacing: 0,
        title: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text('Client Invoices', maxLines: 1, overflow: TextOverflow.ellipsis,
            style: _font.copyWith(color: Colors.white, fontSize: 20, fontWeight: FontWeight.w800)),
          Text(_selectedStore == 'All stores' ? 'All store invoices' : _storeLabel,
            maxLines: 1, overflow: TextOverflow.ellipsis,
            style: _font.copyWith(color: Colors.white70, fontSize: 12)),
        ]),
        actions: [Padding(padding: const EdgeInsets.only(right: 12),
          child: Image.asset(AppHeader.logoAsset,
            width: 100, height: 70, fit: BoxFit.contain,
            errorBuilder: (_, _, _) => const Icon(Icons.storefront_rounded, color: Colors.white)))],
      ),
      body: SafeArea(
        top: false,
        child: AppRefresh(color: accent, onRefresh: _loadInvoices, child: ScrollConfiguration(
          behavior: ScrollConfiguration.of(context).copyWith(overscroll: false),
          child: ListView(
          physics: const AlwaysScrollableScrollPhysics(parent: ClampingScrollPhysics()),
          padding: const EdgeInsets.fromLTRB(14, 14, 14, 24),
          children: [
            _summaryPanel(invoices.length),
            const SizedBox(height: 14),
            _storeSelector(),
            const SizedBox(height: 14),
            _dateFilterPanel(),
            const SizedBox(height: 14),
            _invoiceListPanel(invoices),
          ],
        ))),
      ),
      floatingActionButton: (widget.showCartIcon && widget.onCartTap != null)
          ? _invoiceCartButton()
          : null,
      floatingActionButtonLocation: FloatingActionButtonLocation.endFloat,
      bottomNavigationBar: _invoiceBottomNavigation(),
    );
  }

  Widget _invoiceBottomNavigation() => AreaManagerBottomNav(currentIndex: widget.dashboardSelectedTab, onTap: widget.onDashboardTabTap);

  Widget _invoiceCartButton() {
    return Tooltip(
      message: 'Open product cart',
      child: Material(
        color: const Color(0xFFE8EEF8),
        shape: const CircleBorder(),
        child: InkWell(
          onTap: widget.onCartTap,
          customBorder: const CircleBorder(),
          child: SizedBox(
            width: 48,
            height: 48,
            child: Stack(
              alignment: Alignment.center,
              clipBehavior: Clip.none,
              children: [
                const Icon(Icons.shopping_cart_checkout_rounded,
                    color: Color(0xFF172B4D), size: 23),
                if (widget.cartBadgeCount > 0)
                  Positioned(
                    right: -4,
                    top: -4,
                    child: Container(
                      constraints: const BoxConstraints(
                          minWidth: 18, minHeight: 18),
                      padding: const EdgeInsets.symmetric(
                          horizontal: 4, vertical: 1),
                      decoration: const BoxDecoration(
                        color: Color(0xFFFFC533),
                        shape: BoxShape.circle,
                      ),
                      alignment: Alignment.center,
                      child: Text(
                        widget.cartBadgeCount > 99
                            ? '99+'
                            : '${widget.cartBadgeCount}',
                        style: _font.copyWith(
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

  Widget _summaryPanel(int count) {
    return Container(
      padding: const EdgeInsets.all(13),
      decoration: BoxDecoration(color: Colors.white,
        border: Border.all(color: border),
        borderRadius: BorderRadius.circular(22)),
      child: Row(children: [
        Expanded(child: _summaryTile('Invoices', !_hasLoaded ? '—' : '$count',
          const Color(0xFFE8F0E4), const Color(0xFF526B43), Icons.description_rounded)),
        const SizedBox(width: 10),
        Expanded(child: _summaryTile('Outstanding', !_hasLoaded ? '—' : _money(_totalOutstanding),
          AppColors.balance, const Color(0xFF704718),
          Icons.balance_rounded)),
      ]),
    );
  }

  Widget _summaryTile(String title, String value, Color bg, Color fg, IconData icon) {
    return Container(
      constraints: const BoxConstraints(minHeight: 92),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(color: bg,
        borderRadius: BorderRadius.circular(18)),
      child: Row(children: [
        Container(width: 42, height: 42,
          decoration: BoxDecoration(color: bg, shape: BoxShape.circle),
          child: Icon(icon, color: fg, size: 22)),
        const SizedBox(width: 9),
        Expanded(child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Text(title, maxLines: 1, overflow: TextOverflow.ellipsis,
              style: _font.copyWith(color: navy, fontSize: 12,
                fontWeight: FontWeight.w700)),
            const SizedBox(height: 3),
            FittedBox(fit: BoxFit.scaleDown, alignment: Alignment.centerLeft,
              child: Text(value, style: _font.copyWith(color: fg,
                fontSize: 22, fontWeight: FontWeight.w900))),
          ],
        )),
      ]),
    );
  }

  Widget _storeSelector() {
    return Container(
      padding: const EdgeInsets.all(15),
      decoration: BoxDecoration(color: Colors.white, border: Border.all(color: border), borderRadius: BorderRadius.circular(16)),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          const Icon(Icons.storefront_rounded, color: accent, size: 21),
          const SizedBox(width: 9),
          Text('Show invoices for', style: _font.copyWith(color: navy, fontSize: 13, fontWeight: FontWeight.w700)),
        ]),
        const SizedBox(height: 10),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 12),
          decoration: BoxDecoration(color: AppColors.background, border: Border.all(color: border), borderRadius: BorderRadius.circular(12)),
          child: DropdownButtonHideUnderline(child: DropdownButton<String>(
            value: _selectedStore, isExpanded: true,
            dropdownColor: Colors.white,
            borderRadius: BorderRadius.circular(14),
            icon: const Icon(Icons.keyboard_arrow_down_rounded, color: accent),
            selectedItemBuilder: (_) => _stores.map((store) => Align(alignment: Alignment.centerLeft,
              child: Text(_storeNames[store] ?? store, maxLines: 1, overflow: TextOverflow.ellipsis,
                style: _font.copyWith(color: accent, fontSize: 13, fontWeight: FontWeight.w800)))).toList(),
            items: _stores.map((store) => DropdownMenuItem<String>(value: store,
              child: Container(width: double.infinity, padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                decoration: BoxDecoration(color: store == _selectedStore ? accent : Colors.transparent, borderRadius: BorderRadius.circular(8)),
                child: Row(children: [Expanded(child: Text(_storeNames[store] ?? store, maxLines: 1, overflow: TextOverflow.ellipsis,
                  style: _font.copyWith(color: store == _selectedStore ? Colors.white : navy, fontSize: 12, fontWeight: FontWeight.w700))),
                  if (store == _selectedStore) const Icon(Icons.check_rounded, color: Colors.white, size: 17)])))).toList(),
            onChanged: (value) => setState(() => _selectedStore = value ?? 'All stores'),
          )),
        ),
      ]),
    );
  }

  Widget _dateFilterPanel() {
    return Container(
      padding: const EdgeInsets.fromLTRB(15, 16, 15, 15),
      decoration: BoxDecoration(color: Colors.white,
        border: Border.all(color: border),
        borderRadius: BorderRadius.circular(22)),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        InkWell(onTap: () => setState(() => _dateExpanded = !_dateExpanded), child: Row(children: [
          Container(width: 34, height: 34,
            decoration: BoxDecoration(color: const Color(0xFF526B43),
              borderRadius: BorderRadius.circular(14)),
            child: const Icon(Icons.tune_rounded, color: Colors.white, size: 20)),
          const SizedBox(width: 11),
          Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('Filter by date', style: _font.copyWith(color: navy,
                fontSize: 16, fontWeight: FontWeight.w900)),
              Text('Narrow the list by day, month or year',
                style: _font.copyWith(color: muted, fontSize: 12)),
            ])),
          Text('${_filteredInvoices.length} of ${_storeInvoices.length}',
            style: _font.copyWith(color: navy, fontSize: 12,
              fontWeight: FontWeight.w700)),
          const SizedBox(width: 6),
          Icon(_dateExpanded ? Icons.expand_less : Icons.expand_more, color: navy),
        ])),
        if (_dateExpanded) ...[
        const SizedBox(height: 18),
        Wrap(spacing: 8, runSpacing: 8, children: [
          for (final label in ['Today', 'Last 7 days', 'This month', 'Last month', 'This year'])
            _quickDateChip(label),
        ]),
        const SizedBox(height: 18),
        Row(children: [
          Expanded(child: _dateField('FROM', _fromDate, (date) =>
            setState(() { _fromDate = date; _quickDate = ''; }))),
          const SizedBox(width: 10),
          Expanded(child: _dateField('TO', _toDate, (date) =>
            setState(() { _toDate = date; _quickDate = ''; }))),
        ]),
        const SizedBox(height: 14),
        Row(children: [
          Expanded(child: _dropdownField('MONTH', _month,
            ['All months', for (int i = 1; i <= 12; i++) '$i'],
            (value) => setState(() { _month = value!; _quickDate = ''; }))),
          const SizedBox(width: 10),
          Expanded(child: _dropdownField('YEAR', _year,
            ['All years', '2026', '2025', '2024'],
            (value) => setState(() { _year = value!; _quickDate = ''; }))),
        ]),
        Row(mainAxisAlignment: MainAxisAlignment.end, children: [
          TextButton.icon(
            onPressed: _resetFilters,
            icon: const Icon(Icons.refresh_rounded, size: 18),
            label: Text('Reset', style: _font.copyWith(fontSize: 14,
              fontWeight: FontWeight.w700)),
            style: TextButton.styleFrom(foregroundColor: Colors.black87),
          ),
          const SizedBox(width: 8),
          ElevatedButton(onPressed: () => setState(() => _dateExpanded = false),
            style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFF526B43), foregroundColor: Colors.white, elevation: 0),
            child: Text('Apply filter', style: _font.copyWith(fontSize: 13))),
        ]),
        ],
      ]),
    );
  }

  Widget _quickDateChip(String label) {
    final selected = _quickDate == label;
    return InkWell(
      onTap: () => setState(() {
        _quickDate = selected ? '' : label;
        _fromDate = null;
        _toDate = null;
        _month = 'All months';
        _year = 'All years';
      }),
      borderRadius: BorderRadius.circular(12),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 10),
        decoration: BoxDecoration(
          color: selected ? const Color(0xFFFFEDF2) : Colors.white,
          border: Border.all(color: selected ? accent : border, width: selected ? 1.4 : 1),
          borderRadius: BorderRadius.circular(12)),
        child: Text(label, style: _font.copyWith(color: selected ? accent : Colors.black,
          fontSize: 12, fontWeight: FontWeight.w800)),
      ),
    );
  }

  Widget _dateField(String label, DateTime? value, ValueChanged<DateTime> onPicked) {
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Text(label, style: _font.copyWith(color: muted, fontSize: 11,
        fontWeight: FontWeight.w900, letterSpacing: .4)),
      const SizedBox(height: 6),
      InkWell(
        onTap: () async {
          final date = await showDatePicker(context: context,
            initialDate: value ?? DateTime.now(),
            firstDate: DateTime(2020), lastDate: DateTime(2035));
          if (date != null) onPicked(date);
        },
        borderRadius: BorderRadius.circular(13),
        child: Container(height: 50, padding: const EdgeInsets.symmetric(horizontal: 11),
          decoration: BoxDecoration(color: Colors.white,
            border: Border.all(color: border), borderRadius: BorderRadius.circular(13)),
          child: Row(children: [
            Expanded(child: Text(value == null ? 'dd-mm-yyyy' :
              '${value.day.toString().padLeft(2, '0')}-${value.month.toString().padLeft(2, '0')}-${value.year}',
              maxLines: 1, overflow: TextOverflow.ellipsis,
              style: _font.copyWith(color: value == null ? muted : navy, fontSize: 12))),
            const Icon(Icons.calendar_month_outlined, size: 19, color: Colors.black87),
          ]),
        ),
      ),
    ]);
  }

  Widget _dropdownField(String label, String value, List<String> options,
      ValueChanged<String?> onChanged) {
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Text(label, style: _font.copyWith(color: muted, fontSize: 11,
        fontWeight: FontWeight.w900, letterSpacing: .4)),
      const SizedBox(height: 6),
      Container(height: 50, padding: const EdgeInsets.symmetric(horizontal: 10),
        decoration: BoxDecoration(color: Colors.white,
          border: Border.all(color: border), borderRadius: BorderRadius.circular(13)),
        child: DropdownButtonHideUnderline(child: DropdownButton<String>(
          value: value, isExpanded: true, icon: const Icon(Icons.arrow_drop_down),
          style: _font.copyWith(color: navy, fontSize: 12),
          items: options.map((item) => DropdownMenuItem(value: item,
            child: Text(item == 'All months' || item == 'All years' ? item :
              (label == 'MONTH' ? _monthName(item) : item),
              overflow: TextOverflow.ellipsis))).toList(),
          onChanged: onChanged,
        )),
      ),
    ]);
  }

  String _monthName(String value) {
    const names = ['', 'January', 'February', 'March', 'April', 'May', 'June',
      'July', 'August', 'September', 'October', 'November', 'December'];
    return names[int.parse(value)];
  }

  void _resetFilters() {
    setState(() {
      _quickDate = '';
      _fromDate = null;
      _toDate = null;
      _month = 'All months';
      _year = 'All years';
      _filter = 'All';
      _selectedStore = 'All stores';
      _searchController.clear();
    });
  }

  Widget _invoiceListPanel(List<InvoiceData> invoices) {
    return Container(
      decoration: BoxDecoration(color: Colors.white,
        border: Border.all(color: border), borderRadius: BorderRadius.circular(22)),
      child: Column(children: [
        Padding(padding: const EdgeInsets.fromLTRB(12, 13, 12, 13),
          child: Column(children: [
            Container(height: 52, padding: const EdgeInsets.symmetric(horizontal: 13),
              decoration: BoxDecoration(color: const Color(0xFFF5F6FA),
                borderRadius: BorderRadius.circular(13)),
              child: TextField(
                controller: _searchController,
                onChanged: (_) => setState(() {}),
                style: _font.copyWith(color: navy, fontSize: 13),
                decoration: InputDecoration(border: InputBorder.none,
                  hintText: 'Search invoices, clients or orders',
                  hintStyle: _font.copyWith(color: muted, fontSize: 12.5),
                  prefixIcon: const Icon(Icons.search_rounded, color: navy, size: 21),
                  prefixIconConstraints: const BoxConstraints(minWidth: 34),
                ),
              ),
            ),
            const SizedBox(height: 10),
            Row(children: [
              Expanded(child: SingleChildScrollView(scrollDirection: Axis.horizontal,
                child: Row(children: [
                  _statusChip('All'), const SizedBox(width: 6),
                  _statusChip('Outstanding'), const SizedBox(width: 6),
                  _statusChip('Paid'),
                ]))),
              const SizedBox(width: 8),
              ElevatedButton.icon(
                onPressed: _showAddPaymentDialog,
                icon: const Icon(Icons.add_rounded, size: 19),
                label: Text('Add payment', style: _font.copyWith(
                  fontSize: 12, fontWeight: FontWeight.w800)),
                style: ElevatedButton.styleFrom(backgroundColor: accent,
                  foregroundColor: Colors.white, elevation: 0,
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 13),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(13))),
              ),
            ]),
          ]),
        ),
        const Divider(height: 1, color: border),
        if (_loading && !_hasLoaded)
          ...List.generate(3, (_) => Padding(
            padding: const EdgeInsets.all(14),
            child: Container(height: 100, decoration: BoxDecoration(
              color: const Color(0xFFF0EFEC), borderRadius: BorderRadius.circular(12))),
          ))
        else if (_error != null && !_hasLoaded)
          Padding(padding: const EdgeInsets.all(20), child: Column(children: [
            Text(_error!, textAlign: TextAlign.center),
            TextButton(onPressed: _loadInvoices, child: const Text('Retry')),
          ]))
        else if (invoices.isEmpty)
          Padding(padding: const EdgeInsets.all(30),
            child: Text('No invoices found', style: _font.copyWith(color: muted)))
        else
          ...invoices.map(_invoiceCard),
      ]),
    );
  }

  Widget _statusChip(String label) {
    final selected = _filter == label;
    return InkWell(
      onTap: () => setState(() => _filter = label),
      borderRadius: BorderRadius.circular(18),
      child: Container(padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
        decoration: BoxDecoration(color: selected ? burgundy : Colors.white,
          border: Border.all(color: selected ? burgundy : border),
          borderRadius: BorderRadius.circular(18)),
        child: Text(label, style: _font.copyWith(color: selected ? Colors.white : navy,
          fontSize: 11, fontWeight: FontWeight.w800))),
    );
  }

  Widget _invoiceCard(InvoiceData invoice) {
    final isPaid = invoice.balance <= 0;
    final displayStatus = isPaid
        ? 'Paid'
        : ((invoice.paidAmount ?? 0) > 0 ? 'Partially paid' :
            (invoice.status.toLowerCase() == 'overdue' ? 'Overdue' : 'Outstanding'));
    final statusBg = isPaid
        ? const Color(0xFFE4F4EA)
        : (displayStatus == 'Partially paid'
            ? const Color(0xFFF2E9FF)
            : const Color(0xFFFFF0DE));
    final statusFg = isPaid
        ? AppColors.success
        : (displayStatus == 'Partially paid'
            ? const Color(0xFF8A42B5)
            : const Color(0xFFD9852C));
    return InkWell(
      onTap: () => Navigator.push(context, MaterialPageRoute(
        builder: (_) => ManagerInvoiceDetailsScreen(invoice: invoice,
          dashboardSelectedTab: widget.dashboardSelectedTab,
          onDashboardTabTap: widget.onDashboardTabTap))),
      child: Container(
        width: double.infinity,
        padding: const EdgeInsets.fromLTRB(14, 14, 14, 13),
        decoration: const BoxDecoration(border: Border(
          top: BorderSide(color: border))),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          SizedBox(width: double.infinity, child: FittedBox(fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft, child: Text(invoice.number, maxLines: 1, softWrap: false,
              style: _font.copyWith(color: const Color(0xFF1565C0), fontSize: 14,
                fontWeight: FontWeight.w900, decoration: TextDecoration.underline,
                decorationColor: const Color(0xFF1565C0), decorationThickness: 1.3)))),
          Row(children: [
            const Spacer(),
            Container(padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
              decoration: BoxDecoration(color: statusBg, borderRadius: BorderRadius.circular(18)),
              child: Text(displayStatus,
                style: _font.copyWith(color: statusFg, fontSize: 11,
                  fontWeight: FontWeight.w900))),
          ]),
          const SizedBox(height: 5),
          Row(children: [
            Expanded(child: Text(invoice.customerName ?? 'Client name not set',
              maxLines: 1, overflow: TextOverflow.ellipsis,
              style: _font.copyWith(color: Colors.black, fontSize: 13.5,
                fontWeight: FontWeight.w800))),
            Text(_money(invoice.amount),
              style: _font.copyWith(color: Colors.black, fontSize: 14,
                fontWeight: FontWeight.w900)),
          ]),
          const SizedBox(height: 13),
          Row(children: [
            Expanded(child: _invoiceMeta('ORDER', invoice.orderNumber ?? '—')),
            Expanded(child: _invoiceMeta('DATE', invoice.date)),
            Expanded(child: _invoiceMeta('PAYMENT TYPE', invoice.paymentMethod ?? '—',
              alignEnd: true)),
          ]),
        ]),
      ),
    );
  }

  Widget _invoiceMeta(String label, String value, {bool alignEnd = false}) {
    return Column(crossAxisAlignment: alignEnd ? CrossAxisAlignment.end : CrossAxisAlignment.start,
      children: [
        Text(label, style: _font.copyWith(color: Colors.black, fontSize: 9.5,
          fontWeight: FontWeight.w900, letterSpacing: .25)),
        const SizedBox(height: 4),
        Text(value, maxLines: 1, overflow: TextOverflow.ellipsis,
          textAlign: alignEnd ? TextAlign.right : TextAlign.left,
          style: _font.copyWith(color: Colors.black, fontSize: 12,
            fontWeight: FontWeight.w700)),
      ]);
  }


  void _showAddPaymentDialog() {
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Payment API integration is pending.')));
  }
}
