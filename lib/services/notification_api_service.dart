import 'dart:async';
import 'dart:convert';
import 'dart:math';

import 'package:flutter/foundation.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:http/http.dart' as http;

import 'token_storage.dart';

class NotificationApiService {
  NotificationApiService._();

  static const String baseUrl =
      'https://backend.rockcliffegrouperp.co.uk/api';

  static const FlutterSecureStorage _storage =
      FlutterSecureStorage();

  static const String _deviceIdKey =
      'notification_device_id';

  static StreamSubscription<String>? _tokenSubscription;

  static Future<void> _pending = Future<void>.value();

  static bool _clientActive = false;

  // Android platform check
  static bool get _isSupported =>
      !kIsWeb &&
      defaultTargetPlatform == TargetPlatform.android;

  // Generate and store a permanent installation device ID
  static Future<String> getDeviceId() async {
    final existingId =
        await _storage.read(key: _deviceIdKey);

    if (existingId != null && existingId.isNotEmpty) {
      return existingId;
    }

    final random = Random.secure();

    final deviceId = List.generate(
      16,
      (_) => random.nextInt(256)
          .toRadixString(16)
          .padLeft(2, '0'),
    ).join();

    await _storage.write(
      key: _deviceIdKey,
      value: deviceId,
    );

    return deviceId;
  }

  // Register device with backend
  static Future<bool> registerDevice({
    String? fcmToken,
  }) async {
    if (!_isSupported) return false;

    try {
      final authToken = await TokenStorage.getToken();

      if (authToken == null || authToken.isEmpty) {
        debugPrint(
          'Notification API: Auth token missing',
        );
        return false;
      }

      final token = fcmToken ??
          await FirebaseMessaging.instance
              .getToken()
              .timeout(const Duration(seconds: 10));

      if (token == null || token.isEmpty) {
        debugPrint(
          'Notification API: FCM token missing',
        );
        return false;
      }

      final deviceId = await getDeviceId();

      // final deviceId = await getDeviceId();

// Temporary testing logs
if (kDebugMode) {
  debugPrint('LIVE DEVICE ID: $deviceId');
  debugPrint('LIVE FCM TOKEN: $token');
}

      final response = await http.post(
        Uri.parse('$baseUrl/notification-devices'),
        headers: {
          'Authorization': 'Bearer $authToken',
          'Content-Type': 'application/json',
          'Accept': 'application/json',
        },
        body: jsonEncode({
          'device_id': deviceId,
          'fcm_token': token,
          'platform': 'android',
        }),
      ).timeout(const Duration(seconds: 10));

      if (response.statusCode >= 200 &&
          response.statusCode < 300) {
        debugPrint(
          'Notification API: Device registered successfully',
        );

        return true;
      }

      debugPrint(
        'Notification API: Registration failed '
        '(${response.statusCode})',
      );

      return false;
    } catch (e) {
      debugPrint(
        'Notification API: Device registration error',
      );

      return false;
    }
  }

  // Queue registration requests
  static Future<void> _queueRegistration({
    String? fcmToken,
  }) {
    _pending = _pending.then((_) async {
      if (!_clientActive) return;

      await registerDevice(fcmToken: fcmToken);
    });

    return _pending;
  }

  // Call after successful client login
  static Future<void> startClientNotifications() async {
    if (!_isSupported) return;

    try {
      await _tokenSubscription?.cancel();

      _clientActive = true;

      // Automatically update refreshed FCM token
      _tokenSubscription =
          FirebaseMessaging.instance.onTokenRefresh.listen(
        (newToken) {
          if (_clientActive) {
            unawaited(
              _queueRegistration(fcmToken: newToken),
            );
          }
        },
        onError: (Object error) {
          debugPrint(
            'Notification API: Token refresh error',
          );
        },
      );

      // Initial device registration
      await _queueRegistration();
    } catch (e) {
      debugPrint(
        'Notification API: Initialization failed',
      );
    }
  }

  // Unregister device before logout
  static Future<bool> unregisterDevice() async {
    _clientActive = false;

    try {
      await _tokenSubscription?.cancel();
      _tokenSubscription = null;

      // Wait for any pending registration
      await _pending;

      if (!_isSupported) return true;

      final authToken = await TokenStorage.getToken();

      final deviceId =
          await _storage.read(key: _deviceIdKey);

      if (authToken == null || deviceId == null) {
        return false;
      }

      final response = await http.delete(
        Uri.parse(
          '$baseUrl/notification-devices/'
          '${Uri.encodeComponent(deviceId)}',
        ),
        headers: {
          'Authorization': 'Bearer $authToken',
          'Accept': 'application/json',
        },
      ).timeout(const Duration(seconds: 10));

      if (response.statusCode >= 200 &&
          response.statusCode < 300) {
        debugPrint(
          'Notification API: Device unregistered successfully',
        );

        return true;
      }

      debugPrint(
        'Notification API: Unregister failed '
        '(${response.statusCode})',
      );

      return false;
    } catch (e) {
      debugPrint(
        'Notification API: Unregister error',
      );

      return false;
    }
  }
}