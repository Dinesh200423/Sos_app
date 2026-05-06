// ─── Notification Service ─────────────────────────────────────────────────────
// lib/services/notification_service.dart

import 'dart:convert';
import 'package:dart_jsonwebtoken/dart_jsonwebtoken.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/services.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:http/http.dart' as http;

// Global navigator key — set this in main.dart
// navigatorKey is used to navigate from notification tap
import 'package:flutter/material.dart';

final GlobalKey<NavigatorState> navigatorKey = GlobalKey<NavigatorState>();

@pragma('vm:entry-point')
Future<void> firebaseMessagingBackgroundHandler(RemoteMessage message) async {
  print('📩 Background message: ${message.data}');
}

class NotificationService {
  static final NotificationService _instance = NotificationService._internal();
  factory NotificationService() => _instance;
  NotificationService._internal();

  final FirebaseMessaging _fcm = FirebaseMessaging.instance;
  final FlutterLocalNotificationsPlugin _localNotifications =
      FlutterLocalNotificationsPlugin();

  static const AndroidNotificationChannel _channel =
      AndroidNotificationChannel(
    'sos_channel',
    'SOS Alerts',
    description: 'Emergency SOS Alert Notifications',
    importance: Importance.max,
  );

  Future<void> initialize() async {
    FirebaseMessaging.onBackgroundMessage(firebaseMessagingBackgroundHandler);

    await _fcm.requestPermission(
        alert: true, badge: true, sound: true);

    const androidSettings =
        AndroidInitializationSettings('@mipmap/ic_launcher');
    const initSettings = InitializationSettings(android: androidSettings);

    await _localNotifications.initialize(
      initSettings,
      onDidReceiveNotificationResponse: (NotificationResponse response) {
        print('🔘 Notification tapped: ${response.payload}');
        _handleNotificationTap(response.payload);
      },
      onDidReceiveBackgroundNotificationResponse: _backgroundNotificationHandler,
    );

    final androidPlugin = _localNotifications
        .resolvePlatformSpecificImplementation<
            AndroidFlutterLocalNotificationsPlugin>();
    await androidPlugin?.createNotificationChannel(_channel);

    await _fcm.setForegroundNotificationPresentationOptions(
        alert: true, badge: true, sound: true);

    // ── Foreground message ──
    FirebaseMessaging.onMessage.listen((RemoteMessage message) {
      print('📩 Foreground message: ${message.data}');
      _showLocalNotification(message);
    });

    // ── Background notification tapped ──
    FirebaseMessaging.onMessageOpenedApp.listen((RemoteMessage message) {
      print('📲 Notification opened from background: ${message.data}');
      _handleNotificationData(message.data);
    });

    // ── App was terminated, opened from notification ──
    final initialMessage = await _fcm.getInitialMessage();
    if (initialMessage != null) {
      print('📲 App opened from terminated via notification');
      // Delay to let app fully load before navigating
      Future.delayed(const Duration(seconds: 2), () {
        _handleNotificationData(initialMessage.data);
      });
    }

    print('✅ NotificationService initialized');
  }

  // ── Handle notification tap — navigate to volunteer dashboard ──
  void _handleNotificationTap(String? payload) {
    if (payload == null) return;
    try {
      final data = jsonDecode(payload) as Map<String, dynamic>;
      _handleNotificationData(data);
    } catch (e) {
      print('❌ Payload parse error: $e');
    }
  }

  void _handleNotificationData(Map<String, dynamic> data) {
    final type = data['type'] as String? ?? '';
    final emergencyId = data['emergencyId'] as String? ?? '';

    if (type == 'SOS_ALERT' && emergencyId.isNotEmpty) {
      print('📲 Navigating to volunteer dashboard for emergency: $emergencyId');
      // Navigate to volunteer home screen — they can see and accept from there
      navigatorKey.currentState?.pushNamedAndRemoveUntil(
        '/volunteer',
        (route) => false,
      );
    }
  }

  Future<String?> getFCMToken() async {
    try {
      final token = await _fcm.getToken();
      print('📱 FCM Token: $token');
      return token;
    } catch (e) {
      print('❌ FCM token error: $e');
      return null;
    }
  }

  // ── Show local notification with ACCEPT / DECLINE actions ──
  void _showLocalNotification(RemoteMessage message) {
    final data = message.data;
    if (data.isEmpty) return;

    final emergencyType = data['emergencyType'] ?? 'Emergency';
    final victimName = data['victimName'] ?? 'Unknown';
    final address = data['address'] ?? 'Location shared';

    _localNotifications.show(
      DateTime.now().millisecondsSinceEpoch ~/ 1000,
      '🚨 SOS ALERT — $emergencyType',
      '$victimName needs help at $address',
      NotificationDetails(
        android: AndroidNotificationDetails(
          _channel.id,
          _channel.name,
          channelDescription: _channel.description,
          importance: Importance.max,
          priority: Priority.high,
          playSound: true,
          enableVibration: true,
          color: const Color(0xFFD32F2F),
          largeIcon: const DrawableResourceAndroidBitmap('@mipmap/ic_launcher'),
          styleInformation: BigTextStyleInformation(
            '$victimName needs help at $address\n\nTap to view and respond to emergency.',
            summaryText: emergencyType,
          ),
          actions: const [
            AndroidNotificationAction(
              'VIEW',
              'View Emergency',
              showsUserInterface: true,
              cancelNotification: true,
            ),
          ],
        ),
      ),
      payload: jsonEncode(data),
    );
  }

  // ── Get OAuth2 access token ──
  Future<String?> _getAccessToken() async {
    try {
      final jsonString =
          await rootBundle.loadString('assets/service-account.json');
      final serviceAccount = jsonDecode(jsonString);

      final clientEmail = serviceAccount['client_email'];
      final privateKeyStr = serviceAccount['private_key'];
      final now = DateTime.now();

      final jwt = JWT({
        'iss': clientEmail,
        'scope': 'https://www.googleapis.com/auth/firebase.messaging',
        'aud': 'https://oauth2.googleapis.com/token',
        'iat': now.millisecondsSinceEpoch ~/ 1000,
        'exp': (now.millisecondsSinceEpoch ~/ 1000) + 3600,
      });

      final privateKey = RSAPrivateKey(privateKeyStr);
      final token = jwt.sign(privateKey, algorithm: JWTAlgorithm.RS256);

      final response = await http.post(
        Uri.parse('https://oauth2.googleapis.com/token'),
        headers: {'Content-Type': 'application/x-www-form-urlencoded'},
        body: {
          'grant_type': 'urn:ietf:params:oauth:grant-type:jwt-bearer',
          'assertion': token,
        },
      );

      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);
        return data['access_token'];
      }
      print('❌ Token error: ${response.body}');
      return null;
    } catch (e) {
      print('❌ Access token error: $e');
      return null;
    }
  }

  // ── Send SOS notification ──
  Future<bool> sendSOSNotification({
    required String responderToken,
    required String victimName,
    required String emergencyType,
    required String address,
    required String emergencyId,
  }) async {
    try {
      final accessToken = await _getAccessToken();
      if (accessToken == null) return false;

      final url = Uri.parse(
          'https://fcm.googleapis.com/v1/projects/sos-assist-app/messages:send');

      final response = await http.post(
        url,
        headers: {
          'Content-Type': 'application/json',
          'Authorization': 'Bearer $accessToken',
        },
        body: jsonEncode({
          'message': {
            'token': responderToken,
            'data': {
              'title': 'SOS ALERT',
              'body': '$victimName needs help at $address',
              'emergencyId': emergencyId,
              'type': 'SOS_ALERT',
              'victimName': victimName,
              'emergencyType': emergencyType,
              'address': address,
            },
            'android': {'priority': 'high'},
          },
        }),
      );

      if (response.statusCode == 200) {
        print('✅ SOS sent to responder');
        return true;
      }
      print('❌ FCM error: ${response.body}');
      return false;
    } catch (e) {
      print('❌ Send error: $e');
      return false;
    }
  }
}

// ── Background notification handler (top-level function required) ──
@pragma('vm:entry-point')
void _backgroundNotificationHandler(NotificationResponse response) {
  print('📲 Background notification action: ${response.actionId}');
}