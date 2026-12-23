import 'package:flutter/material.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_native_splash/flutter_native_splash.dart';
import 'package:zulekha_food_app_v2/login/login_screen.dart';
import 'package:zulekha_food_app_v2/services/notification_services.dart';

Future<void> main() async {
  final widgetsBinding =
      WidgetsFlutterBinding.ensureInitialized();

  // Preserve native splash screen
  FlutterNativeSplash.preserve(
    widgetsBinding: widgetsBinding,
  );

  // Minimum splash duration
  final splashDelay = Future<void>.delayed(
    const Duration(seconds: 3),
  );

  bool firebaseReady = false;

  // Firebase initialization
  try {
    debugPrint('Firebase initialization started');

    await Firebase.initializeApp().timeout(
      const Duration(seconds: 15),
    );

    firebaseReady = true;

    debugPrint('Firebase initialization successful');
  } catch (e) {
    debugPrint('Firebase initialization failed: $e');
  }

  // Existing local notification initialization
  try {
    await NotificationService.initialize();
  } catch (e) {
    debugPrint('Notification initialization error: $e');
  }

  // Foreground push notification listener
  if (firebaseReady) {
    FirebaseMessaging.onMessage.listen(
      (RemoteMessage message) async {
        debugPrint('Foreground FCM message received');

        final notification = message.notification;

        if (notification != null) {
          await NotificationService.showNotification(
            title: notification.title ?? 'Zulekha Order Hub',
            body: notification.body ?? '',
          );
        }
      },
    );
  }

  // Ensure minimum 3 seconds splash duration
  await splashDelay;

  runApp(const ZulekhaOrderHub());

  // Remove splash screen
  FlutterNativeSplash.remove();

  WidgetsBinding.instance.addPostFrameCallback((_) async {
    // Notification permission
    try {
      await NotificationService.requestPermission();
    } catch (e) {
      debugPrint('Notification permission error: $e');
    }

    // FCM token generation
    if (firebaseReady) {
      try {
        final token = await FirebaseMessaging.instance
            .getToken()
            .timeout(const Duration(seconds: 30));

        if (kDebugMode) {
          debugPrint(
            token != null
                ? 'FCM TOKEN: $token'
                : 'FCM token not available',
          );
        }
      } catch (e) {
        debugPrint('FCM Token Error: $e');
      }
    }
  });
}

class ZulekhaOrderHub extends StatelessWidget {
  const ZulekhaOrderHub({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Zulekha Order Hub',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        useMaterial3: true,
        scaffoldBackgroundColor: const Color(0xFFFBF7F8),
      ),
      home: const LoginScreen(),
    );
  }
}