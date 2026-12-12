import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:lapakpindah/core/widgets/not_found_screen.dart';
import 'package:lapakpindah/modules/auth/views/login_screen.dart';
import 'package:lapakpindah/modules/auth/views/register_placeholder_screen.dart';
import 'package:lapakpindah/modules/home/views/main_navigation_screen.dart';
import 'package:lapakpindah/modules/onboarding/views/onboarding_screen.dart';
import 'package:lapakpindah/modules/sesi_lokasi/models/location.dart';
import 'package:lapakpindah/modules/sesi_lokasi/views/location_detail_screen.dart';
import 'package:lapakpindah/modules/sesi_lokasi/views/location_form_screen.dart';
import 'package:lapakpindah/modules/sesi_lokasi/views/session_history_screen.dart';
import 'package:lapakpindah/modules/pengeluaran/models/expense.dart';
import 'package:lapakpindah/modules/pengeluaran/view_models/tambah_pengeluaran_view_model.dart';
import 'package:lapakpindah/modules/pengeluaran/views/tambah_pengeluaran_screen.dart';
import 'package:lapakpindah/modules/penjualan/models/product.dart';
import 'package:lapakpindah/modules/penjualan/views/product_catalog_screen.dart';
import 'package:lapakpindah/modules/penjualan/views/product_form_screen.dart';
import 'package:lapakpindah/modules/penjualan/views/sale_history_screen.dart';
import 'package:lapakpindah/modules/evaluasi_lokasi/models/profit_target.dart';
import 'package:lapakpindah/modules/evaluasi_lokasi/views/profit_target_form_screen.dart';
import 'package:lapakpindah/modules/evaluasi_lokasi/views/target_result_screen.dart';

/// Satu tempat untuk seluruh route aplikasi (M4: Named Routes).
///
/// Semua perpindahan layar memakai nama route dari kelas ini, sehingga
/// alur navigasi terpusat dan mudah dibaca (M4: Navigation Architecture).
///
/// Dipakai di MaterialApp:
///   initialRoute: AppRoutes.login,
///   routes: AppRoutes.routes,
///   onGenerateRoute: AppRoutes.onGenerateRoute,
///   onUnknownRoute: AppRoutes.onUnknownRoute,
class AppRoutes {
  AppRoutes._();

  // ── 1. Nama route disimpan sebagai konstanta (hindari salah ketik) ──
  static const String onboarding = '/onboarding';
  static const String login = '/login';
  static const String register = '/register';
  static const String home = '/home';
  static const String locationForm = '/lokasi/tambah'; // Modul 1
  // Modul 1: argumen Location / id lokasi (opsional)
  static const String locationDetail = '/lokasi/detail';
  static const String sessionHistory = '/sesi/riwayat';
  static const String expenseForm = '/pengeluaran/tambah'; // Modul 2
  static const String saleHistory = '/penjualan/riwayat'; // Modul 3
  static const String productCatalog = '/penjualan/produk'; // Modul 3
  static const String productForm = '/penjualan/produk/form'; // Modul 3
  static const String targetForm = '/evaluasi/target'; // Modul 4
  static const String targetResult = '/evaluasi/target/hasil'; // Modul 4

  /// Generic route harus sama dengan tipe result `pushNamed<T>` pemanggil.
  static Route<dynamic>? onGenerateRoute(RouteSettings settings) {
    // Panduan awal 4 slide (arguments: true untuk mode lihat ulang dari menu Profil)
    if (settings.name == onboarding) {
      final isReplay = settings.arguments == true;
      return MaterialPageRoute<void>(
        settings: settings,
        builder: (_) => OnboardingScreen(isReplay: isReplay),
      );
    }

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

    // Modul 2 — Form Tambah Pengeluaran (memerlukan argumen `sessionId` String)
    if (settings.name == expenseForm) {
      final args = settings.arguments;
      final sessionId = args is String ? args.trim() : '';
      return MaterialPageRoute<Expense>(
        settings: settings,
        builder: (_) => sessionId.isNotEmpty
            ? ChangeNotifierProvider(
                create: (_) => TambahPengeluaranViewModel(sessionId: sessionId),
                child: TambahPengeluaranScreen(sessionId: sessionId),
              )
            : NotFoundScreen(routeName: settings.name),
      );
    }

    // Modul 3 — Form Tambah/Ubah Produk (argumen opsional `Product?`)
    if (settings.name == productForm) {
      final args = settings.arguments;
      if (args != null && args is! Product) {
        return MaterialPageRoute<bool>(
          settings: settings,
          builder: (_) => NotFoundScreen(routeName: settings.name),
        );
      }
      return MaterialPageRoute<bool>(
        settings: settings,
        builder: (_) => ProductFormScreen(product: args as Product?),
      );
    }

    // Modul 4 — Form Kelola Target Laba
    if (settings.name == targetForm) {
      return MaterialPageRoute<ProfitTarget>(
        settings: settings,
        builder: (_) => const ProfitTargetFormScreen(),
      );
    }

    // Modul 4 — Pop-up Modal Hasil Simpan Target Laba (transparan agar latar belakang blur)
    if (settings.name == targetResult) {
      final args = settings.arguments;
      if (args is! SavedTarget) {
        return MaterialPageRoute<TargetResultAction>(
          settings: settings,
          builder: (_) => NotFoundScreen(routeName: settings.name),
        );
      }
      return PageRouteBuilder<TargetResultAction>(
        settings: settings,
        opaque: false,
        barrierDismissible: false,
        transitionDuration: const Duration(milliseconds: 220),
        reverseTransitionDuration: const Duration(milliseconds: 160),
        pageBuilder: (_, _, _) => TargetResultScreen(saved: args),
        transitionsBuilder: (_, animation, _, child) {
          final curved = CurvedAnimation(
            parent: animation,
            curve: Curves.easeOutCubic,
          );
          return FadeTransition(
            opacity: curved,
            child: ScaleTransition(
              scale: Tween<double>(begin: 0.94, end: 1.0).animate(curved),
              child: child,
            ),
          );
        },
      );
    }
    return null;
  }

  // ── 2. Daftar route: nama → layar ──
  // Jika sebuah layar butuh data, kirim lewat `arguments` lalu baca di
  // layar tujuan dengan ModalRoute.of(context)?.settings.arguments.
  static final Map<String, WidgetBuilder> routes = {
    login: (context) => const LoginScreen(),
    register: (context) => const RegisterPlaceholderScreen(),
    home: (context) => const MainNavigationScreen(), // Beranda + 5 tab
    locationForm: (context) => const LocationFormScreen(), // Modul 1
    saleHistory: (context) => const SaleHistoryScreen(), // Modul 3
    productCatalog: (context) => const ProductCatalogScreen(), // Modul 3
  };

  // ── 3. Halaman cadangan jika nama route tidak terdaftar ──
  static Route<dynamic> onUnknownRoute(RouteSettings settings) {
    return MaterialPageRoute<void>(
      builder: (_) => NotFoundScreen(routeName: settings.name),
      settings: settings,
    );
  }
}
