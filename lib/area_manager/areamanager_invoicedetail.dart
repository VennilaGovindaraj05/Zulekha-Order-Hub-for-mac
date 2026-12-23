



import 'package:zulekha_food_app_v2/common/app_colour.dart';
import 'package:zulekha_food_app_v2/common/app_font.dart';
import 'package:zulekha_food_app_v2/common/app_header.dart';
import 'package:zulekha_food_app_v2/common/app_refresh.dart';
import 'package:zulekha_food_app_v2/common/am_bottom_nav.dart';
// import 'package:zulekha_food_app_v2/services/invoice_pdf_service.dart';
import 'package:zulekha_food_app_v2/services/invoice_pdf_preview.dart';

import 'dart:io';
import 'dart:convert';
import 'package:http/http.dart' as http;
import '../services/token_storage.dart';

import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:zulekha_food_app_v2/area_manager/areamanager_invoice.dart';

class ManagerInvoiceDetailsScreen extends StatefulWidget {
  const ManagerInvoiceDetailsScreen({
    super.key,
    required this.invoice,
    this.dashboardSelectedTab = 1,
    this.onDashboardTabTap,
  });
  final InvoiceData invoice;
  final int dashboardSelectedTab;
  final ValueChanged<int>? onDashboardTabTap;

  @override
  State<ManagerInvoiceDetailsScreen> createState() =>
      _ManagerInvoiceDetailsScreenState();
}

class _ManagerInvoiceDetailsScreenState extends State<ManagerInvoiceDetailsScreen> {
  static const Color navy = AppColors.navy;
  static const Color burgundy = AppColors.primary;
  static const Color accent = AppColors.primary;
  static const Color blue = AppColors.paymentBlue;
  static const Color page = AppColors.background;
  static const Color border = Color(0xFFE1E4EC);
  static const Color muted = Color(0xFF697386);

  final _payerController = TextEditingController();
  final _referenceController = TextEditingController();
  final _amountController = TextEditingController();
  String _paymentMethod = 'Online';
  String _receivedBy = 'Priya Shah (Area Manager)';
  DateTime _paymentDate = DateTime.now();
  final ImagePicker _imagePicker = ImagePicker();
  final List<XFile> _invoicePhotos = [];
  bool _showUploadPhotoPage = false;

  InvoiceData get invoice => _loaded ?? widget.invoice;
  TextStyle get font => AppFonts.jakarta();
  String money(double value) => '£${value.toStringAsFixed(2)}';
  bool get isPaid => invoice.balance <= 0;

  String get _paymentStatus {
    final raw = invoice.status.trim().toLowerCase();
    if (raw == 'draft' || raw == 'cancelled' || raw == 'canceled' || raw == 'void') {
      return invoice.status;
    }
    if (isPaid) return 'Paid';
    final parts = invoice.dueDate.trim().split(RegExp(r'\s+'));
    if (parts.length == 3) {
      final day = int.tryParse(parts[0]);
      final year = int.tryParse(parts[2]);
      final month = const ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun',
        'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'].indexOf(parts[1]) + 1;
      if (day != null && year != null && month > 0) {
        final now = DateTime.now();
        if (DateTime(year, month, day).isBefore(DateTime(now.year, now.month, now.day))) {
          return 'Overdue';
        }
      }
    }
    if (raw == 'overdue') return 'Overdue';
    return (invoice.paidAmount ?? 0) > 0 ? 'Partially paid' : 'Unpaid';
  }


  InvoiceData? _loaded;
  bool _loading = true;
  bool _requestRunning = false;
  String? _error;
  double _discount = 0;

  @override
  void initState() {
    super.initState();
    _loadDetails();
  }

  double _number(dynamic value) {
    final result = double.tryParse(value.toString());
    if (result == null || !result.isFinite) {
      throw const FormatException('Invalid invoice amount');
    }
    return result;
  }

  String _date(dynamic value) {
    final date = DateTime.tryParse(value?.toString() ?? '');
    if (date == null) return '—';
    return '${date.day.toString().padLeft(2, '0')} ${_monthName(date.month)} ${date.year}';
  }

  Future<void> _loadDetails() async {
    if (!mounted || _requestRunning) return;
    _requestRunning = true;
    setState(() { _loading = _loaded == null; _error = null; });
    try {
      final id = widget.invoice.invoiceId;
      final customerId = widget.invoice.customerId;
      if (id == null || id <= 0 || customerId == null) {
        throw Exception('Missing invoice or customer ID.');
      }
      final token = await TokenStorage.getToken();
      if (token == null || token.trim().isEmpty) {
        throw Exception('Please login again.');
      }
      final response = await http.get(
        Uri.parse('https://backend.rockcliffegrouperp.co.uk/api/invoices/$id'),
        headers: {'Authorization': 'Bearer $token', 'Accept': 'application/json'},
      ).timeout(const Duration(seconds: 30));
      if (response.statusCode != 200) {
        throw Exception('Unable to load invoice (${response.statusCode}).');
      }
      final data = jsonDecode(response.body) as Map<String, dynamic>;
      final row = data['invoice'] as Map<String, dynamic>;
      if (row['id'].toString() != id.toString() ||
          row['client_id'].toString() != customerId) {
        throw Exception('Invoice/customer mismatch.');
      }
      final items = (data['items'] as List).map((raw) {
        final item = raw as Map<String, dynamic>;
        if (item['invoice_id'].toString() != id.toString()) {
          throw Exception('Invoice item mismatch.');
        }
        return InvoiceLineItem(
          name: item['product_name']?.toString() ?? '—',
          category: item['product_code']?.toString() ?? '',
          quantityLabel: _number(item['qty']).toString(),
          unitPrice: _number(item['unit_price']),
          total: _number(item['line_total']),
        );
      }).toList();
      final discount = _number(row['discount']);
      final result = InvoiceData(
        row['invoice_number'].toString(), _date(row['invoice_date']),
        _date(row['due_date']), _number(row['total']),
        _number(row['balance_due']), row['status'].toString(),
        invoiceId: id, customerId: customerId,
        customerName: row['customer_name']?.toString(),
        orderNumber: row['order_id']?.toString(),
        items: items, netAmount: _number(row['subtotal']),
        vatAmount: _number(row['tax_amount']),
        paidAmount: _number(row['amount_paid']),
        paymentDate: row['paid_on'] == null ? null : _date(row['paid_on']),
      );
      if (!mounted) return;
      setState(() { _loaded = result; _discount = discount; _loading = false; });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        if (_loaded == null) {
          _error = 'Unable to load invoice details. Please retry or login again.';
        }
      });
    } finally {
      _requestRunning = false;
    }
  }

  List<InvoiceLineItem> get displayItems => invoice.items;
  double get netAmount => invoice.netAmount!;
  double get vatAmount => invoice.vatAmount!;

  @override
  void dispose() {
    _payerController.dispose();
    _referenceController.dispose();
    _amountController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final status = _paymentStatus;
    final statusBg = status == 'Paid' ? const Color(0xFFE3F4E9)
        : status == 'Partially paid' ? const Color(0xFFFFEEDC)
        : status == 'Unpaid' || status == 'Overdue' ? const Color(0xFFFBE3E8)
        : const Color(0xFFECEFF3);
    final statusFg = status == 'Paid' ? const Color(0xFF1C783F)
        : status == 'Partially paid' ? const Color(0xFF8A5A00)
        : status == 'Unpaid' || status == 'Overdue' ? const Color(0xFFA10C38)
        : const Color(0xFF514C55);
    return Scaffold(
      backgroundColor: page,
      appBar: AppHeader(
        backgroundColor: burgundy,
        foregroundColor: Colors.white,
        elevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_rounded),
          onPressed: () {
            if (_showUploadPhotoPage) {
              setState(() => _showUploadPhotoPage = false);
            } else {
              Navigator.of(context).maybePop();
            }
          },
        ),
        actions: [
          if (!_showUploadPhotoPage)
            IconButton(
              tooltip: 'Print Invoice',
              icon: const Icon(Icons.print_outlined),
              onPressed: _loading || _error != null || _loaded == null
                  ? null
                  : () {
                      final id = invoice.invoiceId;
                      final customerId = invoice.customerId;
                      if (id == null || customerId == null) return;
                      Navigator.of(context).push(MaterialPageRoute(
                        builder: (_) => InvoicePdfPreview(
                          invoiceId: id,
                          customerId: customerId,
                          invoiceNumber: invoice.number,
                        ),
                      ));
                    },
            ),
        ],
        title: Text(
          _showUploadPhotoPage ? 'Invoice ${invoice.number}' : 'Invoice Details',
          style: font.copyWith(fontSize: 20, fontWeight: FontWeight.w800,
            color: Colors.white),
        ),
      ),
      body: _loading ? const Center(child: CircularProgressIndicator())
          : _error != null ? Center(child: Column(mainAxisSize: MainAxisSize.min, children: [
              Padding(padding: const EdgeInsets.all(20), child: Text(_error!, textAlign: TextAlign.center)),
              TextButton(onPressed: _loadDetails, child: const Text('Retry')),
            ]))
          : AppRefresh(
              color: accent,
              onRefresh: _loadDetails,
              child: ScrollConfiguration(
                behavior: ScrollConfiguration.of(context).copyWith(overscroll: false),
                child: ListView(
                  key: ValueKey(_showUploadPhotoPage),
                  physics: const AlwaysScrollableScrollPhysics(parent: ClampingScrollPhysics()),
                  padding: const EdgeInsets.fromLTRB(16, 10, 16, 28),
                  children: [
                    if (!_showUploadPhotoPage) ...[
                      _heroCard(statusBg, statusFg),
                      const SizedBox(height: 16),
                    ],
                    _actionPanel(),
                    const SizedBox(height: 16),
                    if (_showUploadPhotoPage)
                      _uploadPhotoSection()
                    else ...[
                      _invoiceCard(),
                      const SizedBox(height: 16),
                      _invoiceSummaryCard(),
                      const SizedBox(height: 16),
                      _paymentCard(),
                      if (invoice.paidAmount != null && invoice.paidAmount! > 0) ...[
                        const SizedBox(height: 16),
                        _previousPaymentCard(),
                      ],
                    ],
                  ],
                ),
              ),
            ),
      bottomNavigationBar: _invoiceDetailsBottomNavigation(),
    );
  }

  Widget _invoiceDetailsBottomNavigation() => AreaManagerBottomNav(currentIndex: widget.dashboardSelectedTab, onTap: widget.onDashboardTabTap);

  Widget _heroCard(Color statusBg, Color statusFg) => Container(
    padding: const EdgeInsets.all(18),
    decoration: BoxDecoration(color: navy, borderRadius: BorderRadius.circular(22)),
    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Row(children: [
        Container(width: 44, height: 44,
          decoration: BoxDecoration(color: Colors.white.withValues(alpha: .13),
            borderRadius: BorderRadius.circular(12)),
          child: const Icon(Icons.receipt_long_rounded, color: Colors.white, size: 27)),
        const SizedBox(width: 12),
        Expanded(child: _heroInfo('INVOICE NUMBER', invoice.number)),
      ]),
      const SizedBox(height: 14),
      Row(children: [
        Expanded(child: Text(invoice.customerName ?? 'Client', style: font.copyWith(
          color: Colors.white, fontSize: 18, fontWeight: FontWeight.w800))),
        const SizedBox(width: 8),
        Container(padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
          decoration: BoxDecoration(color: statusBg, borderRadius: BorderRadius.circular(10)),
          child: Text(_paymentStatus, style: font.copyWith(color: statusFg,
            fontSize: 11, fontWeight: FontWeight.w800))),
      ]),
      const Divider(color: Colors.white24, height: 24),
      Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Expanded(child: _heroInfo('ORDER ID', invoice.orderNumber ?? '—')),
        const SizedBox(width: 12),
        Expanded(child: _heroInfo('INVOICE DATE', invoice.date)),
      ]),
      const SizedBox(height: 12),
      _heroInfo('DUE DATE', invoice.dueDate),
    ]),
  );

  Widget _heroInfo(String label, String value) => Column(
    crossAxisAlignment: CrossAxisAlignment.start, children: [
      Text(label, style: font.copyWith(color: const Color(0xFFCCD5E5),
        fontSize: 11, fontWeight: FontWeight.w700)),
      const SizedBox(height: 4),
      Text(value, style: font.copyWith(color: Colors.white,
        fontSize: 13, fontWeight: FontWeight.w800)),
    ]);

  Widget _actionPanel() => Container(
    padding: const EdgeInsets.all(12),
    decoration: BoxDecoration(color: Colors.white, border: Border.all(color: border),
      borderRadius: BorderRadius.circular(28)),
    child: Wrap(spacing: 4, runSpacing: 8, children: [
      _action(Icons.request_quote_rounded, 'Invoice & Payment', !_showUploadPhotoPage, () {
        if (_showUploadPhotoPage) {
          setState(() => _showUploadPhotoPage = false);
        } else {
          _scrollToInvoice();
        }
      }),
      _action(Icons.camera_alt_outlined, 'Upload Photo', _showUploadPhotoPage, _openUploadPhotoPage),
    ]),
  );


  void _openUploadPhotoPage() {
    setState(() => _showUploadPhotoPage = true);
  }

  Future<void> _pickInvoicePhoto(ImageSource source) async {
    final remaining = 8 - _invoicePhotos.length;
    if (remaining <= 0) {
      _message('Maximum 8 photos allowed for this invoice.');
      return;
    }
    try {
      if (source == ImageSource.camera) {
        final photo = await _imagePicker.pickImage(
          source: ImageSource.camera, imageQuality: 85, maxWidth: 1800);
        if (photo != null && mounted) {
          setState(() => _invoicePhotos.add(photo));
        }
      } else {
        final photos = await _imagePicker.pickMultiImage(
          imageQuality: 85, maxWidth: 1800, limit: remaining);
        if (photos.isNotEmpty && mounted) {
          setState(() => _invoicePhotos.addAll(photos.take(remaining)));
        }
      }
    } catch (e) {
      _message('Unable to select photo. Please check gallery/camera permissions.');
    }
  }

  Widget _uploadPhotoSection() => Column(
    children: [
      Container(
        width: double.infinity,
        padding: const EdgeInsets.all(20),
        decoration: BoxDecoration(color: Colors.white,
          border: Border.all(color: border), borderRadius: BorderRadius.circular(26)),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            const Icon(Icons.camera_alt_rounded, color: accent, size: 24),
            const SizedBox(width: 12),
            Text('Upload photo', style: font.copyWith(
              color: navy, fontSize: 15, fontWeight: FontWeight.w900)),
          ]),
          const SizedBox(height: 18),
          Text('Add photos to invoice ${invoice.number}: delivery proof, damaged or wrong goods, payment slips. Your area manager can see photos you add.',
            style: font.copyWith(color: muted, fontSize: 13, height: 1.55)),
          const SizedBox(height: 18),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.fromLTRB(16, 24, 16, 20),
            decoration: BoxDecoration(color: const Color(0xFFF8F9FD),
              border: Border.all(color: border, width: 1.5),
              borderRadius: BorderRadius.circular(22)),
            child: Column(children: [
              Container(width: 92, height: 92,
                decoration: const BoxDecoration(color: accent, shape: BoxShape.circle),
                child: const Icon(Icons.cloud_upload_rounded, color: Colors.white, size: 48)),
              const SizedBox(height: 18),
              Text('Add invoice photos', style: font.copyWith(
                color: navy, fontSize: 16, fontWeight: FontWeight.w900)),
              const SizedBox(height: 8),
              Text('${8 - _invoicePhotos.length} more allowed on this invoice',
                textAlign: TextAlign.center,
                style: font.copyWith(color: muted, fontSize: 12.5)),
              const SizedBox(height: 22),
              SizedBox(width: 220, child: ElevatedButton.icon(
                onPressed: _invoicePhotos.length >= 8 ? null : () => _pickInvoicePhoto(ImageSource.camera),
                icon: const Icon(Icons.camera_alt_rounded),
                label: const Text('Take photo'),
                style: ElevatedButton.styleFrom(
                  backgroundColor: accent, foregroundColor: Colors.white,
                  padding: const EdgeInsets.symmetric(vertical: 16),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16))),
              )),
              const SizedBox(height: 12),
              SizedBox(width: 240, child: OutlinedButton.icon(
                onPressed: _invoicePhotos.length >= 8 ? null : () => _pickInvoicePhoto(ImageSource.gallery),
                icon: const Icon(Icons.photo_library_outlined),
                label: const Text('Choose from gallery'),
                style: OutlinedButton.styleFrom(
                  foregroundColor: navy, side: const BorderSide(color: border),
                  padding: const EdgeInsets.symmetric(vertical: 15),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16))),
              )),
            ]),
          ),
        ]),
      ),
      const SizedBox(height: 16),
      Container(
        width: double.infinity,
        padding: const EdgeInsets.all(20),
        decoration: BoxDecoration(color: Colors.white,
          border: Border.all(color: border), borderRadius: BorderRadius.circular(26)),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            const Icon(Icons.photo_library_rounded, color: accent, size: 24),
            const SizedBox(width: 12),
            Expanded(child: Text('Photos on this invoice', style: font.copyWith(
              color: navy, fontSize: 15, fontWeight: FontWeight.w900))),
            Container(padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
              decoration: BoxDecoration(color: const Color(0xFFE9EDF4),
                borderRadius: BorderRadius.circular(20)),
              child: Text('${_invoicePhotos.length}/8', style: font.copyWith(
                color: muted, fontSize: 12, fontWeight: FontWeight.w900))),
          ]),
          const SizedBox(height: 18),
          if (_invoicePhotos.isEmpty)
            Container(width: double.infinity, padding: const EdgeInsets.symmetric(vertical: 34),
              decoration: BoxDecoration(border: Border.all(color: border, width: 1.5),
                borderRadius: BorderRadius.circular(20)),
              child: Column(children: [
                const Icon(Icons.camera_alt_rounded, color: Color(0xFFADB6C5), size: 54),
                const SizedBox(height: 12),
                Text('No photos yet. Take or upload one above.',
                  textAlign: TextAlign.center,
                  style: font.copyWith(color: muted, fontSize: 12.5)),
              ]),
            )
          else
            Wrap(spacing: 10, runSpacing: 10, children: _invoicePhotos.asMap().entries.map((entry) {
              final index = entry.key;
              final photo = entry.value;
              return Stack(children: [
                ClipRRect(borderRadius: BorderRadius.circular(14),
                  child: Image.file(File(photo.path), width: 132, height: 132, fit: BoxFit.cover)),
                Positioned(right: 5, top: 5,
                  child: InkWell(
                    onTap: () => setState(() => _invoicePhotos.removeAt(index)),
                    child: Container(padding: const EdgeInsets.all(5),
                      decoration: const BoxDecoration(color: Colors.black54, shape: BoxShape.circle),
                      child: const Icon(Icons.close, color: Colors.white, size: 17))),
                ),
              ]);
            }).toList()),
        ]),
      ),
    ],
  );

  Widget _action(IconData icon, String label, bool selected, VoidCallback onTap) {
    return SizedBox(width: (MediaQuery.sizeOf(context).width - 64) / 2,
      child: InkWell(onTap: onTap, borderRadius: BorderRadius.circular(30),
        child: Container(padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 14),
          decoration: BoxDecoration(color: selected ? accent : const Color(0xFFE8F0E4),
            borderRadius: BorderRadius.circular(30)),
          child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
            Icon(icon, size: 18, color: selected ? Colors.white : const Color(0xFF526B43)),
            const SizedBox(width: 7),
            Flexible(child: Text(label, maxLines: 1, overflow: TextOverflow.ellipsis,
              style: font.copyWith(color: selected ? Colors.white : const Color(0xFF526B43),
                fontSize: 11.5, fontWeight: FontWeight.w800))),
          ]),
        )),
    );
  }

  final GlobalKey _invoiceKey = GlobalKey();
  void _scrollToInvoice() {
    final ctx = _invoiceKey.currentContext;
    if (ctx != null) Scrollable.ensureVisible(ctx, duration: const Duration(milliseconds: 350));
  }

  Widget _invoiceCard() => Container(
    key: _invoiceKey,
    padding: const EdgeInsets.all(16),
    decoration: BoxDecoration(color: Colors.white, border: Border.all(color: border),
      borderRadius: BorderRadius.circular(16)),
    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Text('Product Details', style: font.copyWith(color: navy,
        fontSize: 16, fontWeight: FontWeight.w800)),
      const SizedBox(height: 12),
      _itemsTable(),
    ]),
  );

  Widget _invoiceSummaryCard() => Container(
    padding: const EdgeInsets.all(16),
    decoration: BoxDecoration(color: Colors.white, border: Border.all(color: border),
      borderRadius: BorderRadius.circular(16)),
    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Text('Invoice Summary', style: font.copyWith(color: navy,
        fontSize: 16, fontWeight: FontWeight.w800)),
      const SizedBox(height: 14),
      _amountRow('Subtotal', money(netAmount)),
      if (_discount != 0) ...[const SizedBox(height: 12), _amountRow('Discount', money(_discount))],
      const SizedBox(height: 12),
      _amountRow('VAT', money(vatAmount)),
      const Divider(height: 24),
      _amountRow('Total Amount', money(invoice.amount)),
      const SizedBox(height: 12),
      _amountRow('Paid Amount', money(invoice.paidAmount ?? 0)),
      const SizedBox(height: 14),
      Container(padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(color: AppColors.balance,
          borderRadius: BorderRadius.circular(12)),
        child: Row(children: [
          Expanded(child: Text('Balance Due', style: font.copyWith(
            color: const Color(0xFF704718), fontSize: 13, fontWeight: FontWeight.w700))),
          Flexible(child: FittedBox(fit: BoxFit.scaleDown, child: Text(money(invoice.balance),
            style: font.copyWith(color: const Color(0xFF704718), fontSize: 22,
              fontWeight: FontWeight.w900)))),
        ])),
    ]),
  );

  Widget _itemsTable() => Container(
    decoration: BoxDecoration(border: Border.all(color: border), borderRadius: BorderRadius.circular(17)),
    clipBehavior: Clip.antiAlias,
    child: Column(children: [
      Container(color: const Color(0xFFF1F3F9), padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 15),
        child: Row(children: [
          Expanded(flex: 5, child: _tableHead('ITEM')),
          Expanded(flex: 2, child: _tableHead('QTY')),
          Expanded(flex: 2, child: _tableHead('PRICE', align: TextAlign.right)),
        ])),
      ...displayItems.map((item) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 16),
        decoration: const BoxDecoration(border: Border(top: BorderSide(color: border))),
        child: Row(children: [
          Expanded(flex: 5, child: Text(item.name, style: font.copyWith(
            color: Colors.black, fontSize: 11.5, fontWeight: FontWeight.w800))),
          Expanded(flex: 2, child: Text(item.quantityLabel, style: font.copyWith(
            color: Colors.black, fontSize: 12, fontWeight: FontWeight.w600))),
          Expanded(flex: 2, child: Text(money(item.total), textAlign: TextAlign.right,
            style: font.copyWith(color: Colors.black, fontSize: 12, fontWeight: FontWeight.w900))),
        ]),
      )),
    ]),
  );

  Widget _tableHead(String text, {TextAlign align = TextAlign.left}) => Text(text,
    textAlign: align, style: font.copyWith(color: const Color(0xFF7A8498),
      fontSize: 11, fontWeight: FontWeight.w900, letterSpacing: .5));

  Widget _amountRow(String label, String value) => Row(children: [
    Text(label, style: font.copyWith(color: Colors.black87, fontSize: 13, fontWeight: FontWeight.w600)),
    const Spacer(),
    Text(value, style: font.copyWith(color: Colors.black, fontSize: 13, fontWeight: FontWeight.w900)),
  ]);

  Widget _paymentCard() => Container(
    padding: const EdgeInsets.all(22),
    decoration: BoxDecoration(
      color: AppColors.paymentBlue,
      borderRadius: BorderRadius.circular(28),
    ),
    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Row(children: [
        const Icon(Icons.credit_card_rounded, color: Colors.white70, size: 23),
        const SizedBox(width: 10),
        Text('PAYMENT', style: font.copyWith(color: Colors.white,
          fontSize: 13, fontWeight: FontWeight.w900, letterSpacing: 1.2)),
      ]),
      const SizedBox(height: 20),
      if (!isPaid)
        Material(color: Colors.white, borderRadius: BorderRadius.circular(18),
          child: InkWell(onTap: _showPaymentDialog, borderRadius: BorderRadius.circular(18),
            child: Padding(padding: const EdgeInsets.symmetric(horizontal: 17, vertical: 19),
              child: Row(children: [
                const Icon(Icons.lock_rounded, color: AppColors.paymentBlue),
                const SizedBox(width: 12),
                Expanded(child: Text('Pay Now', style: font.copyWith(
                  color: AppColors.paymentBlue, fontSize: 13, fontWeight: FontWeight.w900))),
                const Icon(Icons.arrow_forward_rounded, color: AppColors.paymentBlue),
              ]))),
        )
      else
        Text('This invoice has been fully paid.', style: font.copyWith(color: Colors.white, fontSize: 13)),
      const SizedBox(height: 15),
      Row(children: [
        const Icon(Icons.shield_rounded, color: Colors.white70, size: 17),
        const SizedBox(width: 8),
        Expanded(child: Text('Payment options preview only. Payment submission is not available yet.',
          style: font.copyWith(color: Colors.white70, fontSize: 11.5))),
      ]),
    ]),
  );

  Widget _previousPaymentCard() => Container(
    padding: const EdgeInsets.all(18),
    decoration: BoxDecoration(color: Colors.white, border: Border.all(color: border),
      borderRadius: BorderRadius.circular(22)),
    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Text('PREVIOUS PAYMENT', style: font.copyWith(fontSize: 13, fontWeight: FontWeight.w900, letterSpacing: 1)),
      const SizedBox(height: 12),
      _amountRow('Paid amount', money(invoice.paidAmount ?? 0)),
      const SizedBox(height: 8),
      _amountRow('Payment date', invoice.paymentDate ?? '—'),
      const SizedBox(height: 8),
      _amountRow('Payment method', invoice.paymentMethod ?? '—'),
      const SizedBox(height: 8),
      _amountRow('Paid by', invoice.paidBy ?? '—'),
    ]),
  );


  // Online payment demo flow: choose Apple Pay or UK bank transfer.
  void _showOnlinePaymentOptions() {
    showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (dialogContext) => Dialog(
        insetPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 24),
        backgroundColor: Colors.transparent,
        child: Container(
          decoration: BoxDecoration(
            color: const Color(0xFFF8F8F2),
            borderRadius: BorderRadius.circular(22),
          ),
          clipBehavior: Clip.antiAlias,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                padding: const EdgeInsets.fromLTRB(20, 18, 12, 18),
                decoration: const BoxDecoration(
                  gradient: LinearGradient(
                    colors: [Color(0xFF071D1A), Color(0xFF102D27), Color(0xFF5B1D20)],
                  ),
                  border: Border(bottom: BorderSide(color: Color(0xFF35A66A), width: 3)),
                ),
                child: Row(children: [
                  const Icon(Icons.credit_card, color: Colors.white, size: 25),
                  const SizedBox(width: 14),
                  Expanded(child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('ONLINE PAYMENT', style: font.copyWith(
                        color: const Color(0xFFB9C9D0), fontSize: 11,
                        fontWeight: FontWeight.w800, letterSpacing: 1.2)),
                      Text('Choose how to pay', style: font.copyWith(
                        color: Colors.white, fontSize: 19, fontWeight: FontWeight.w900)),
                    ],
                  )),
                  IconButton(
                    onPressed: () => Navigator.pop(dialogContext),
                    icon: const Icon(Icons.close, color: Colors.white),
                  ),
                ]),
              ),
              Padding(
                padding: const EdgeInsets.all(18),
                child: Column(children: [
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 17),
                    decoration: BoxDecoration(
                      color: const Color(0xFFEAF0EF),
                      borderRadius: BorderRadius.circular(14),
                    ),
                    child: Row(children: [
                      Text('Amount', style: font.copyWith(
                        color: navy, fontWeight: FontWeight.w800, fontSize: 15)),
                      const Spacer(),
                      Text(money(invoice.balance), style: font.copyWith(
                        color: Colors.black, fontWeight: FontWeight.w900, fontSize: 23)),
                    ]),
                  ),
                  const SizedBox(height: 18),
                  Row(children: [
                    Expanded(child: _onlineChoice(
                      icon: Icons.apple, title: 'Apple Pay',
                      subtitle: 'Fast and secure',
                      onTap: () {
                        Navigator.pop(dialogContext);
                        _message('Apple Pay integration is pending. No payment was processed.');
                      },
                    )),
                    const SizedBox(width: 10),
                    Expanded(child: _onlineChoice(
                      icon: Icons.account_balance, title: 'Bank transfer',
                      subtitle: 'UK banks',
                      onTap: () {
                        Navigator.pop(dialogContext);
                        Future.delayed(const Duration(milliseconds: 180), () {
                          if (mounted) _showBankTransferDetails();
                        });
                      },
                    )),
                  ]),
                  const SizedBox(height: 16),
                  Row(children: [
                    const Icon(Icons.lock, size: 17, color: Color(0xFF73849A)),
                    const SizedBox(width: 8),
                    Expanded(child: Text(
                      'Payment options preview only. No payment will be processed.',
                      style: font.copyWith(color: muted, fontSize: 11.5),
                    )),
                  ]),
                  const SizedBox(height: 12),
                  Align(
                    alignment: Alignment.centerRight,
                    child: TextButton(
                      onPressed: () => Navigator.pop(dialogContext),
                      child: Text('Cancel', style: font.copyWith(
                        color: navy, fontWeight: FontWeight.w800)),
                    ),
                  ),
                ]),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _onlineChoice({
    required IconData icon,
    required String title,
    required String subtitle,
    required VoidCallback onTap,
  }) => InkWell(
    onTap: onTap,
    borderRadius: BorderRadius.circular(16),
    child: Container(
      padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 17),
      decoration: BoxDecoration(
        color: Colors.white,
        border: Border.all(color: const Color(0xFFD7D9D3)),
        borderRadius: BorderRadius.circular(16),
      ),
      child: Row(children: [
        Icon(icon, color: navy, size: 25),
        const SizedBox(width: 9),
        Expanded(child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(title, maxLines: 1, overflow: TextOverflow.ellipsis,
              style: font.copyWith(color: navy, fontWeight: FontWeight.w900, fontSize: 12)),
            Text(subtitle, maxLines: 1, overflow: TextOverflow.ellipsis,
              style: font.copyWith(color: muted, fontSize: 10)),
          ],
        )),
      ]),
    ),
  );

  void _showBankTransferDetails() {
    String selectedBank = '';
    String transferType = 'Faster Payments';
    final bankController = TextEditingController();
    final holderController = TextEditingController(text: _payerController.text.trim().isEmpty
        ? '' : _payerController.text.trim());
    final accountController = TextEditingController();
    final sortCodeController = TextEditingController();
    final transactionController = TextEditingController(text: _referenceController.text.trim());
    DateTime transferDate = _paymentDate;
    const banks = <String>[
      'Barclays', 'HSBC', 'Lloyds', 'NatWest', 'Santander',
      'Halifax', 'Nationwide', 'Monzo', 'Starling', 'TSB',
    ];

    showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (dialogContext) => StatefulBuilder(
        builder: (context, setBankState) {
          final width = MediaQuery.sizeOf(context).width;
          final compact = width < 620;
          final preview = Container(
            width: double.infinity,
            padding: const EdgeInsets.all(18),
            decoration: BoxDecoration(
              gradient: const LinearGradient(
                begin: Alignment.topLeft, end: Alignment.bottomRight,
                colors: [Color(0xFF68251D), Color(0xFF56204C)],
              ),
              borderRadius: BorderRadius.circular(20),
            ),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Row(children: [
                const Icon(Icons.credit_card, color: Color(0xFFFFD45A)),
                const Spacer(),
                Text('YOUR BANK', style: font.copyWith(
                  color: Colors.white, fontWeight: FontWeight.w900, fontSize: 11)),
              ]),
              const SizedBox(height: 20),
              Text('AMOUNT', style: font.copyWith(color: Colors.white70, fontSize: 10)),
              Text(money(invoice.balance), style: font.copyWith(
                color: Colors.white, fontSize: 27, fontWeight: FontWeight.w900)),
              const SizedBox(height: 12),
              Text('••••  ••••  ••••  ${accountController.text.isEmpty ? '••••' : accountController.text}',
                style: font.copyWith(color: Colors.white70, letterSpacing: 1.5)),
              const SizedBox(height: 15),
              _previewRow('Type', transferType),
              _previewRow('From', holderController.text.isEmpty ? '—' : holderController.text),
              _previewRow('Sort code', sortCodeController.text.isEmpty ? '—' : sortCodeController.text),
              _previewRow('Txn ID', transactionController.text.isEmpty ? '—' : transactionController.text),
              _previewRow('Date', '${transferDate.day.toString().padLeft(2, '0')} ${_monthName(transferDate.month)} ${transferDate.year}'),
              _previewRow('Invoice', invoice.number),
            ]),
          );

          return Dialog(
            insetPadding: const EdgeInsets.symmetric(horizontal: 10, vertical: 18),
            backgroundColor: Colors.transparent,
            child: Container(
              constraints: BoxConstraints(maxHeight: MediaQuery.sizeOf(context).height * .92),
              decoration: BoxDecoration(color: const Color(0xFFF8F8F2),
                borderRadius: BorderRadius.circular(22)),
              clipBehavior: Clip.antiAlias,
              child: Column(children: [
                Container(
                  padding: const EdgeInsets.fromLTRB(18, 14, 10, 14),
                  decoration: const BoxDecoration(
                    gradient: LinearGradient(colors: [Color(0xFF071D1A), Color(0xFF102D27), Color(0xFF5B1D20)]),
                    border: Border(bottom: BorderSide(color: Color(0xFF35A66A), width: 3)),
                  ),
                  child: Row(children: [
                    const Icon(Icons.account_balance, color: Colors.white, size: 24),
                    const SizedBox(width: 12),
                    Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text('NET BANKING', style: font.copyWith(color: Colors.white70,
                        fontSize: 10, letterSpacing: 1.2, fontWeight: FontWeight.w800)),
                      Text('Bank transfer details', style: font.copyWith(
                        color: Colors.white, fontSize: 18, fontWeight: FontWeight.w900)),
                    ])),
                    IconButton(onPressed: () => Navigator.pop(dialogContext),
                      icon: const Icon(Icons.close, color: Colors.white)),
                  ]),
                ),
                Expanded(child: SingleChildScrollView(
                  padding: const EdgeInsets.all(16),
                  child: compact
                    ? Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        _bankTransferForm(banks, selectedBank, bankController, holderController,
                          accountController, sortCodeController, transactionController,
                          transferType, transferDate, () => setBankState(() {}),
                          (v) => setBankState(() { selectedBank = v; bankController.text = v; }),
                          (v) => setBankState(() => transferType = v),
                          (v) => setBankState(() => transferDate = v)),
                        const SizedBox(height: 18),
                        Text('LIVE PREVIEW', style: font.copyWith(color: navy,
                          fontWeight: FontWeight.w900, fontSize: 11)),
                        const SizedBox(height: 8),
                        preview,
                      ])
                    : Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Expanded(flex: 6, child: _bankTransferForm(banks, selectedBank,
                          bankController, holderController, accountController, sortCodeController,
                          transactionController, transferType, transferDate,
                          () => setBankState(() {}),
                          (v) => setBankState(() { selectedBank = v; bankController.text = v; }),
                          (v) => setBankState(() => transferType = v),
                          (v) => setBankState(() => transferDate = v))),
                        const SizedBox(width: 18),
                        Expanded(flex: 4, child: Column(crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text('LIVE PREVIEW', style: font.copyWith(color: navy,
                              fontWeight: FontWeight.w900, fontSize: 11)),
                            const SizedBox(height: 8), preview,
                          ])),
                      ]),
                )),
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 8, 16, 14),
                  child: Row(mainAxisAlignment: MainAxisAlignment.end, children: [
                    TextButton(onPressed: () => Navigator.pop(dialogContext),
                      child: Text('Cancel', style: font.copyWith(color: navy))),
                    const SizedBox(width: 8),
                    ElevatedButton.icon(
                      onPressed: null, // Payment API pending.
                      icon: const Icon(Icons.check, size: 18),
                      label: const Text('Save details'),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: const Color(0xFF269B5B),
                        foregroundColor: Colors.white,
                        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 13),
                      ),
                    ),
                  ]),
                ),
              ]),
            ),
          );
        },
      ),
    ).whenComplete(() {
      bankController.dispose();
      holderController.dispose();
      accountController.dispose();
      sortCodeController.dispose();
      transactionController.dispose();
    });
  }

  Widget _previewRow(String label, String value) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 5),
    child: Row(children: [
      Expanded(child: Text(label, style: font.copyWith(color: Colors.white70, fontSize: 11))),
      Flexible(child: Text(value, textAlign: TextAlign.right, overflow: TextOverflow.ellipsis,
        style: font.copyWith(color: Colors.white, fontWeight: FontWeight.w800, fontSize: 11))),
    ]),
  );

  String _monthName(int month) => const [
    'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun',
    'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec',
  ][month - 1];

  Widget _bankTransferForm(
    List<String> banks,
    String selectedBank,
    TextEditingController bankController,
    TextEditingController holderController,
    TextEditingController accountController,
    TextEditingController sortCodeController,
    TextEditingController transactionController,
    String transferType,
    DateTime transferDate,
    VoidCallback refreshPreview,
    ValueChanged<String> onBank,
    ValueChanged<String> onTransferType,
    ValueChanged<DateTime> onDate,
  ) {
    Widget field(String label, TextEditingController controller, {String? hint, bool required = false}) =>
      Padding(
        padding: const EdgeInsets.only(bottom: 13),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text('$label${required ? ' *' : ''}', style: font.copyWith(
            color: navy, fontSize: 12, fontWeight: FontWeight.w900)),
          const SizedBox(height: 6),
          TextField(
            controller: controller,
            onChanged: (_) => refreshPreview(),
            decoration: InputDecoration(
              hintText: hint,
              filled: true,
              fillColor: Colors.white,
              contentPadding: const EdgeInsets.symmetric(horizontal: 13, vertical: 13),
              border: OutlineInputBorder(borderRadius: BorderRadius.circular(13),
                borderSide: const BorderSide(color: border)),
              enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(13),
                borderSide: const BorderSide(color: border)),
            ),
            style: font.copyWith(color: navy, fontSize: 13),
          ),
        ]),
      );

    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Text('Amount  ${money(invoice.balance)}', style: font.copyWith(
        color: navy, fontWeight: FontWeight.w900, fontSize: 17)),
      const SizedBox(height: 16),
      Text('POPULAR UK BANKS', style: font.copyWith(
        color: muted, fontWeight: FontWeight.w900, fontSize: 11, letterSpacing: .8)),
      const SizedBox(height: 10),
      Wrap(spacing: 8, runSpacing: 10, children: banks.map((bank) {
        final selected = selectedBank == bank;
        return InkWell(
          onTap: () => onBank(bank),
          borderRadius: BorderRadius.circular(14),
          child: Container(
            width: 76, padding: const EdgeInsets.symmetric(vertical: 9, horizontal: 4),
            decoration: BoxDecoration(
              color: selected ? const Color(0xFFE7EDF9) : Colors.white,
              border: Border.all(color: selected ? blue : border, width: selected ? 2 : 1),
              borderRadius: BorderRadius.circular(14),
            ),
            child: Column(children: [
              CircleAvatar(radius: 16, backgroundColor: selected ? blue : navy,
                child: Text(bank.substring(0, 2).toUpperCase(),
                  style: font.copyWith(color: Colors.white, fontSize: 9, fontWeight: FontWeight.w900))),
              const SizedBox(height: 5),
              Text(bank, textAlign: TextAlign.center, maxLines: 1,
                style: font.copyWith(color: navy, fontSize: 9, fontWeight: FontWeight.w800)),
            ]),
          ),
        );
      }).toList()),
      const SizedBox(height: 18),
      Text('TRANSFER TYPE', style: font.copyWith(
        color: muted, fontWeight: FontWeight.w900, fontSize: 11, letterSpacing: .8)),
      const SizedBox(height: 8),
      Wrap(spacing: 6, children: ['Faster Payments', 'BACS', 'CHAPS', 'Other'].map((type) {
        final selected = transferType == type;
        return ChoiceChip(
          label: Text(type, style: font.copyWith(fontSize: 10,
            color: selected ? Colors.white : navy, fontWeight: FontWeight.w800)),
          selected: selected,
          selectedColor: burgundy,
          backgroundColor: Colors.white,
          onSelected: (_) => onTransferType(type),
        );
      }).toList()),
      const SizedBox(height: 18),
      Text('BANK DETAILS', style: font.copyWith(
        color: muted, fontWeight: FontWeight.w900, fontSize: 11, letterSpacing: .8)),
      const SizedBox(height: 10),
      field('Bank name', bankController, hint: 'Pick above or type a bank name', required: true),
      field('Account holder name', holderController, hint: 'Account holder name'),
      Row(children: [
        Expanded(child: field('Account number (last 4 only)', accountController, hint: 'Last 4 digits')),
        const SizedBox(width: 10),
        Expanded(child: field('Sort code', sortCodeController, hint: 'e.g. 20-45-45')),
      ]),
      const SizedBox(height: 4),
      Text('TRANSACTION', style: font.copyWith(
        color: muted, fontWeight: FontWeight.w900, fontSize: 11, letterSpacing: .8)),
      const SizedBox(height: 10),
      field('Transaction ID / reference', transactionController, hint: 'Enter reference', required: true),
      InkWell(
        onTap: () async {
          final picked = await showDatePicker(
            context: context, initialDate: transferDate,
            firstDate: DateTime(2020), lastDate: DateTime(2035));
          if (picked != null) onDate(picked);
        },
        child: Container(
          width: double.infinity,
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(color: Colors.white, border: Border.all(color: border),
            borderRadius: BorderRadius.circular(13)),
          child: Row(children: [
            Text('Transfer date: ${transferDate.day.toString().padLeft(2, '0')}-${transferDate.month.toString().padLeft(2, '0')}-${transferDate.year}',
              style: font.copyWith(color: navy, fontWeight: FontWeight.w700)),
            const Spacer(), const Icon(Icons.calendar_month, color: blue),
          ]),
        ),
      ),
      const SizedBox(height: 8),
      Text('Only the last 4 digits of the account number should be stored in this demo.',
        style: font.copyWith(color: muted, fontSize: 10.5)),
    ]);
  }

  void _showPaymentDialog() {
    _amountController.text = invoice.balance.toStringAsFixed(2);
    final chequeNumberController = TextEditingController();
    final chequeBankController = TextEditingController();
    final chequeHolderController = TextEditingController(text: _payerController.text.trim());
    DateTime chequeDate = _paymentDate;
    XFile? chequePhoto;

    showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (dialogContext) => StatefulBuilder(
        builder: (context, setDialogState) {
          Future<void> pickChequePhoto(ImageSource source) async {
            try {
              final picked = await _imagePicker.pickImage(
                source: source, imageQuality: 85, maxWidth: 1800);
              if (picked != null) setDialogState(() => chequePhoto = picked);
            } catch (_) {
              _message('Unable to select cheque photo. Please check camera/gallery permissions.');
            }
          }

          final chequeInputDecoration = InputDecoration(
            filled: true,
            fillColor: Colors.white.withValues(alpha: .10),
            hintStyle: font.copyWith(color: Colors.white70, fontSize: 13),
            labelStyle: font.copyWith(color: Colors.white, fontSize: 13, fontWeight: FontWeight.w700),
            floatingLabelStyle: font.copyWith(color: Colors.white, fontSize: 13, fontWeight: FontWeight.w800),
            enabledBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(14),
              borderSide: const BorderSide(color: Colors.white24)),
            focusedBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(14),
              borderSide: const BorderSide(color: Colors.white, width: 1.4)),
            contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 15),
          );

          Widget chequeField(String label, TextEditingController controller,
              {String? hint, int? maxLength}) => Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: TextField(
              controller: controller,
              keyboardType: maxLength != null ? TextInputType.number : TextInputType.text,
              maxLength: maxLength,
              style: font.copyWith(color: Colors.white, fontSize: 13, fontWeight: FontWeight.w700),
              decoration: chequeInputDecoration.copyWith(
                labelText: label, hintText: hint, counterText: ''),
            ),
          );

          return Dialog(
            backgroundColor: Colors.transparent,
            insetPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 24),
            child: Container(
              constraints: BoxConstraints(maxHeight: MediaQuery.sizeOf(context).height * .9),
              padding: const EdgeInsets.all(18),
              decoration: BoxDecoration(
                gradient: const LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight,
                  colors: [AppColors.paymentBlue, Color(0xFF1B2E68)]),
                borderRadius: BorderRadius.circular(28)),
              child: SingleChildScrollView(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Row(children: [
                    const Icon(Icons.credit_card_rounded, color: Colors.white),
                    const SizedBox(width: 10),
                    Text('PAYMENT', style: font.copyWith(
                      color: Colors.white, fontSize: 15, fontWeight: FontWeight.w900)),
                    const Spacer(),
                    IconButton(onPressed: () => Navigator.pop(dialogContext),
                      icon: const Icon(Icons.close_rounded, color: Colors.white)),
                  ]),
                  Text('Amount due', style: font.copyWith(color: Colors.white70)),
                  Text(money(invoice.balance), style: font.copyWith(
                    color: Colors.white, fontSize: 34, fontWeight: FontWeight.w900)),
                  const SizedBox(height: 15),
                  _paymentField('AMOUNT TO PAY (£)', _amountController, keyboard: TextInputType.number),
                  const SizedBox(height: 12),
                  Text('PAYMENT RECEIVED BY', style: _fieldLabel),
                  const SizedBox(height: 7),
                  DropdownButtonFormField<String>(
                    initialValue: _receivedBy,
                    dropdownColor: navy,
                    style: font.copyWith(color: Colors.white, fontWeight: FontWeight.w700),
                    decoration: _fieldDecoration(),
                    items: ['Priya Shah (Area Manager)', 'Bilal (Area Manager)']
                      .map((v) => DropdownMenuItem(value: v, child: Text(v))).toList(),
                    onChanged: (v) => setDialogState(() => _receivedBy = v ?? _receivedBy)),
                  const SizedBox(height: 12),
                  _paymentField('EMAIL', TextEditingController(text: 'priya.shah@zulekha.co.uk'), readOnly: true),
                  const SizedBox(height: 16),
                  Text('CHOOSE PAYMENT METHOD', style: _fieldLabel),
                  const SizedBox(height: 8),
                  ...[
                    ('Online', 'Card / Apple Pay / Net banking', Icons.language_rounded),
                    ('Cheque', 'Enter cheque details', Icons.credit_card_rounded),
                    ('Cash', 'Paid in cash', Icons.payments_rounded),
                  ].map((method) => _methodTile(method.$1, method.$2, method.$3,
                    _paymentMethod == method.$1, () {
                      if (method.$1 == 'Online') {
                        setDialogState(() => _paymentMethod = 'Online');
                        Navigator.pop(dialogContext);
                        Future.delayed(const Duration(milliseconds: 180), () {
                          if (mounted) _showOnlinePaymentOptions();
                        });
                      } else {
                        setDialogState(() => _paymentMethod = method.$1);
                      }
                    })),
                  if (_paymentMethod == 'Cheque') ...[
                    const SizedBox(height: 14),
                    Container(
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        color: Colors.white.withValues(alpha: .07),
                        border: Border.all(color: Colors.white38),
                        borderRadius: BorderRadius.circular(16)),
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Text('CHEQUE DETAILS', style: font.copyWith(
                          color: Colors.white, fontSize: 14, fontWeight: FontWeight.w900)),
                        const SizedBox(height: 12),
                        chequeField('Cheque number (6 digits) *', chequeNumberController,
                          hint: 'Enter 6-digit cheque number', maxLength: 6),
                        chequeField('Bank name *', chequeBankController, hint: 'Enter bank name'),
                        chequeField('Account holder name *', chequeHolderController,
                          hint: 'Enter account holder name'),
                        Text('CHEQUE DATE *', style: _fieldLabel),
                        const SizedBox(height: 7),
                        InkWell(
                          onTap: () async {
                            final picked = await showDatePicker(
                              context: context, initialDate: chequeDate,
                              firstDate: DateTime(2020), lastDate: DateTime(2035));
                            if (picked != null) setDialogState(() => chequeDate = picked);
                          },
                          child: Container(
                            width: double.infinity, padding: const EdgeInsets.all(15),
                            decoration: _fieldBox,
                            child: Row(children: [
                              Text('${chequeDate.day.toString().padLeft(2, '0')}-${chequeDate.month.toString().padLeft(2, '0')}-${chequeDate.year}',
                                style: font.copyWith(color: Colors.white, fontWeight: FontWeight.w700)),
                              const Spacer(), const Icon(Icons.calendar_month_rounded, color: Colors.white),
                            ])),
                        ),
                        const SizedBox(height: 14),
                        Text('CHEQUE PHOTO *', style: _fieldLabel),
                        const SizedBox(height: 8),
                        Container(
                          width: double.infinity, padding: const EdgeInsets.all(14),
                          decoration: BoxDecoration(
                            color: Colors.white.withValues(alpha: .07),
                            border: Border.all(color: Colors.white38),
                            borderRadius: BorderRadius.circular(16)),
                          child: Column(children: [
                            if (chequePhoto != null)
                              ClipRRect(borderRadius: BorderRadius.circular(12),
                                child: Image.file(File(chequePhoto!.path), height: 130,
                                  width: double.infinity, fit: BoxFit.contain))
                            else ...[
                              const Icon(Icons.camera_alt_rounded, color: Colors.white, size: 34),
                              const SizedBox(height: 8),
                              Text('Upload a clear photo of the cheque',
                                textAlign: TextAlign.center,
                                style: font.copyWith(color: Colors.white, fontSize: 12)),
                            ],
                            const SizedBox(height: 10),
                            Wrap(spacing: 8, runSpacing: 8, children: [
                              OutlinedButton.icon(
                                onPressed: () => pickChequePhoto(ImageSource.camera),
                                icon: const Icon(Icons.camera_alt_rounded, size: 17),
                                label: const Text('Take photo'),
                                style: OutlinedButton.styleFrom(foregroundColor: Colors.white,
                                  side: const BorderSide(color: Colors.white70))),
                              OutlinedButton.icon(
                                onPressed: () => pickChequePhoto(ImageSource.gallery),
                                icon: const Icon(Icons.photo_library_outlined, size: 17),
                                label: const Text('Choose file'),
                                style: OutlinedButton.styleFrom(foregroundColor: Colors.white,
                                  side: const BorderSide(color: Colors.white70))),
                            ]),
                          ]),
                        ),
                      ]),
                    ),
                  ] else if (_paymentMethod == 'Cash') ...[
                    const SizedBox(height: 14),
                    _paymentField('PAID BY (NAME) *', _payerController),
                    const SizedBox(height: 12),
                    InkWell(onTap: () async {
                      final date = await showDatePicker(context: context, initialDate: _paymentDate,
                        firstDate: DateTime(2020), lastDate: DateTime(2035));
                      if (date != null) setDialogState(() => _paymentDate = date);
                    }, child: Container(width: double.infinity, padding: const EdgeInsets.all(16),
                      decoration: _fieldBox, child: Row(children: [
                        Text('${_paymentDate.day.toString().padLeft(2, '0')}-${_paymentDate.month.toString().padLeft(2, '0')}-${_paymentDate.year}',
                          style: font.copyWith(color: Colors.white, fontWeight: FontWeight.w700)),
                        const Spacer(), const Icon(Icons.calendar_month, color: Colors.white),
                    ]))),
                  ] else ...[
                    const SizedBox(height: 12),
                    _paymentField('PAYER NAME *', _payerController),
                    const SizedBox(height: 12),
                    _paymentField('TRANSACTION / REFERENCE ID *', _referenceController),
                    const SizedBox(height: 12),
                    InkWell(onTap: () async {
                      final date = await showDatePicker(context: context, initialDate: _paymentDate,
                        firstDate: DateTime(2020), lastDate: DateTime(2035));
                      if (date != null) setDialogState(() => _paymentDate = date);
                    }, child: Container(width: double.infinity, padding: const EdgeInsets.all(16),
                      decoration: _fieldBox, child: Row(children: [
                        Text('${_paymentDate.day.toString().padLeft(2, '0')}-${_paymentDate.month.toString().padLeft(2, '0')}-${_paymentDate.year}',
                          style: font.copyWith(color: Colors.white, fontWeight: FontWeight.w700)),
                        const Spacer(), const Icon(Icons.calendar_month, color: Colors.white),
                    ]))),
                  ],
                  const SizedBox(height: 18),
                  Row(children: [
                    OutlinedButton(onPressed: () => Navigator.pop(dialogContext),
                      style: OutlinedButton.styleFrom(foregroundColor: Colors.white,
                        side: const BorderSide(color: Colors.white54)),
                      child: const Text('Cancel')),
                    const SizedBox(width: 10),
                    Expanded(child: ElevatedButton(
                      onPressed: null, // Enable only after payment API integration.
                      style: ElevatedButton.styleFrom(backgroundColor: Colors.white,
                        foregroundColor: const Color(0xFF244C9B),
                        padding: const EdgeInsets.symmetric(vertical: 15)),
                      child: Text(_paymentMethod == 'Cheque' ? 'Submit cheque' : (_paymentMethod == 'Cash' ? 'Record cash ${money(invoice.balance)}' : 'Confirm ${money(invoice.balance)}'),
                        style: font.copyWith(fontWeight: FontWeight.w900)),
                    )),
                  ]),
                  const SizedBox(height: 10),
                  Text('Payment options preview only. Payment submission is not available yet.',
                    style: font.copyWith(color: Colors.white70, fontSize: 11)),
                ]),
              ),
            ),
          );
        },
      ),
    ).whenComplete(() {
      chequeNumberController.dispose();
      chequeBankController.dispose();
      chequeHolderController.dispose();
    });
  }

  TextStyle get _fieldLabel => font.copyWith(color: Colors.white70, fontSize: 11,
    fontWeight: FontWeight.w900, letterSpacing: .5);
  BoxDecoration get _fieldBox => BoxDecoration(color: Colors.white.withValues(alpha: .13),
    border: Border.all(color: Colors.white24), borderRadius: BorderRadius.circular(16));
  InputDecoration _fieldDecoration() => InputDecoration(
    filled: true, fillColor: Colors.white.withValues(alpha: .13),
    border: OutlineInputBorder(borderRadius: BorderRadius.circular(16), borderSide: BorderSide(color: Colors.white24)),
    enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(16), borderSide: BorderSide(color: Colors.white24)),
    contentPadding: const EdgeInsets.symmetric(horizontal: 15, vertical: 16));
  Widget _paymentField(String label, TextEditingController controller,
      {TextInputType? keyboard, bool readOnly = false}) => Column(
    crossAxisAlignment: CrossAxisAlignment.start, children: [
      Text(label, style: _fieldLabel),
      const SizedBox(height: 7),
      TextField(controller: controller, readOnly: readOnly, keyboardType: keyboard,
        style: font.copyWith(color: Colors.white, fontWeight: FontWeight.w700),
        decoration: _fieldDecoration()),
    ]);

  Widget _methodTile(String title, String subtitle, IconData icon, bool selected, VoidCallback tap) =>
    Padding(padding: const EdgeInsets.only(bottom: 9), child: InkWell(onTap: tap,
      borderRadius: BorderRadius.circular(17), child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
        decoration: BoxDecoration(color: Colors.white.withValues(alpha: .10),
          border: Border.all(color: selected ? Colors.white : Colors.white24, width: selected ? 2 : 1),
          borderRadius: BorderRadius.circular(17)),
        child: Row(children: [
          Icon(icon, color: Colors.white, size: 25), const SizedBox(width: 13),
          Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(title, style: font.copyWith(color: Colors.white, fontWeight: FontWeight.w900)),
            Text(subtitle, style: font.copyWith(color: Colors.white70, fontSize: 11.5)),
          ])),
          Icon(selected ? Icons.radio_button_checked : Icons.radio_button_off, color: Colors.white),
        ]),
      )));

  void _message(String value) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(value)));
  }
}
