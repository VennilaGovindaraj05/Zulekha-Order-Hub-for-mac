import 'package:zulekha_food_app_v2/common/app_colour.dart';
import 'package:zulekha_food_app_v2/common/app_font.dart';
import 'package:zulekha_food_app_v2/common/app_header.dart';
import 'package:zulekha_food_app_v2/common/app_sizes.dart';

import 'package:flutter/material.dart';
import 'package:zulekha_food_app_v2/services/am_account_statement_api.dart';


class CustomerAccountStatementScreen extends StatefulWidget {
  const CustomerAccountStatementScreen({
    super.key,
    this.storeName = 'Al-Noor Superstore',
    this.storeCode = 'ALN001',
    this.customerId,
  });

  final String storeName;
  final String storeCode;
  final int? customerId;

  @override
  State<CustomerAccountStatementScreen> createState() =>
      _CustomerAccountStatementScreenState();
}

class _CustomerAccountStatementScreenState
    extends State<CustomerAccountStatementScreen> {
  static const Color pink = Color(0xFFEA0050);
  static const Color navy = AppColors.navy;
  static const Color green = Color(0xFF176B43);
  static const Color page = AppColors.roseBackground;
  static const Color muted = Color(0xFF77727A);
  static const Color border = AppColors.border;

  List<_StatementInvoice> _invoices = [];
  bool _loading = true;
  String? _error;
  @override
  void initState() { super.initState(); _loadStatement(); }
  Future<void> _loadStatement() async {
    setState(() { _loading = true; _error = null; });
    try {
      final id = widget.customerId != null && widget.customerId! > 0 ? widget.customerId! : await AreaManagerAccountStatementApi.resolveClientId(widget.storeCode);
      final data = await AreaManagerAccountStatementApi.fetch(clientId: id);
      final rows = (data['invoices'] as List).map((i) => _StatementInvoice(
        number: '${i['invoice_number']}',
        date: AreaManagerAccountStatementApi.date(i['invoice_date']),
        dueDate: AreaManagerAccountStatementApi.date(i['due_date']),
        total: AreaManagerAccountStatementApi.amount(i['total_amount']),
        paid: AreaManagerAccountStatementApi.amount(i['paid_amount']),
      )).toList();
      if (!mounted) return;
      setState(() { _invoices = rows; _loading = false; });
    } catch (e) {
      if (!mounted) return;
      setState(() { _error = e.toString(); _loading = false; });
    }
  }

  TextStyle get _font => AppFonts.jakarta();
  String _money(double value) => '£${value.toStringAsFixed(2)}';
  double get _balanceDue =>
      _invoices.fold<double>(0.0, (sum, invoice) => sum + invoice.balance);
  double get _totalPaid =>
      _invoices.fold<double>(0.0, (sum, invoice) => sum + invoice.paid);
  int get _dueCount => _invoices.where((invoice) => invoice.balance > 0).length;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: page,
      appBar: AppHeader(
        backgroundColor: AppColors.header,
        foregroundColor: Colors.white,
        elevation: 0,
        toolbarHeight: AppSizes.header,
        leading: IconButton(
          onPressed: () => Navigator.pop(context),
          icon: const Icon(Icons.arrow_back_rounded),
        ),
        titleSpacing: 0,
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('CLIENT STATEMENT',
                style: _font.copyWith(
                    color: Colors.white70,
                    fontSize: 10,
                    fontWeight: FontWeight.w600)),
            Text('Customer Statement',
                style: _font.copyWith(
                    color: Colors.white,
                    fontSize: 18,
                    fontWeight: FontWeight.w800)),
            Text('${widget.storeName} · ${widget.storeCode}',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: _font.copyWith(color: Colors.white70, fontSize: 10.5)),
          ],
        ),
      ),
      body: _loading ? const Center(child: CircularProgressIndicator()) : _error != null ? Center(child: Column(mainAxisSize: MainAxisSize.min, children: [Text(_error!, textAlign: TextAlign.center), TextButton(onPressed: _loadStatement, child: const Text('Retry'))])) : SafeArea(
        top: false,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 20, 16, 28),
          children: [
            Row(
              children: [
                Expanded(
                  child: Text('Statement',
                      style: _font.copyWith(
                          color: navy,
                          fontSize: 20,
                          fontWeight: FontWeight.w800)),
                ),
                Text('All dates',
                    style: _font.copyWith(fontSize: 12, color: muted)),
              ],
            ),
            const SizedBox(height: 14),
            _summaryCard(),
            const SizedBox(height: 16),
            ..._invoices.map(_invoiceCard),
          ],
        ),
      ),
    );
  }

  Widget _summaryCard() => Container(
        padding: const EdgeInsets.fromLTRB(19, 18, 19, 18),
        decoration: BoxDecoration(
          color: navy,
          borderRadius: BorderRadius.circular(21),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('BALANCE DUE',
                style: _font.copyWith(
                    color: Colors.white70,
                    fontSize: 12,
                    fontWeight: FontWeight.w600)),
            const SizedBox(height: 2),
            Text(_money(_balanceDue),
                style: _font.copyWith(
                    color: Colors.white,
                    fontSize: 37,
                    height: 1.12,
                    fontWeight: FontWeight.w800)),
            Text('$_dueCount invoice${_dueCount == 1 ? '' : 's'} with balance due',
                style: _font.copyWith(color: Colors.white70, fontSize: 12)),
            const SizedBox(height: 9),
            Text('Total paid ${_money(_totalPaid)}',
                style: _font.copyWith(
                    color: Colors.white,
                    fontSize: 13,
                    fontWeight: FontWeight.w600)),
          ],
        ),
      );

  Widget _invoiceCard(_StatementInvoice invoice) {
    final isPaid = invoice.balance <= 0;
    return Container(
      margin: const EdgeInsets.only(bottom: 13),
      padding: const EdgeInsets.fromLTRB(15, 14, 15, 14),
      decoration: BoxDecoration(
        color: Colors.white,
        border: Border.all(color: border),
        borderRadius: BorderRadius.circular(18),
        boxShadow: const [
          BoxShadow(
              color: Color(0x08000000),
              blurRadius: 8,
              offset: Offset(0, 2)),
        ],
      ),
      child: Column(
        children: [
          Row(
            children: [
              Expanded(
                child: Text(invoice.number,
                    style: _font.copyWith(
                        color: pink,
                        fontSize: 15,
                        fontWeight: FontWeight.w800,
                        decoration: TextDecoration.underline)),
              ),
              _status(isPaid),
            ],
          ),
          const SizedBox(height: 9),
          Row(
            children: [
              Expanded(
                child: Text('${invoice.date} · Due ${invoice.dueDate}',
                    style: _font.copyWith(fontSize: 11.5, color: muted)),
              ),
              Text('Total ${_money(invoice.total)}',
                  style: _font.copyWith(fontSize: 11.5, color: muted)),
            ],
          ),
          const SizedBox(height: 5),
          Row(
            children: [
              Expanded(
                child: Text('Paid ${_money(invoice.paid)}',
                    style: _font.copyWith(
                        color: green,
                        fontSize: 12,
                        fontWeight: FontWeight.w600)),
              ),
              Text('Due ${_money(invoice.balance)}',
                  style: _font.copyWith(
                      color: isPaid ? green : pink,
                      fontSize: 12,
                      fontWeight: FontWeight.w700)),
            ],
          ),
          if (isPaid) ...[
            const SizedBox(height: 8),
            Align(
              alignment: Alignment.centerRight,
              child: Text('Fully paid',
                  style: _font.copyWith(
                      color: green,
                      fontSize: 11,
                      fontWeight: FontWeight.w600)),
            ),
          ] else ...[
            const SizedBox(height: 15),
            Align(
              alignment: Alignment.centerRight,
              child: ElevatedButton.icon(
                onPressed: () => _openPayment(invoice),
                icon: const Icon(Icons.credit_card_rounded, size: 17),
                label: Text('Pay now · ${_money(invoice.balance)}',
                    style: _font.copyWith(
                        fontSize: 12, fontWeight: FontWeight.w700)),
                style: ElevatedButton.styleFrom(
                  backgroundColor: pink,
                  foregroundColor: Colors.white,
                  elevation: 0,
                  padding:
                      const EdgeInsets.symmetric(horizontal: 15, vertical: 12),
                  shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12)),
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _status(bool paid) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
        decoration: BoxDecoration(
          color: paid ? const Color(0xFFE5F4EB) : const Color(0xFFFBE5EC),
          borderRadius: BorderRadius.circular(20),
        ),
        child: Text(paid ? 'Paid' : 'Due',
            style: _font.copyWith(
                color: paid ? green : pink,
                fontSize: 10.5,
                fontWeight: FontWeight.w700)),
      );

  Future<void> _openPayment(_StatementInvoice invoice) async {
    final result = await Navigator.push<_RecordedPayment>(
      context,
      MaterialPageRoute(
        builder: (_) => _StatementPaymentScreen(
          invoice: invoice,
          onConfirm: (amount, method, paidBy) =>
              _confirmPayment(invoice, amount, method, paidBy),
        ),
      ),
    );

    if (!mounted || result == null) return;
    setState(() {
      invoice.paid = (invoice.paid + result.amount).clamp(0, invoice.total).toDouble();
    });

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        backgroundColor: green,
        behavior: SnackBarBehavior.floating,
        content: Text('${invoice.number} paid successfully',
            style: _font.copyWith(
                color: Colors.white, fontWeight: FontWeight.w600)),
      ),
    );
  }

  Future<_RecordedPayment?> _confirmPayment(
    _StatementInvoice invoice,
    double amount,
    String method,
    String paidBy,
  ) {
    final remaining = (invoice.balance - amount).clamp(0, invoice.total).toDouble();
    return showDialog<_RecordedPayment>(
      context: context,
      barrierDismissible: false,
      builder: (dialogContext) => Dialog(
        backgroundColor: Colors.white,
        insetPadding: const EdgeInsets.symmetric(horizontal: 20),
        shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(24)),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(22, 22, 22, 20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('Confirm payment?',
                  style: _font.copyWith(
                      color: navy,
                      fontSize: 20,
                      fontWeight: FontWeight.w800)),
              const SizedBox(height: 9),
              Text('Please review the payment details before recording.',
                  style: _font.copyWith(
                      color: muted, fontSize: 12, height: 1.5)),
              const SizedBox(height: 18),
              _detail('Invoice', invoice.number),
              _detail('Amount', _money(amount)),
              _detail('Method', method),
              _detail('Paid by', paidBy),
              const Divider(height: 24, color: border),
              _detail('Remaining balance', _money(remaining), bold: true),
              const SizedBox(height: 18),
              Row(
                children: [
                  TextButton(
                    onPressed: () => Navigator.pop(dialogContext),
                    child: Text('Cancel',
                        style: _font.copyWith(
                            color: muted, fontWeight: FontWeight.w700)),
                  ),
                  const Spacer(),
                  ElevatedButton(
                    onPressed: () { ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Payment recording API is not connected yet.'))); Navigator.pop(dialogContext); },
                    style: ElevatedButton.styleFrom(
                      backgroundColor: green,
                      foregroundColor: Colors.white,
                      elevation: 0,
                      padding: const EdgeInsets.symmetric(
                          horizontal: 18, vertical: 13),
                      shape: const StadiumBorder(),
                    ),
                    child: Text('Confirm payment',
                        style: _font.copyWith(
                            fontSize: 12, fontWeight: FontWeight.w800)),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _detail(String label, String value, {bool bold = false}) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 5),
        child: Row(
          children: [
            Expanded(
                child: Text(label,
                    style: _font.copyWith(fontSize: 12, color: muted))),
            Text(value,
                style: _font.copyWith(
                    fontSize: 12,
                    color: navy,
                    fontWeight: bold ? FontWeight.w800 : FontWeight.w600)),
          ],
        ),
      );
}

class _StatementPaymentScreen extends StatefulWidget {
  const _StatementPaymentScreen({
    required this.invoice,
    required this.onConfirm,
  });

  final _StatementInvoice invoice;
  final Future<_RecordedPayment?> Function(
      double amount, String method, String paidBy) onConfirm;

  @override
  State<_StatementPaymentScreen> createState() =>
      _StatementPaymentScreenState();
}

class _StatementPaymentScreenState extends State<_StatementPaymentScreen> {
  static const Color pink = Color(0xFFEA0050);
  static const Color green = Color(0xFF176B43);
  static const Color navy = AppColors.navy;

  late final TextEditingController _amountController;
  final TextEditingController _paidByController =
      TextEditingController(text: 'Amir Hussain');
  String _method = 'Cash';

  TextStyle get _font => AppFonts.jakarta();

  @override
  void initState() {
    super.initState();
    _amountController =
        TextEditingController(text: widget.invoice.balance.toStringAsFixed(2));
  }

  @override
  void dispose() {
    _amountController.dispose();
    _paidByController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final due = widget.invoice.balance;
    return Scaffold(
      backgroundColor: AppColors.roseBackground,
      appBar: AppBar(
        backgroundColor: AppColors.roseBackground,
        foregroundColor: navy,
        elevation: 0,
        title: Text('Invoice payment · ${widget.invoice.number}',
            style: _font.copyWith(fontSize: 16, fontWeight: FontWeight.w800)),
      ),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 14, 16, 28),
          children: [
            TextButton.icon(
              onPressed: () => Navigator.pop(context),
              icon: const Icon(Icons.arrow_back, size: 17),
              label: Text('Back to invoice',
                  style: _font.copyWith(color: pink, fontSize: 13)),
              style: TextButton.styleFrom(
                  alignment: Alignment.centerLeft, padding: EdgeInsets.zero),
            ),
            const SizedBox(height: 14),
            Text('Invoice payment · ${widget.invoice.number}',
                style: _font.copyWith(
                    color: navy, fontSize: 20, fontWeight: FontWeight.w800)),
            const SizedBox(height: 8),
            RichText(
              text: TextSpan(
                style: _font.copyWith(color: navy, fontSize: 14),
                children: [
                  const TextSpan(text: 'Balance due '),
                  TextSpan(
                    text: '£${due.toStringAsFixed(2)}',
                    style: _font.copyWith(
                        color: pink, fontWeight: FontWeight.w800),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 20),
            _label('Amount paid (£)'),
            _input(_amountController,
                keyboard:
                    const TextInputType.numberWithOptions(decimal: true)),
            const SizedBox(height: 9),
            Align(
              alignment: Alignment.centerLeft,
              child: OutlinedButton(
                onPressed: () => setState(
                    () => _amountController.text = due.toStringAsFixed(2)),
                style: OutlinedButton.styleFrom(
                    foregroundColor: navy,
                    side: const BorderSide(color: Color(0xFFE7E0E4)),
                    shape: const StadiumBorder()),
                child: Text('Fill full balance',
                    style: _font.copyWith(fontSize: 11)),
              ),
            ),
            const SizedBox(height: 18),
            _label('Method'),
            const SizedBox(height: 9),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: ['Cash', 'Card', 'Cheque', 'Bank transfer', 'Apple Pay']
                  .map((item) {
                final selected = _method == item;
                return ChoiceChip(
                  label: Text(item,
                      style: _font.copyWith(
                          fontSize: 11,
                          color: selected ? Colors.white : navy,
                          fontWeight: FontWeight.w600)),
                  selected: selected,
                  onSelected: (_) => setState(() => _method = item),
                  selectedColor: pink,
                  backgroundColor: Colors.white,
                  side: BorderSide(
                      color: selected ? pink : const Color(0xFFE7E0E4)),
                  showCheckmark: false,
                );
              }).toList(),
            ),
            const SizedBox(height: 20),
            _label('Paid by'),
            _input(_paidByController),
            const SizedBox(height: 18),
            SizedBox(
              height: 54,
              child: ElevatedButton(
                onPressed: () async {
                  final amount =
                      double.tryParse(_amountController.text.trim());
                  if (amount == null || amount <= 0 || amount > due) {
                    _message(
                        'Enter an amount greater than zero and not more than the balance due.');
                    return;
                  }
                  final paidBy = _paidByController.text.trim();
                  if (paidBy.isEmpty) {
                    _message('Please enter who made the payment.');
                    return;
                  }
                 final result =
                 await widget.onConfirm(amount, _method, paidBy);

                    if (!context.mounted) return;

                    if (result != null) {
                    Navigator.pop(context, result);
                  }
                },
                style: ElevatedButton.styleFrom(
                  backgroundColor: green,
                  foregroundColor: Colors.white,
                  elevation: 0,
                  shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14)),
                ),
                child: Text('Confirm payment · ${_moneyLabel(due)}',
                    style: _font.copyWith(
                        fontSize: 14, fontWeight: FontWeight.w800)),
              ),
            ),
          ],
        ),
      ),
    );
  }

  String _moneyLabel(double amount) => '£${amount.toStringAsFixed(2)}';

  Widget _label(String text) => Padding(
        padding: const EdgeInsets.only(bottom: 8),
        child: Text(text,
            style: _font.copyWith(
                color: navy, fontSize: 13, fontWeight: FontWeight.w700)),
      );

  Widget _input(TextEditingController controller,
          {TextInputType? keyboard}) =>
      TextField(
        controller: controller,
        keyboardType: keyboard,
        style: _font.copyWith(fontSize: 15, color: navy),
        decoration: InputDecoration(
          filled: true,
          fillColor: Colors.white,
          contentPadding:
              const EdgeInsets.symmetric(horizontal: 16, vertical: 17),
          border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(15),
              borderSide: const BorderSide(color: Color(0xFFE7E0E4))),
          enabledBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(15),
              borderSide: const BorderSide(color: Color(0xFFE7E0E4))),
          focusedBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(15),
              borderSide: const BorderSide(color: pink, width: 1.4)),
        ),
      );

  void _message(String message) {
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(message)));
  }
}

class _StatementInvoice {
  _StatementInvoice({
    required this.number,
    required this.date,
    required this.dueDate,
    required this.total,
    required this.paid,
  });

  final String number;
  final String date;
  final String dueDate;
  final double total;
  double paid;

  double get balance => (total - paid).clamp(0, total).toDouble();
}

class _RecordedPayment {
  const _RecordedPayment(this.amount);
  final double amount;
}
