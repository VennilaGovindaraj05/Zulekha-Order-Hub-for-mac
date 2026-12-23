
import 'package:zulekha_food_app_v2/common/app_sizes.dart';
import 'package:zulekha_food_app_v2/common/app_bottom_nav.dart';
import 'package:zulekha_food_app_v2/common/app_colour.dart';
import 'package:zulekha_food_app_v2/common/app_header.dart';
import 'package:zulekha_food_app_v2/common/app_font.dart';

import 'package:zulekha_food_app_v2/client/client_dashboard.dart';
import 'package:flutter/material.dart';
import 'package:zulekha_food_app_v2/client/client_invoice.dart';
import 'package:zulekha_food_app_v2/client/myoffere.dart';
import 'package:zulekha_food_app_v2/client/place_order_screen.dart';

class ContactSupportScreen extends StatefulWidget {
  const ContactSupportScreen({super.key, this.customerId});

  final int? customerId;

  @override
  State<ContactSupportScreen> createState() => _ContactSupportScreenState();
}

class _ContactSupportScreenState extends State<ContactSupportScreen> {
  static const burgundy = AppColors.primary;
  static const accent = AppColors.primary;
  static const navy = AppColors.navy;
  static const background = AppColors.roseBackground;
  static const border = AppColors.border;
  static const muted = Color(0xFF625D66);

  TextStyle get font => AppFonts.jakarta();
  final _detailsController = TextEditingController();
  String _selectedInvoice = 'INV-1127 · ORD-1009';
  String _issueType = 'Wrong item delivered';

  final List<String> _invoices = const [
    'INV-1127 · ORD-1009',
    'INV-1131 · ORD-1010',
    'INV-1134 · ORD-1012',
  ];

  final List<String> _issueTypes = const [
    'Wrong item delivered',
    'Wrong price charged',
    'Adjustment for items not delivered',
    'Other',
  ];

  @override
  void dispose() {
    _detailsController.dispose();
    super.dispose();
  }

  void _submitTicket() {
    if (_detailsController.text.trim().isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Please enter the issue details.', style: font),
          backgroundColor: burgundy,
          behavior: SnackBarBehavior.floating,
        ),
      );
      return;
    }

    FocusScope.of(context).unfocus();
    showDialog<void>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
        icon: const Icon(Icons.check_circle_rounded, color: Color(0xFF176B3B), size: 42),
        title: Text('Ticket prepared', style: font.copyWith(fontWeight: FontWeight.w700, color: navy)),
        content: Text(
          'Your support request for $_selectedInvoice has been recorded in this demo.',
          style: font.copyWith(fontSize: 13, color: Colors.black, height: 1.45),
        ),
        actions: [
          TextButton(
            onPressed: () {
              Navigator.pop(dialogContext);
              _detailsController.clear();
            },
            child: Text('Done', style: font.copyWith(color: accent, fontWeight: FontWeight.w700)),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: background,
      appBar: AppHeader(
        backgroundColor: burgundy,
        foregroundColor: Colors.white,
        elevation: 0,
        toolbarHeight: AppSizes.header,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_rounded),
          onPressed: () => ClientDashboard.goHome(context, widget.customerId),
        ),
        titleSpacing: 0,
        title: Text(
          'Contact Support',
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: font.copyWith(
            fontSize: 18,
            fontWeight: FontWeight.w700,
            color: Colors.white,
          ),
        ),
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: 12),
            child: Image.asset(
              AppHeader.logoAsset,
              width: 100,
              height: 70,
              fit: BoxFit.contain,
              errorBuilder: (_, _, _) => const Icon(
                Icons.storefront_rounded,
                color: Colors.white,
              ),
            ),
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(17, 17, 17, 20),
        children: [
          _buildReportCard(),
          const SizedBox(height: 19),
          Text('Frequently asked', style: font.copyWith(fontSize: 15, fontWeight: FontWeight.w700, color: navy)),
          const SizedBox(height: 10),
          _faq('How do I place a new order?', 'Tap Order in the bottom bar, add products to your cart, then tap Place order.', true),
          _faq('How do I track an order?', 'Open My Invoices or Recent Orders to review your order information and current status.', false),
          _faq('Where is my invoice?', 'Go to Invoices. Every invoice is listed with its balance due and can be printed.', true),
          _faq('How do I cancel an order?', 'Please submit a support ticket with the order number. Our support team can review the request.', false),
          _faq('How do I update my address or contact details?', 'Open My Details, update your business contact information and save the changes.', false),
          const SizedBox(height: 14),
          Center(
            child: Text('Email: support@megworld.com', style: font.copyWith(fontSize: 12, color: muted)),
          ),
        ],
      ),
      bottomNavigationBar: _bottomNavigation(),
    );
  }

  Widget _buildReportCard() {
    return Container(
      padding: const EdgeInsets.all(15),
      decoration: BoxDecoration(
        color: Colors.white,
        border: Border.all(color: border),
        borderRadius: BorderRadius.circular(17),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('Report a mistake in this order', style: font.copyWith(fontSize: 14, fontWeight: FontWeight.w700, color: navy)),
          const SizedBox(height: 10),
          Text('Select invoice', style: font.copyWith(fontSize: 12.5, fontWeight: FontWeight.w600, color: navy)),
          const SizedBox(height: 6),
          Container(
            height: 47,
            padding: const EdgeInsets.symmetric(horizontal: 12),
            decoration: BoxDecoration(border: Border.all(color: border), borderRadius: BorderRadius.circular(13)),
            child: DropdownButtonHideUnderline(
              child: DropdownButton<String>(
                value: _selectedInvoice,
                isExpanded: true,
                icon: const Icon(Icons.keyboard_arrow_down_rounded, color: Colors.black),
                style: font.copyWith(fontSize: 13, color: Colors.black),
                items: _invoices.map((e) => DropdownMenuItem(value: e, child: Text(e))).toList(),
                onChanged: (value) => setState(() => _selectedInvoice = value ?? _selectedInvoice),
              ),
            ),
          ),
          const SizedBox(height: 12),
          Text('What went wrong?', style: font.copyWith(fontSize: 12.5, fontWeight: FontWeight.w600, color: navy)),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: _issueTypes.map((type) {
              final selected = _issueType == type;
              return ChoiceChip(
                label: Text(type),
                selected: selected,
                onSelected: (_) => setState(() => _issueType = type),
                showCheckmark: false,
                backgroundColor: Colors.white,
                selectedColor: burgundy,
                side: BorderSide(color: selected ? burgundy : border),
                shape: const StadiumBorder(),
                labelStyle: font.copyWith(
                  color: selected ? Colors.white : navy,
                  fontSize: 11.5,
                  fontWeight: FontWeight.w600,
                ),
                padding: const EdgeInsets.symmetric(horizontal: 3, vertical: 5),
              );
            }).toList(),
          ),
          const SizedBox(height: 12),
          Text('Details', style: font.copyWith(fontSize: 12.5, fontWeight: FontWeight.w600, color: navy)),
          const SizedBox(height: 6),
          TextField(
            controller: _detailsController,
            minLines: 3,
            maxLines: 4,
            style: font.copyWith(fontSize: 12.5, color: Colors.black),
            decoration: InputDecoration(
              hintText: 'Example: we ordered 20 packs but only 15 arrived.',
              hintStyle: font.copyWith(fontSize: 12, color: muted, height: 1.4),
              contentPadding: const EdgeInsets.all(13),
              enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(13), borderSide: const BorderSide(color: border)),
              focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(13), borderSide: const BorderSide(color: burgundy, width: 1.3)),
            ),
          ),
          const SizedBox(height: 13),
          SizedBox(
            width: double.infinity,
            height: 49,
            child: ElevatedButton(
              onPressed: _submitTicket,
              style: ElevatedButton.styleFrom(
                backgroundColor: accent,
                foregroundColor: Colors.white,
                elevation: 0,
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(13)),
              ),
              child: Text('Submit ticket', style: font.copyWith(fontSize: 13.5, fontWeight: FontWeight.w700)),
            ),
          ),
        ],
      ),
    );
  }

  Widget _faq(String question, String answer, bool initiallyExpanded) {
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      decoration: BoxDecoration(
        color: Colors.white,
        border: Border.all(color: border),
        borderRadius: BorderRadius.circular(15),
      ),
      child: Theme(
        data: Theme.of(context).copyWith(dividerColor: Colors.transparent),
        child: ExpansionTile(
          initiallyExpanded: initiallyExpanded,
          tilePadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 1),
          childrenPadding: const EdgeInsets.fromLTRB(14, 0, 14, 13),
          iconColor: accent,
          collapsedIconColor: navy,
          title: Text(question, style: font.copyWith(fontSize: 13, fontWeight: FontWeight.w600, color: navy)),
          children: [
            Align(
              alignment: Alignment.centerLeft,
              child: Text(answer, style: font.copyWith(fontSize: 11.5, height: 1.45, color: muted)),
            ),
          ],
        ),
      ),
    );
  }

  Widget _bottomNavigation() {
    return AppBottomNav(

      currentIndex: 4,
      selectedItemColor: accent,
      unselectedItemColor: Colors.black,


      onTap: (index) {
        switch (index) {
          case 0:
            ClientDashboard.goHome(context, widget.customerId);
            break;
          case 1:
            Navigator.of(context).push(MaterialPageRoute(builder: (_) => PlaceOrderScreen(clientId: widget.customerId)));
            break;
          case 2:
            Navigator.of(context).push(MaterialPageRoute(builder: (_) => ClientInvoicesScreen(customerId: widget.customerId)));
            break;
          case 3:
            Navigator.of(context).push(MaterialPageRoute(builder: (_) => MyOffersScreen(customerId: widget.customerId)));
            break;
          case 4:
            break;
        }
      },
    );
  }

}
