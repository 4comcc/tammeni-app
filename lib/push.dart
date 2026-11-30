import 'dart:async';

import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';

import 'api.dart';

/// Push notifications. Everything here is best-effort: if Firebase is not configured
/// (no google-services.json) the app still works, it just polls instead of receiving pushes.
class Push {
  Push._();
  static final Push instance = Push._();

  bool _ready = false;
  final _foreground = StreamController<RemoteMessage>.broadcast();

  /// Messages that arrive while the app is open (the OS shows nothing in that case).
  Stream<RemoteMessage> get foreground => _foreground.stream;

  /// Call once at startup, before runApp.
  Future<void> init() async {
    try {
      await Firebase.initializeApp();
      _ready = true;
      FirebaseMessaging.onMessage.listen(_foreground.add);
      FirebaseMessaging.instance.onTokenRefresh.listen(_send);
    } catch (e) {
      debugPrint('Push disabled (Firebase not configured): $e');
    }
  }

  /// Call after the user is signed in (onboarding done or app reopened signed in).
  Future<void> register() async {
    if (!_ready || !Api.instance.signedIn) return;
    try {
      final settings = await FirebaseMessaging.instance.requestPermission();
      if (settings.authorizationStatus == AuthorizationStatus.denied) return;
      final token = await FirebaseMessaging.instance.getToken();
      if (token != null) await _send(token);
    } catch (e) {
      debugPrint('Push register failed: $e');
    }
  }

  Future<void> _send(String token) async {
    if (!Api.instance.signedIn) return;
    try {
      await Api.instance.setPushToken(token);
    } catch (e) {
      debugPrint('Push token upload failed: $e');
    }
  }
}
