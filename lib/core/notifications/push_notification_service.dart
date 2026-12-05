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
Future<void> renovaFirebaseMessagingBackgroundHandler(RemoteMessage message) async {
  WidgetsFlutterBinding.ensureInitialized();
  if (Firebase.apps.isEmpty) await Firebase.initializeApp();
}

class PushNotificationService {
  PushNotificationService._();

  static SupabaseClient? _client;
  static StreamSubscription<String>? _tokenSubscription;
  static StreamSubscription<AuthState>? _authSubscription;
  static StreamSubscription<RemoteMessage>? _messageSubscription;
  static StreamSubscription<RemoteMessage>? _openedSubscription;
  static bool _initialized = false;
  static String? _registeredUserId;
  static String? _registeredToken;
  static Map<String,dynamic>? _pendingOpenData;
  static Future<void> Function(Map<String,dynamic>)? _openHandler;

  static void clearNotificationOpenHandler(){_openHandler=null;}

  static void setNotificationOpenHandler(
    Future<void> Function(Map<String,dynamic>) handler,
  ) {
    _openHandler=handler;
    final pending=_pendingOpenData;
    if(pending!=null){
      _pendingOpenData=null;
      unawaited(_dispatchOpen(pending));
    }
  }

  static Future<void> initialize(SupabaseClient? client) async {
    if (_initialized || kIsWeb ||
        (defaultTargetPlatform != TargetPlatform.android &&
         defaultTargetPlatform != TargetPlatform.iOS)) return;
    _client=client;
    try {
      if(Firebase.apps.isEmpty) await Firebase.initializeApp();
      FirebaseMessaging.onBackgroundMessage(renovaFirebaseMessagingBackgroundHandler);

      const initializationSettings=InitializationSettings(
        android:AndroidInitializationSettings('@mipmap/ic_launcher'),
        iOS:DarwinInitializationSettings(),
      );
      await _localNotifications.initialize(
        settings:initializationSettings,
        onDidReceiveNotificationResponse:(response){
          final payload=response.payload;
          if(payload==null||payload.isEmpty)return;
          try{
            final decoded=jsonDecode(payload);
            if(decoded is Map)unawaited(_dispatchOpen(Map<String,dynamic>.from(decoded)));
          }catch(error){debugPrint('RENOVA invalid local notification payload: $error');}
        },
      );

      if(defaultTargetPlatform==TargetPlatform.android){
        final androidPlugin=_localNotifications.resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin>();
        await androidPlugin?.createNotificationChannel(_channel);
      }

      _messageSubscription=FirebaseMessaging.onMessage.listen(_showForegroundNotification);
      _openedSubscription=FirebaseMessaging.onMessageOpenedApp.listen((message){
        unawaited(_dispatchOpen(Map<String,dynamic>.from(message.data)));
      });

      final messaging=FirebaseMessaging.instance;
      final currentUser=client?.auth.currentUser;
      if(currentUser!=null)await _enableForUser(currentUser.id);

      _tokenSubscription=messaging.onTokenRefresh.listen((token)async{
        final userId=_client?.auth.currentUser?.id;
        if(userId!=null)await _saveToken(userId,token);
      });

      if(client!=null){
        _authSubscription=client.auth.onAuthStateChange.listen((event)async{
          final user=event.session?.user;
          if(user==null){
            await _removeCurrentDeviceToken();
          }else{
            if(_registeredUserId!=null&&_registeredUserId!=user.id){
              await _removeCurrentDeviceToken();
            }
            await _enableForUser(user.id);
          }
        });
      }

      final initialMessage=await messaging.getInitialMessage();
      if(initialMessage!=null){
        _pendingOpenData=Map<String,dynamic>.from(initialMessage.data);
      }
      _initialized=true;
    }catch(error,stackTrace){
      debugPrint('RENOVA push initialization skipped: $error');
      debugPrintStack(stackTrace:stackTrace);
      await _tokenSubscription?.cancel();
      await _authSubscription?.cancel();
      await _messageSubscription?.cancel();
      await _openedSubscription?.cancel();
      _tokenSubscription=null;_authSubscription=null;
      _messageSubscription=null;_openedSubscription=null;
      _initialized=false;
    }
  }

  static Future<void> _dispatchOpen(Map<String,dynamic> data) async {
    final handler=_openHandler;
    if(handler==null){_pendingOpenData=data;return;}
    try{await handler(data);}catch(error,stackTrace){
      debugPrint('RENOVA could not open push destination: $error');
      debugPrintStack(stackTrace:stackTrace);
    }
  }

  static Future<void> _enableForUser(String userId) async {
    final settings=await FirebaseMessaging.instance.requestPermission(
      alert:true,badge:true,sound:true,
    );
    if(settings.authorizationStatus==AuthorizationStatus.denied){
      debugPrint('RENOVA notifications permission denied by the user.');
      return;
    }
    await _registerCurrentToken(userId);
  }

  static Future<void> _registerCurrentToken(String userId) async {
    final token=await FirebaseMessaging.instance.getToken();
    if(token!=null&&token.isNotEmpty)await _saveToken(userId,token);
  }

  static Future<void> _saveToken(String userId,String token) async {
    final client=_client;
    if(client==null)return;
    final platform=defaultTargetPlatform==TargetPlatform.iOS?'ios':'android';
    await client.from('user_push_tokens').upsert({
      'user_id':userId,'token':token,'platform':platform,
      'last_seen_at':DateTime.now().toUtc().toIso8601String(),
      'updated_at':DateTime.now().toUtc().toIso8601String(),
    },onConflict:'user_id,token');
    _registeredUserId=userId;
    _registeredToken=token;
  }

  static Future<void> unregisterCurrentDevice()=>_removeCurrentDeviceToken();

  static Future<void> _removeCurrentDeviceToken() async {
    final client=_client;
    if(client==null)return;
    try{
      final token=_registeredToken??await FirebaseMessaging.instance.getToken();
      final userId=_registeredUserId;
      if(token!=null&&userId!=null){
        await client.from('user_push_tokens').delete().eq('user_id',userId).eq('token',token);
      }
      _registeredUserId=null;
      _registeredToken=null;
    }catch(error){debugPrint('RENOVA could not unregister push token: $error');}
  }

  static Future<void> _showForegroundNotification(RemoteMessage message) async {
    final notification=message.notification;
    final title=notification?.title??message.data['title']?.toString();
    final body=notification?.body??message.data['body']?.toString();
    if(title==null||body==null)return;
    await _localNotifications.show(
      id:message.messageId?.hashCode??DateTime.now().millisecondsSinceEpoch~/1000,
      title:title,body:body,
      notificationDetails:const NotificationDetails(
        android:AndroidNotificationDetails(
          'renova_activity','Activité RENOVA',
          channelDescription:'Alertes concernant vos projets, chantiers et votre entreprise.',
          importance:Importance.high,priority:Priority.high,icon:'@mipmap/ic_launcher',
        ),
        iOS:DarwinNotificationDetails(presentAlert:true,presentBadge:true,presentSound:true),
      ),
      payload:jsonEncode(message.data),
    );
  }

  static Future<void> dispose() async {
    await _tokenSubscription?.cancel();
    await _authSubscription?.cancel();
    await _messageSubscription?.cancel();
    await _openedSubscription?.cancel();
    _tokenSubscription=null;_authSubscription=null;
    _messageSubscription=null;_openedSubscription=null;
    _initialized=false;
  }
}
