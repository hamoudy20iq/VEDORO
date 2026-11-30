import 'dart:async';
import 'dart:io';
import 'dart:math';

import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

class VedoroPushNotifications {
  VedoroPushNotifications._();

  static final FirebaseMessaging _messaging = FirebaseMessaging.instance;
  static StreamSubscription<String>? _tokenSubscription;
  static StreamSubscription<AuthState>? _authSubscription;
  static bool _started = false;

  static Future<void> initialize() async {
    if (_started) return;
    _started = true;
    try {
      FirebaseMessaging.onBackgroundMessage(vedoroFirebaseMessagingBackgroundHandler);
      await _messaging.setForegroundNotificationPresentationOptions(
        alert: true,
        badge: true,
        sound: true,
      );
      _authSubscription = Supabase.instance.client.auth.onAuthStateChange.listen((state) {
        if (state.session != null) {
          registerCurrentDevice();
        }
      });
      if (Supabase.instance.client.auth.currentSession != null) {
        await registerCurrentDevice();
      }
      _tokenSubscription = _messaging.onTokenRefresh.listen((token) {
        _saveToken(token);
      });
      FirebaseMessaging.onMessageOpenedApp.listen((message) {
        // The notification remains available in VEDORO's in-app notification center.
      });
    } catch (error) {
      // Firebase config is added per Firebase project; keep sign-in/app startup available
      // while that one-time configuration is pending.
      print('VEDORO Push initialization skipped: $error');
      _started = false;
    }
  }

  static Future<String> _installationId() async {
    final prefs = await SharedPreferences.getInstance();
    var id = prefs.getString('vedoro_installation_id');
    if (id == null || id.length < 16) {
      final random = Random.secure();
      id = List.generate(32, (_) => random.nextInt(16).toRadixString(16)).join();
      await prefs.setString('vedoro_installation_id', id);
    }
    return id;
  }

  static Future<void> registerCurrentDevice() async {
    final user = Supabase.instance.client.auth.currentUser;
    if (user == null) return;
    try {
      final permission = await _messaging.requestPermission(
        alert: true,
        badge: true,
        sound: true,
        provisional: false,
      );
      if (permission.authorizationStatus == AuthorizationStatus.denied) return;
      final token = await _messaging.getToken();
      if (token == null || token.isEmpty) return;
      await _saveToken(token);
    } catch (error) {
      print('VEDORO Push token registration failed: $error');
    }
  }

  static Future<void> _saveToken(String token) async {
    final user = Supabase.instance.client.auth.currentUser;
    if (user == null || token.isEmpty) return;
    try {
      await Supabase.instance.client.rpc('upsert_my_push_token', params: {
        'p_device_id': await _installationId(),
        'p_platform': Platform.isIOS ? 'ios' : 'android',
        'p_push_token': token,
      });
    } catch (error) {
      print('VEDORO Push token save failed: $error');
    }
  }

  static Future<void> dispose() async {
    await _tokenSubscription?.cancel();
    await _authSubscription?.cancel();
    _tokenSubscription = null;
    _authSubscription = null;
    _started = false;
  }
}

@pragma('vm:entry-point')
Future<void> vedoroFirebaseMessagingBackgroundHandler(RemoteMessage message) async {
  // FCM displays notification payloads automatically while the app is backgrounded.
}
