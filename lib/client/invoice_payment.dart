import 'package:zulekha_food_app_v2/common/app_sizes.dart';
import 'package:zulekha_food_app_v2/common/app_colour.dart';
import 'package:zulekha_food_app_v2/common/app_header.dart';
import 'package:zulekha_food_app_v2/common/app_font.dart';
import 'dart:convert';
import 'package:http/http.dart' as http;
import 'package:zulekha_food_app_v2/services/token_storage.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'package:zulekha_food_app_v2/client/client_invoice_detail.dart';

class InvoicePaymentScreen extends StatefulWidget {
  const InvoicePaymentScreen({
    super.key,
    required this.invoice,
    this.asPopup = false,
  });

  final InvoiceData invoice;
  final bool asPopup;

  @override
  State<InvoicePaymentScreen> createState() => _InvoicePaymentScreenState();
}

class _InvoicePaymentScreenState extends State<InvoicePaymentScreen> {
  static const Color blue = Color(0xFF245BA7);
  static const Color deepBlue = Color(0xFF12366B);
  static const Color paleText = Color(0xFFDCE6FF);

  final _amountController = TextEditingController();
  final _payerController = TextEditingController();
  final _referenceController = TextEditingController();

  static const _base = String.fromEnvironment('PAYMENT_TEST_API_BASE');
  bool _saving = false;
  bool _attempted = false;
  bool get _testEnabled {
    final uri = Uri.tryParse(_base);
    return uri != null && uri.scheme == 'https' && uri.host.isNotEmpty &&
        uri.host != 'backend.rockcliffegrouperp.co.uk' && uri.userInfo.isEmpty &&
        !uri.hasQuery && !uri.hasFragment;
  }

  String _receivedBy = 'Area Manager';
  String _email = 'area.manager@zulekha.co.uk';
  String _method = 'Online';
  bool _showOnlineCheckout = false;
  String _onlineOption = 'Apple Pay';
  String _selectedBank = '';
  String _transferType = 'Faster Payments';
  final _bankNameController = TextEditingController();
  final _accountHolderController = TextEditingController();
  final _accountNumberController = TextEditingController();
  final _sortCodeController = TextEditingController();
  final _transferReferenceController = TextEditingController();
  DateTime _transferDate = DateTime.now();

  static const List<Map<String, String>> _banks = [
    {'name': 'Barclays', 'short': 'BA', 'color': '1976D2'},
    {'name': 'HSBC', 'short': 'HS', 'color': 'C62828'},
    {'name': 'Lloyds', 'short': 'LL', 'color': '16834A'},
    {'name': 'NatWest', 'short': 'NW', 'color': '3949AB'},
    {'name': 'Santander', 'short': 'SA', 'color': 'C62828'},
    {'name': 'Halifax', 'short': 'HX', 'color': '2454B8'},
    {'name': 'Nationwide', 'short': 'NB', 'color': '8E2948'},
    {'name': 'Monzo', 'short': 'MZ', 'color': 'C2185B'},
    {'name': 'Starling', 'short': 'ST', 'color': '304FBD'},
    {'name': 'TSB', 'short': 'TS', 'color': '1686B8'},
  ];

  TextStyle get _font => AppFonts.jakarta();
  double get _due => widget.invoice.balance;

  @override
  void initState() {
    super.initState();
    _amountController.text = _due.toStringAsFixed(2);
  }

  @override
  void dispose() {
    _amountController.dispose();
    _payerController.dispose();
    _referenceController.dispose();
    _bankNameController.dispose();
    _accountHolderController.dispose();
    _accountNumberController.dispose();
    _sortCodeController.dispose();
    _transferReferenceController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (_showOnlineCheckout) return _onlineCheckoutScreen();
    return Scaffold(
      backgroundColor: const Color(0xFFF2F3F8),
      appBar: AppHeader(
        backgroundColor: AppColors.header,
        surfaceTintColor: Colors.transparent,
        systemOverlayStyle: const SystemUiOverlayStyle(
          statusBarColor: Colors.transparent,
          statusBarIconBrightness: Brightness.light,
          statusBarBrightness: Brightness.dark,
        ),
        foregroundColor: Colors.white,
        elevation: 0,
        automaticallyImplyLeading: !widget.asPopup,
        leading: widget.asPopup
            ? IconButton(
                tooltip: 'Close payment',
                onPressed: () => Navigator.pop(context),
                icon: const Icon(Icons.close_rounded),
              )
            : null,
        title: Text('Invoice Payment', style: _font.copyWith(
          fontSize: 19, fontWeight: FontWeight.w800)),
      ),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(14, 14, 14, 24),
          children: [
            Container(
              padding: const EdgeInsets.fromLTRB(18, 20, 18, 22),
              decoration: BoxDecoration(
                gradient: const LinearGradient(
                  colors: [blue, deepBlue],
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                ),
                borderRadius: BorderRadius.circular(25),
                boxShadow: [
                  BoxShadow(color: blue.withValues(alpha: .22),
                    blurRadius: 20, offset: const Offset(0, 8)),
                ],
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(children: [
                    const Icon(Icons.credit_card_rounded, color: paleText, size: 21),
                    const SizedBox(width: 10),
                    Text('PAYMENT', style: _font.copyWith(
                      color: Colors.white, fontSize: 15,
                      fontWeight: FontWeight.w900, letterSpacing: .8)),
                  ]),
                  const SizedBox(height: 24),
                  Text('Invoice ${widget.invoice.number}',
                    style: _font.copyWith(color: paleText, fontSize: 12,
                      fontWeight: FontWeight.w700)),
                  const SizedBox(height: 13),
                  Text('Amount due', style: _font.copyWith(
                    color: paleText, fontSize: 14)),
                  const SizedBox(height: 3),
                  Text('£${_due.toStringAsFixed(2)}',
                    style: _font.copyWith(color: Colors.white, fontSize: 38,
                      fontWeight: FontWeight.w900)),
                  const SizedBox(height: 22),
                  _label('AMOUNT TO PAY (£)'),
                  const SizedBox(height: 8),
                  _field(
                    controller: _amountController,
                    hint: 'Enter amount',
                    keyboard: const TextInputType.numberWithOptions(decimal: true),
                    inputFormatters: [
                      FilteringTextInputFormatter.allow(RegExp(r'[0-9.]')),
                    ],
                  ),
                  const SizedBox(height: 18),
                  _label('PAYMENT RECEIVED BY'),
                  const SizedBox(height: 8),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 14),
                    decoration: _fieldDecoration(),
                    child: DropdownButtonHideUnderline(
                      child: DropdownButton<String>(
                        value: _receivedBy,
                        isExpanded: true,
                        dropdownColor: deepBlue,
                        style: _font.copyWith(color: Colors.white, fontSize: 13),
                        icon: const Icon(Icons.keyboard_arrow_down,
                          color: Colors.white),
                        items: const [
                          DropdownMenuItem(
                            value: 'Area Manager',
                            child: Text('Area Manager')),
                        ],
                        onChanged: (v) {
                          if (v != null) setState(() => _receivedBy = v);
                        },
                      ),
                    ),
                  ),
                  const SizedBox(height: 10),
                  _field(
                    initialValue: _email,
                    hint: 'Payment receiver email',
                    keyboard: TextInputType.emailAddress,
                    onChanged: (v) => _email = v,
                  ),
                  const SizedBox(height: 20),
                  _label('CHOOSE PAYMENT METHOD'),
                  const SizedBox(height: 10),
                  _methodTile(
                    'Online',
                    'Card / Apple Pay / Net banking',
                    Icons.language_rounded,
                    onTap: () => setState(() => _showOnlineCheckout = true),
                  ),
                  const SizedBox(height: 18),
                  _label('PAYER NAME *'),
                  const SizedBox(height: 8),
                  _field(controller: _payerController, hint: 'Payer name'),
                  const SizedBox(height: 14),
                  _label('TRANSACTION / REFERENCE ID *'),
                  const SizedBox(height: 8),
                  _field(controller: _referenceController,
                    hint: 'Transaction / reference ID'),
                  const SizedBox(height: 20),
                  SizedBox(
                    width: double.infinity,
                    height: 52,
                    child: ElevatedButton(
                      onPressed: _submit,
                      style: ElevatedButton.styleFrom(
                        backgroundColor: Colors.white,
                        foregroundColor: deepBlue,
                        elevation: 0,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(15)),
                      ),
                      child: Text('Continue Payment',
                        style: _font.copyWith(fontSize: 15,
                          fontWeight: FontWeight.w900)),
                    ),
                  ),
                  const SizedBox(height: 12),
                  Text(
                    'Online checkout is not connected. Bank transfer recording is test-only.',
                    textAlign: TextAlign.center,
                    style: _font.copyWith(color: paleText, fontSize: 11),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _onlineCheckoutScreen() {
    final isBank = _onlineOption == 'Bank transfer';
    return Scaffold(
      backgroundColor: const Color(0xFFE8EDF2),
      appBar: AppHeader(
        backgroundColor: AppColors.header,
        surfaceTintColor: Colors.transparent,
        systemOverlayStyle: const SystemUiOverlayStyle(
          statusBarColor: Colors.transparent,
          statusBarIconBrightness: Brightness.light,
          statusBarBrightness: Brightness.dark,
        ),
        foregroundColor: Colors.white,
        elevation: 0,
        toolbarHeight: AppSizes.header,
        leading: IconButton(
          icon: const Icon(Icons.close_rounded),
          onPressed: () => setState(() => _showOnlineCheckout = false),
        ),
        title: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(isBank ? 'NET BANKING' : 'ONLINE PAYMENT',
            style: _font.copyWith(fontSize: 10, letterSpacing: 1.5, color: const Color(0xFFB8C8C0), fontWeight: FontWeight.w800)),
          Text(isBank ? 'Bank transfer details' : 'Choose how to pay',
            style: _font.copyWith(fontSize: 19, fontWeight: FontWeight.w900, color: Colors.white)),
        ]),
        bottom: const PreferredSize(
          preferredSize: Size.fromHeight(4),
          child: LinearProgressIndicator(value: 1, minHeight: 3, backgroundColor: Colors.transparent, color: Color(0xFF48A66A)),
        ),
      ),
      body: SafeArea(child: LayoutBuilder(builder: (context, constraints) {
        final wide = constraints.maxWidth >= 760;
        final leftContent = Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          _checkoutAmountCard(),
          Row(children: [
            Expanded(child: _onlineChoice('Apple Pay', Icons.apple, 'Fast and secure')),
            const SizedBox(width: 12),
            Expanded(child: _onlineChoice('Bank transfer', Icons.account_balance, 'UK banks')),
          ]),
          if (!isBank) ...[
            const SizedBox(height: 18),
            _hintPanel(Icons.lock, 'Apple Pay gateway is not connected.'),
            const SizedBox(height: 24),
            Row(children: [
              TextButton(onPressed: () => setState(() => _showOnlineCheckout = false),
                style: TextButton.styleFrom(foregroundColor: const Color(0xFF26364B)), child: const Text('Cancel')),
              const Spacer(),
              ElevatedButton.icon(
                onPressed: null,
                icon: const Icon(Icons.apple), label: Text('Pay £${_payAmount.toStringAsFixed(2)}'),
                style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFF101010), foregroundColor: Colors.white,
                  padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 16), shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12))),
              ),
            ]),
          ] else ...[
            const SizedBox(height: 22),
            _sectionTitle('POPULAR UK BANKS'),
            const SizedBox(height: 12),
            GridView.builder(
              shrinkWrap: true, physics: const NeverScrollableScrollPhysics(),
              itemCount: _banks.length,
              gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                crossAxisCount: 5, mainAxisSpacing: 12, crossAxisSpacing: 8, childAspectRatio: wide ? 1.25 : .72),
              itemBuilder: (context, index) {
                final bank = _banks[index];
                final selected = _selectedBank == bank['name'];
                final color = Color(int.parse('FF${bank['color']}', radix: 16));
                return InkWell(
                  onTap: () => setState(() { _selectedBank = bank['name']!; _bankNameController.text = _selectedBank; }),
                  borderRadius: BorderRadius.circular(12),
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 3, vertical: 6),
                    decoration: BoxDecoration(color: selected ? const Color(0xFFF0F7F2) : Colors.white,
                      border: Border.all(color: selected ? const Color(0xFF23864B) : const Color(0xFFE1E5E8), width: selected ? 1.8 : 1),
                      borderRadius: BorderRadius.circular(12)),
                    child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
                      CircleAvatar(radius: wide ? 17 : 15, backgroundColor: color,
                        child: Text(bank['short']!, style: _font.copyWith(color: Colors.white, fontSize: wide ? 9 : 9.5, fontWeight: FontWeight.w900))),
                      const SizedBox(height: 5),
                      Text(bank['name']!, textAlign: TextAlign.center, maxLines: 2, softWrap: true, overflow: TextOverflow.visible,
                        style: _font.copyWith(fontSize: wide ? 9.5 : 9, height: 1.1, fontWeight: FontWeight.w800, color: const Color(0xFF26364B))),
                    ]),
                  ),
                );
              },
            ),
            const SizedBox(height: 24),
            _sectionTitle('TRANSFER TYPE'),
            const SizedBox(height: 9),
            Wrap(spacing: 8, runSpacing: 8, children: ['Faster Payments', 'BACS', 'CHAPS', 'Other'].map((type) => ChoiceChip(
              label: Text(type), selected: _transferType == type,
              onSelected: (_) => setState(() => _transferType = type),
              selectedColor: const Color(0xFF8B1745), backgroundColor: Colors.white,
              side: BorderSide(color: _transferType == type ? const Color(0xFF8B1745) : const Color(0xFFDDE2E7)),
              labelStyle: _font.copyWith(fontSize: 12, fontWeight: FontWeight.w800,
                color: _transferType == type ? Colors.white : const Color(0xFF24324A)),
            )).toList()),
            const SizedBox(height: 22),
            _sectionTitle('BANK DETAILS'),
            const SizedBox(height: 12),
            _checkoutField('Bank name *', _bankNameController, hint: 'Pick above or type a bank name'),
            _checkoutField('Account holder name', _accountHolderController, hint: 'Account holder name'),
            Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Expanded(child: _checkoutField('Account number', _accountNumberController, hint: 'Only last 4 saved', keyboard: TextInputType.number)),
              const SizedBox(width: 12),
              Expanded(child: _checkoutField('Sort code', _sortCodeController, hint: 'e.g. 20-45-45')),
            ]),
            const SizedBox(height: 4),
            _sectionTitle('TRANSACTION'),
            const SizedBox(height: 10),
            Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Expanded(child: _checkoutField('Transaction ID / reference *', _transferReferenceController, hint: 'Transaction ID')),
              const SizedBox(width: 12),
              Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text('Transfer date *', style: _font.copyWith(fontSize: 12, fontWeight: FontWeight.w800, color: const Color(0xFF24324A))),
                const SizedBox(height: 7),
                OutlinedButton.icon(onPressed: _pickTransferDate,
                  icon: const Icon(Icons.calendar_month_outlined, size: 17),
                  label: Text(_dateLabel(_transferDate), style: _font.copyWith(fontSize: 10.5)),
                  style: OutlinedButton.styleFrom(minimumSize: const Size(double.infinity, 49), foregroundColor: const Color(0xFF24324A),
                    side: const BorderSide(color: Color(0xFFDDE1E7)), shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(11))),
                ),
              ])),
            ]),
            const SizedBox(height: 10),
            _hintPanel(Icons.lock_outline, 'Only the last 4 digits of the account number are kept. The transaction ID is saved as the payment reference.'),
            if (!wide) ...[
              const SizedBox(height: 20),
              _livePreviewCard(),
            ],
            const SizedBox(height: 18),
            Row(children: [
              TextButton(onPressed: () => setState(() => _showOnlineCheckout = false), child: const Text('Cancel')),
              const Spacer(),
              ElevatedButton.icon(onPressed: _saving || _attempted ? null : _saveBankTransfer,
                icon: const Icon(Icons.check_circle_outline), label: Text(_saving ? 'Saving…' : 'Record test transfer'),
                style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFF239653), foregroundColor: Colors.white,
                  padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 15), shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(11)))),
            ]),
          ],
        ]);
        return SingleChildScrollView(
          padding: EdgeInsets.all(wide ? 24 : 12),
          child: Center(child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 1120),
            child: Container(
              padding: EdgeInsets.all(wide ? 24 : 14),
              decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(18),
                border: Border.all(color: const Color(0xFFE0E4E8)),
                boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: .06), blurRadius: 22, offset: const Offset(0, 8))]),
              child: wide && isBank
                ? Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Expanded(flex: 7, child: leftContent),
                    const SizedBox(width: 24),
                    Expanded(flex: 4, child: Padding(padding: const EdgeInsets.only(top: 4), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      _sectionTitle('LIVE PREVIEW'), const SizedBox(height: 12), _livePreviewCard(),
                    ]))),
                  ])
                : leftContent,
            ),
          )),
        );
      })),
    );
  }

  double get _payAmount => double.tryParse(_amountController.text.trim()) ?? _due;

  Widget _checkoutAmountCard() => Container(
    margin: const EdgeInsets.only(bottom: 14), padding: const EdgeInsets.all(17),
    decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(17),
      border: Border.all(color: const Color(0xFFE4E7EB))),
    child: Row(children: [Expanded(child: Text('Amount', style: _font.copyWith(fontSize: 16, fontWeight: FontWeight.w800, color: const Color(0xFF24324A)))),
      Text('£${_payAmount.toStringAsFixed(2)}', style: _font.copyWith(fontSize: 25, fontWeight: FontWeight.w900, color: Colors.black))]),
  );

  Widget _onlineChoice(String title, IconData icon, String subtitle) {
    final selected = _onlineOption == title;
    return InkWell(onTap: () => setState(() => _onlineOption = title), borderRadius: BorderRadius.circular(13),
      child: Container(constraints: const BoxConstraints(minHeight: 76), padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 13),
        decoration: BoxDecoration(color: selected ? const Color(0xFFFBFCFB) : Colors.white, borderRadius: BorderRadius.circular(13),
          border: Border.all(color: selected ? const Color(0xFF59665F) : const Color(0xFFD9DDE3), width: selected ? 1.5 : 1)),
        child: Row(children: [
          Icon(icon, size: 25, color: const Color(0xFF182B3F)), const SizedBox(width: 10),
          Expanded(child: Column(mainAxisAlignment: MainAxisAlignment.center, crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(title, maxLines: 1, overflow: TextOverflow.ellipsis, style: _font.copyWith(fontSize: 12.5, fontWeight: FontWeight.w900, color: const Color(0xFF24324A))),
            Text(subtitle, maxLines: 1, overflow: TextOverflow.ellipsis, style: _font.copyWith(fontSize: 9.5, color: Colors.black54)),
          ])),
        ]),
      ),
    );
  }

  Widget _sectionTitle(String title) => Text(title, style: _font.copyWith(
    fontSize: 12, fontWeight: FontWeight.w900, letterSpacing: .9, color: const Color(0xFF53627A)));

  Widget _checkoutField(String label, TextEditingController controller, {required String hint, TextInputType? keyboard}) => Padding(
    padding: const EdgeInsets.only(bottom: 13), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Text(label, style: _font.copyWith(fontSize: 12, fontWeight: FontWeight.w800, color: const Color(0xFF24324A))),
      const SizedBox(height: 6),
      TextField(controller: controller, keyboardType: keyboard, onChanged: (_) => setState(() {}),
        style: _font.copyWith(fontSize: 13, color: const Color(0xFF24324A)),
        decoration: InputDecoration(hintText: hint, isDense: true, filled: true, fillColor: Colors.white,
          contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 14),
          border: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: const BorderSide(color: Color(0xFFDDE1E7))),
          enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: const BorderSide(color: Color(0xFFDDE1E7)))),
      ),
    ]),
  );

  Widget _hintPanel(IconData icon, String text) => Container(padding: const EdgeInsets.all(12),
    decoration: BoxDecoration(color: const Color(0xFFEAF0F5), borderRadius: BorderRadius.circular(12)),
    child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [Icon(icon, size: 17, color: const Color(0xFF607087)),
      const SizedBox(width: 9), Expanded(child: Text(text, style: _font.copyWith(fontSize: 11, color: const Color(0xFF607087), height: 1.4))) ]));

  Widget _livePreviewCard() => Container(padding: const EdgeInsets.all(17),
    decoration: BoxDecoration(gradient: const LinearGradient(colors: [Color(0xFF69252B), Color(0xFF7C2868)], begin: Alignment.topLeft, end: Alignment.bottomRight),
      borderRadius: BorderRadius.circular(19)),
    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Row(children: [const Icon(Icons.credit_card, color: Color(0xFFFFD36A)), const Spacer(),
        Text(_selectedBank.isEmpty ? 'YOUR BANK' : _selectedBank.toUpperCase(), style: _font.copyWith(color: Colors.white, fontSize: 11, fontWeight: FontWeight.w900))]),
      const SizedBox(height: 18),
      Text('AMOUNT', style: _font.copyWith(color: Colors.white70, fontSize: 9)),
      Text('£${_payAmount.toStringAsFixed(2)}', style: _font.copyWith(color: Colors.white, fontSize: 27, fontWeight: FontWeight.w900)),
      const SizedBox(height: 12),
      Text('••••  ••••  ••••  ${_accountNumberController.text.length >= 4 ? _accountNumberController.text.substring(_accountNumberController.text.length - 4) : '••••'}', style: _font.copyWith(color: Colors.white70, letterSpacing: 2)),
      const Divider(color: Colors.white24, height: 22),
      _previewLine('Type', _transferType),
      _previewLine('From', _accountHolderController.text.isEmpty ? 'Account holder' : _accountHolderController.text),
      _previewLine('Sort code', _sortCodeController.text.isEmpty ? '-' : _sortCodeController.text),
      _previewLine('Txn ID', _transferReferenceController.text.isEmpty ? '—' : _transferReferenceController.text),
      _previewLine('Date', _dateLabel(_transferDate)),
      _previewLine('Invoice', widget.invoice.number),
    ]));

  Widget _previewLine(String label, String value) => Padding(padding: const EdgeInsets.symmetric(vertical: 4),
    child: Row(children: [Expanded(child: Text(label, style: _font.copyWith(color: Colors.white70, fontSize: 10))),
      Flexible(child: Text(value, textAlign: TextAlign.right, overflow: TextOverflow.ellipsis,
        style: _font.copyWith(color: Colors.white, fontSize: 10, fontWeight: FontWeight.w800))) ]));

  String _dateLabel(DateTime date) => '${date.day.toString().padLeft(2, '0')}-${date.month.toString().padLeft(2, '0')}-${date.year}';

  Future<void> _pickTransferDate() async {
    final picked = await showDatePicker(context: context, initialDate: _transferDate,
      firstDate: DateTime(2020), lastDate: DateTime(2035));
    if (picked != null) setState(() => _transferDate = picked);
  }

  Future<void> _saveBankTransfer() async {
    if (_saving || _attempted) return;
    if (!_testEnabled) {
      _message('Payment recording requires an approved HTTPS test API.');
      return;
    }
    final amount = double.tryParse(_amountController.text.trim());
    final ref = _transferReferenceController.text.trim();
    final id = widget.invoice.invoiceId;
    final customer = int.tryParse(widget.invoice.customerId ?? '');
    if (amount == null || !amount.isFinite || amount <= 0 || amount > _due ||
        !RegExp(r'^\d+(\.\d{1,2})?$').hasMatch(_amountController.text.trim()) ||
        ref.isEmpty || id == null || id <= 0 || customer == null || customer <= 0) {
      _message('Check invoice, amount and transaction reference.');
      return;
    }
    if (_transferDate.isAfter(DateTime.now())) {
      _message('Transfer date cannot be in the future.');
      return;
    }
    setState(() => _saving = true);
    try {
      final token = await TokenStorage.getToken();
      if (token == null || token.isEmpty) throw StateError('Login required');
      final url = '${_base.replaceFirst(RegExp(r'/+$'), '')}/invoices/$id';
      final headers = {'Accept': 'application/json', 'Authorization': 'Bearer $token'};
      final before = await http.get(Uri.parse(url), headers: headers).timeout(const Duration(seconds: 20));
      if (before.statusCode != 200) throw StateError('Invoice verification failed');
      final body = jsonDecode(before.body);
      final row = body['invoice'];
      if (row is! Map || '${row['id']}' != '$id' || '${row['client_id']}' != '$customer' ||
          row['invoice_number'] != widget.invoice.number ||
          !['issued', 'partially paid'].contains('${row['status']}'.toLowerCase()) ||
          (double.tryParse('${row['balance_due']}') ?? -1) < amount) {
        throw StateError('Invoice or balance verification failed');
      }
      final payments = body['payments'];
      if (payments is! List || payments.any((p) => p is Map && '${p['payment_reference']}' == ref)) {
        throw StateError('Payment reference already exists or cannot be checked');
      }
      if (!mounted) return;
      final confirmed = await showDialog<bool>(context: context, builder: (ctx) => AlertDialog(
        title: const Text('Record test payment?'),
        content: Text('Confirm that £${amount.toStringAsFixed(2)} was already transferred in the approved test environment. This does not move money.'),
        actions: [TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
          TextButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Record'))],
      ));
      if (confirmed != true || !mounted) return;
      setState(() => _attempted = true);
      final date = '${_transferDate.year}-${_transferDate.month.toString().padLeft(2, '0')}-${_transferDate.day.toString().padLeft(2, '0')}';
      final response = await http.post(Uri.parse('$url/payments'), headers: {...headers, 'Content-Type': 'application/json'},
        body: jsonEncode({'payment_reference': ref, 'payment_date': date, 'amount': amount,
          'payment_method': 'Bank Transfer', 'notes': 'Test bank transfer'})).timeout(const Duration(seconds: 20));
      if (response.statusCode != 200 && response.statusCode != 201) {
        throw StateError('Payment request returned HTTP ${response.statusCode}');
      }
      if (!mounted) return;
      Navigator.pop(context, true);
    } catch (e) {
      if (mounted) _message(_attempted ? 'Payment result uncertain. Check payment history before trying again.' : 'Unable to verify test invoice. Check login and test API.');
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Widget _label(String text) => Text(text, style: _font.copyWith(
    color: paleText, fontSize: 11.5, fontWeight: FontWeight.w900,
    letterSpacing: .25));

  BoxDecoration _fieldDecoration() => BoxDecoration(
    color: Colors.white.withValues(alpha: .13),
    border: Border.all(color: Colors.white.withValues(alpha: .18)),
    borderRadius: BorderRadius.circular(15),
  );

  Widget _field({
    TextEditingController? controller,
    String? initialValue,
    required String hint,
    TextInputType? keyboard,
    List<TextInputFormatter>? inputFormatters,
    ValueChanged<String>? onChanged,
  }) {
    return TextFormField(
      controller: controller,
      initialValue: controller == null ? initialValue : null,
      onChanged: onChanged,
      keyboardType: keyboard,
      inputFormatters: inputFormatters,
      style: _font.copyWith(color: Colors.white, fontSize: 13.5,
        fontWeight: FontWeight.w700),
      cursorColor: Colors.white,
      decoration: InputDecoration(
        hintText: hint,
        hintStyle: _font.copyWith(color: paleText.withValues(alpha: .75),
          fontSize: 13),
        filled: true,
        fillColor: Colors.white.withValues(alpha: .13),
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 15, vertical: 17),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(15),
          borderSide: BorderSide(color: Colors.white.withValues(alpha: .18))),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(15),
          borderSide: const BorderSide(color: Colors.white, width: 1.4)),
      ),
    );
  }

  Widget _methodTile(String title, String subtitle, IconData icon, {VoidCallback? onTap}) {
    final selected = _method == title;
    return InkWell(
      borderRadius: BorderRadius.circular(17),
      onTap: onTap ?? () => setState(() => _method = title),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 15),
        decoration: BoxDecoration(
          color: Colors.white.withValues(alpha: selected ? .19 : .09),
          border: Border.all(
            color: selected ? Colors.white : Colors.white.withValues(alpha: .16),
            width: selected ? 1.5 : 1),
          borderRadius: BorderRadius.circular(17),
        ),
        child: Row(children: [
          Icon(icon, color: Colors.white, size: 23),
          const SizedBox(width: 14),
          Expanded(child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(title, style: _font.copyWith(color: Colors.white,
                fontSize: 14, fontWeight: FontWeight.w900)),
              const SizedBox(height: 3),
              Text(subtitle, style: _font.copyWith(color: paleText,
                fontSize: 11.5, fontWeight: FontWeight.w600)),
            ],
          )),
          Icon(
            selected ? Icons.radio_button_checked : Icons.radio_button_off,
            color: selected ? Colors.white : paleText,
            size: 22,
          ),
        ]),
      ),
    );
  }

  void _submit() {
    final amount = double.tryParse(_amountController.text.trim());
    if (amount == null || amount <= 0 || amount > _due) {
      _message('Enter an amount greater than zero and not more than the balance due.');
      return;
    }
    if (_payerController.text.trim().isEmpty) {
      _message('Please enter payer name.');
      return;
    }
    if (_method == 'Online' && _referenceController.text.trim().isEmpty) {
      _message('Please enter transaction / reference ID.');
      return;
    }
    _message('Online payment gateway is not connected. Use bank transfer recording for approved tests.');
  }

  void _message(String text) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(text), backgroundColor: const Color(0xFF78002C)),
    );
  }
}
