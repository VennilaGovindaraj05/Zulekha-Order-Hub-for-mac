import 'package:zulekha_food_app_v2/common/app_colour.dart';

import 'package:zulekha_food_app_v2/common/app_header.dart';
import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:zulekha_food_app_v2/services/token_storage.dart';
import 'package:zulekha_food_app_v2/common/app_font.dart';


class AccountStatementScreen extends StatefulWidget {
  const AccountStatementScreen({super.key, this.customerId});
  final int? customerId;

  @override
  State<AccountStatementScreen> createState() => _AccountStatementScreenState();
}

class _AccountStatementScreenState extends State<AccountStatementScreen> {
  static const burgundy = AppColors.primary;
  static const accent = AppColors.primary;
  static const bg = AppColors.roseBackground;
  static const navy = AppColors.navy;
  static const black = Color(0xFF171717);
  static const muted = Color(0xFF5E5A66);
  static const border = AppColors.border;
  static const green = AppColors.success;

  TextStyle get f => AppFonts.jakarta();

  late DateTimeRange _period;
  Map<String, dynamic>? _statement;
  bool _loading = true;
  String? _error;
  int _requestId = 0;
  bool _single = false;
  Future<void> _switchMode(bool single) async {
    if (_single == single) return;
    setState(() => _single = single);
    if (_statement == null) await _load();
  }

  @override
  void initState() {
    super.initState();
    final now = DateTime.now();
    _period = DateTimeRange(start: DateTime(now.year, now.month), end: DateTime(now.year, now.month, now.day));
    _load();
  }

  String _iso(DateTime d) => '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';
  String _date(dynamic value) {
    final d = DateTime.tryParse(value?.toString() ?? '');
    if (d == null) return value?.toString() ?? '—';
    const months = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];
    return '${d.day.toString().padLeft(2, '0')} ${months[d.month - 1]}';
  }
  String _money(dynamic value) {
    final n = double.tryParse(value?.toString() ?? '');
    if (n == null || !n.isFinite) return '—';
    return '£${n.toStringAsFixed(2)}';
  }
  Map<String, dynamic> _map(dynamic value) => value is Map ? Map<String, dynamic>.from(value) : <String, dynamic>{};
  List<dynamic> _list(dynamic value) => value is List ? value : <dynamic>[];

  Future<void> _load() async {
    final request = ++_requestId;
    setState(() { _loading = true; _error = null; _statement = null; });
    try {
      final token = await TokenStorage.getToken();
      if (token == null || token.isEmpty) throw Exception('Please sign in again.');
      final uri = Uri.https('backend.rockcliffegrouperp.co.uk', '/api/client-portal/account-statement', {
        'from_date': _iso(_period.start), 'to_date': _iso(_period.end),
      });
      final response = await http.get(uri, headers: {'Authorization': 'Bearer $token', 'Accept': 'application/json'}).timeout(const Duration(seconds: 30));
      if (response.statusCode == 401 || response.statusCode == 403) throw Exception('Session expired or access denied. Please sign in again.');
      if (response.statusCode != 200) throw Exception('Unable to load statement (${response.statusCode}).');
      final data = _map(jsonDecode(response.body));
      final statement = data['client_account_statement'];
      if (statement is! Map) throw Exception('Invalid statement response.');
      if (!mounted || request != _requestId) return;
      setState(() { _statement = _map(statement); _loading = false; });
    } catch (e) {
      if (!mounted || request != _requestId) return;
      setState(() { _error = e.toString().replaceFirst('Exception: ', ''); _loading = false; });
    }
  }

  Future<void> _pickPeriod() async {
    final now = DateTime.now();
    final selected = await showDateRangePicker(context: context, firstDate: DateTime(2000), lastDate: DateTime(now.year, now.month, now.day), initialDateRange: _period);
    if (!mounted || selected == null) return;
    setState(() => _period = selected);
    await _load();
  }

  @override
  Widget build(BuildContext context) {
    final statement = _statement ?? <String, dynamic>{};
    final ageing = _map(statement['ageing_of_outstanding_balance']);
    final transactions = _list(statement['statement_transactions']);
    final notes = _list(statement['credit_notes']);
    final serverPeriod = _map(statement['statement_period']);
    final from = serverPeriod['from_date'] ?? _iso(_period.start);
    final to = serverPeriod['to_date'] ?? _iso(_period.end);
    return Scaffold(
      backgroundColor: bg,
      appBar: AppHeader(
        backgroundColor: burgundy,
        foregroundColor: Colors.white,
        elevation: 0,
        titleSpacing: 0,
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Account Statement',
                style: f.copyWith(fontSize: 21, fontWeight: FontWeight.w800)),
            Text(_statement == null ? 'Client statement' : '${statement['client_name'] ?? '—'} · ${statement['client_code'] ?? '—'}',
                style: f.copyWith(fontSize: 14, fontWeight: FontWeight.w700, color: Colors.white70)),
          ],
        ),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(14, 14, 14, 24),
        children: [
          Row(
            children: [
              InkWell(onTap: () => _switchMode(false), child: _periodChip('Period-wise Statement', !_single)),
          //     const SizedBox(width: 8),
          //     InkWell(onTap: () => _switchMode(true), child: _periodChip('Single invoice', _single)),
             ],
           ),
          const SizedBox(height: 14),
          InkWell(onTap: _pickPeriod, child: _card(
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _eyebrow('STATEMENT PERIOD'),
                const SizedBox(height: 7),
                Row(
                  children: [
                    Expanded(
                      child: Text('${_date(from)} – ${_date(to)} ${DateTime.tryParse(to.toString())?.year ?? _period.end.year}',
                          style: f.copyWith(
                              fontSize: 15,
                              fontWeight: FontWeight.w600,
                              color: black)),
                    ),
                    const Icon(Icons.keyboard_arrow_down_rounded,
                        color: black, size: 22),
                  ],
                ),
              ],
            ),
          ),
          ),
          const SizedBox(height: 18),
          if (_loading)
            const Center(child: CircularProgressIndicator(color: accent))
          else if (_error != null)
            _card(Column(children: [Text(_error!, style: f), TextButton(onPressed: _load, child: const Text('Retry'))]))
          else if (_statement != null) ...[

          if (_single) ...[
            Text('Showing period statement. Single-invoice filtering is not enabled.',
                style: f.copyWith(fontSize: 12, color: muted)),
            const SizedBox(height: 12),
          ],

          // Heading is separate; Current and Due are individual cards.
          _eyebrow('AGEING OF OUTSTANDING BALANCE'),
          const SizedBox(height: 9),
          Row(
            children: [
              Expanded(child: _ageingCard('Current', _money(ageing['current']),
                  const Color(0xFFEAF1FC), const Color(0xFF22427A))),
              const SizedBox(width: 10),
              Expanded(child: _ageingCard('Due', _money(ageing['due']),
                  const Color(0xFFFCEBF0), accent)),
            ],
          ),
          const SizedBox(height: 16),

          Text('Statement Transactions',
              style: f.copyWith(fontSize: 17, fontWeight: FontWeight.w700, color: black)),
          const SizedBox(height: 12),
          if (transactions.isEmpty)
            _card(Text('No transactions available', style: f)),
          for (final group in _transactionGroups(transactions)) ...[
            _card(Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                for (final raw in group)
                  _transactionRow(_date(raw['date']), raw['detail']?.toString() ?? '—',
                      _money(raw['debit']), _money(raw['credit']), _money(raw['balance'])),
              ],
            )),
            const SizedBox(height: 12),
          ],
          _card(Row(children: [
            Expanded(child: Text('TOTAL BALANCE DUE', style: f.copyWith(
                fontSize: 14, fontWeight: FontWeight.w700, color: black))),
            Text(_money(statement['balance_due']), style: f.copyWith(
                fontSize: 18, fontWeight: FontWeight.w700, color: accent)),
          ])),
          const SizedBox(height: 14),
          _card(
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _eyebrow('CREDIT NOTES'),
                const SizedBox(height: 7),
                if (notes.isEmpty) Text('No credit note records available', style: f.copyWith(fontSize: 14, color: black))
                else Text('${notes.length} credit note record(s) available. Details pending API field confirmation.', style: f.copyWith(fontSize: 14, color: black)),
              ],
            ),
          ),
          const SizedBox(height: 14),
          OutlinedButton.icon(
            onPressed: () => ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(
                content: Text('Print statement feature will be connected later.',
                    style: f),
              ),
            ),
            icon: const Icon(Icons.print_outlined, size: 19),
            label: Text('Print statement',
                style: f.copyWith(fontSize: 14, fontWeight: FontWeight.w600)),
            style: OutlinedButton.styleFrom(
              foregroundColor: accent,
              side: const BorderSide(color: accent, width: 1.3),
              minimumSize: const Size.fromHeight(46),
              shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(11)),
            ),
          ),
          ],
        ],
      ),
    );
  }

  Widget _periodChip(String text, bool active) => Container(
        height: 36,
        padding: const EdgeInsets.symmetric(horizontal: 13),
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: active ? burgundy : Colors.white,
          borderRadius: BorderRadius.circular(999),
          border: Border.all(color: active ? burgundy : border),
        ),
        child: Text(
          text,
          style: f.copyWith(
            fontSize: 12,
            fontWeight: FontWeight.w600,
            color: active ? Colors.white : black,
          ),
        ),
      );

  Widget _card(Widget child) => Container(
        padding: const EdgeInsets.all(13),
        decoration: BoxDecoration(
          color: Colors.white,
          border: Border.all(color: border),
          borderRadius: BorderRadius.circular(13),
          boxShadow: const [
            BoxShadow(
                color: Color(0x08000000),
                blurRadius: 8,
                offset: Offset(0, 2)),
          ],
        ),
        child: child,
      );

  Widget _eyebrow(String s) => Text(
        s,
        style: f.copyWith(
            fontSize: 11.5,
            letterSpacing: .45,
            fontWeight: FontWeight.w700,
            color: black),
      );

  Widget _ageingCard(
      String label, String value, Color cardColor, Color valueColor) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 13),
        decoration: BoxDecoration(
          color: cardColor,
          borderRadius: BorderRadius.circular(13),
          border: Border.all(color: valueColor.withValues(alpha: .18)),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(label,
                style: f.copyWith(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: black)),
            const SizedBox(height: 5),
            FittedBox(
              fit: BoxFit.scaleDown,
              alignment: Alignment.centerLeft,
              child: Text(value,
                  style: f.copyWith(
                      fontSize: 22,
                      fontWeight: FontWeight.w700,
                      color: valueColor)),
            ),
          ],
        ),
      );

  // Visual grouping only. Preserve ledger order and server balances.
  // Rows after an invoice are chronological entries, not verified allocations.
  List<List<Map<String, dynamic>>> _transactionGroups(List<dynamic> rows) {
    final groups = <List<Map<String, dynamic>>>[];
    var group = <Map<String, dynamic>>[];
    var hasInvoice = false;
    for (final raw in rows) {
      final row = _map(raw);
      final invoice = (row['detail'] ?? '').toString().trim().toUpperCase().startsWith('INV-');
      if (invoice && hasInvoice) {
        groups.add(group);
        group = <Map<String, dynamic>>[];
      }
      group.add(row);
      if (invoice) hasInvoice = true;
    }
    if (group.isNotEmpty) groups.add(group);
    return groups;
  }

  Widget _transactionRow(
      String date, String detail, String debit, String credit, String balance) =>
      Container(
        width: double.infinity,
        padding: const EdgeInsets.symmetric(vertical: 9),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Text(date,
                    style: f.copyWith(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color: black)),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(detail,
                      softWrap: true,
                      style: f.copyWith(
                          fontSize: detail.trim().toUpperCase().startsWith('INV-') ? 15 : 14,
                          fontWeight: FontWeight.w700,
                          color: detail.trim().toUpperCase().startsWith('INV-')
                              ? const Color(0xFF2456A6)
                              : black)),
                ),
              ],
            ),
            const SizedBox(height: 9),
            Wrap(
              spacing: 14,
              runSpacing: 6,
              children: [
                _amountLabel('Debit', debit, black),
                _amountLabel('Credit', credit, green),
                _amountLabel('Balance', balance, black),
              ],
            ),
          ],
        ),
      );

  Widget _amountLabel(String label, String value, Color valueColor) =>
      SizedBox(
        width: 88,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(label,
                style: f.copyWith(fontSize: 12, color: muted)),
            const SizedBox(height: 2),
            Text(value.isEmpty ? '—' : value,
                softWrap: true,
                style: f.copyWith(
                    fontSize: 14,
                    fontWeight: FontWeight.w700,
                    color: valueColor)),
          ],
        ),
      );

}
