import 'dart:async';
import 'dart:convert';

import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

const _channel = AndroidNotificationChannel(
  'renova_activity',
  'Activité RENOVA',
  description: 'Alertes concernant vos projets, chantiers et votre entreprise.',
  importance: Importance.high,
);

final FlutterLocalNotificationsPlugin _localNotifications =
    FlutterLocalNotificationsPlugin();

@pragma('vm:entry-point')
Future<void> renovaFirebaseMessagingBackgroundHandler(
  RemoteMessage message,
) async {
  WidgetsFlutterBinding.ensureInitialized();
  if (defaultTargetPlatform == TargetPlatform.android && Firebase.apps.isEmpty) {
    await Firebase.initializeApp();
  }
}

class PushNotificationService {
  PushNotificationService._();

  static SupabaseClient? _client;
  static StreamSubscription<String>? _tokenSubscription;
  static StreamSubscription<AuthState>? _authSubscription;
  static StreamSubscription<RemoteMessage>? _messageSubscription;
  static bool _initialized = false;
  static String? _registeredUserId;

  static Future<void> initialize(SupabaseClient? client) async {
    if (_initialized || kIsWeb || defaultTargetPlatform != TargetPlatform.android) return;
    _initialized = true;
    _client = client;

    try {
      await Firebase.initializeApp();
      FirebaseMessaging.onBackgroundMessage(
        renovaFirebaseMessagingBackgroundHandler,
      );

      await _localNotifications.initialize(
        settings: const InitializationSettings(
          android: AndroidInitializationSettings('@mipmap/ic_launcher'),
        ),
      );

      final androidPlugin = _localNotifications
          .resolvePlatformSpecificImplementation<
              AndroidFlutterLocalNotificationsPlugin>();
      await androidPlugin?.createNotificationChannel(_channel);

      _messageSubscription = FirebaseMessaging.onMessage.listen(
        _showForegroundNotification,
      );
      FirebaseMessaging.onMessageOpenedApp.listen((message) {
        // The in-app notification remains the source of truth for navigation.
        // Opening the push brings the user back into RENOVA.
        debugPrint('RENOVA push opened: ${message.messageId ?? 'no-id'}');
      });

      final messaging = FirebaseMessaging.instance;
      final settings = await messaging.requestPermission(
        alert: true,
        badge: true,
        sound: true,
      );
      if (settings.authorizationStatus == AuthorizationStatus.denied) {
        debugPrint('RENOVA notifications permission denied by the user.');
      }

      final currentUser = client?.auth.currentUser;
      if (currentUser != null) {
        await _enableForUser(currentUser.id);
      }

      _tokenSubscription = messaging.onTokenRefresh.listen((token) async {
        final userId = _client?.auth.currentUser?.id;
        if (userId != null) await _saveToken(userId, token);
      });

      if (client != null) {
        _authSubscription = client.auth.onAuthStateChange.listen((event) async {
          final user = event.session?.user;
          if (user == null) {
            await _removeCurrentDeviceToken();
          } else {
            await _enableForUser(user.id);
          }
        });
      }

      final initialMessage = await messaging.getInitialMessage();
      if (initialMessage != null) {
        debugPrint('RENOVA launched from push: ${initialMessage.messageId ?? 'no-id'}');
      }
    } catch (error, stackTrace) {
      // Push setup must never prevent the core app (authentication and offline
      // calculators) from opening when Firebase is not yet fully configured.
      debugPrint('RENOVA push initialization skipped: $error');
      debugPrintStack(stackTrace: stackTrace);
    }
  }

  static Future<void> _enableForUser(String userId) async {
    final settings = await FirebaseMessaging.instance.requestPermission(
      alert: true,
      badge: true,
      sound: true,
    );
    if (settings.authorizationStatus == AuthorizationStatus.denied) {
      debugPrint('RENOVA notifications permission denied by the user.');
      return;
    }
    await _registerCurrentToken(userId);
  }

  static Future<void> _registerCurrentToken(String userId) async {
    final token = await FirebaseMessaging.instance.getToken();
    if (token != null && token.isNotEmpty) await _saveToken(userId, token);
  }

  static Future<void> _saveToken(String userId, String token) async {
    final client = _client;
    if (client == null) return;
    await client.from('user_push_tokens').upsert(
      {
        'user_id': userId,
        'token': token,
        'platform': 'android',
        'last_seen_at': DateTime.now().toUtc().toIso8601String(),
        'updated_at': DateTime.now().toUtc().toIso8601String(),
      },
      onConflict: 'user_id,token',
    );
    _registeredUserId = userId;
  }

  static Future<void> _removeCurrentDeviceToken() async {
    final client = _client;
    if (client == null) return;
    try {
      final token = await FirebaseMessaging.instance.getToken();
      final userId = _registeredUserId;
      if (token != null && userId != null) {
        await client
            .from('user_push_tokens')
            .delete()
            .eq('user_id', userId)
            .eq('token', token);
      }
      _registeredUserId = null;
    } catch (error) {
      debugPrint('RENOVA could not unregister push token: $error');
    }
  }

  static Future<void> _showForegroundNotification(RemoteMessage message) async {
    final notification = message.notification;
    final title = notification?.title ?? message.data['title']?.toString();
    final body = notification?.body ?? message.data['body']?.toString();
    if (title == null || body == null) return;

    await _localNotifications.show(
      id: message.messageId?.hashCode ?? DateTime.now().millisecondsSinceEpoch ~/ 1000,
      title: title,
      body: body,
      notificationDetails: const NotificationDetails(
        android: AndroidNotificationDetails(
          'renova_activity',
          'Activité RENOVA',
          channelDescription:
              'Alertes concernant vos projets, chantiers et votre entreprise.',
          importance: Importance.high,
          priority: Priority.high,
          icon: '@mipmap/ic_launcher',
        ),
      ),
      payload: jsonEncode(message.data),
    );
  }

  static Future<void> dispose() async {
    await _tokenSubscription?.cancel();
    await _authSubscription?.cancel();
    await _messageSubscription?.cancel();
    _tokenSubscription = null;
    _authSubscription = null;
    _messageSubscription = null;
    _initialized = false;
  }
}
