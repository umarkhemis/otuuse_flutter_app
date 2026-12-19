import 'dart:async';
import 'dart:io' show Platform;

import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart' show kIsWeb;

import '../api/api_client.dart';

/// Registers this device for push notifications.
///
/// Everything here is best effort: if Firebase is not configured for the
/// build (no google-services.json / GoogleService-Info.plist) or the
/// platform is unsupported, it silently does nothing and the app keeps
/// working through polling.
class PushService {
  PushService._();

  static final PushService instance = PushService._();

  bool _firebaseReady = false;
  String? _token;
  StreamSubscription<String>? _refreshSub;

  /// The latest FCM token, if the device has registered one.
  String? get token => _token;

  bool get _supported => !kIsWeb && (Platform.isAndroid || Platform.isIOS);

  Future<bool> _ensureFirebase() async {
    if (!_supported) return false;
    if (_firebaseReady) return true;
    try {
      await Firebase.initializeApp();
      _firebaseReady = true;
    } catch (_) {
      return false;
    }
    return true;
  }

  Future<void> registerDevice(ApiClient api) async {
    if (!await _ensureFirebase()) return;
    try {
      final messaging = FirebaseMessaging.instance;
      await messaging.requestPermission();
      final token = await messaging.getToken();
      if (token == null) return;
      _token = token;
      await _send(api, token);
      _refreshSub ??= messaging.onTokenRefresh.listen((t) {
        _token = t;
        _send(api, t);
      });
    } catch (_) {}
  }

  Future<void> _send(ApiClient api, String token) async {
    try {
      await api.dio.post('/auth/push-token', data: {
        'fcm_token': token,
        'device_type': Platform.isIOS ? 'ios' : 'android',
      });
    } catch (_) {}
  }
}
