import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:provider/provider.dart';
import 'package:lapakpindah/core/services/notification_service.dart';
import 'package:lapakpindah/core/theme/app_theme.dart';
import 'package:lapakpindah/modules/auth/view_models/auth_view_model.dart';
import 'package:lapakpindah/modules/home/repositories/home_repository.dart';
import 'package:lapakpindah/modules/home/view_models/home_view_model.dart';
import 'package:lapakpindah/modules/sesi_lokasi/view_models/location_view_model.dart';
import 'package:lapakpindah/modules/sesi_lokasi/view_models/session_view_model.dart';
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

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await initializeDateFormatting('id_ID');
  await NotificationService().initialize();
  runApp(const LapakPindahApp());
}

/// Root widget LapakPindah — setup Provider & Theme & Routing.
class LapakPindahApp extends StatefulWidget {
  const LapakPindahApp({
    super.key,
    this.locationRepository,
    this.sessionRepository,
  });
  final LocationRepository? locationRepository;
  final SessionRepository? sessionRepository;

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
  late final _locations =
      widget.locationRepository ??
      LocationRepository(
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
  late final _sessions =
      widget.sessionRepository ??
      SessionRepository(initialSessions: _demo ? [_demoActiveSession()] : []);
  late final _targets = ProfitTargetRepository();
  late final _evaluation = EvaluationRepository(demo: _demo);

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
            ),
          ),
        ), // Beranda
        ChangeNotifierProvider(
          create: (_) => LocationViewModel(repository: _locations),
        ),
        ChangeNotifierProvider(
          create: (_) => SessionViewModel(repository: _sessions),
        ), // Modul 1: sesi jualan
        ChangeNotifierProvider(create: (_) => PengeluaranViewModel()),
        ChangeNotifierProvider(create: (_) => SaleViewModel()),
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
        theme: AppTheme.lightTheme,
        // M4: Named routes. Jika memakai initialRoute, properti `home` tidak dipakai.
        initialRoute: AppRoutes.login,
        routes: AppRoutes.routes,
        onGenerateRoute: AppRoutes.onGenerateRoute,
        onUnknownRoute: AppRoutes.onUnknownRoute,
      ),
    );
  }
}
