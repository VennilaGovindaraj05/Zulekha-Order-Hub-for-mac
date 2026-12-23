import 'package:zulekha_food_app_v2/common/app_sizes.dart';
import 'package:zulekha_food_app_v2/common/app_bottom_nav.dart';
import 'package:zulekha_food_app_v2/common/app_colour.dart';
import 'package:zulekha_food_app_v2/common/app_header.dart';
import 'package:zulekha_food_app_v2/client/client_dashboard.dart';
import 'dart:convert';
import 'package:http/http.dart' as http;
import 'package:flutter/material.dart';
import 'package:zulekha_food_app_v2/common/app_font.dart';
import 'package:zulekha_food_app_v2/client/place_order_screen.dart';
import 'package:zulekha_food_app_v2/client/client_invoice.dart';
import 'package:zulekha_food_app_v2/client/contact_support.dart';
import 'package:zulekha_food_app_v2/services/token_storage.dart';

class MyOffersScreen extends StatefulWidget {
  const MyOffersScreen({super.key, this.customerId});
  final int? customerId;
  @override
  State<MyOffersScreen> createState() => _MyOffersScreenState();
}

class _MyOffersScreenState extends State<MyOffersScreen> {
  static const burgundy = AppColors.primary;
  static const accent = burgundy;
  static const bg = AppColors.roseBackground;
  static const navy = AppColors.navy;
  static const muted = Color(0xFF5E5A66);
  static const border = AppColors.border;
  TextStyle get f => AppFonts.jakarta();
  late Future<List<Map<String, dynamic>>> _offers;
  @override
  void initState() { super.initState(); _offers = _loadOffers(); }
  bool _true(dynamic v) => v == true || v == 1 || '$v'.toLowerCase() == 'true' || '$v' == '1';
  String _text(dynamic v) => v?.toString().trim() ?? '';
  bool _eligible(Map<String, dynamic> p) {
    if (!_true(p['is_active'])) return false;
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    for (final key in ['start_date', 'end_date']) {
      final raw = _text(p[key]);
      if (raw.isEmpty) continue;
      final d = DateTime.tryParse(raw);
      if (d == null) return false;
      final day = DateTime(d.year, d.month, d.day);
      if (key == 'start_date' ? today.isBefore(day) : today.isAfter(day)) return false;
    }
    if (_true(p['all_clients'])) return true;
    final ids = p['client_ids'];
    return ids is List && ids.any((id) => _text(id) == '${widget.customerId}');
  }
  Future<List<Map<String, dynamic>>> _loadOffers() async {
    if (widget.customerId == null || widget.customerId! <= 0) {
      throw Exception('Customer ID unavailable. Open My Offers from your dashboard.');
    }
    final token = await TokenStorage.getToken();
    if (token == null || token.trim().isEmpty) throw Exception('Please login again.');
    final result = <Map<String, dynamic>>[];
    final seen = <String>{};
    int page = 1, lastPage = 1;
    do {
      final response = await http.get(Uri.https('backend.rockcliffegrouperp.co.uk', '/api/promotions', {'is_active':'1', 'page':'$page'}), headers: {'Accept':'application/json', 'Authorization':'Bearer $token'}).timeout(const Duration(seconds: 30));
      if (response.statusCode != 200) throw Exception('Unable to load offers (${response.statusCode}).');
      final root = jsonDecode(response.body);
      if (root is! Map || root['success'] == false) throw Exception('Invalid promotions response.');
      final data = root['data'];
      final rows = data is Map ? data['data'] : data;
      if (rows is! List) throw Exception('Invalid promotions list.');
      lastPage = data is Map ? int.tryParse('${data['last_page']}') ?? 1 : 1;
      for (final row in rows) {
        if (row is! Map) continue;
        final p = Map<String,dynamic>.from(row);
        final key = _text(p['id']).isNotEmpty ? _text(p['id']) : _text(p['code']);
        if (_eligible(p) && (key.isEmpty || seen.add(key))) result.add(p);
      }
      page++;
    } while (page <= lastPage);
    return result;
  }
  void _openPage(BuildContext context, Widget page) => Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => page));
  void _message(String value) => ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(value, style: f)));
  String _number(double n) => n.toStringAsFixed(n == n.roundToDouble() ? 0 : 2);
  Widget _apiOffer(Map<String,dynamic> p, int index) {
    final type = _text(p['promo_type']);
    final pct = double.tryParse(_text(p['pct'])) ?? 0;
    final title = (type.toLowerCase() == 'percentage' || type.toLowerCase() == 'percent') && pct > 0 ? '${_number(pct)}% off' : (type.isEmpty ? 'Offer' : type);
    final description = [_text(p['note']), _text(p['description']), _text(p['name'])].firstWhere((v) => v.isNotEmpty, orElse: () => 'Promotion');
    final conditions = <String>[_true(p['all_clients']) ? 'All clients' : 'Selected clients'];
    final minOrder = double.tryParse(_text(p['min_order'])) ?? 0;
    final minQty = double.tryParse(_text(p['min_qty'])) ?? 0;
    if (minOrder > 0) conditions.add('Min. order £${minOrder.toStringAsFixed(2)}');
    if (minQty > 0) conditions.add('Min. quantity ${_number(minQty)}');
    final end = DateTime.tryParse(_text(p['end_date']));
    final validity = end == null ? 'No expiry date specified' : 'Valid until ${MaterialLocalizations.of(context).formatMediumDate(end)}';
    return _offer(title, description, _text(p['code']), conditions.join(' · '), validity, [navy, burgundy, const Color(0xFF8A5A00)][index % 3]);
  }
  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: bg,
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
      title: Text('My Offers', style: f.copyWith(
        color: Colors.white, fontSize: 21, fontWeight: FontWeight.w800)),
      actions: [
        Padding(
          padding: const EdgeInsets.only(right: 12),
          child: Image.asset(
            AppHeader.logoAsset,
            width: 100,
            height: 70,
            fit: BoxFit.contain,
            errorBuilder: (_, _, _) => const Icon(
              Icons.storefront_rounded, color: Colors.white),
          ),
        ),
      ],
    ),
    body: FutureBuilder<List<Map<String,dynamic>>>(future:_offers,builder:(context,snapshot){
      if (snapshot.connectionState != ConnectionState.done) return const Center(child:CircularProgressIndicator(color:burgundy));
      if (snapshot.hasError) return Center(child:Padding(padding:const EdgeInsets.all(24),child:Column(mainAxisSize:MainAxisSize.min,children:[Text(snapshot.error.toString().replaceFirst('Exception: ',''),textAlign:TextAlign.center,style:f.copyWith(color:navy)),const SizedBox(height:12),OutlinedButton(onPressed:()=>setState(()=>_offers=_loadOffers()),child:const Text('Retry'))])));
      final offers = snapshot.data ?? [];
      if (offers.isEmpty) return Center(child:Text('No active offers available',style:f.copyWith(color:navy)));
      return ListView(padding:const EdgeInsets.all(16),children:[for(int i=0;i<offers.length;i++) ...[_apiOffer(offers[i],i),const SizedBox(height:14)],OutlinedButton.icon(onPressed:()=>_message('Print offers feature will be connected later.'),icon:const Icon(Icons.print_outlined),label:Text('Print offers',style:f.copyWith(fontWeight:FontWeight.w700)),style:OutlinedButton.styleFrom(foregroundColor:accent,side:const BorderSide(color:accent,width:1.5),minimumSize:const Size.fromHeight(48),shape:RoundedRectangleBorder(borderRadius:BorderRadius.circular(12))))]);
    }),bottomNavigationBar:_bottomNavigation(context));
  Widget _offer(String title,String subtitle,String code,String condition,String validity,Color headerColor) => Container(
    decoration:BoxDecoration(color:Colors.white,border:Border.all(color:border),borderRadius:BorderRadius.circular(16)),clipBehavior:Clip.antiAlias,child:Column(children:[
      Container(width:double.infinity,color:headerColor,padding:const EdgeInsets.all(14),child:Row(mainAxisAlignment:MainAxisAlignment.spaceBetween,children:[Expanded(child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[Text(title,style:f.copyWith(color:Colors.white,fontSize:22,fontWeight:FontWeight.w800)),const SizedBox(height:3),Text(subtitle,style:f.copyWith(color:Colors.white.withValues(alpha:.9),fontSize:12))])),const SizedBox(width:8),Flexible(child:Container(padding:const EdgeInsets.symmetric(horizontal:9,vertical:7),decoration:BoxDecoration(border:Border.all(color:Colors.white70),borderRadius:BorderRadius.circular(8)),child:Text(code,style:f.copyWith(color:Colors.white,fontSize:11,fontWeight:FontWeight.w800,letterSpacing:.4))))])),
      Padding(padding:const EdgeInsets.all(13),child:Row(children:[Expanded(child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[Text(condition,style:f.copyWith(fontSize:12,color:navy)),const SizedBox(height:4),Text(validity,style:f.copyWith(fontSize:11,color:muted))])),const SizedBox(width:8),FilledButton(onPressed:code.trim().isEmpty ? null : ()=>_openPage(context,PlaceOrderScreen(clientId:widget.customerId,initialPromoCode:code)),style:FilledButton.styleFrom(backgroundColor:accent,foregroundColor:Colors.white,shape:RoundedRectangleBorder(borderRadius:BorderRadius.circular(10))),child:Text('Use offer',style:f.copyWith(fontSize:12,fontWeight:FontWeight.w700)))]))]));
  Widget _bottomNavigation(BuildContext context) => Container(decoration:const BoxDecoration(color:Colors.white,border:Border(top:BorderSide(color:border))),child:SafeArea(top:false,child:SizedBox(height:62,child:Row(children:[
    _navItem(Icons.home_outlined,'Home',false,()=>ClientDashboard.goHome(context, widget.customerId)),
    _navItem(Icons.shopping_cart_outlined,'Order',false,()=>_openPage(context,PlaceOrderScreen(clientId:widget.customerId))),
    _navItem(Icons.description_outlined,'Invoices',false,()=>_openPage(context,ClientInvoicesScreen(customerId:widget.customerId))),
    _navItem(Icons.local_offer_outlined,'Offers',true,(){}),
    _navItem(Icons.support_agent_rounded,'Support',false,()=>_openPage(context,ContactSupportScreen(customerId: widget.customerId)))]))));
  Widget _navItem(IconData icon, String label, bool selected, VoidCallback onTap) => AppNavItem(icon: icon, label: label, selected: selected, onTap: onTap);
}