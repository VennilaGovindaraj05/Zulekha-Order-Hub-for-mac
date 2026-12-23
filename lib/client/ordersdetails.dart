import 'package:flutter/material.dart';
import 'package:zulekha_food_app_v2/common/app_colour.dart';
import 'package:zulekha_food_app_v2/common/app_font.dart';
import 'package:zulekha_food_app_v2/common/app_header.dart';
import 'package:zulekha_food_app_v2/common/app_loading.dart';
import 'package:zulekha_food_app_v2/common/app_formatters.dart';
import 'package:zulekha_food_app_v2/services/order_api_service.dart';

class OrderDetailsScreen extends StatefulWidget {
  const OrderDetailsScreen({super.key, this.orderId, this.numericOrderId,
    this.customerId, this.asPopup = false});
  final bool asPopup;
  final String? orderId;
  final int? numericOrderId;
  final int? customerId;

  @override
  State<OrderDetailsScreen> createState() => _OrderDetailsScreenState();
}

class _OrderDetailsScreenState extends State<OrderDetailsScreen> {
  late Future<Map<String, dynamic>> _details;
  TextStyle get font => AppFonts.jakarta(color: Colors.black, fontSize: 13, fontWeight: FontWeight.w600);

  @override
  void initState() {
    super.initState();
    _details = _load();
  }

  Future<Map<String, dynamic>> _load() async {
    final id = widget.numericOrderId;
    final customer = widget.customerId;
    if (id == null || customer == null) {
      throw StateError('Select an order from Order History');
    }
    return OrderApiService.getOrderDetails(orderId: id, customerId: customer);
  }

  String _text(dynamic value) {
    final text = value?.toString().trim() ?? '';
    return text.isEmpty ? '—' : text;
  }

  String _money(dynamic value) {
    final amount = double.tryParse('$value');
    return amount == null || !amount.isFinite ? '—' : AppFormatters.money(amount);
  }

  String _qty(dynamic value) {
    final quantity = double.tryParse('$value');
    if (quantity == null || !quantity.isFinite) return '—';
    return quantity == quantity.truncateToDouble()
        ? quantity.toStringAsFixed(0) : quantity.toString();
  }

  Widget _field(String label, String value) => Padding(
    padding: const EdgeInsets.only(bottom: 12),
    child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Expanded(child: Text(label, style: font)),
      const SizedBox(width: 12),
      Expanded(child: Text(value, textAlign: TextAlign.end,
        style: font.copyWith(fontWeight: FontWeight.w700))),
    ]),
  );

  Widget _cell(String text, int flex, {bool heading = false, bool right = false}) =>
    Expanded(flex: flex, child: Text(text,
      textAlign: right ? TextAlign.end : TextAlign.start,
      style: font.copyWith(fontSize: 11,
        fontWeight: heading ? FontWeight.w800 : FontWeight.w700)));

  Widget _line(Map line) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 8),
    child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Expanded(flex: 5, child: Column(crossAxisAlignment: CrossAxisAlignment.start,
        children: [Text(_text(line['product_name']), style: font.copyWith(
          fontSize: 12, fontWeight: FontWeight.w700)),
          Text(_text(line['product_code']), style: font.copyWith(fontSize: 11, fontWeight: FontWeight.w600))])),
      _cell(_qty(line['qty']), 2, right: true),
      _cell(_money(line['price']), 3, right: true),
      _cell(_money(line['line_total']), 3, right: true),
    ]),
  );

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: widget.asPopup ? Colors.white : AppColors.roseBackground,
    appBar: widget.asPopup ? null : AppHeader(
      title: const Text('ORDER DETAILS'),
      automaticallyImplyLeading: !widget.asPopup,
      actions: widget.asPopup ? [
        IconButton(
          tooltip: 'Close',
          onPressed: () => Navigator.of(context).pop(),
          icon: const Icon(Icons.close_rounded, color: Colors.white),
        ),
      ] : null,
    ),
    body: SafeArea(child: Column(children: [
      if (widget.asPopup) Padding(
        padding: const EdgeInsets.fromLTRB(16, 4, 4, 0),
        child: Row(children: [
          Expanded(child: Text('ORDER DETAILS', style: font.copyWith(fontSize: 16, fontWeight: FontWeight.w800))),
          IconButton(tooltip: 'Close', onPressed: () => Navigator.of(context).pop(),
            icon: const Icon(Icons.close_rounded)),
        ]),
      ),
      Expanded(child: FutureBuilder<Map<String, dynamic>>(
      future: _details,
      builder: (context, snapshot) {
        if (snapshot.connectionState != ConnectionState.done) {
          return const SingleChildScrollView(child: Padding(padding: EdgeInsets.all(16), child: Column(children: [
            AppSkeleton(width: double.infinity, height: 140),
            SizedBox(height: 16), AppSkeleton(width: double.infinity, height: 220),
          ])));
        }
        if (snapshot.hasError || !snapshot.hasData) {
          return Center(child: Padding(padding: const EdgeInsets.all(24),
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              Text('Unable to load order details', style: font),
              TextButton(onPressed: () => setState(() => _details = _load()),
                child: const Text('Retry')),
            ])));
        }
        final data = snapshot.data!;
        final order = data['order'] as Map;
        final lines = data['lines'] as List;
        return ScrollConfiguration(
          behavior: ScrollConfiguration.of(context).copyWith(overscroll: false),
          child: ListView(physics: const ClampingScrollPhysics(),
            padding: EdgeInsets.all(widget.asPopup ? 0 : 16), children: [
              Container(padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(color: Colors.white,
                  borderRadius: BorderRadius.circular(16),
                  border: widget.asPopup ? null : Border.all(color: AppColors.border)),
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: const Color(0xFFEAF0FF),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Text(_text(order['order_number']), style: font.copyWith(
                      color: const Color(0xFF315FC0),
                      fontSize: 17, fontWeight: FontWeight.w800)),
                  ),
                  const Divider(height: 28),
                  _field('Order date', _text(order['order_date'])),
                  _field('Order status', _text(order['status'])),
                  _field('Placed by', _text(order['placed_by_name'])),
                  const Divider(height: 24),
                  Text('PRODUCT DETAILS', style: font.copyWith(fontWeight: FontWeight.w800)),
                  const SizedBox(height: 12),
                  Container(color: const Color(0xFFDCE7FA),
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 12),
                    child: Row(children: [
                      _cell('ITEM', 5, heading: true),
                      _cell('QTY', 2, heading: true, right: true),
                      _cell('PRICE', 3, heading: true, right: true),
                      _cell('TOTAL', 3, heading: true, right: true),
                    ])),
                  if (lines.isEmpty) const Padding(padding: EdgeInsets.all(16),
                    child: Text('No product details available')),
                  for (final line in lines) ...[
                    _line(line as Map), const Divider(height: 1),
                  ],
                  const SizedBox(height: 16),
                  _field('Subtotal', _money(order['subtotal'])),
                  _field('Discount', _money(order['discount'])),
                  Container(padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(color: const Color(0xFFE8C98F),
                      borderRadius: BorderRadius.circular(12)),
                    child: Row(children: [
                      Expanded(child: Text('ORDER TOTAL', style: font.copyWith(
                        fontWeight: FontWeight.w800))),
                      Text(_money(order['total']), style: font.copyWith(
                        fontSize: 23, fontWeight: FontWeight.w800)),
                    ])),
                ])),
            ]),
        );
      },
      )),
    ])),
  );
}
