import 'dart:convert';
import 'dart:io' show Platform;

import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:get/get.dart';
import 'package:salon_user/app/backend/api/api.dart';
import 'package:salon_user/app/helper/router.dart';
import 'package:salon_user/app/helper/shared_pref.dart';
import 'package:salon_user/app/util/constant.dart';
import 'package:salon_user/firebase_options.dart';

/// Runs in a separate isolate when a push arrives while the app is in the
/// background or killed. The system tray shows `notification` messages by
/// itself, so nothing else is needed here.
@pragma('vm:entry-point')
Future<void> firebaseMessagingBackgroundHandler(RemoteMessage message) async {
  if (Firebase.apps.isEmpty) {
    await Firebase.initializeApp(
        options: DefaultFirebaseOptions.currentPlatform);
  }
}

/// Firebase Cloud Messaging (FCM) push notifications.
///
/// - asks permission (Android 13+ and iOS)
/// - gets the FCM token, keeps it in prefs as `fcm_token` and, when the user
///   is logged in, saves this phone with `push/registerDevice` (on app
///   start, after login/signup and on token refresh)
/// - shows a heads-up notification while the app is open (Android)
/// - on tap opens the booking (payment pushes) or the notifications page
class PushService {
  PushService._();

  static const _channel = AndroidNotificationChannel(
    'fcm_default_channel',
    'Papa Bear notifications',
    description: 'Bookings, orders, offers and wallet updates',
    importance: Importance.high,
  );

  static final _local = FlutterLocalNotificationsPlugin();
  static bool _started = false;

  /// A tap that arrived before the app could navigate (cold start).
  static RemoteMessage? _pendingOpen;

  static bool get _supported =>
      !kIsWeb && (Platform.isAndroid || Platform.isIOS);

  static Future<void> init() async {
    if (_started || !_supported) return;
    _started = true;
    try {
      final fm = FirebaseMessaging.instance;
      fm.onTokenRefresh.listen(_saveToken);

      // Android: the token does not need permission, so get it first.
      // iOS: the APNs token comes after permission, so ask first.
      if (Platform.isAndroid) await _fetchToken();
      await fm.requestPermission(alert: true, badge: true, sound: true);
      // iOS: show banners while the app is open too.
      await fm.setForegroundNotificationPresentationOptions(
          alert: true, badge: true, sound: true);

      if (Platform.isAndroid) {
        await _local.initialize(
          const InitializationSettings(
            android: AndroidInitializationSettings('@mipmap/ic_launcher'),
          ),
          onDidReceiveNotificationResponse: (r) =>
              _openFromData(_decode(r.payload)),
        );
        await _local
            .resolvePlatformSpecificImplementation<
                AndroidFlutterLocalNotificationsPlugin>()
            ?.createNotificationChannel(_channel);
      }

      FirebaseMessaging.onMessage.listen(_showForeground);
      FirebaseMessaging.onMessageOpenedApp.listen((m) => _openFromData(m.data));
      _pendingOpen = await fm.getInitialMessage();

      if (Platform.isIOS) await _fetchToken();
    } catch (e) {
      debugPrint('PushService.init: $e');
    }
  }

  /// Call once the first screen is up (home) to handle a cold-start tap.
  static void handlePendingOpen() {
    final m = _pendingOpen;
    _pendingOpen = null;
    if (m != null) _openFromData(m.data);
  }

  /// Send the saved token again (for example right after login).
  static Future<void> syncToken() async {
    final prefs = _prefs;
    final token = prefs?.getString('fcm_token');
    if (token == null || token.isEmpty) {
      await _fetchToken();
    } else {
      await _sendToServer(token, force: true);
    }
  }

  // ---------------------------------------------------------------- token

  static Future<void> _fetchToken() async {
    try {
      final fm = FirebaseMessaging.instance;
      if (Platform.isIOS) {
        // FCM needs the APNs token first. It is null on the Simulator.
        String? apns;
        for (var i = 0; i < 10 && apns == null; i++) {
          apns = await fm.getAPNSToken();
          if (apns == null) await Future.delayed(const Duration(seconds: 1));
        }
        if (apns == null) {
          debugPrint('PushService: no APNs token (Simulator?)');
          return;
        }
      }
      final token = await fm.getToken();
      if (token != null && token.isNotEmpty) await _saveToken(token);
    } catch (e) {
      debugPrint('PushService token: $e');
    }
  }

  static Future<void> _saveToken(String token) async {
    if (token.isEmpty) return;
    // Debug builds only: the token is not printed in release logs.
    if (kDebugMode) {
      debugPrint('==================== PUSH ====================');
      debugPrint('FCM token : $token');
      debugPrint('Device id : ${_prefs?.deviceId() ?? '-'}');
      debugPrint(
          'Logged in : ${(_prefs?.getString('token') ?? '').isNotEmpty}');
      debugPrint('==============================================');
    }
    _prefs?.putString('fcm_token', token);
    await _sendToServer(token);
  }

  static SharedPreferencesManager? get _prefs =>
      Get.isRegistered<SharedPreferencesManager>()
          ? Get.find<SharedPreferencesManager>()
          : null;

  /// Login token + FCM token already sent in this run, so login and the
  /// app-start call do not both hit the server.
  static String? _sentKey;

  static Future<void> _sendToServer(String token, {bool force = false}) async {
    final prefs = _prefs;
    if (prefs == null || !Get.isRegistered<ApiService>()) return;
    if (token.isEmpty || token == 'NA') return;
    final auth = prefs.getString('token') ?? '';
    if (auth.isEmpty) return; // not logged in: login/signup sends it later
    final key = '$auth|$token';
    if (!force && _sentKey == key) return;
    try {
      final res = await Get.find<ApiService>().postPrivate(
        AppConstants.registerDevice,
        {
          'fcm_token': token,
          'device_id': prefs.deviceId(),
          'platform': Platform.isIOS ? 'ios' : 'android',
        },
        auth,
      );
      if (res.statusCode == 200) {
        _sentKey = key;
        debugPrint('PushService registerDevice OK: ${res.body}');
      } else {
        debugPrint('PushService registerDevice ${res.statusCode}: ${res.body}');
      }
    } catch (e) {
      debugPrint('PushService send token: $e');
    }
  }

  // ------------------------------------------------------------- messages

  static Future<void> _showForeground(RemoteMessage m) async {
    // iOS shows it itself (presentation options above).
    if (!Platform.isAndroid) return;
    final n = m.notification;
    final title = n?.title ?? m.data['title']?.toString();
    final body =
        n?.body ?? m.data['body']?.toString() ?? m.data['message']?.toString();
    if ((title ?? '').isEmpty && (body ?? '').isEmpty) return;
    await _local.show(
      m.hashCode & 0x7fffffff,
      title,
      body,
      NotificationDetails(
        android: AndroidNotificationDetails(
          _channel.id,
          _channel.name,
          channelDescription: _channel.description,
          importance: Importance.high,
          priority: Priority.high,
          icon: '@mipmap/ic_launcher',
        ),
      ),
      payload: jsonEncode(m.data),
    );
  }

  static Map<String, dynamic> _decode(String? payload) {
    if (payload == null || payload.isEmpty) return {};
    try {
      final v = jsonDecode(payload);
      return v is Map ? Map<String, dynamic>.from(v) : {};
    } catch (_) {
      return {};
    }
  }

  /// Tapped notification (only when logged in):
  /// - payment_options / payment_paid: open that booking
  /// - admin_push: no screen, the app just opens
  /// - anything else: the notifications page
  static void _openFromData(Map<String, dynamic> data) {
    final loggedIn = (_prefs?.getString('uid') ?? '').isNotEmpty;
    if (!loggedIn) return;
    final type = data['type']?.toString() ?? '';
    if (type == 'admin_push') return;
    final appointmentId =
        int.tryParse(data['appointment_id']?.toString() ?? '');
    Future.delayed(const Duration(milliseconds: 300), () {
      if ((type == 'payment_options' || type == 'payment_paid') &&
          appointmentId != null) {
        Get.toNamed(AppRouter.getAppointmentDetailRoutes(),
            arguments: [appointmentId]);
        return;
      }
      if (Get.currentRoute == AppRouter.getNotificatinRoutes()) return;
      Get.toNamed(AppRouter.getNotificatinRoutes());
    });
  }
}
