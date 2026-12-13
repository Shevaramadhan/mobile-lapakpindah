import 'dart:convert';
import 'dart:developer' as developer;

import 'package:flutter/foundation.dart';

class AppLogger {
  AppLogger._();

  static void info(String message, {String tag = 'app', Object? data}) {
    if (!kDebugMode) return;
    developer.log(
      message,
      name: 'lapakpindah.$tag',
      error: data == null ? null : _safeEncode(data),
    );
  }

  static void error(
    String message, {
    String tag = 'app',
    Object? error,
    StackTrace? stackTrace,
  }) {
    if (!kDebugMode) return;
    developer.log(
      message,
      name: 'lapakpindah.$tag',
      level: 1000,
      error: error,
      stackTrace: stackTrace,
    );
  }

  static Object _safeEncode(Object data) {
    try {
      return jsonEncode(data);
    } catch (_) {
      return data.toString();
    }
  }
}
