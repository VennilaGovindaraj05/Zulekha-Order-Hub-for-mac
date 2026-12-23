

import 'package:zulekha_food_app_v2/common/app_font.dart';
import 'package:zulekha_food_app_v2/common/app_sizes.dart';
import 'package:zulekha_food_app_v2/common/app_formatters.dart';
import 'package:zulekha_food_app_v2/common/app_bottom_nav.dart';
import 'package:zulekha_food_app_v2/common/app_refresh.dart';
import 'package:zulekha_food_app_v2/common/app_colour.dart';
import 'package:zulekha_food_app_v2/common/app_header.dart';



import 'package:zulekha_food_app_v2/client/client_dashboard.dart';
import 'package:zulekha_food_app_v2/client/place_order_screen.dart';
import 'package:zulekha_food_app_v2/client/client_invoice.dart';
import 'package:zulekha_food_app_v2/client/myoffere.dart';
import 'package:zulekha_food_app_v2/client/contact_support.dart';
import 'dart:convert';
import 'package:http/http.dart' as http;
import 'package:zulekha_food_app_v2/services/token_storage.dart';
import 'package:flutter/material.dart';
import 'package:zulekha_food_app_v2/client/invoice_payment.dart';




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
    this.customerAddress,
    this.customerEmail,
    this.customerPhone,
    this.customerCode,
    this.payments = const [],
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
    this.photoCount = 0,
  });

  final int? invoiceId;
  final String? customerAddress, customerEmail, customerPhone, customerCode;
  final List<Map<String, dynamic>> payments;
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
  final int photoCount;
}

class InvoiceDetailsScreen extends StatefulWidget {
  const InvoiceDetailsScreen({super.key, required this.invoice});

  final InvoiceData invoice;

  @override
  State<InvoiceDetailsScreen> createState() => _InvoiceDetailsScreenState();
}

class _InvoiceDetailsScreenState extends State<InvoiceDetailsScreen> {
  late InvoiceData invoice = widget.invoice;
  bool _loading = true;
  bool _fetching = false;
  bool _hasLoaded = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _loadDetails();
  }

  double _amount(dynamic v) {
    final n = double.tryParse('$v');
    if (n == null || !n.isFinite) throw const FormatException('Invalid invoice amount');
    return n;
  }

  String _date(dynamic v) {
    final date = DateTime.tryParse('$v');
    if (date == null) return '—';
    const months = ['Jan','Feb','Mar','Apr','May','Jun','Jul','Aug','Sep','Oct','Nov','Dec'];
    return '${date.day.toString().padLeft(2, '0')} ${months[date.month - 1]} ${date.year}';
  }

  String _detailsBase() {
    const test = String.fromEnvironment('PAYMENT_TEST_API_BASE');
    final uri = Uri.tryParse(test);
    if (uri != null && uri.scheme == 'https' && uri.host.isNotEmpty &&
        uri.host != 'backend.rockcliffegrouperp.co.uk' && uri.userInfo.isEmpty &&
        !uri.hasQuery && !uri.hasFragment) {
      return test.replaceFirst(RegExp(r'/+$'), '');
    }
    return 'https://backend.rockcliffegrouperp.co.uk/api';
  }

  Future<void> _loadDetails() async {
    if (_fetching || !mounted) return;
    _fetching = true;
    setState(() { _loading = !_hasLoaded; _error = null; });
    try {
      final id = widget.invoice.invoiceId;
      final customerId = int.tryParse(widget.invoice.customerId ?? '');
      if (id == null || id <= 0 || customerId == null || customerId <= 0) {
        throw StateError('Missing invoice or customer ID');
      }
      final token = await TokenStorage.getToken();
      if (token == null || token.isEmpty) throw StateError('Login required');
      final response = await http.get(
        Uri.parse('${_detailsBase()}/invoices/$id'),
        headers: {'Accept': 'application/json', 'Authorization': 'Bearer $token'},
      ).timeout(const Duration(seconds: 20));
      if (response.statusCode != 200) throw StateError('Invoice API failed: ${response.statusCode}');
      final body = jsonDecode(response.body);
      if (body is! Map || body['invoice'] is! Map || body['items'] is! List || body['payments'] is! List) {
        throw const FormatException('Invalid invoice details response');
      }
      final r = body['invoice'] as Map;
      if (int.tryParse('${r['id']}') != id || int.tryParse('${r['client_id']}') != customerId) {
        throw StateError('Invoice ownership mismatch');
      }
      final items = (body['items'] as List).map((item) {
        if (item is! Map || int.tryParse('${item['invoice_id']}') != id) throw const FormatException('Invalid invoice item');
        final qty = _amount(item['qty']);
        return InvoiceLineItem(name: '${item['product_name'] ?? ''}', category: '',
          quantityLabel: qty.toStringAsFixed(qty == qty.roundToDouble() ? 0 : 3),
          unitPrice: _amount(item['unit_price']), total: _amount(item['line_total']));
      }).toList();
      final payments = (body['payments'] as List).map((p) {
        if (p is! Map || (p['invoice_id'] != null && int.tryParse('${p['invoice_id']}') != id)) throw const FormatException('Invalid payment record');
        _amount(p['amount']);
        return Map<String, dynamic>.from(p);
      }).toList();
      final balance = _amount(r['balance_due']);
      final paid = _amount(r['amount_paid']);
      final raw = '${r['status'] ?? ''}';
      final due = DateTime.tryParse('${r['due_date']}');
      final now = DateTime.now();
      final today = DateTime(now.year, now.month, now.day);
      final status = raw.toLowerCase() == 'issued' ? (balance <= 0 ? 'Paid' : due != null && due.isBefore(today) ? 'Overdue' : paid > 0 ? 'Partially paid' : 'Unpaid') : raw.toLowerCase() == 'partially paid' ? 'Partially paid' : raw;
      final result = InvoiceData('${r['invoice_number']}', _date(r['invoice_date']), _date(r['due_date']), _amount(r['total']), balance, status,
        invoiceId: id, customerId: '$customerId', customerName: r['customer_name']?.toString(),
        customerAddress: r['customer_address']?.toString(), customerEmail: r['customer_email']?.toString(),
        customerPhone: r['customer_phone']?.toString(), customerCode: r['customer_code']?.toString(),
        items: items, payments: payments, netAmount: _amount(r['subtotal']) - _amount(r['discount']),
        vatAmount: _amount(r['tax_amount']), paidAmount: paid);
      if (mounted) setState(() { invoice = result; _hasLoaded = true; });
    } catch (e) {
      if (mounted) setState(() => _error = e is StateError ? e.message : 'Unable to load invoice details');
      debugPrint('Invoice details error: ${e.runtimeType}');
    } finally {
      _fetching = false;
      if (mounted) setState(() => _loading = false);
    }
  }

  int _selectedTab = 0;

  static const Color accent = AppColors.primary;
  static const Color navy = AppColors.navy;
  static const Color page = AppColors.background;
  static const Color muted = Colors.black;
  static const Color border = Color(0xFFE5E7EF);

  TextStyle get _font => AppFonts.jakarta(
    fontWeight: FontWeight.w500,
  );
  String _money(double value) => AppFormatters.money(value);

  (Color, Color) get _statusColors {
    switch (invoice.status) {
      case 'Unpaid':
        return (const Color(0xFFFBE3E8), const Color(0xFFA10C38));
      case 'Partially paid':
        return (const Color(0xFFFFF3D6), const Color(0xFF8A5A00));
      case 'Overdue':
        return (accent, Colors.white);
      default:
        return (const Color(0xFFE0F5E9), const Color(0xFF23764A));
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: page,
      appBar: AppHeader(
        backgroundColor: AppColors.primary,
        foregroundColor: Colors.white,
        elevation: 0,
        toolbarHeight: AppSizes.header,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_rounded, size: 29),
          onPressed: () => Navigator.pop(context),
        ),
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Invoice Details',
              style: _font.copyWith(fontSize: 19, fontWeight: FontWeight.w800)),
            Text(
              '${invoice.number}${invoice.customerName == null ? '' : ' · ${invoice.customerName}'}',
              maxLines: 1, overflow: TextOverflow.ellipsis,
              style: _font.copyWith(fontSize: 12.5, color: Colors.white),
            ),
          ],
        ),
      ),
      body: SafeArea(
        top: false,
        child: _loading ? const Center(child: CircularProgressIndicator()) : _error != null && !_hasLoaded ? Center(child: Column(mainAxisSize: MainAxisSize.min, children: [Text(_error!), TextButton(onPressed: _loadDetails, child: const Text('Retry'))])) : AppRefresh(
          color: accent,
          onRefresh: _loadDetails,
          child: ScrollConfiguration(
            behavior: ScrollConfiguration.of(context).copyWith(overscroll: false),
            child: _selectedTab == 0
                ? _invoiceAndPaymentTab(context)
                : _uploadPhotosTab(context),
          ),
        ),
      ),
      bottomNavigationBar: _bottomNavigation(),
    );
  }

  int? get _navigationCustomerId => int.tryParse(invoice.customerId ?? widget.invoice.customerId ?? '');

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
                Navigator.pushReplacement(context,
                  MaterialPageRoute(builder: (_) => PlaceOrderScreen(
                    clientId: _navigationCustomerId, onHomeTap: null)));
              }),
              _navItem(Icons.description_outlined, 'Invoices', true, () {
                Navigator.pushReplacement(context, MaterialPageRoute(
                  builder: (_) => ClientInvoicesScreen(customerId: _navigationCustomerId)));
              }),
              _navItem(Icons.sell_outlined, 'Offers', false, () {
                Navigator.pushReplacement(context,
                  MaterialPageRoute(builder: (_) => MyOffersScreen(customerId: _navigationCustomerId)));
              }),
              _navItem(Icons.support_agent_rounded, 'Support', false, () {
                Navigator.of(context).pushReplacement(
                  MaterialPageRoute<void>(
                    builder: (_) => ContactSupportScreen(customerId: _navigationCustomerId),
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
    ClientDashboard.goHome(context, _navigationCustomerId);
  }

  Widget _navItem(IconData icon, String label, bool selected, VoidCallback onTap) => AppNavItem(icon: icon, label: label, selected: selected, onTap: () {
      if (_navigationCustomerId == null || _navigationCustomerId! <= 0) {
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Customer ID unavailable. Please sign in again.')));
        return;
      }
      onTap();
    });

  Widget _detailTabs() {
    return Container(
      margin: const EdgeInsets.only(bottom: 14),
      padding: const EdgeInsets.all(6),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: border),
      ),
      child: Row(
        children: [
          Expanded(child: _detailTabButton(
            title: 'Invoice & Payment',
            icon: Icons.receipt_long_rounded,
            selected: _selectedTab == 0,
            onTap: () => setState(() => _selectedTab = 0),
          )),
          const SizedBox(width: 5),
          Expanded(child: _detailTabButton(
            title: 'Upload Photo',
            icon: Icons.camera_alt_rounded,
            selected: _selectedTab == 1,
            onTap: () => setState(() => _selectedTab = 1),
          )),
        ],
      ),
    );
  }

  Widget _detailTabButton({
    required String title,
    required IconData icon,
    required bool selected,
    required VoidCallback onTap,
  }) {
    return Material(
      color: selected ? accent : const Color(0xFFE8F0E4),
      borderRadius: BorderRadius.circular(15),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(15),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 13),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(icon, size: 19, color: selected ? Colors.white : navy),
              const SizedBox(width: 7),
              Flexible(
                child: Text(
                  title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: _font.copyWith(
                    color: selected ? Colors.white : navy,
                    fontSize: 12.5,
                    fontWeight: FontWeight.w900,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _invoiceAndPaymentTab(BuildContext context) {
    final due = invoice.balance;
    final vat = invoice.vatAmount ?? (invoice.amount / 6);
    final net = invoice.netAmount ?? (invoice.amount - vat);
    final paid = invoice.paidAmount ?? (invoice.amount - due);
    return ListView(
      physics: const AlwaysScrollableScrollPhysics(parent: ClampingScrollPhysics()),
          padding: const EdgeInsets.fromLTRB(15, 16, 15, 26),
          children: [
            _detailTabs(),
            _invoiceInfoCard(),
            const SizedBox(height: 14),
            Container(
              padding: const EdgeInsets.fromLTRB(16, 17, 16, 17),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(22),
                border: Border.all(color: const Color(0xFFE5E7EF)),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Container(
                        width: 34, height: 34,
                        decoration: BoxDecoration(
                          color: const Color(0xFFF9EAF0),
                          borderRadius: BorderRadius.circular(11)),
                        child: const Icon(Icons.shopping_bag_outlined,
                          color: accent, size: 18),
                      ),
                      const SizedBox(width: 10),
                      Text('PRODUCT DETAILS', style: _font.copyWith(
                        color: navy, fontSize: 13,
                        fontWeight: FontWeight.w900, letterSpacing: .45)),
                    ],
                  ),
                  const SizedBox(height: 17),
                  _itemTableHeader(),
                  const Divider(color: border, thickness: 1, height: 14),
                  if (invoice.items.isEmpty)
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 22),
                      child: Center(
                        child: Text(
                          'Invoice item details have not been added yet.',
                          textAlign: TextAlign.center,
                          style: _font.copyWith(color: muted, fontSize: 12),
                        ),
                      ),
                    )
                  else
                    ...invoice.items.asMap().entries.map((entry) => Container(
                      padding: const EdgeInsets.symmetric(vertical: 10),
                      decoration: BoxDecoration(
                        border: entry.key == 0 ? null : const Border(
                          top: BorderSide(color: Color(0xFFF0E5E9))),
                      ),
                      child: _itemRow(
                        entry.value.name,
                        entry.value.quantityLabel,
                        _money(entry.value.unitPrice),
                        _money(entry.value.total),
                      ),
                    )),
                  const SizedBox(height: 4),
                ],
              ),
            ),
            const SizedBox(height: 17),
            _totalsSummaryCard(net, vat, due, paid),
            if (due > 0) ...[
              const SizedBox(height: 14),
              _paymentActionCard(context, due),
            ],
            const SizedBox(height: 14),
            _paymentRecordCard(),
            /* Temporarily hidden: Print invoice and Report a Mistake.
            const SizedBox(height: 16),
            Row(
              children: [
                Expanded(child: OutlinedButton.icon(
                  onPressed: () => ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(content: Text('Print invoice action can be connected next.')),
                  ),
                  icon: const Icon(Icons.print_outlined),
                  label: const Text('Print invoice'),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: accent,
                    side: const BorderSide(color: accent),
                    minimumSize: const Size(0, 50),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(16)),
                  ),
                )),
                const SizedBox(width: 10),
                Expanded(child: OutlinedButton.icon(
                  onPressed: () => ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(content: Text('Report a mistake action can be connected next.')),
                  ),
                  icon: const Icon(Icons.warning_amber_rounded),
                  label: const Text('Report a Mistake'),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: accent,
                    side: const BorderSide(color: accent),
                    minimumSize: const Size(0, 50),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(16)),
                  ),
                )),
              ],
            ),
            */
          ],
        );
  }

  Widget _uploadPhotosTab(BuildContext context) {
    final remaining = (8 - invoice.photoCount).clamp(0, 8);
    return ListView(
      physics: const AlwaysScrollableScrollPhysics(parent: ClampingScrollPhysics()),
      padding: const EdgeInsets.fromLTRB(15, 10, 15, 26),
      children: [
        _detailTabs(),
        Container(
          padding: const EdgeInsets.fromLTRB(17, 18, 17, 18),
          decoration: _sectionCardDecoration(),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(children: [
                const Icon(Icons.camera_alt_rounded, color: accent, size: 25),
                const SizedBox(width: 12),
                Expanded(child: Text('Upload photo', style: _font.copyWith(
                  color: navy, fontSize: 19, fontWeight: FontWeight.w900))),
                _photoCountBadge(),
              ]),
              const SizedBox(height: 16),
              Text(
                'Add photos to invoice ${invoice.number}: delivery proof, damaged or wrong goods, payment slips. Your area manager can see photos you add.',
                style: _font.copyWith(color: const Color(0xFF172033), fontSize: 14, height: 1.5),
              ),
              const SizedBox(height: 17),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.fromLTRB(15, 23, 15, 21),
                decoration: BoxDecoration(
                  color: const Color(0xFFFAFAFD),
                  border: Border.all(color: border, width: 1.5),
                  borderRadius: BorderRadius.circular(21),
                ),
                child: Column(children: [
                  Container(
                    width: 84, height: 84,
                    decoration: const BoxDecoration(color: accent, shape: BoxShape.circle),
                    child: const Icon(Icons.cloud_upload_rounded, color: Colors.white, size: 42),
                  ),
                  const SizedBox(height: 18),
                  Text('Drag photos here', style: _font.copyWith(
                    color: navy, fontSize: 18, fontWeight: FontWeight.w900)),
                  const SizedBox(height: 8),
                  Text('JPG, PNG or WEBP · $remaining more allowed on this invoice',
                    textAlign: TextAlign.center,
                    style: _font.copyWith(color: Colors.black, fontSize: 12.5, height: 1.5)),
                  const SizedBox(height: 22),
                  SizedBox(
                    width: 210, height: 52,
                    child: ElevatedButton.icon(
                      onPressed: remaining == 0 ? null : () => _showPhotoMessage(context, 'Camera capture will be connected next.'),
                      icon: const Icon(Icons.camera_alt_rounded),
                      label: Text('Take photo', style: _font.copyWith(fontWeight: FontWeight.w800)),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: accent, foregroundColor: Colors.white,
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(15))),
                    ),
                  ),
                  const SizedBox(height: 12),
                  SizedBox(
                    width: 245, height: 52,
                    child: OutlinedButton.icon(
                      onPressed: remaining == 0 ? null : () => _showPhotoMessage(context, 'Gallery picker will be connected next.'),
                      icon: const Icon(Icons.photo_library_outlined),
                      label: Text('Choose from gallery', style: _font.copyWith(color: navy, fontWeight: FontWeight.w800)),
                      style: OutlinedButton.styleFrom(
                        foregroundColor: navy, side: const BorderSide(color: border, width: 1.5),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(15))),
                    ),
                  ),
                ]),
              ),
            ],
          ),
        ),
        const SizedBox(height: 16),
        Container(
          padding: const EdgeInsets.fromLTRB(17, 18, 17, 18),
          decoration: _sectionCardDecoration(),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(children: [
              const Icon(Icons.photo_library_rounded, color: accent, size: 23),
              const SizedBox(width: 10),
              Expanded(child: Text('Photos on this invoice', style: _font.copyWith(
                color: navy, fontSize: 16, fontWeight: FontWeight.w900))),
              _photoCountBadge(),
            ]),
            const SizedBox(height: 16),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(vertical: 32, horizontal: 14),
              decoration: BoxDecoration(
                color: const Color(0xFFFAFAFD),
                border: Border.all(color: border, width: 1.5),
                borderRadius: BorderRadius.circular(19)),
              child: Column(children: [
                const Icon(Icons.camera_alt_rounded, color: Color(0xFFADB7C7), size: 55),
                const SizedBox(height: 13),
                Text('No photos yet. Take or upload one above.',
                  textAlign: TextAlign.center,
                  style: _font.copyWith(color: Colors.black, fontSize: 12.5)),
              ]),
            ),
          ]),
        ),
      ],
    );
  }

  // ignore: unused_element
  Widget _clientDetailsTab() {
    return ListView(
      padding: const EdgeInsets.fromLTRB(15, 10, 15, 26),
      children: [
        Container(
          padding: const EdgeInsets.all(18),
          decoration: _sectionCardDecoration(),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(children: [
              const Icon(Icons.business_rounded, color: accent, size: 24),
              const SizedBox(width: 10),
              Text('CLIENT DETAILS', style: _font.copyWith(
                color: navy, fontSize: 16, fontWeight: FontWeight.w900)),
            ]),
            const SizedBox(height: 20),
            _clientInfoRow('Customer / Business Name', invoice.customerName ?? 'Not provided'),
            _clientInfoRow('Customer ID', invoice.customerId ?? 'Not provided'),
            _clientInfoRow('Customer Order Number', invoice.customerOrderNumber ?? invoice.orderNumber ?? 'Not provided'),
            _clientInfoRow('Invoice Number', invoice.number),
          ]),
        ),
      ],
    );
  }

  Widget _clientInfoRow(String label, String value) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 16),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(label.toUpperCase(), style: _font.copyWith(
          color: Colors.black, fontSize: 10.5, fontWeight: FontWeight.w800, letterSpacing: .4)),
        const SizedBox(height: 5),
        Text(value, style: _font.copyWith(color: navy, fontSize: 14, fontWeight: FontWeight.w700)),
      ]),
    );
  }

  Widget _photoCountBadge() => Container(
    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
    decoration: BoxDecoration(color: const Color(0xFFE9EDF4), borderRadius: BorderRadius.circular(20)),
    child: Text('${invoice.photoCount}/8', style: _font.copyWith(
      color: Colors.black, fontSize: 11.5, fontWeight: FontWeight.w900)),
  );

  BoxDecoration _sectionCardDecoration() => BoxDecoration(
    color: Colors.white,
    border: Border.all(color: const Color(0xFFE5E7EF)),
    borderRadius: BorderRadius.circular(22),
  );

  void _showPhotoMessage(BuildContext context, String message) {
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(message)));
  }

  Widget _invoiceInfoCard() {
    return Container(
      padding: const EdgeInsets.all(17),
      decoration: BoxDecoration(
        color: Colors.white,
        border: Border.all(color: const Color(0xFFE5E7EF)),
        borderRadius: BorderRadius.circular(22),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(children: [
            Expanded(child: Text('INVOICE NO', style: _font.copyWith(
              color: muted, fontSize: 11, fontWeight: FontWeight.w800))),
            _statusBadge(),
          ]),
          const SizedBox(height: 8),
          SizedBox(width: double.infinity, child: FittedBox(
            fit: BoxFit.scaleDown, alignment: Alignment.centerLeft,
            child: Text(invoice.number, style: _font.copyWith(
              color: accent, fontSize: 16, fontWeight: FontWeight.w800)),
          )),
          const SizedBox(height: 16),
          Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Expanded(child: _infoField('INVOICE / TAX DATE', invoice.date)),
            const SizedBox(width: 12),
            Expanded(child: _infoField('DUE DATE', invoice.dueDate, valueColor: accent)),
          ]),
          const Padding(padding: EdgeInsets.symmetric(vertical: 14),
            child: Divider(height: 1, color: Color(0xFFE5E7EF))),
          Text('CUSTOMER DETAILS', style: _font.copyWith(
            color: navy, fontSize: 13, fontWeight: FontWeight.w800)),
          const SizedBox(height: 12),
          _infoField('CUSTOMER NAME', invoice.customerName ?? '—',
            valueBold: true, valueColor: const Color(0xFF174A80)),
          if (invoice.customerCode?.trim().isNotEmpty == true) ...[
            const SizedBox(height: 12),
            _infoField('CUSTOMER CODE', invoice.customerCode!),
          ],
          if (invoice.customerAddress?.replaceAll(',', '').trim().isNotEmpty == true) ...[
            const SizedBox(height: 12),
            _infoField('ADDRESS', invoice.customerAddress!.split(',').map((v) => v.trim()).where((v) => v.isNotEmpty).join(', ')),
          ],
          if (invoice.customerEmail?.trim().isNotEmpty == true) ...[
            const SizedBox(height: 12),
            _infoField('EMAIL', invoice.customerEmail!),
          ],
          if (invoice.customerPhone?.trim().isNotEmpty == true) ...[
            const SizedBox(height: 12),
            _infoField('PHONE', invoice.customerPhone!),
          ],
          const SizedBox(height: 12),
          Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Expanded(child: _infoField('CUSTOMER ORDER NO.',
              (invoice.customerOrderNumber ?? invoice.orderNumber ?? '').trim().isEmpty
                ? '—' : (invoice.customerOrderNumber ?? invoice.orderNumber!))),
            const SizedBox(width: 12),
            Expanded(child: _infoField('CUSTOMER ID', invoice.customerId ?? '—')),
          ]),
        ],
      ),
    );
  }

  Widget _statusBadge() {
    final colors = _statusColors;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 7),
      decoration: BoxDecoration(
        color: colors.$1,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Text(invoice.status, style: _font.copyWith(
        color: colors.$2, fontSize: 11.5, fontWeight: FontWeight.w800)),
    );
  }

  Widget _infoField(String label, String value,
      {bool valueBold = false, Color valueColor = const Color(0xFF172033)}) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label, style: _font.copyWith(
          color: const Color(0xFF475569), fontSize: 12,
          fontWeight: FontWeight.w700, letterSpacing: .3)),
        const SizedBox(height: 3),
        Text(value, style: _font.copyWith(
          color: valueColor, fontSize: valueBold ? 19 : 14, height: 1.4,
          fontWeight: valueBold ? FontWeight.w700 : FontWeight.w500)),
      ],
    );
  }

  Widget _totalsSummaryCard(double net, double vat, double due, double paid) {
    return Container(
      padding: const EdgeInsets.all(17),
      decoration: BoxDecoration(
        color: Colors.white,
        border: Border.all(color: const Color(0xFFE5E7EF)),
        borderRadius: BorderRadius.circular(22),
      ),
      child: Column(
        children: [
          Row(
            children: [
              Container(
                width: 34, height: 34,
                decoration: BoxDecoration(
                  color: const Color(0xFFEAF1FF),
                  borderRadius: BorderRadius.circular(11)),
                child: const Icon(Icons.receipt_long_rounded,
                  color: Color(0xFF3156B4), size: 18),
              ),
              const SizedBox(width: 10),
              Text('INVOICE SUMMARY', style: _font.copyWith(
                color: navy, fontSize: 13,
                fontWeight: FontWeight.w900, letterSpacing: .45)),
            ],
          ),
          const SizedBox(height: 16),
          _totalLine('Total Net Amount', _money(net)),
          const SizedBox(height: 11),
          _totalLine('Total VAT Amount', _money(vat)),
          const SizedBox(height: 11),
          _totalLine('Invoice Total', _money(invoice.amount),
            valueColor: navy, bold: true),
          const SizedBox(height: 11),
          _totalLine('Amount Paid', '-${_money(invoice.paidAmount ?? paid)}',
            valueColor: const Color(0xFF087A4B)),
          const Padding(
            padding: EdgeInsets.symmetric(vertical: 13),
            child: Divider(height: 1, color: Color(0xFFE5E7EF)),
          ),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
            decoration: BoxDecoration(
              color: AppColors.balance,
              borderRadius: BorderRadius.circular(15),
              border: Border.all(color: const Color(0xFFEBD8B5)),
            ),
            child: Row(
              children: [
                Expanded(child: Text('BALANCE DUE', style: _font.copyWith(
                  color: const Color(0xFF704718), fontSize: 13, fontWeight: FontWeight.w900))),
                Text(_money(due), style: _font.copyWith(
                  color: const Color(0xFF704718), fontSize: 19, fontWeight: FontWeight.w900)),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _paymentActionCard(BuildContext context, double due) {
    return Container(
      padding: const EdgeInsets.fromLTRB(18, 19, 18, 18),
      decoration: BoxDecoration(
        color: AppColors.paymentBlue,
        borderRadius: BorderRadius.circular(23),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(children: [
            const Icon(Icons.credit_card_rounded,
              color: Color(0xFFDCE6FF), size: 22),
            const SizedBox(width: 10),
            Text('PAYMENT', style: _font.copyWith(
              color: Colors.white, fontSize: 15,
              fontWeight: FontWeight.w900, letterSpacing: .8)),
          ]),
          const SizedBox(height: 14),
          Text('Amount due', style: _font.copyWith(
            color: const Color(0xFFDCE6FF), fontSize: 13)),
          const SizedBox(height: 4),
          Text(_money(due), style: _font.copyWith(
            color: Colors.white, fontSize: 34,
            fontWeight: FontWeight.w900)),
          const SizedBox(height: 19),
          SizedBox(
            width: double.infinity,
            height: 52,
            child: ElevatedButton(
              onPressed: () async {
                FocusScope.of(context).unfocus();
                final recorded = await Navigator.of(context).push<bool>(
                  MaterialPageRoute<bool>(
                    fullscreenDialog: true,
                    builder: (_) => InvoicePaymentScreen(invoice: invoice, asPopup: true),
                  ),
                );
                if (recorded == true && mounted) await _loadDetails();
              },
              style: ElevatedButton.styleFrom(
                backgroundColor: Colors.white,
                foregroundColor: AppColors.paymentBlue,
                elevation: 0,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(15),
                ),
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  const Icon(Icons.lock_outline_rounded, size: 19),
                  const SizedBox(width: 9),
                  Text('Pay Now', style: _font.copyWith(
                    fontSize: 15, fontWeight: FontWeight.w900)),
                  const SizedBox(width: 8),
                  const Icon(Icons.arrow_forward_rounded, size: 19),
                ],
              ),
            ),
          ),
          const SizedBox(height: 12),
          Row(children: [
            const Icon(Icons.shield_rounded,
              color: Color(0xFFDCE6FF), size: 17),
            const SizedBox(width: 8),
            Expanded(child: Text(
              'Bank transfer recording is test-only. Online gateway pending.',
              style: _font.copyWith(
                color: const Color(0xFFDCE6FF), fontSize: 10.5,
                fontWeight: FontWeight.w600),
            )),
          ]),
        ],
      ),
    );
  }

  Widget _paymentRecordCard() {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: _sectionCardDecoration(),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text('INVOICE PAYMENT', style: _font.copyWith(color: navy, fontWeight: FontWeight.w900)),
        const SizedBox(height: 8),
        if (invoice.payments.isEmpty) const Text('No payment records returned'),
        for (final p in invoice.payments) ...[
          _totalLine('${_date(p['payment_date'])} · ${p['payment_method'] ?? 'Payment'}', _money(_amount(p['amount']))),
          if (p['payment_reference'] != null) Text('${p['payment_reference']}'),
          const Divider(),
        ],
      ]),
    );
  }


  Widget _itemTableHeader() {
    final style = _font.copyWith(
      color: Colors.black,
      fontSize: 11.5,
      fontWeight: FontWeight.w700,
      letterSpacing: .1,
    );

    return Container(
      color: const Color(0xFFF1F3F9),
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Row(
      children: [
        Expanded(flex: 48, child: Text('PRODUCT', style: style)),
        Expanded(flex: 13, child: Text('QTY', textAlign: TextAlign.center, style: style)),
        Expanded(flex: 19, child: Text('PRICE', textAlign: TextAlign.center, style: style)),
        Expanded(flex: 20, child: Text('TOTAL', textAlign: TextAlign.end, style: style)),
      ],
    ));
  }

  Widget _itemRow(String item, String qty, String price, String total) {
    final style = _font.copyWith(color: navy, fontSize: 13, height: 1.4);
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(flex: 48, child: Text(item, style: style)),
        Expanded(flex: 13, child: Text(qty, textAlign: TextAlign.center, style: style)),
        Expanded(flex: 19, child: FittedBox(
          fit: BoxFit.scaleDown,
          child: Text(price, style: style),
        )),
        Expanded(flex: 20, child: FittedBox(
          fit: BoxFit.scaleDown,
          alignment: Alignment.centerRight,
          child: Text(total, textAlign: TextAlign.end,
            style: style.copyWith(fontWeight: FontWeight.w900)),
        )),
      ],
    );
  }

  Widget _totalLine(String label, String value,
      {Color valueColor = navy, bool bold = false}) {
    return Row(
      children: [
        Expanded(child: Text(label, style: _font.copyWith(
          color: const Color(0xFF172033), fontSize: 14,
          fontWeight: bold ? FontWeight.w800 : FontWeight.w500))),
        Text(value, textAlign: TextAlign.end, style: _font.copyWith(
          color: valueColor, fontSize: 14,
          fontWeight: bold ? FontWeight.w900 : FontWeight.w500)),
      ],
    );
  }
}
