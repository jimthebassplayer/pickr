import 'dart:io' show Platform;

import 'package:flutter/foundation.dart' show kIsWeb;

/// Supabase connection, passed at build time:
///
///   flutter run --dart-define-from-file=config/local.json
///
/// See config/local.example.json. With no URL the app runs as the personal
/// sheet only, with no sign-in.
class AppConfig {
  const AppConfig._();

  static const String _url = String.fromEnvironment('SUPABASE_URL');
  static const String publishableKey = String.fromEnvironment(
    'SUPABASE_PUBLISHABLE_KEY',
  );

  static bool get hasSupabase => _url.isNotEmpty && publishableKey.isNotEmpty;

  /// The Android emulator reaches the host at 10.0.2.2, not 127.0.0.1.
  static String get supabaseUrl {
    if (!kIsWeb && Platform.isAndroid) {
      return _url
          .replaceFirst('127.0.0.1', '10.0.2.2')
          .replaceFirst('localhost', '10.0.2.2');
    }
    return _url;
  }
}
