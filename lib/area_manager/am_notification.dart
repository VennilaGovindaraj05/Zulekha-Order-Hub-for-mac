import 'package:zulekha_food_app_v2/common/app_colour.dart';
import 'package:zulekha_food_app_v2/common/app_font.dart';
import 'package:zulekha_food_app_v2/common/app_header.dart';
import 'package:flutter/material.dart';

class ManagerNotification {
  const ManagerNotification(this.title, this.message, this.time, this.icon,
      this.color, {this.isRead = false});
  final String title, message, time;
  final IconData icon;
  final Color color;
  final bool isRead;

  ManagerNotification read() => ManagerNotification(title, message, time,
      icon, color, isRead: true);
}

class ManagerNotificationScreen extends StatefulWidget {
  const ManagerNotificationScreen({super.key, required this.notifications});
  final ValueNotifier<List<ManagerNotification>> notifications;

  @override
  State<ManagerNotificationScreen> createState() => _ManagerNotificationScreenState();
}

class _ManagerNotificationScreenState extends State<ManagerNotificationScreen> {
  static const burgundy = AppColors.primary;
  static const navy = AppColors.navy;
  static const border = AppColors.border;
  bool _unreadOnly = false;
  TextStyle get font => AppFonts.jakarta();

  void _markRead(ManagerNotification item) {
    widget.notifications.value = [
      for (final n in widget.notifications.value)
        if (identical(n, item)) n.read() else n,
    ];
  }

  void _markAllRead() {
    widget.notifications.value = widget.notifications.value.map((n) => n.read()).toList();
  }

  void _open(ManagerNotification item) {
    _markRead(item);
    showDialog<void>(context: context, builder: (dialogContext) => AlertDialog(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
      title: Text(item.title, style: font.copyWith(color: navy, fontWeight: FontWeight.w700)),
      content: Text(item.message, style: font),
      actions: [TextButton(onPressed: () => Navigator.pop(dialogContext),
        child: Text('Close', style: font.copyWith(color: burgundy)))],
    ));
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.roseBackground,
      appBar: AppHeader(backgroundColor: burgundy, foregroundColor: Colors.white,
        title: Text('Notifications', style: font.copyWith(fontWeight: FontWeight.w800))),
      body: SafeArea(child: ValueListenableBuilder<List<ManagerNotification>>(
        valueListenable: widget.notifications,
        builder: (context, items, _) {
          final count = items.where((n) => !n.isRead).length;
          final visible = items.where((n) => !_unreadOnly || !n.isRead).toList();
          return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Container(color: AppColors.header, padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
              child: Text('You have $count unread notifications', style: font.copyWith(color: Colors.white))),
            Padding(padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
              child: Text('Sample notifications · UI preview', style: font.copyWith(color: navy, fontSize: 11))),
            Padding(padding: const EdgeInsets.all(12), child: Wrap(
              spacing: 8, runSpacing: 4, crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                ChoiceChip(label: const Text('All'), selected: !_unreadOnly,
                  selectedColor: const Color(0xFFF7E8ED), onSelected: (_) => setState(() => _unreadOnly = false)),
                ChoiceChip(label: const Text('Unread'), selected: _unreadOnly,
                  selectedColor: const Color(0xFFF7E8ED), onSelected: (_) => setState(() => _unreadOnly = true)),
                TextButton(onPressed: count == 0 ? null : _markAllRead,
                  child: Text('Mark all as read', style: font.copyWith(color: count == 0 ? Colors.grey : burgundy, fontSize: 12))),
              ])),
            Expanded(child: visible.isEmpty ? Center(child: Column(mainAxisSize: MainAxisSize.min, children: [
              const Icon(Icons.notifications_none_rounded, size: 48, color: burgundy),
              const SizedBox(height: 12), Text('No notifications', style: font.copyWith(color: navy, fontWeight: FontWeight.w700)),
            ])) : ListView.builder(padding: const EdgeInsets.fromLTRB(16, 0, 16, 20),
              itemCount: visible.length, itemBuilder: (context, index) {
                final item = visible[index];
                final group = item.time == 'Yesterday' ? 'Yesterday' : 'Today';
                final showGroup = index == 0 || (visible[index - 1].time == 'Yesterday') != (item.time == 'Yesterday');
                return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  if (showGroup) Padding(padding: const EdgeInsets.symmetric(vertical: 10),
                    child: Text(group, style: font.copyWith(color: navy, fontWeight: FontWeight.w700))),
                  Padding(padding: const EdgeInsets.only(bottom: 10), child: Material(
                    color: item.isRead ? Colors.white : const Color(0xFFFFF0F5),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(17), side: const BorderSide(color: border)),
                    child: InkWell(borderRadius: BorderRadius.circular(17), onTap: () => _open(item),
                      child: Padding(padding: const EdgeInsets.all(13), child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Container(width: 44, height: 44, decoration: BoxDecoration(color: item.color.withValues(alpha: .10), borderRadius: BorderRadius.circular(13)),
                          child: Icon(item.icon, color: item.color)),
                        const SizedBox(width: 12),
                        Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                          Text(item.title, style: font.copyWith(color: navy, fontWeight: FontWeight.w700, fontSize: 14)),
                          const SizedBox(height: 4), Text(item.message, style: font.copyWith(color: navy, fontSize: 12)),
                          const SizedBox(height: 6), Text(item.time, style: font.copyWith(color: Colors.black54, fontSize: 11)),
                        ])),
                        if (!item.isRead) ...[const SizedBox(width: 8), const Icon(Icons.circle, size: 9, color: burgundy)],
                      ])),
                    ),
                  )),
                ]);
              })),
          ]);
        },
      )),
    );
  }
}
