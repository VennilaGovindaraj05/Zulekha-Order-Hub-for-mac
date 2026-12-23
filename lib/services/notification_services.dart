import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';

class NotificationService {
  NotificationService._();

  static final FlutterLocalNotificationsPlugin _plugin =
      FlutterLocalNotificationsPlugin();

  static bool _initialized = false;

  // Initialize notifications
  static Future<void> initialize() async {
    if (_initialized) return;

    const androidSettings = AndroidInitializationSettings(
      '@mipmap/ic_launcher',
    );

    const iosSettings = DarwinInitializationSettings(
      requestAlertPermission: false,
      requestBadgePermission: false,
      requestSoundPermission: false,
    );

    const settings = InitializationSettings(
      android: androidSettings,
      iOS: iosSettings,
    );

    await _plugin.initialize(settings: settings);

    _initialized = true;
  }

  // Request notification permission
  static Future<void> requestPermission() async {
    await initialize();

    await _plugin
        .resolvePlatformSpecificImplementation<
            AndroidFlutterLocalNotificationsPlugin>()
        ?.requestNotificationsPermission();

    await _plugin
        .resolvePlatformSpecificImplementation<
            IOSFlutterLocalNotificationsPlugin>()
        ?.requestPermissions(
          alert: true,
          badge: true,
          sound: true,
        );
  }

  // Common notification
  static Future<void> showNotification({
    required String title,
    required String body,
  }) async {
    try {
      await initialize();

      const androidDetails = AndroidNotificationDetails(
        'zulekha_client_notifications',
        'Zulekha Client Notifications',
        channelDescription:
            'Order and payment notifications',
        importance: Importance.max,
        priority: Priority.high,
        playSound: true,
        enableVibration: true,
      );

      const iosDetails = DarwinNotificationDetails(
        presentAlert: true,
        presentSound: true,
        presentBanner: true,
        presentList: true,
      );

      const details = NotificationDetails(
        android: androidDetails,
        iOS: iosDetails,
      );

      await _plugin.show(
        id: DateTime.now().millisecondsSinceEpoch %
            2147483647,
        title: title,
        body: body,
        notificationDetails: details,
      );
    } catch (e) {
      debugPrint('Notification error: $e');
    }
  }

  // Order success notification
  static Future<void> orderSuccess({
    required String orderNumber,
  }) async {
    await showNotification(
      title: 'Order Placed Successfully',
      body:
          'Your order #$orderNumber has been placed successfully.',
    );
  }

  // Payment success notification
  static Future<void> paymentSuccess({
    required double amount,
  }) async {
    await showNotification(
      title: 'Payment Successful',
      body:
          'Your payment of £${amount.toStringAsFixed(2)} has been recorded successfully.',
    );
  }
}