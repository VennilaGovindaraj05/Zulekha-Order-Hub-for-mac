import 'package:zulekha_food_app_v2/common/app_bottom_nav.dart';
import 'package:zulekha_food_app_v2/common/app_colour.dart';
import 'package:zulekha_food_app_v2/common/app_header.dart';

import 'package:flutter/material.dart';
import 'package:zulekha_food_app_v2/services/client_dashboard_service.dart';
import 'package:flutter/services.dart';
import 'package:zulekha_food_app_v2/services/customer_update_service.dart';
import 'package:zulekha_food_app_v2/common/app_font.dart';

class MyDetailsScreen extends StatefulWidget {
  const MyDetailsScreen({
    super.key,
    this.customerId,
    this.businessName = '',
    this.contactPerson = '',
    this.phone = '',
    this.email = '',
    this.address = '',
    this.pincode = '',
    this.accountId = '',
    this.onSave,
    this.onNavigationTap,
  });

  final int? customerId;
  final String businessName;
  final String contactPerson;
  final String phone;
  final String email;
  final String address;
  final String pincode;
  final String accountId;
  final ValueChanged<MyDetailsData>? onSave;
  final ValueChanged<int>? onNavigationTap;

  @override
  State<MyDetailsScreen> createState() => _MyDetailsScreenState();
}

class MyDetailsData {
  const MyDetailsData({
    required this.businessName,
    required this.contactPerson,
    required this.phone,
    required this.email,
    required this.address,
    required this.pincode,
    required this.accountId,
  });

  final String businessName;
  final String contactPerson;
  final String phone;
  final String email;
  final String address;
  final String pincode;
  final String accountId;
}

class _MyDetailsScreenState extends State<MyDetailsScreen> {
  static const navy = AppColors.navy;
  static const slate = Color(0xFF354665);
  static const page = Color(0xFFF3F5F9);
  late MyDetailsData _data;
  bool _loading = true;
  bool _failed = false;
  Map<String, dynamic> _customer = {};
  TextStyle get _font => AppFonts.jakarta();

  @override
  void initState() {
    super.initState();
    _data = MyDetailsData(
      businessName: widget.businessName,
      contactPerson: widget.contactPerson,
      phone: widget.phone,
      email: widget.email,
      address: widget.address,
      pincode: widget.pincode,
      accountId: widget.accountId,
    );
    _loadCustomer();
  }

  Future<void> _loadCustomer() async {
    setState(() { _loading = true; _failed = false; });
    try {
      final id = widget.customerId;
      if (id == null || id <= 0) throw StateError('Customer ID missing');
      final customer = await ClientDashboardService.getCustomerDetails(id);
      String field(String key) => (customer[key] ?? '').toString().trim();
      final data = MyDetailsData(
        businessName: field('customer_name'),
        contactPerson: field('contact_name'),
        phone: field('phone'),
        email: field('email'),
        address: ['address1', 'address2', 'address3'].map(field)
            .where((value) => value.isNotEmpty).join(', '),
        pincode: field('postcode'),
        accountId: field('customer_code'),
      );
      if (!mounted) return;
      setState(() { _customer = customer; _data = data; _loading = false; });
    } catch (_) {
      if (!mounted) return;
      setState(() { _failed = true; _loading = false; });
    }
  }

  Future<void> _edit() async {
    final id = widget.customerId;
    if (id == null || id <= 0 || _loading || _failed) return;
    final saved = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      isDismissible: false,
      enableDrag: false,
      useSafeArea: true,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(26)),
      ),
      builder: (_) => _DetailsEditor(customer: _customer, customerId: id),
    );
    if (!mounted || saved != true) return;
    await _loadCustomer();
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(
      content: Text(_failed ? 'Saved, but refresh failed. Please retry.' : 'Details updated successfully.'),
      behavior: SnackBarBehavior.floating,
    ));
    if (!_failed) widget.onSave?.call(_data);
  }

  Future<void> _copyId() async {
    await Clipboard.setData(ClipboardData(text: _data.accountId));
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
      content: Text('Account ID copied'),
      behavior: SnackBarBehavior.floating,
    ));
  }

  String _initials(String value) {
    final parts = value.trim().split(RegExp(r'\s+')).where((e) => e.isNotEmpty);
    return parts.isEmpty ? 'C' : parts.take(2).map((e) => e[0].toUpperCase()).join();
  }

  Widget _detail(IconData icon, String label, String value) => Padding(
    padding: const EdgeInsets.only(bottom: 18),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          width: 42, height: 42,
          decoration: BoxDecoration(color: slate, borderRadius: BorderRadius.circular(12)),
          child: Icon(icon, color: const Color(0xFFDCE7FF), size: 21),
        ),
        const SizedBox(width: 13),
        Expanded(child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(label, style: _font.copyWith(color: const Color(0xFFB5C4DC), fontSize: 12)),
            const SizedBox(height: 4),
            Text(value, style: _font.copyWith(color: Colors.white, fontSize: 14, fontWeight: FontWeight.w500)),
          ],
        )),
      ],
    ),
  );

  Widget _bottomNavigation() => AppBottomNav(

    currentIndex: 0,
    selectedItemColor: const Color(0xFF625D66),
    unselectedItemColor: const Color(0xFF625D66),


    onTap: widget.onNavigationTap ?? (index) {
      if (index == 0) Navigator.maybePop(context);
    },
  );

  @override
  Widget build(BuildContext context) => Scaffold(
        bottomNavigationBar: widget.onNavigationTap == null ? null : _bottomNavigation(),
    backgroundColor: page,
    appBar: AppHeader(
      backgroundColor: Colors.white,
      foregroundColor: navy,
      elevation: 0,
      title: Text('My Details', style: _font.copyWith(fontSize: 18, fontWeight: FontWeight.w600)),
    ),
    body: _loading ? const Center(child: CircularProgressIndicator(color: navy))
      : _failed ? Center(child: Column(mainAxisSize: MainAxisSize.min, children: [
          const Text('Unable to load customer details'),
          TextButton(onPressed: _loadCustomer, child: const Text('Retry')),
        ])) : SafeArea(
      child: ListView(
        padding: const EdgeInsets.all(18),
        children: [
          Container(
            padding: const EdgeInsets.all(22),
            decoration: BoxDecoration(
              color: navy,
              borderRadius: BorderRadius.circular(26),
              boxShadow: const [BoxShadow(color: Color(0x221B2A4A), blurRadius: 18, offset: Offset(0, 8))],
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(children: [
                  Expanded(child: Text('BUSINESS PROFILE', style: _font.copyWith(color: const Color(0xFFCBD5E1), fontSize: 11, letterSpacing: 1))),
                  TextButton.icon(
                    onPressed: _edit,
                    style: TextButton.styleFrom(backgroundColor: slate, foregroundColor: Colors.white),
                    icon: const Icon(Icons.edit_outlined, size: 17),
                    label: const Text('Edit'),
                  ),
                ]),
                const SizedBox(height: 18),
                Center(child: CircleAvatar(radius: 40, backgroundColor: const Color(0xFFE4EBF8), child: Text(_initials(_data.businessName), style: _font.copyWith(color: navy, fontSize: 27, fontWeight: FontWeight.w700)))),
                const SizedBox(height: 14),
                Text(_data.businessName, textAlign: TextAlign.center, style: _font.copyWith(color: Colors.white, fontSize: 22, fontWeight: FontWeight.w700)),
                const SizedBox(height: 5),
                Text(_data.contactPerson, textAlign: TextAlign.center, style: _font.copyWith(color: const Color(0xFFCBD5E1), fontSize: 14)),
                const SizedBox(height: 18),
                const Divider(color: Color(0xFF475569)),
                const SizedBox(height: 16),
                _detail(Icons.phone_outlined, 'Phone number', _data.phone),
                _detail(Icons.mail_outline_rounded, 'Email address', _data.email),
                _detail(Icons.location_on_outlined, 'Business address', _data.address),
                _detail(Icons.map_outlined, 'Pincode', _data.pincode),
                Container(
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(color: const Color(0xFFF1F5F9), borderRadius: BorderRadius.circular(16)),
                  child: Row(children: [
                    const Icon(Icons.lock_outline, color: Color(0xFF64748B)),
                    const SizedBox(width: 12),
                    Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text('ACCOUNT ID', style: _font.copyWith(color: const Color(0xFF64748B), fontSize: 10, letterSpacing: 1)),
                      Text(_data.accountId, style: _font.copyWith(color: navy, fontSize: 19, fontWeight: FontWeight.w600)),
                    ])),
                    IconButton(onPressed: _data.accountId.isEmpty ? null : _copyId, tooltip: 'Copy account ID', icon: const Icon(Icons.copy_rounded, color: navy)),
                  ]),
                ),
              ],
            ),
          ),
        ],
      ),
    ),
  );
}

class _DetailsEditor extends StatefulWidget {
  const _DetailsEditor({required this.customer, required this.customerId});
  final Map<String, dynamic> customer;
  final int customerId;
  @override
  State<_DetailsEditor> createState() => _DetailsEditorState();
}

class _DetailsEditorState extends State<_DetailsEditor> {
  static const navy = AppColors.navy;
  final _form = GlobalKey<FormState>();
  late final List<TextEditingController> _controllers;
  static const _keys = ['customer_name', 'contact_name', 'phone', 'email', 'address1', 'address2', 'address3', 'postcode'];
  bool _saving = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _controllers = _keys.map((key) => TextEditingController(
      text: (widget.customer[key] ?? '').toString(),
    )).toList();
  }

  @override
  void dispose() {
    for (final controller in _controllers) {
      controller.dispose();
    }
    super.dispose();
  }

  Future<void> _save() async {
    if (_saving || !_form.currentState!.validate()) return;
    final changes = <String, String>{};
    for (var i = 0; i < _keys.length; i++) {
      final value = _controllers[i].text.trim();
      if (value != (widget.customer[_keys[i]] ?? '').toString().trim()) {
        changes[_keys[i]] = value;
      }
    }
    if (changes.isEmpty) {
      Navigator.pop(context, false);
      return;
    }
    setState(() { _saving = true; _error = null; });
    try {
      await CustomerUpdateService.update(widget.customerId, changes);
      if (!mounted) return;
      Navigator.pop(context, true);
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _saving = false;
        _error = e is CustomerUpdateException ? e.message : 'Unable to confirm update. Check your connection and retry.';
      });
    }
  }

  Widget _field(int i, String label, {TextInputType? keyboard, int lines = 1}) => Padding(
    padding: const EdgeInsets.only(bottom: 15),
    child: TextFormField(
      enabled: !_saving, controller: _controllers[i], keyboardType: keyboard, maxLines: lines,
      decoration: InputDecoration(
        labelText: label, filled: true, fillColor: const Color(0xFFF3F5F9),
        border: OutlineInputBorder(borderRadius: BorderRadius.circular(13)),
        enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(13), borderSide: const BorderSide(color: Color(0xFFE1E5EE))),
        focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(13), borderSide: const BorderSide(color: navy, width: 1.5)),
      ),
      validator: (value) {
        final text = value?.trim() ?? '';
        if (text == (widget.customer[_keys[i]] ?? '').toString().trim()) return null;
        if (text.isEmpty && i != 5 && i != 6) return 'This field is required';
        if (i == 3 && !RegExp(r'^[^\s@]+@[^\s@]+\.[^\s@]+$').hasMatch(text)) return 'Enter a valid email address';
        return null;
      },
    ),
  );

  @override
  Widget build(BuildContext context) => PopScope(
    canPop: !_saving,
    child: Padding(
    padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
    child: SafeArea(
      top: false,
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(22, 12, 22, 24),
        child: Form(key: _form, child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisSize: MainAxisSize.min,
          children: [
            Center(child: Container(width: 36, height: 4, decoration: BoxDecoration(color: const Color(0xFFCBD5E1), borderRadius: BorderRadius.circular(4)))),
            Row(children: [
              Expanded(child: Text('Edit Details', style: AppFonts.jakarta(color: navy, fontSize: 21, fontWeight: FontWeight.w700))),
              IconButton(onPressed: _saving ? null : () => Navigator.pop(context), icon: const Icon(Icons.close, color: navy)),
            ]),
            const SizedBox(height: 12),
            _field(0, 'Business Name'),
            _field(1, 'Contact Person'),
            _field(2, 'Phone', keyboard: TextInputType.phone),
            _field(3, 'Email', keyboard: TextInputType.emailAddress),
            _field(4, 'Address line 1', lines: 2),
            _field(5, 'Address line 2 (optional)'),
            _field(6, 'Address line 3 (optional)'),
            _field(7, 'Pincode'),
            if (_error != null) Padding(padding: const EdgeInsets.only(bottom: 12), child: Text(_error!, style: const TextStyle(color: Colors.red))),
            SizedBox(height: 52, child: ElevatedButton.icon(
              onPressed: _saving ? null : _save,
              style: ElevatedButton.styleFrom(backgroundColor: navy, foregroundColor: Colors.white, shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14))),
              icon: _saving ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2)) : const Icon(Icons.save_outlined), label: Text(_saving ? 'Saving...' : 'Save Changes'),
            )),
          ],
        )),
      ),
    ),
    ),
  );
}
