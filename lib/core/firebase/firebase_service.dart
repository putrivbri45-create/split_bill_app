import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';

/// Manages Firebase Core initialization and runtime mode detection.
///
/// Supports initialization via:
/// 1. Native Android/iOS config (`google-services.json` / `GoogleService-Info.plist`).
/// 2. `.env` keys (`FIREBASE_API_KEY`, `FIREBASE_APP_ID`, `FIREBASE_MESSAGING_SENDER_ID`,
///    `FIREBASE_PROJECT_ID`, optional `FIREBASE_STORAGE_BUCKET`, `FIREBASE_AUTH_DOMAIN`).
class FirebaseService {
  FirebaseService._();
  static final FirebaseService instance = FirebaseService._();

  bool _initialized = false;

  /// True when Firebase has been initialized and is ready for online/realtime calls.
  bool get isFirebaseActive => _initialized && Firebase.apps.isNotEmpty;

  /// Attempts to initialize Firebase. Safe to call on startup even if Firebase
  /// credentials have not been added yet (falls back cleanly to local mode).
  Future<bool> init({FirebaseOptions? explicitOptions}) async {
    if (isFirebaseActive) return true;

    try {
      if (Firebase.apps.isNotEmpty) {
        _initialized = true;
        return true;
      }

      final options = explicitOptions ?? _optionsFromEnv();
      if (options != null) {
        await Firebase.initializeApp(options: options);
      } else {
        await Firebase.initializeApp();
      }

      if (Firebase.apps.isNotEmpty) {
        FirebaseFirestore.instance.settings = const Settings(
          persistenceEnabled: true,
        );
        _initialized = true;
        return true;
      }
    } catch (e) {
      debugPrint('Firebase belum aktif (mode lokal SQLite digunakan): $e');
    }

    _initialized = false;
    return false;
  }

  FirebaseOptions? _optionsFromEnv() {
    if (!dotenv.isInitialized) return null;
    final apiKey = dotenv.maybeGet('FIREBASE_API_KEY')?.trim() ?? '';
    final appId = dotenv.maybeGet('FIREBASE_APP_ID')?.trim() ?? '';
    final senderId = dotenv.maybeGet('FIREBASE_MESSAGING_SENDER_ID')?.trim() ?? '';
    final projectId = dotenv.maybeGet('FIREBASE_PROJECT_ID')?.trim() ?? '';
    final storageBucket = dotenv.maybeGet('FIREBASE_STORAGE_BUCKET')?.trim();
    final authDomain = dotenv.maybeGet('FIREBASE_AUTH_DOMAIN')?.trim();

    if (apiKey.isEmpty ||
        appId.isEmpty ||
        senderId.isEmpty ||
        projectId.isEmpty) {
      return null;
    }

    return FirebaseOptions(
      apiKey: apiKey,
      appId: appId,
      messagingSenderId: senderId,
      projectId: projectId,
      storageBucket:
          (storageBucket != null && storageBucket.isNotEmpty) ? storageBucket : null,
      authDomain:
          (authDomain != null && authDomain.isNotEmpty) ? authDomain : null,
    );
  }
}
