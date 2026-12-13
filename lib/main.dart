import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:provider/provider.dart';
import 'package:lapakpindah/core/network/api_client.dart';
import 'package:lapakpindah/core/services/fcm_service.dart';
import 'package:lapakpindah/core/services/notification_inbox_service.dart';
import 'package:lapakpindah/core/services/notification_service.dart';
import 'package:lapakpindah/core/theme/app_theme.dart';
import 'package:lapakpindah/core/utils/app_logger.dart';
import 'package:lapakpindah/firebase_options.dart';
import 'package:lapakpindah/modules/auth/view_models/auth_view_model.dart';
import 'package:lapakpindah/modules/home/repositories/home_repository.dart';
import 'package:lapakpindah/modules/home/view_models/home_view_model.dart';
import 'package:lapakpindah/modules/onboarding/services/onboarding_prefs.dart';
import 'package:lapakpindah/modules/sesi_lokasi/view_models/location_view_model.dart';
import 'package:lapakpindah/modules/sesi_lokasi/view_models/session_view_model.dart';
import 'package:lapakpindah/modules/sesi_lokasi/view_models/trip_view_model.dart';
import 'package:lapakpindah/modules/pengeluaran/repositories/pengeluaran_repository.dart';
import 'package:lapakpindah/modules/pengeluaran/view_models/pengeluaran_view_model.dart';
import 'package:lapakpindah/modules/penjualan/view_models/sale_view_model.dart';
import 'package:lapakpindah/routes/app_routes.dart';
import 'package:lapakpindah/modules/sesi_lokasi/models/location.dart';
import 'package:lapakpindah/modules/sesi_lokasi/repositories/location_repository.dart';
import 'package:lapakpindah/modules/sesi_lokasi/models/sales_session.dart';
import 'package:lapakpindah/modules/sesi_lokasi/repositories/session_repository.dart';
import 'package:lapakpindah/modules/evaluasi_lokasi/repositories/evaluation_repository.dart';
import 'package:lapakpindah/modules/evaluasi_lokasi/repositories/profit_target_repository.dart';
import 'package:lapakpindah/modules/evaluasi_lokasi/view_models/evaluation_view_model.dart';
import 'package:lapakpindah/modules/evaluasi_lokasi/view_models/profit_target_view_model.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await initializeDateFormatting('id_ID');

  // Inisialisasi Firebase & FCM untuk Push Notification Android (Modul Praktikum 3).
  if (!kIsWeb && defaultTargetPlatform == TargetPlatform.android) {
    try {
      await Firebase.initializeApp(
        options: DefaultFirebaseOptions.currentPlatform,
      );
      // Didaftarkan sebelum runApp agar pesan background/terminated tertangani.
      FirebaseMessaging.onBackgroundMessage(firebaseMessagingBackgroundHandler);
      await fcmService.init();
    } catch (e, st) {
      AppLogger.error(
        'Gagal menginisialisasi Firebase/FCM',
        tag: 'main',
        error: e,
        stackTrace: st,
      );
    }
  }

  await notificationInboxService.load();
  await NotificationService().initialize();
  // Pulihkan token JWT tersimpan sebelum runApp agar refresh Web langsung di /#/home tetap terautentikasi.
  await ApiClient.shared?.restoreToken();
  final hasSeenOnboarding = await OnboardingPrefs.hasSeen();
  final hasSavedToken = ApiClient.shared?.hasToken ?? false;
  final initialRoute = (hasSeenOnboarding || hasSavedToken)
      ? AppRoutes.login
      : AppRoutes.onboarding;
  runApp(LapakPindahApp(initialRoute: initialRoute));
}

/// Root widget LapakPindah — setup Provider, Theme, Routing, dan NavigatorKey FCM.
class LapakPindahApp extends StatefulWidget {
  const LapakPindahApp({
    super.key,
    this.locationRepository,
    this.sessionRepository,
    this.initialRoute = AppRoutes.login,
  });
  final LocationRepository? locationRepository;
  final SessionRepository? sessionRepository;
  final String initialRoute;

  @override
  State<LapakPindahApp> createState() => _LapakPindahAppState();
}

class _LapakPindahAppState extends State<LapakPindahApp> {
  // flutter run memakai data contoh; build rilis tetap mulai tanpa data contoh.
  // --dart-define=LAPAK_DEMO=false dapat dipakai untuk menguji keadaan kosong.
  static const _demo = bool.fromEnvironment(
    'LAPAK_DEMO',
    defaultValue: kDebugMode,
  );
  // Modul 1: server + cache SQLite jika API_BASE_URL diisi, selain itu lokal.
  late final _locations =
      widget.locationRepository ??
      LocationRepository.auto(
        initialLocations: _demo
            ? [
                const Location(
                  id: 'demo-cfd',
                  name: 'CFD Jam Gadang',
                  note: 'Dekat pintu masuk, ramai pagi',
                  latitude: -0.3051,
                  longitude: 100.3694,
                ),
                const Location(id: 'demo-office', name: 'Area Perkantoran'),
              ]
            : [],
      );

  // Sesi jualan Modul 1, dibuat sekali dan dipakai BERSAMA (Beranda; Modul 2–4
  // menyusul, lihat docs/progress/INTEGRASI_SESI_MODUL1.md).
  // Data contoh: lapak sedang buka di CFD Jam Gadang. Id 'session-cfd-01' sama
  // dengan sesi data contoh Modul 2, jadi Beranda menampilkan pengeluarannya.
  // Modul 1: server + cache SQLite jika API_BASE_URL diisi, selain itu lokal.
  late final _sessions =
      widget.sessionRepository ??
      SessionRepository.auto(
        initialSessions: _demo ? [_demoActiveSession()] : [],
      );
  late final _expenses = PengeluaranRepository.auto();
  late final _targets = ProfitTargetRepository.auto();
  late final _evaluation = EvaluationRepository.auto(demo: _demo);

  static SalesSession _demoActiveSession() {
    final today = DateTime.now();
    return SalesSession(
      id: 'session-cfd-01',
      locationId: 'demo-cfd',
      openTime: DateTime(today.year, today.month, today.day, 6, 10),
      plannedCloseTime: DateTime(today.year, today.month, today.day, 10, 30),
    );
  }

  @override
  Widget build(BuildContext context) {
    // Provider: menyediakan ViewModel ke semua layar di bawahnya (M3: MVVM).
    // Tiap modul mendaftarkan ViewModel-nya di sini.
    return MultiProvider(
      providers: [
        ChangeNotifierProvider(
          create: (_) => AuthViewModel(),
        ), // sesi login (global)
        ChangeNotifierProvider(
          create: (_) => HomeViewModel(
            repository: HomeRepository(
              sessionRepository: _sessions,
              locationRepository: _locations,
              expenseRepository: _expenses,
            ),
          ),
        ), // Beranda
        ChangeNotifierProvider(
          create: (_) => LocationViewModel(repository: _locations),
        ),
        ChangeNotifierProvider(
          create: (_) => SessionViewModel(repository: _sessions),
        ), // Modul 1: sesi jualan
        ChangeNotifierProvider(
          create: (context) => TripViewModel(
            sessions: context.read<SessionViewModel>(),
            locations: context.read<LocationViewModel>(),
            auth: context.read<AuthViewModel>(),
          ),
        ), // Modul 1: rute ke lokasi (FR-04)
        ChangeNotifierProvider(
          create: (_) => PengeluaranViewModel(
            repository: _expenses,
            sessionRepository: _sessions,
            locationRepository: _locations,
          ),
        ),
        ChangeNotifierProvider(
          create: (_) => SaleViewModel(
            sessionRepository: _sessions,
            locationRepository: _locations,
            expenseRepository: _expenses,
          ),
        ),
        ChangeNotifierProvider(
          create: (_) => EvaluationViewModel(
            locationsRepository: _locations,
            repository: _evaluation,
            targetsRepository: _targets,
          ),
        ),
        ChangeNotifierProvider(
          create: (_) => ProfitTargetViewModel(
            repository: _targets,
            locationsRepository: _locations,
          ),
        ),
      ],
      child: MaterialApp(
        title: 'LapakPindah',
        debugShowCheckedModeBanner: false,
        navigatorKey: navigatorKey,
        theme: AppTheme.lightTheme,
        // M4: Named routes. Jika memakai initialRoute, properti `home` tidak dipakai.
        initialRoute: widget.initialRoute,
        routes: AppRoutes.routes,
        onGenerateRoute: AppRoutes.onGenerateRoute,
        onUnknownRoute: AppRoutes.onUnknownRoute,
      ),
    );
  }
}
