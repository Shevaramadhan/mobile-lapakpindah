import 'package:flutter/material.dart';
import 'package:lapakpindah/core/widgets/not_found_screen.dart';
import 'package:lapakpindah/modules/auth/views/login_screen.dart';
import 'package:lapakpindah/modules/auth/views/register_placeholder_screen.dart';
import 'package:lapakpindah/modules/home/views/main_navigation_screen.dart';
import 'package:lapakpindah/modules/sesi_lokasi/models/location.dart';
import 'package:lapakpindah/modules/sesi_lokasi/views/location_detail_screen.dart';
import 'package:lapakpindah/modules/sesi_lokasi/views/location_form_screen.dart';
import 'package:lapakpindah/modules/sesi_lokasi/views/session_history_screen.dart';
import 'package:lapakpindah/modules/evaluasi_lokasi/models/profit_target.dart';
import 'package:lapakpindah/modules/evaluasi_lokasi/views/profit_target_form_screen.dart';
import 'package:lapakpindah/modules/evaluasi_lokasi/views/target_result_screen.dart';

class AppRoutes {
  AppRoutes._();

  // ── 1. Nama route disimpan sebagai konstanta  ──
  static const String login = '/login';
  static const String register = '/register';
  static const String home = '/home';
  static const String locationForm = '/lokasi/tambah'; // Modul 1
  // Modul 1: argumen Location / id lokasi (opsional)
  static const String locationDetail = '/lokasi/detail';
  static const String sessionHistory = '/sesi/riwayat';
  static const String expenseForm = '/pengeluaran/tambah'; // Modul 2
  static const String targetForm = '/evaluasi/target';
  static const String targetResult = '/evaluasi/target/hasil';

  /// Generic route harus sama dengan tipe result `pushNamed<T>` pemanggil.
  static Route<dynamic>? onGenerateRoute(RouteSettings settings) {
    // Modul 1: layar yang butuh data dikirim lewat `arguments`
    if (settings.name == locationDetail) {
      final args = settings.arguments;
      return MaterialPageRoute<void>(
        settings: settings,
        builder: (_) => args is Location
            ? LocationDetailScreen(location: args)
            : NotFoundScreen(routeName: settings.name),
      );
    }
    if (settings.name == sessionHistory) {
      final args = settings.arguments;
      return MaterialPageRoute<void>(
        settings: settings,
        builder: (_) =>
            SessionHistoryScreen(locationId: args is String ? args : null),
      );
    }
    if (settings.name == targetForm) {
      return MaterialPageRoute<ProfitTarget>(
        settings: settings,
        builder: (_) => const ProfitTargetFormScreen(),
      );
    }
    if (settings.name == targetResult) {
      final args = settings.arguments;
      return MaterialPageRoute<TargetResultAction>(
        settings: settings,
        builder: (_) => args is SavedTarget
            ? TargetResultScreen(saved: args)
            : NotFoundScreen(routeName: settings.name),
      );
    }
    return null;
  }

  // ── 2. Daftar route: nama → layar ──

  static final Map<String, WidgetBuilder> routes = {
    login: (context) => const LoginScreen(),
    register: (context) => const RegisterPlaceholderScreen(),
    home: (context) => const MainNavigationScreen(), // Beranda + 5 tab
    locationForm: (context) => const LocationFormScreen(), // form tambah lokasi
  };

  // ── 3. Halaman cadangan jika nama route tidak terdaftar ──
  static Route<dynamic> onUnknownRoute(RouteSettings settings) {
    return MaterialPageRoute<void>(
      builder: (_) => NotFoundScreen(routeName: settings.name),
      settings: settings,
    );
  }
}
