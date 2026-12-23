
import 'package:zulekha_food_app_v2/common/app_sizes.dart';
import 'package:zulekha_food_app_v2/common/app_formatters.dart';
import 'package:zulekha_food_app_v2/common/app_bottom_nav.dart';
import 'package:zulekha_food_app_v2/common/app_refresh.dart';
import 'package:zulekha_food_app_v2/common/app_colour.dart';
import 'package:zulekha_food_app_v2/common/app_font.dart';
import 'package:zulekha_food_app_v2/common/app_header.dart';
import 'package:zulekha_food_app_v2/client/client_dashboard.dart';
import 'package:zulekha_food_app_v2/services/client_dashboard_service.dart';

import 'package:flutter/material.dart';
import 'package:zulekha_food_app_v2/client/place_order_screen.dart';
import 'package:zulekha_food_app_v2/client/myoffere.dart';
import 'package:zulekha_food_app_v2/client/client_invoice_detail.dart';
import 'package:zulekha_food_app_v2/client/contact_support.dart';

class ClientInvoicesScreen extends StatefulWidget {
  const ClientInvoicesScreen({
    super.key,
    this.customerId,
    this.cartBadgeCount = 0,
    this.onCartTap,
    this.onHomeTap,
    this.showPaidInvoices = true,
  });

  final int? customerId;
  final int cartBadgeCount;
  final VoidCallback? onCartTap;
  final VoidCallback? onHomeTap;
  /// Set false when opened from the Place Order invoice shortcut.
  /// Bottom-navigation entry points use the default and show every invoice.
  final bool showPaidInvoices;

  @override
  State<ClientInvoicesScreen> createState() => _ClientInvoicesScreenState();
}

class _ClientInvoicesScreenState extends State<ClientInvoicesScreen> {
  static const Color burgundy = AppColors.primary;
  static const Color accent = AppColors.primary;
  static const Color page = AppColors.background;
  static const Color navy = AppColors.navy;
  static const Color muted = Color(0xFF514C55);
  static const Color border = AppColors.border;

  final TextEditingController _searchController = TextEditingController();
  String _filter = 'All';
  bool _filterExpanded = false;
  bool _fetching = false;
  bool _loaded = false;

  // Date filter state
  String _quickDateFilter = '';
  DateTime? _fromDate;
  DateTime? _toDate;
  int? _selectedMonth;
  int? _selectedYear;

  TextStyle get _font => AppFonts.jakarta(fontWeight: FontWeight.w500);

  List<InvoiceData> _invoices = [];
  bool _loading = true;
  String? _error;
  String _customerName = 'Customer';

  @override
  void initState() {
    super.initState();
    _loadInvoices();
  }

  double _requiredMoney(dynamic value) {
    final n = double.tryParse('$value');
    if (n == null || !n.isFinite) throw FormatException('Invalid invoice amount');
    return n;
  }

  String _displayDate(dynamic value) {
    final d = DateTime.tryParse('$value');
    if (d == null) return '—';
    const months = ['Jan','Feb','Mar','Apr','May','Jun','Jul','Aug','Sep','Oct','Nov','Dec'];
    return '${d.day.toString().padLeft(2, '0')} ${months[d.month - 1]} ${d.year}';
  }

  Future<void> _loadInvoices() async {
    if (_fetching || !mounted) return;
    _fetching = true;
    setState(() { _loading = !_loaded; _error = null; });
    try {
      final id = widget.customerId;
      if (id == null || id <= 0) throw StateError('Open invoices from your client dashboard');
      final customer = await ClientDashboardService.getCustomerDetails(id);
      final rows = await ClientDashboardService.getInvoices(id);
      final invoices = rows.map((r) {
        final balance = _requiredMoney(r['balance_due']);
        final paid = _requiredMoney(r['amount_paid']);
        final raw = '${r['status'] ?? ''}';
        final due = DateTime.tryParse('${r['due_date']}');
        final now = DateTime.now();
        final today = DateTime(now.year, now.month, now.day);
        final status = raw.toLowerCase() == 'issued'
            ? (balance <= 0 ? 'Paid' : due != null && due.isBefore(today) ? 'Overdue' : paid > 0 ? 'Partially paid' : 'Unpaid')
            : raw.toLowerCase() == 'partially paid' ? 'Partially paid' : raw;
        return InvoiceData('${r['invoice_number']}', _displayDate(r['invoice_date']),
          _displayDate(r['due_date']), _requiredMoney(r['total']), balance, status,
          netAmount: _requiredMoney(r['subtotal']) - _requiredMoney(r['discount']),
          vatAmount: _requiredMoney(r['tax_amount']), paidAmount: paid,
          customerName: '${r['customer_name'] ?? ''}', customerId: '$id',
          invoiceId: int.tryParse('${r['id']}'));
      }).toList();
      if (!mounted) return;
      setState(() { _invoices = invoices; _customerName = '${customer['customer_name'] ?? 'Customer'}'; _loaded = true; if (_selectedYear != null && !invoices.any((i) => _parseInvoiceDate(i.date)?.year == _selectedYear)) _selectedYear = null; });
    } catch (e) {
      debugPrint('Invoice loading error: $e');
      if (mounted) setState(() => _error = e is StateError ? e.message : 'Unable to load invoices');
    } finally {
      _fetching = false;
      if (mounted) setState(() => _loading = false);
    }
  }

  bool _billable(InvoiceData i) => !['draft','cancelled','canceled'].contains(i.status.toLowerCase());
  String _summary(bool balance) => !_loaded ? '—' : _money(_invoices.where(_billable).fold<double>(0, (sum, i) => sum + (balance ? i.balance : i.amount)));

  List<InvoiceData> get _filteredInvoices {
    final query = _searchController.text.trim().toLowerCase();
    return _invoices.where((invoice) {
      final matchesQuery = invoice.number.toLowerCase().contains(query);
      // Place Order shortcut hides fully paid invoices; bottom navigation shows all.
      final matchesFilter = widget.showPaidInvoices || invoice.balance > 0;

      final invoiceDate = _parseInvoiceDate(invoice.date);
      if (invoiceDate == null) return false;

      final matchesQuickDate = _matchesQuickDate(invoiceDate);
      final matchesFromDate = _fromDate == null ||
          !invoiceDate.isBefore(DateTime(_fromDate!.year, _fromDate!.month, _fromDate!.day));
      final matchesToDate = _toDate == null ||
          !invoiceDate.isAfter(DateTime(_toDate!.year, _toDate!.month, _toDate!.day));
      final matchesMonth = _selectedMonth == null ||
          invoiceDate.month == _selectedMonth;
      final matchesYear = _selectedYear == null ||
          invoiceDate.year == _selectedYear;

      return matchesQuery &&
          matchesFilter &&
          matchesQuickDate &&
          matchesFromDate &&
          matchesToDate &&
          matchesMonth &&
          matchesYear;
    }).toList();
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  String _money(double value) => AppFormatters.money(value);

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: page,
      appBar: AppHeader(
        backgroundColor: burgundy,
        foregroundColor: Colors.white,
        elevation: 0,
        toolbarHeight: AppSizes.header,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_ios_new_rounded, size: 20),
          onPressed: () => Navigator.pop(context),
        ),
        titleSpacing: 0,
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('My Invoices', style: _font.copyWith(
              color: Colors.white, fontSize: 20, fontWeight: FontWeight.w800)),
            Text(_customerName, style: _font.copyWith(
              color: Colors.white,
              fontSize: 14, fontWeight: FontWeight.w700)),
          ],
        ),
        actions: [Padding(padding: const EdgeInsets.only(right: 12),
          child: Image.asset(AppHeader.logoAsset,
            width: 100, height: 70, fit: BoxFit.contain,
            errorBuilder: (_, _, _) => const Icon(Icons.storefront_rounded, color: Colors.white)))],
      ),
      body: SafeArea(
        top: false,
        child: Column(
          children: [
            Expanded(
              child: AppRefresh(
                color: burgundy, onRefresh: _loadInvoices,
                child: ScrollConfiguration(
                behavior: ScrollConfiguration.of(context).copyWith(overscroll: false),
                child: ListView(
                physics: const AlwaysScrollableScrollPhysics(parent: ClampingScrollPhysics()),
                padding: EdgeInsets.fromLTRB(
                  MediaQuery.sizeOf(context).width < 360 ? 12 : 20,
                  18,
                  MediaQuery.sizeOf(context).width < 360 ? 12 : 20,
                  18,
                ),
                children: [
                  Row(
                    children: [
                      Expanded(child: _summaryCard(
                        'TOTAL OUTSTANDING', _summary(true), accent)),
                      const SizedBox(width: 10),
                      Expanded(child: _summaryCard(
                        'TOTAL INVOICED', _summary(false), navy)),
                    ],
                  ),
                  const SizedBox(height: 15),
                  _dateFilterCard(),
                  const SizedBox(height: 15),
                  Container(
                    height: 55,
                    decoration: BoxDecoration(
                      color: Colors.white,
                      border: Border.all(color: border),
                      borderRadius: BorderRadius.circular(16),
                    ),
                    child: TextField(
                      controller: _searchController,
                      onChanged: (_) => setState(() {}),
                      style: _font.copyWith(color: navy, fontSize: 13),
                      decoration: InputDecoration(
                        border: InputBorder.none,
                        hintText: 'Search invoice number',
                        hintStyle: _font.copyWith(color: muted, fontSize: 13),
                        prefixIcon: const Icon(Icons.search, color: muted),
                        contentPadding: const EdgeInsets.symmetric(vertical: 16),
                      ),
                    ),
                  ),
                  const SizedBox(height: 14),
                  const SizedBox(height: 15),
                  ..._filteredInvoices.map(_invoiceCard),
                  if (_loading)
                    ...List.generate(3, (_) => Container(height: 110, margin: const EdgeInsets.only(bottom: 12), decoration: BoxDecoration(color: const Color(0xFFF0E8EB), borderRadius: BorderRadius.circular(16))))
                  else if (_error != null && !_loaded)
                    Column(children: [Text(_error!), TextButton(onPressed: _loadInvoices, child: const Text('Retry'))])
                  else if (_filteredInvoices.isEmpty)
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 35),
                      child: Center(
                        child: Text('No invoices found',
                          style: _font.copyWith(color: muted, fontSize: 14)),
                      ),
                    ),
                ],
              ),
              ),
              ),
            ),
          ],
        ),
      ),
      bottomNavigationBar: _bottomNavigation(),
      floatingActionButton: widget.onCartTap == null
          ? null
          : _invoiceCartButton(),
      floatingActionButtonLocation: FloatingActionButtonLocation.endFloat,
    );
  }

  Widget _invoiceCartButton() {
    return Padding(
      // Keep the cart clearly above the bottom navigation bar.
      padding: const EdgeInsets.only(bottom: 8, right: 2),
      child: Material(
        color: burgundy,
        elevation: 7,
        shape: const CircleBorder(),
        child: InkWell(
          customBorder: const CircleBorder(),
          onTap: widget.onCartTap,
          child: SizedBox(
            width: 58,
            height: 58,
            child: Stack(
              clipBehavior: Clip.none,
              children: [
                const Center(
                  child: Icon(
                    Icons.shopping_cart_checkout_rounded,
                    color: Colors.white,
                    size: 27,
                  ),
                ),
                if (widget.cartBadgeCount > 0)
                  Positioned(
                    right: 1,
                    top: 0,
                    child: Container(
                      constraints: const BoxConstraints(
                        minWidth: 20,
                        minHeight: 20,
                      ),
                      padding: const EdgeInsets.all(4),
                      decoration: const BoxDecoration(
                        color: Colors.white,
                        shape: BoxShape.circle,
                      ),
                      child: Text(
                        widget.cartBadgeCount > 99
                            ? '99+'
                            : widget.cartBadgeCount.toString(),
                        textAlign: TextAlign.center,
                        style: _font.copyWith(
                          color: burgundy,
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

  DateTime? _parseInvoiceDate(String value) {
    final parts = value.trim().split(RegExp(r'\s+'));
    if (parts.length != 3) return null;

    const months = {
      'Jan': 1, 'Feb': 2, 'Mar': 3, 'Apr': 4,
      'May': 5, 'Jun': 6, 'Jul': 7, 'Aug': 8,
      'Sep': 9, 'Oct': 10, 'Nov': 11, 'Dec': 12,
    };

    final day = int.tryParse(parts[0]);
    final month = months[parts[1]];
    final year = int.tryParse(parts[2]);
    if (day == null || month == null || year == null) return null;

    return DateTime(year, month, day);
  }

  bool _matchesQuickDate(DateTime date) {
    if (_quickDateFilter.isEmpty) return true;

    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final invoiceDay = DateTime(date.year, date.month, date.day);

    switch (_quickDateFilter) {
      case 'Today':
        return invoiceDay == today;
      case 'Last 7 days':
        final start = today.subtract(const Duration(days: 6));
        return !invoiceDay.isBefore(start) && !invoiceDay.isAfter(today);
      case 'This month':
        return date.year == today.year && date.month == today.month;
      case 'Last month':
        final previousMonth = DateTime(today.year, today.month - 1, 1);
        return date.year == previousMonth.year &&
            date.month == previousMonth.month;
      case 'This year':
        return date.year == today.year;
      default:
        return true;
    }
  }

  String _dateLabel(DateTime? date) {
    if (date == null) return 'dd-mm-yyyy';
    final day = date.day.toString().padLeft(2, '0');
    final month = date.month.toString().padLeft(2, '0');
    return '$day-$month-${date.year}';
  }

  Future<void> _pickDate({required bool isFrom}) async {
    final initial = (isFrom ? _fromDate : _toDate) ?? DateTime.now();
    final picked = await showDatePicker(
      context: context,
      initialDate: initial,
      firstDate: DateTime(2020),
      lastDate: DateTime(2035),
      builder: (context, child) => Theme(
        data: Theme.of(context).copyWith(
          colorScheme: Theme.of(context).colorScheme.copyWith(
            primary: burgundy,
            onPrimary: Colors.white,
            surface: Colors.white,
          ),
        ),
        child: child!,
      ),
    );

    if (picked == null || !mounted) return;

    setState(() {
      _quickDateFilter = '';
      if (isFrom) {
        _fromDate = picked;
        if (_toDate != null && _toDate!.isBefore(picked)) {
          _toDate = picked;
        }
      } else {
        _toDate = picked;
        if (_fromDate != null && _fromDate!.isAfter(picked)) {
          _fromDate = picked;
        }
      }
    });
  }

  void _selectQuickDate(String value) {
    setState(() {
      _quickDateFilter = _quickDateFilter == value ? '' : value;
      _fromDate = null;
      _toDate = null;
      _selectedMonth = null;
      _selectedYear = null;
    });
  }

  void _resetDateFilters() {
    setState(() {
      _quickDateFilter = '';
      _fromDate = null;
      _toDate = null;
      _selectedMonth = null;
      _selectedYear = null;
    });
  }

  Widget _dateFilterCard() {
    final count = _filteredInvoices.length;
    final total = _invoices.where((invoice) => widget.showPaidInvoices || invoice.balance > 0).length;
    final months = const [
      'January', 'February', 'March', 'April', 'May', 'June',
      'July', 'August', 'September', 'October', 'November', 'December',
    ];
    final years = _invoices
    .map((invoice) => _parseInvoiceDate(invoice.date))
    .whereType<DateTime>()
    .map((date) => date.year)
    .toSet()
    .toList()
  ..sort((a, b) => b.compareTo(a));

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        border: Border.all(color: border),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          InkWell(onTap: () => setState(() => _filterExpanded = !_filterExpanded), child: Row(
            children: [
              Container(
                width: 43,
                height: 43,
                decoration: BoxDecoration(
                  color: accent,
                  borderRadius: BorderRadius.circular(13),
                ),
                child: const Icon(
                  Icons.tune_rounded,
                  color: Colors.white,
                  size: 23,
                ),
              ),
              const SizedBox(width: 11),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('Filter by date', style: _font.copyWith(
                      color: Colors.black,
                      fontSize: 16,
                      fontWeight: FontWeight.w800,
                    )),
                    Text('Narrow the list by day, month or year',
                      style: _font.copyWith(
                        color: muted,
                        fontSize: 12,
                      )),
                  ],
                ),
              ),
              Text('$count of $total', style: _font.copyWith(
                color: navy,
                fontSize: 12,
                fontWeight: FontWeight.w800,
              )),
              Icon(_filterExpanded ? Icons.expand_less : Icons.expand_more),
            ],
          )),
          if (_filterExpanded) ...[
          const SizedBox(height: 18),
          Wrap(
            spacing: 8,
            runSpacing: 9,
            children: [
              _quickDateChip('Today'),
              _quickDateChip('Last 7 days'),
              _quickDateChip('This month'),
              _quickDateChip('Last month'),
              _quickDateChip('This year'),
            ],
          ),
          const SizedBox(height: 17),
          Row(
            children: [
              Expanded(child: _datePickerField('FROM', _fromDate, true)),
              const SizedBox(width: 10),
              Expanded(child: _datePickerField('TO', _toDate, false)),
            ],
          ),
          const SizedBox(height: 13),
          Row(
            children: [
              Expanded(child: _dateDropdown<int>(
                label: 'MONTH',
                value: _selectedMonth,
                hint: 'All months',
                items: List.generate(12, (index) => index + 1),
                itemLabel: (value) => months[value - 1],
                onChanged: (value) => setState(() {
                  _selectedMonth = value;
                  _quickDateFilter = '';
                }),
              )),
              const SizedBox(width: 10),
              Expanded(child: _dateDropdown<int>(
                label: 'YEAR',
                value: _selectedYear,
                hint: 'All years',
                items: years,
                itemLabel: (value) => value.toString(),
                onChanged: (value) => setState(() {
                  _selectedYear = value;
                  _quickDateFilter = '';
                }),
              )),
            ],
          ),
          const SizedBox(height: 8),
          Align(
            alignment: Alignment.centerRight,
            child: TextButton.icon(
              onPressed: _resetDateFilters,
              icon: const Icon(Icons.refresh_rounded, size: 18),
              label: Text('Reset', style: _font.copyWith(
                fontSize: 14,
                fontWeight: FontWeight.w700,
              )),
              style: TextButton.styleFrom(foregroundColor: muted),
            ),
          ),
          Align(alignment: Alignment.centerRight, child: TextButton(style: TextButton.styleFrom(foregroundColor: const Color(0xFF526B43)), onPressed: () => setState(() => _filterExpanded = false), child: const Text("Apply Filter"))),
          ],
        ],
      ),
    );
  }

  Widget _quickDateChip(String label) {
    final selected = _quickDateFilter == label;
    return InkWell(
      borderRadius: BorderRadius.circular(12),
      onTap: () => _selectQuickDate(label),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 10),
        decoration: BoxDecoration(
          color: selected ? const Color(0xFFFBE3E8) : Colors.white,
          border: Border.all(
            color: selected ? burgundy : border,
            width: selected ? 1.4 : 1,
          ),
          borderRadius: BorderRadius.circular(12),
        ),
        child: Text(label, style: _font.copyWith(
          color: selected ? burgundy : Colors.black,
          fontSize: 12,
          fontWeight: FontWeight.w700,
        )),
      ),
    );
  }

  Widget _datePickerField(String label, DateTime? date, bool isFrom) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label, style: _font.copyWith(
          color: Colors.black87,
          fontSize: 11,
          fontWeight: FontWeight.w800,
        )),
        const SizedBox(height: 6),
        InkWell(
          borderRadius: BorderRadius.circular(12),
          onTap: () => _pickDate(isFrom: isFrom),
          child: Container(
            height: 48,
            padding: const EdgeInsets.symmetric(horizontal: 10),
            decoration: BoxDecoration(
              color: Colors.white,
              border: Border.all(color: border),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Row(
              children: [
                Expanded(
                  child: Text(_dateLabel(date), style: _font.copyWith(
                    color: date == null ? muted : navy,
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                  )),
                ),
                const Icon(Icons.calendar_month_outlined,
                  size: 18, color: Colors.black87),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _dateDropdown<T>({
    required String label,
    required T? value,
    required String hint,
    required List<T> items,
    required String Function(T) itemLabel,
    required ValueChanged<T?> onChanged,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label, style: _font.copyWith(
          color: Colors.black87,
          fontSize: 11,
          fontWeight: FontWeight.w800,
        )),
        const SizedBox(height: 6),
        DropdownButtonFormField<T>(
          initialValue: value,
          isExpanded: true,
          hint: Text(hint, style: _font.copyWith(
            color: Colors.black87, fontSize: 12,
          )),
          style: _font.copyWith(
            color: navy, fontSize: 12, fontWeight: FontWeight.w600,
          ),
          decoration: InputDecoration(
            contentPadding: const EdgeInsets.symmetric(horizontal: 10, vertical: 12),
            filled: true,
            fillColor: Colors.white,
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(12),
              borderSide: BorderSide(color: border),
            ),
            enabledBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(12),
              borderSide: BorderSide(color: border),
            ),
          ),
          items: items.map((item) => DropdownMenuItem<T>(
            value: item,
            child: Text(itemLabel(item), overflow: TextOverflow.ellipsis),
          )).toList(),
          onChanged: onChanged,
        ),
      ],
    );
  }

  Widget _summaryCard(String label, String value, Color valueColor) {
    final isOutstanding = label == 'TOTAL OUTSTANDING';
    final cardColor = isOutstanding
        ? AppColors.balance
        : const Color(0xFFE8F0E4);
    final labelColor = isOutstanding
        ? const Color(0xFF704718)
        : const Color(0xFF526B43);

    return Container(
      width: double.infinity,
      padding: EdgeInsets.fromLTRB(
        MediaQuery.sizeOf(context).width < 360 ? 11 : 15,
        14,
        9,
        13,
      ),
      decoration: BoxDecoration(
        color: cardColor,
        border: Border.all(
          color: isOutstanding
              ? const Color(0xFFEBD8B5)
              : const Color(0xFFD1DFC9),
        ),
        borderRadius: BorderRadius.circular(18),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: _font.copyWith(
              color: labelColor,
              fontSize: 11,
              fontWeight: FontWeight.w800,
              letterSpacing: .45,
            ),
          ),
          const SizedBox(height: 4),
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Text(
              value,
              style: _font.copyWith(
                color: labelColor,
                fontSize: 22,
                fontWeight: FontWeight.w800,
              ),
            ),
          ),
        ],
      ),
    );
  }

  // ignore: unused_element
  Widget _filterChip(String label) {
    final selected = _filter == label;
    return InkWell(
      borderRadius: BorderRadius.circular(30),
      onTap: () => setState(() => _filter = label),
      child: Container(
        padding: EdgeInsets.symmetric(
          horizontal: MediaQuery.sizeOf(context).width < 360 ? 14 : 18,
          vertical: 11,
        ),
        decoration: BoxDecoration(
          color: selected ? burgundy : Colors.white,
          border: Border.all(color: selected ? burgundy : border),
          borderRadius: BorderRadius.circular(30),
        ),
        child: Text(label, style: _font.copyWith(
          color: selected ? Colors.white : navy,
          fontSize: 13, fontWeight: FontWeight.w600)),
      ),
    );
  }

  Widget _invoiceCard(InvoiceData invoice) {
    final statusStyle = _statusStyle(invoice.status);

    return LayoutBuilder(
      builder: (context, constraints) {
        final compact = constraints.maxWidth < 370;
        final small = constraints.maxWidth < 410;

        Widget amountLine() => RichText(
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          text: TextSpan(
            style: _font.copyWith(color: const Color(0xFF252B36), fontSize: 13),
            children: [
              const TextSpan(text: 'Amount : '),
              TextSpan(
                text: _money(invoice.amount),
                style: _font.copyWith(
                  color: navy,
                  fontSize: 13,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ],
          ),
        );

        Widget balanceLine() => RichText(
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          text: TextSpan(
            style: _font.copyWith(color: const Color(0xFF252B36), fontSize: 13),
            children: [
              const TextSpan(text: 'Balance due: '),
              TextSpan(
                text: _money(invoice.balance),
                style: _font.copyWith(
                  color: accent,
                  fontSize: 13,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ],
          ),
        );

        return Material(
          color: Colors.transparent,
          child: InkWell(
            borderRadius: BorderRadius.circular(18),
            onTap: () {
              Navigator.push(context, MaterialPageRoute(builder: (_) =>
                InvoiceDetailsScreen(invoice: invoice)));
            },
            child: Container(
              margin: const EdgeInsets.only(bottom: 12),
              padding: EdgeInsets.fromLTRB(
                compact ? 12 : 16, compact ? 13 : 15,
                compact ? 12 : 15, compact ? 12 : 14,
              ),
              decoration: BoxDecoration(
                color: Colors.white,
                border: Border.all(color: border),
                borderRadius: BorderRadius.circular(18),
              ),
              child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      alignment: Alignment.centerLeft,
                      child: Text(
                        invoice.number,
                        maxLines: 1,
                        softWrap: false,
                        style: _font.copyWith(
                          color: const Color(0xFF1565C0),
                          decoration: TextDecoration.underline,
                          decorationColor: const Color(0xFF1565C0),
                          decorationThickness: 1.3,
                          fontSize: 14,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 7),
                  Container(
                    padding: EdgeInsets.symmetric(
                      horizontal: compact ? 9 : 12, vertical: 5),
                    decoration: BoxDecoration(
                      color: statusStyle.$1,
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: Text(
                      invoice.status,
                      style: _font.copyWith(
                        color: statusStyle.$2,
                        fontSize: 11,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Row(
                children: [
                  Expanded(
                    child: Text(
                      'Invoice date ${invoice.date}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: _font.copyWith(
                        color: Colors.black,
                        fontSize: 12,
                      ),
                    ),
                  ),
                  const SizedBox(width: 6),
                  Text(
                    'Due ${invoice.dueDate}',
                    maxLines: 1,
                    style: _font.copyWith(
                      color: Colors.black,
                      fontSize: 12,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              if (small) ...[
                Row(children: [Expanded(child: amountLine())]),
                const SizedBox(height: 4),
                Row(children: [Expanded(child: balanceLine())]),
              ] else
                Row(
                  children: [
                    Expanded(child: amountLine()),
                    const SizedBox(width: 8),
                    balanceLine(),
                  ],
                ),

              ],
            ),
          ),
        ),
      );
      },
    );
  }

  (Color, Color) _statusStyle(String status) {
    switch (status) {
      case 'Unpaid':
        return (const Color(0xFFFBE3E8), const Color(0xFFA10C38));
      case 'Partially paid':
        return (const Color(0xFFFFF3D6), const Color(0xFF8A5A00));
      case 'Overdue':
        return (const Color(0xFFA10C38), Colors.white);
      default:
        return (const Color(0xFFE3F4EA), AppColors.success);
    }
  }

  Widget _bottomNavigation() {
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
              _navItem(Icons.home_outlined, 'Home', false,
                _goHome),
              _navItem(Icons.shopping_cart_outlined, 'Order', false, () {
                Navigator.push(context,
                  MaterialPageRoute(builder: (_) => PlaceOrderScreen(
                    clientId: widget.customerId, onHomeTap: _goHome)));
              }),
              _navItem(Icons.description_outlined, 'Invoices', true, () {}),
              _navItem(Icons.sell_outlined, 'Offers', false, () {
                Navigator.push(context,
                  MaterialPageRoute(builder: (_) => MyOffersScreen(customerId: widget.customerId)));
              }),
              _navItem(Icons.support_agent_rounded, 'Support', false, () {
                Navigator.of(context).push(
                  MaterialPageRoute<void>(
                    builder: (_) => ContactSupportScreen(customerId: widget.customerId),
                  ),
                );
              }),
            ],
          ),
        ),
      ),
    );
  }

  void _goHome() {
    ClientDashboard.goHome(context, widget.customerId);
  }

  Widget _navItem(IconData icon, String label, bool selected, VoidCallback onTap) => AppNavItem(icon: icon, label: label, selected: selected, onTap: onTap);
}
