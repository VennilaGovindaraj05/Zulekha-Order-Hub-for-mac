import 'package:zulekha_food_app_v2/common/app_colour.dart';
import 'package:zulekha_food_app_v2/common/app_font.dart';
import 'package:zulekha_food_app_v2/common/app_header.dart';
import 'package:zulekha_food_app_v2/common/app_refresh.dart';
import 'package:zulekha_food_app_v2/common/app_sizes.dart';
import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:zulekha_food_app_v2/services/am_client_credit_aging_api.dart';


class CreditAgingScreen extends StatefulWidget {
  const CreditAgingScreen({super.key, this.onBack});

  final VoidCallback? onBack;

  @override
  State<CreditAgingScreen> createState() => _CreditAgingScreenState();
}

class _CreditAgingScreenState extends State<CreditAgingScreen> {
  static const burgundy = AppColors.primary;
  static const accent = AppColors.primary;
  static const navy = Color(0xFF101B33);
  static const background = AppColors.roseBackground;
  static const border = AppColors.border;
  static const muted = Color(0xFF3F4652);
  static const green = Color(0xFF145A32);

  final _search = TextEditingController();
  bool _excludeCurrent = false;
  bool _excludePaid = true;
  int _expandedClient = -1;
  final String _selectedMethod = 'Cash';

  List<_CreditClient> _clients = [];
  double _currentTotal = 0, _dueTotal = 0, _total = 0;
  bool _loading = true;
  String? _error;
  Timer? _debounce;
  int _request = 0;

  @override
  void initState() {
    super.initState();
    _load();
  }

  double _num(dynamic v) {
    final n = double.tryParse('$v');
    if (n == null || !n.isFinite) throw const FormatException('Invalid amount');
    return n;
  }
  bool _bool(dynamic v) => v == true || v == 1 || v == '1' || v == 'true';
  List<Map<String, dynamic>> _rows(dynamic v) {
    if (v is! List) throw const FormatException('Invalid list');
    return v.map((e) => Map<String, dynamic>.from(e as Map)).toList();
  }
  Future<void> _load() async {
    final request = ++_request;
    setState(() { _loading = true; _error = null; _clients = []; _expandedClient = -1; });
    try {
      final data = await AreaManagerCreditAgingApi.fetchCreditAging(
        searchClient: _search.text, excludeCurrent: _excludeCurrent, excludePaid: _excludePaid);
      final summary = data['summary'] as Map;
      final clients = _rows(data['clients']).map((c) => _CreditClient(
        '${c['client_name']}', _rows(c['invoices']).map((i) => _CreditInvoice(
          '${i['invoice_number']}', _num(i['invoice_amount']), 0,
          current: _bool(i['is_current']), paid: _bool(i['is_paid']),
          collected: _num(i['collected_amount']), balanceDue: _num(i['balance_due']),
          items: _rows(i['items']).map((item) => _CreditItem(
            '${item['item_code']}', '${item['description']}', _num(item['quantity']),
            _num(item['unit_price']), _num(item['line_total']))).toList(),
        )).toList(), current: _num(c['current_balance']), due: _num(c['due_balance']), total: _num(c['total_balance']),
      )).toList();
      final current = _num(summary['current_not_yet_due']);
      final due = _num(summary['due_overdue_balance']);
      final total = _num(summary['total_outstanding']);
      if (!mounted || request != _request) return;
      setState(() { _clients = clients; _currentTotal = current; _dueTotal = due; _total = total; _loading = false; });
    } catch (e) {
      if (!mounted || request != _request) return;
      setState(() { _loading = false; _error = 'Unable to load credit aging. Please retry.'; });
    }
  }
  void _searchChanged() {
    _debounce?.cancel();
    ++_request;
    setState(() { _loading = true; _error = null; _clients = []; });
    _debounce = Timer(const Duration(milliseconds: 400), _load);
  }

  TextStyle get font => AppFonts.jakarta(
    color: navy,
    fontWeight: FontWeight.w500,
  );

  String money(double value) =>
      '£${value.toStringAsFixed(2).replaceAllMapped(RegExp(r'(\d)(?=(\d{3})+\.)'), (m) => '${m[1]},')}';

  List<_CreditClient> get _visibleClients => _clients;
  double _balance(_CreditInvoice invoice) => invoice.balanceDue;

  @override
  void dispose() {
    _debounce?.cancel();
    ++_request;
    _search.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final clients = _visibleClients;
    final total = _total;
    return _PageStatusBarArea(
      bottom: false,
      child: ColoredBox(
      color: background,
      child: AppRefresh(onRefresh: _load,
        child: ListView(
        padding: EdgeInsets.zero,
        physics: const AlwaysScrollableScrollPhysics(parent: ClampingScrollPhysics()),
        children: [
          _header(),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                _searchField(),
                const SizedBox(height: 10),
                _filters(),
                const SizedBox(height: 12),
                if (_loading) const Center(child: CircularProgressIndicator(color: burgundy))
                else if (_error != null) ...[
                  Text(_error!, style: font),
                  OutlinedButton(onPressed: _load, child: const Text('Retry')),
                ] else ...[
                _summaryCards(),
                const SizedBox(height: 17),
                Row(
                  children: [
                    Expanded(child: Text('Clients (${clients.length})',
                        style: font.copyWith(fontSize: 15, fontWeight: FontWeight.w800, color: navy))),
                    Text('Total  ', style: font.copyWith(fontSize: 12, color: muted)),
                    Text(money(total), style: font.copyWith(fontSize: 13, color: navy, fontWeight: FontWeight.w800)),
                  ],
                ),
                const SizedBox(height: 10),
                if (clients.isEmpty)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 34),
                    child: Column(children: [
                      const Icon(Icons.search_off_rounded, size: 38, color: muted),
                      const SizedBox(height: 8),
                      Text('No clients found', style: font.copyWith(color: muted, fontSize: 13)),
                    ]),
                  )
                else
                  ...clients.map((client) {
                    final originalIndex = _clients.indexOf(client);
                    return _clientCard(client, originalIndex);
                  }),
                const SizedBox(height: 6),
                OutlinedButton.icon(
                  onPressed: _printReport,
                  icon: const Icon(Icons.print_outlined, size: 19),
                  label: const Text('Print report'),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: accent,
                    side: const BorderSide(color: accent, width: 1.3),
                    backgroundColor: Colors.white,
                    minimumSize: const Size.fromHeight(46),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                    textStyle: font.copyWith(fontSize: 14, fontWeight: FontWeight.w700),
                  ),
                ),
                ],
              ],
            ),
          ),
        ],
      ),
      ),
      ),
    );
  }

  String _displayStoreName(String name) {
    final value = name.trim().toLowerCase();
    if (value.isEmpty) return value;
    return value.split(RegExp(r'\s+')).map((word) =>
        word.isEmpty ? word : word[0].toUpperCase() + word.substring(1)).join(' ');
  }

  Widget _header() => Container(
        height: AppSizes.header,
        padding: const EdgeInsets.only(left: 8, right: 12),
        decoration: const BoxDecoration(color: AppColors.header),
        child: Row(children: [
          IconButton(
            onPressed: widget.onBack,
            icon: const Icon(Icons.arrow_back_ios_new_rounded,
                color: Colors.white, size: 21),
            tooltip: 'Back to dashboard',
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Client',
                    style: font.copyWith(color: Colors.white, fontSize: 11,
                        fontWeight: FontWeight.w600)),
                FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerLeft,
                  child: Text('Credit Aging',
                    style: font.copyWith(color: Colors.white, fontSize: 18,
                        fontWeight: FontWeight.w800)),
                ),
              ],
            ),
          ),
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

  Widget _searchField() => TextField(
    controller: _search,
    onChanged: (_) => _searchChanged(),
    style: font.copyWith(color: navy, fontSize: 14),
    decoration: InputDecoration(
      hintText: 'Search client...',
      hintStyle: font.copyWith(color: muted, fontSize: 13),
      prefixIcon: const Icon(Icons.search_rounded, color: muted, size: 21),
      filled: true, fillColor: Colors.white,
      contentPadding: const EdgeInsets.symmetric(vertical: 13),
      border: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: const BorderSide(color: border)),
      enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: const BorderSide(color: border)),
      focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: const BorderSide(color: burgundy, width: 1.4)),
    ),
  );

  Widget _filters() => Row(children: [
    Expanded(child: _filterChip('Exclude current', _excludeCurrent, (v) { _debounce?.cancel(); _excludeCurrent = v; _load(); })),
    const SizedBox(width: 8),
    Expanded(child: _filterChip('Exclude paid', _excludePaid, (v) { _debounce?.cancel(); _excludePaid = v; _load(); })),
  ]);

  Widget _filterChip(String label, bool value, ValueChanged<bool> onChanged) => InkWell(
    onTap: () => onChanged(!value),
    borderRadius: BorderRadius.circular(12),
    child: Container(
      height: 44, padding: const EdgeInsets.symmetric(horizontal: 8),
      decoration: BoxDecoration(color: Colors.white, border: Border.all(color: border), borderRadius: BorderRadius.circular(12)),
      child: Row(children: [
        Checkbox(
          value: value, onChanged: (v) => onChanged(v ?? false),
          activeColor: burgundy, materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
          visualDensity: VisualDensity.compact,
        ),
        Expanded(child: Text(label, maxLines: 1, overflow: TextOverflow.ellipsis,
          style: font.copyWith(color: navy, fontSize: 11.5, fontWeight: FontWeight.w600))),
      ]),
    ),
  );

  Widget _summaryCards() => Row(children: [
    Expanded(child: _summaryTile('CURRENT', _excludeCurrent ? 'Excluded' : money(_currentTotal), 'not yet due', navy)),
    const SizedBox(width: 10),
    Expanded(child: _summaryTile('DUE', money(_dueTotal), 'overdue balance', accent)),
  ]);

  Widget _summaryTile(String label, String value, String caption, Color color) => Container(
    constraints: const BoxConstraints(minHeight: 98),
    padding: const EdgeInsets.all(13),
    decoration: BoxDecoration(color: color, borderRadius: BorderRadius.circular(14)),
    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Text(label, style: font.copyWith(color: Colors.white.withValues(alpha: .9), fontSize: 11, fontWeight: FontWeight.w800, letterSpacing: .8)),
      const SizedBox(height: 5),
      FittedBox(fit: BoxFit.scaleDown, alignment: Alignment.centerLeft,
        child: Text(value, style: font.copyWith(color: Colors.white, fontSize: 21, fontWeight: FontWeight.w800))),
      Text(caption, style: font.copyWith(color: Colors.white.withValues(alpha: .86), fontSize: 11)),
    ]),
  );

  Widget _clientCard(_CreditClient client, int index) {
    final expanded = _expandedClient == index;
    final invoices = client.invoices;
    final current = client.current;
    final due = client.due;
    final total = client.total;
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      decoration: BoxDecoration(color: Colors.white, border: Border.all(color: border), borderRadius: BorderRadius.circular(14)),
      child: Column(children: [
        InkWell(
          onTap: () => setState(() => _expandedClient = expanded ? -1 : index),
          borderRadius: BorderRadius.circular(14),
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Row(children: [
                Expanded(child: Text(_displayStoreName(client.name), maxLines: 2, overflow: TextOverflow.ellipsis,
                  style: font.copyWith(color: navy, fontSize: 13.5, fontWeight: FontWeight.w700))),
                const SizedBox(width: 8),
                Text(money(total), style: font.copyWith(color: navy, fontSize: 13.5, fontWeight: FontWeight.w800)),
              ]),
              const SizedBox(height: 10),
              Row(children: [
                Expanded(
                  child: _clientAmount(
                    'Current',
                    _excludeCurrent ? 'Excluded' : money(current),
                    navy,
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: _clientAmount(
                    'Due',
                    money(due),
                    accent,
                  ),
                ),
              ]),
              const SizedBox(height: 8),
              Row(children: [
                Expanded(child: Text(expanded ? 'Hide invoices' : 'Show ${invoices.length} invoices',
                  style: font.copyWith(color: accent, fontSize: 12, fontWeight: FontWeight.w700))),
                Icon(expanded ? Icons.keyboard_arrow_up_rounded : Icons.keyboard_arrow_down_rounded, color: accent, size: 20),
              ]),
            ]),
          ),
        ),
        if (expanded) ...[
          const Divider(height: 1, color: border),
          Padding(
            padding: const EdgeInsets.fromLTRB(14, 2, 14, 12),
            child: Column(children: [
              ...invoices.map((invoice) => _invoiceRow(client, invoice)),
              const SizedBox(height: 8),
              SizedBox(width: double.infinity, child: ElevatedButton(
                onPressed: () {
                  FocusScope.of(context).unfocus();
                  _openStatement(client);
                },
                style: ElevatedButton.styleFrom(backgroundColor: navy, foregroundColor: Colors.white,
                  minimumSize: const Size.fromHeight(44), shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10))),
                child: Text(
                  'Open statement · take payment',
                  style: font.copyWith(
                    color: Colors.white,
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              )),
            ]),
          ),
        ],
      ]),
    );
  }

  Widget _clientAmount(String title, Object value, Color valueColor) {
    final displayValue = value.toString();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          title,
          style: font.copyWith(color: muted, fontSize: 10.5),
        ),
        const SizedBox(height: 2),
        Text(
          displayValue,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: font.copyWith(
            color: valueColor,
            fontSize: 13,
            fontWeight: FontWeight.w800,
          ),
        ),
      ],
    );
  }

  Widget _invoiceRow(_CreditClient client, _CreditInvoice invoice) {
    // Show payment status only.
    final status = invoice.paid ? 'Paid' : (invoice.current ? 'Current' : 'Due');
    final color = invoice.paid ? green : accent;
    final bg = invoice.paid ? const Color(0xFFE3F4EA) : const Color(0xFFFBE3E8);
    return InkWell(
      onTap: () => _openInvoicePayment(client, invoice),
      child: Container(
        constraints: const BoxConstraints(minHeight: 45),
        decoration: const BoxDecoration(border: Border(top: BorderSide(color: border))),
        child: Row(children: [
          Expanded(child: Text(invoice.number, style: font.copyWith(color: accent, fontSize: 12.5, fontWeight: FontWeight.w700, decoration: TextDecoration.underline))),
          Container(padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
            decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(20)),
            child: Text(status, style: font.copyWith(color: color, fontSize: 10.5, fontWeight: FontWeight.w700))),
          const SizedBox(width: 9),
          Text(money(_balance(invoice)), style: font.copyWith(color: navy, fontSize: 12.5, fontWeight: FontWeight.w800)),
        ]),
      ),
    );
  }

  void _openStatement(_CreditClient client) {
    showDialog<void>(
      context: context,
      useRootNavigator: true,
      barrierDismissible: true,
      barrierColor: Colors.black.withValues(alpha: .50),
      builder: (ctx) => Dialog(
        insetPadding: const EdgeInsets.symmetric(horizontal: 7, vertical: 12),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(22)),
        clipBehavior: Clip.antiAlias,
        child: SizedBox(
          height: MediaQuery.sizeOf(ctx).height * .94,
          child: StatefulBuilder(
            builder: (ctx, setStatementState) {
              final balance = client.total;
              return Column(
                children: [
                  _dialogHeader(ctx, 'Client statement', _displayStoreName(client.name)),
                  Expanded(
                    child: ListView(
                      physics: const ClampingScrollPhysics(),
                      padding: const EdgeInsets.fromLTRB(16, 12, 16, 18),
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
                              Text('BALANCE DUE',
                                style: font.copyWith(color: Colors.white70, fontSize: 11, fontWeight: FontWeight.w800, letterSpacing: .7)),
                              const SizedBox(height: 3),
                              Text(money(balance),
                                style: font.copyWith(color: Colors.white, fontSize: 27, fontWeight: FontWeight.w800)),
                              Text('Tap an invoice to expand it',
                                style: font.copyWith(color: Colors.white70, fontSize: 12)),
                            ],
                          ),
                        ),
                        const SizedBox(height: 12),
                        ...client.invoices.map((invoice) => _statementInvoiceCard(
                          ctx, client, invoice, setStatementState,
                        )),
                        if (client.payments.isNotEmpty) ...[
                          const SizedBox(height: 2),
                          Container(
                            padding: const EdgeInsets.all(13),
                            decoration: BoxDecoration(
                              color: Colors.white,
                              border: Border.all(color: border),
                              borderRadius: BorderRadius.circular(15),
                            ),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text('PAYMENTS THIS VISIT',
                                  style: font.copyWith(color: muted, fontSize: 11, fontWeight: FontWeight.w800, letterSpacing: .5)),
                                const SizedBox(height: 7),
                                ...client.payments.reversed.map((payment) => Padding(
                                  padding: const EdgeInsets.only(bottom: 9),
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Text('${money(payment.amount)} · ${payment.method} · Ref ${payment.invoiceNumber}',
                                        style: font.copyWith(color: navy, fontSize: 12, fontWeight: FontWeight.w700)),
                                      Text(payment.note,
                                        style: font.copyWith(color: muted, fontSize: 12)),
                                    ],
                                  ),
                                )),
                              ],
                            ),
                          ),
                        ],
                        const SizedBox(height: 12),
                        Row(
                          children: [
                            Expanded(
                              child: OutlinedButton.icon(
                                onPressed: () => Navigator.pop(ctx),
                                icon: const Icon(Icons.description_outlined, size: 17),
                                label: const Text('STATEMENT'),
                                style: OutlinedButton.styleFrom(
                                  foregroundColor: burgundy,
                                  side: const BorderSide(color: burgundy),
                                  minimumSize: const Size.fromHeight(45),
                                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                                  textStyle: font.copyWith(fontSize: 11, fontWeight: FontWeight.w800),
                                ),
                              ),
                            ),
                            const SizedBox(width: 9),
                            Expanded(
                              child: ElevatedButton.icon(
                                onPressed: () {
                                  final unpaid = client.invoices.where((i) => _balance(i) > 0).toList();
                                  if (unpaid.isEmpty) {
                                    ScaffoldMessenger.of(context).showSnackBar(
                                      SnackBar(content: Text('No balance due', style: font)),
                                    );
                                    return;
                                  }
                                  Navigator.pop(ctx);
                                  _openInvoicePayment(client, unpaid.first);
                                },
                                icon: const Icon(Icons.add_rounded, size: 18),
                                label: const Text('ADD PAY'),
                                style: ElevatedButton.styleFrom(
                                  backgroundColor: burgundy,
                                  foregroundColor: Colors.white,
                                  minimumSize: const Size.fromHeight(45),
                                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                                  textStyle: font.copyWith(fontSize: 11, fontWeight: FontWeight.w800),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ],
              );
            },
          ),
        ),
      ),
    );
  }

  Widget _statementInvoiceCard(
    BuildContext dialogContext,
    _CreditClient client,
    _CreditInvoice invoice,
    StateSetter refresh,
  ) {
    final expanded = invoice.statementExpanded;
    final due = _balance(invoice);
    final status = invoice.paid ? 'Paid' : (invoice.current ? 'Current' : 'Due');
    final statusColor = invoice.paid ? green : accent;
    final statusBg = invoice.paid ? const Color(0xFFE3F4EA) : const Color(0xFFFBE3E8);
    return Container(
      margin: const EdgeInsets.only(bottom: 9),
      decoration: BoxDecoration(
        color: Colors.white,
        border: Border.all(color: border),
        borderRadius: BorderRadius.circular(15),
      ),
      child: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 8, 8, 8),
            child: Row(
              children: [
                Expanded(
                  child: InkWell(
                    onTap: () => refresh(() => invoice.statementExpanded = !invoice.statementExpanded),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Flexible(
                              child: Text(invoice.number,
                                style: font.copyWith(color: accent, fontSize: 13.5, fontWeight: FontWeight.w800)),
                            ),
                            Icon(invoice.statementExpanded ? Icons.arrow_drop_up : Icons.arrow_drop_down,
                              color: accent, size: 20),
                          ],
                        ),
                        Text('Invoice ${money(invoice.amount)}',
                          style: font.copyWith(color: muted, fontSize: 12)),
                      ],
                    ),
                  ),
                ),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
                  decoration: BoxDecoration(color: statusBg, borderRadius: BorderRadius.circular(20)),
                  child: Text(status,
                    style: font.copyWith(color: statusColor, fontSize: 11, fontWeight: FontWeight.w800)),
                ),
                const SizedBox(width: 8),
                Text(money(due),
                  style: font.copyWith(color: navy, fontSize: 13, fontWeight: FontWeight.w800)),
                const SizedBox(width: 8),
                SizedBox(
                  width: 44,
                  height: 44,
                  child: OutlinedButton(
                    onPressed: () => _openInvoiceDetails(client, invoice),
                    style: OutlinedButton.styleFrom(
                      padding: EdgeInsets.zero,
                      foregroundColor: navy,
                      side: const BorderSide(color: border),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(11)),
                    ),
                    child: const Icon(Icons.visibility_outlined, size: 21),
                  ),
                ),
              ],
            ),
          ),
          if (expanded) ...[
            const Divider(height: 1, color: border),
            Padding(
              padding: const EdgeInsets.fromLTRB(13, 8, 13, 12),
              child: Column(
                children: [
                  _paymentLine('Invoice amount', money(invoice.amount)),
                  _paymentLine('Paid so far', '-${money(invoice.collected)}'),
                  _paymentLine('Balance due', money(due), strong: true),
                  if (invoice.payments.isNotEmpty) ...[
                    const SizedBox(height: 5),
                    ...invoice.payments.map((payment) => Align(
                      alignment: Alignment.centerLeft,
                      child: Text('✓ ${payment.dateLabel} · ${payment.method} · ${money(payment.amount)}',
                        style: font.copyWith(color: green, fontSize: 12, fontWeight: FontWeight.w700)),
                    )),
                  ],
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }

  void _openInvoiceDetails(_CreditClient client, _CreditInvoice invoice) {
    showDialog<void>(
      context: context,
      barrierColor: Colors.black.withValues(alpha: .50),
      builder: (ctx) => Dialog(
        insetPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 24),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(22)),
        clipBehavior: Clip.antiAlias,
        child: ConstrainedBox(
          constraints: BoxConstraints(maxHeight: MediaQuery.sizeOf(ctx).height * .78),
          child: SingleChildScrollView(
            physics: const ClampingScrollPhysics(),
            padding: const EdgeInsets.fromLTRB(17, 15, 17, 17),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text('INVOICE', style: font.copyWith(color: muted, fontSize: 11, fontWeight: FontWeight.w800, letterSpacing: .6)),
                          Text(invoice.number, style: font.copyWith(color: navy, fontSize: 21, fontWeight: FontWeight.w800)),
                          Text(_displayStoreName(client.name), style: font.copyWith(color: muted, fontSize: 12)),
                        ],
                      ),
                    ),
                    IconButton(
                      onPressed: () => Navigator.pop(ctx),
                      icon: const Icon(Icons.close_rounded, color: accent),
                    ),
                  ],
                ),
                const Divider(color: navy, thickness: 1.2),
                const SizedBox(height: 7),
                Row(
                  children: [
                    Expanded(child: Text('CODE · DESCRIPTION', style: font.copyWith(color: muted, fontSize: 9.5, fontWeight: FontWeight.w800))),
                    SizedBox(width: 35, child: Text('QTY', textAlign: TextAlign.center, style: font.copyWith(color: muted, fontSize: 9.5, fontWeight: FontWeight.w800))),
                    SizedBox(width: 62, child: Text('PRICE', textAlign: TextAlign.right, style: font.copyWith(color: muted, fontSize: 9.5, fontWeight: FontWeight.w800))),
                    SizedBox(width: 67, child: Text('LINE', textAlign: TextAlign.right, style: font.copyWith(color: muted, fontSize: 9.5, fontWeight: FontWeight.w800))),
                  ],
                ),
                const SizedBox(height: 5),
                ...invoice.items.map((item) => Container(
                  padding: const EdgeInsets.symmetric(vertical: 9),
                  decoration: const BoxDecoration(border: Border(bottom: BorderSide(color: border))),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(
                        child: RichText(
                          text: TextSpan(
                            style: font.copyWith(color: navy, fontSize: 12),
                            children: [
                              TextSpan(text: '${item.code} ', style: const TextStyle(fontWeight: FontWeight.w800)),
                              TextSpan(text: item.description),
                            ],
                          ),
                        ),
                      ),
                      SizedBox(width: 35, child: Text(item.quantity.toStringAsFixed(item.quantity == item.quantity.roundToDouble() ? 0 : 3), textAlign: TextAlign.center, style: font.copyWith(color: navy, fontSize: 12))),
                      SizedBox(width: 62, child: Text(money(item.price), textAlign: TextAlign.right, style: font.copyWith(color: navy, fontSize: 12))),
                      SizedBox(width: 67, child: Text(money(item.lineTotal), textAlign: TextAlign.right, style: font.copyWith(color: navy, fontSize: 12, fontWeight: FontWeight.w800))),
                    ],
                  ),
                )),
                const SizedBox(height: 10),
                _paymentLine('Total net amount', 'Unavailable'),
                _paymentLine('Total VAT amount', 'Unavailable'),
                _paymentLine('Invoice total', money(invoice.amount), strong: true),
                _paymentLine('Paid', '-${money(invoice.collected)}'),
                const Divider(color: border),
                _paymentLine('Balance due', money(_balance(invoice)), strong: true),
                if (!invoice.paid) ...[
                  const SizedBox(height: 12),
                  SizedBox(
                    width: double.infinity,
                    child: ElevatedButton.icon(
                      onPressed: () {
                        Navigator.pop(ctx);
                        _openInvoicePayment(client, invoice);
                      },
                      icon: const Icon(Icons.payments_outlined),
                      label: const Text('Take payment'),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: burgundy,
                        foregroundColor: Colors.white,
                        minimumSize: const Size.fromHeight(44),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(11)),
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _dialogHeader(BuildContext ctx, String title, String subtitle) => Padding(
    padding: const EdgeInsets.fromLTRB(18, 16, 12, 13),
    child: Row(children: [
      Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(title, style: font.copyWith(color: navy, fontSize: 17, fontWeight: FontWeight.w800)),
        Text(subtitle, maxLines: 1, overflow: TextOverflow.ellipsis, style: font.copyWith(color: muted, fontSize: 12)),
      ])),
      IconButton(onPressed: () => Navigator.pop(ctx), icon: const Icon(Icons.close_rounded, color: accent)),
    ]),
  );

  void _openInvoicePayment(_CreditClient client, _CreditInvoice invoice) {
    final amountController = TextEditingController(text: _balance(invoice).toStringAsFixed(2));
    String method = _selectedMethod;
    showDialog<void>(
      context: context, barrierColor: Colors.black.withValues(alpha: .48),
      builder: (ctx) => StatefulBuilder(builder: (ctx, setDialogState) {
        final due = _balance(invoice);
        return Dialog(
          insetPadding: const EdgeInsets.symmetric(horizontal: 18, vertical: 24),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(22)),
          child: Padding(
            padding: const EdgeInsets.all(18),
            child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
              Row(children: [
                Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(invoice.number, style: font.copyWith(color: navy, fontSize: 18, fontWeight: FontWeight.w800)),
                  Text(_displayStoreName(client.name), style: font.copyWith(color: muted, fontSize: 12)),
                ])),
                IconButton(onPressed: () => Navigator.pop(ctx), icon: const Icon(Icons.close_rounded, color: accent)),
              ]),
              const Divider(color: border),
              _paymentLine('Invoice amount', money(invoice.amount)),
              _paymentLine('Paid so far', money(invoice.collected)),
              _paymentLine('Balance due', money(due), strong: true),
              const SizedBox(height: 12),
              Text('Collect amount (£)', style: font.copyWith(color: navy, fontSize: 12, fontWeight: FontWeight.w700)),
              const SizedBox(height: 6),
              TextField(controller: amountController, keyboardType: const TextInputType.numberWithOptions(decimal: true),
                style: font.copyWith(color: navy, fontSize: 19, fontWeight: FontWeight.w800),
                decoration: InputDecoration(prefixText: '£ ', filled: true, fillColor: background,
                  border: OutlineInputBorder(borderRadius: BorderRadius.circular(11), borderSide: const BorderSide(color: border)),
                  enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(11), borderSide: const BorderSide(color: border)))),
              const SizedBox(height: 10),
              Text('Payment method', style: font.copyWith(color: navy, fontSize: 12, fontWeight: FontWeight.w700)),
              const SizedBox(height: 7),
              Wrap(spacing: 6, runSpacing: 6, children: ['Cash', 'Card', 'Cheque', 'Bank transfer'].map((m) =>
                ChoiceChip(label: Text(m, style: font.copyWith(fontSize: 11, fontWeight: FontWeight.w600)),
                  selected: method == m, selectedColor: const Color(0xFFF7E8ED),
                  onSelected: (_) => setDialogState(() => method = m),
                  side: BorderSide(color: method == m ? accent : border),
                )).toList()),
              const SizedBox(height: 14),
              SizedBox(width: double.infinity, child: ElevatedButton(
                 onPressed: null,
                style: ElevatedButton.styleFrom(backgroundColor: green, foregroundColor: Colors.white,
                  minimumSize: const Size.fromHeight(47), shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12))),
                child: Text('Collect payment', style: font.copyWith(fontSize: 14, fontWeight: FontWeight.w800)),
              )),
              const SizedBox(height: 4),
              Center(child: Text('Payment API not connected yet · no payment will be recorded',
                textAlign: TextAlign.center, style: font.copyWith(color: muted, fontSize: 9.5))),
            ]),
          ),
        );
      }),
    ).then((_) => amountController.dispose());
  }

  Widget _paymentLine(String label, String value, {bool strong = false}) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 4),
    child: Row(children: [
      Expanded(child: Text(label, style: font.copyWith(color: strong ? navy : muted, fontSize: 12, fontWeight: strong ? FontWeight.w800 : FontWeight.w500))),
      Text(value, style: font.copyWith(color: strong ? accent : navy, fontSize: strong ? 14 : 12.5, fontWeight: FontWeight.w800)),
    ]),
  );

  void _printReport() {
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(
      content: Text('Print report can be connected to PDF/printing next.', style: font),
      backgroundColor: burgundy,
    ));
  }
}

class _CreditClient {
  _CreditClient(this.name, this.invoices, {required this.current, required this.due, required this.total});
  final double current, due, total;
  final String name;
  final List<_CreditInvoice> invoices;
  final List<_CreditPayment> payments = [];
}

class _CreditInvoice {
  _CreditInvoice(
    this.number,
    this.amount,
    this.days, {
    required this.balanceDue,
    this.current = false,
    this.paid = false,
    this.collected = 0,
    List<_CreditItem>? items,
  })  : items = items ?? [];

  final String number;
  final double amount;
  final int days;
  final double balanceDue;
  final bool current;
  bool paid;
  double collected;
  final List<_CreditItem> items;
  final List<_CreditPayment> payments = [];
  bool statementExpanded = false;
}

class _CreditItem {
  _CreditItem(this.code, this.description, this.quantity, this.price, this.lineTotal);
  final String code;
  final String description;
  final double quantity;
  final double price;
  final double lineTotal;
}

class _CreditPayment {
  _CreditPayment({
    required this.amount,
    required this.method,
    required this.invoiceNumber,
    required this.note,
    required this.dateLabel,
  });

  final double amount;
  final String method;
  final String invoiceNumber;
  final String note;
  final String dateLabel;
}


// Top status bar background.
class _PageStatusBarArea extends StatelessWidget {
  const _PageStatusBarArea({required this.child, this.bottom = true});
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
