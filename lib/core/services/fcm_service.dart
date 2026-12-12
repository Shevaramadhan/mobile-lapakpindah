import 'dart:async';

import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import '../../routes/app_routes.dart';
import '../utils/app_logger.dart';
import 'notification_inbox_service.dart';

/// Kunci navigator global untuk berpindah layar saat notifikasi FCM ditekan
/// (Modul Praktikum 3 — dibutuhkan ketika tidak ada BuildContext aktif).
final GlobalKey<NavigatorState> navigatorKey = GlobalKey<NavigatorState>();

/// Instance bersama [FcmService] untuk seluruh aplikasi LapakPindah.
final FcmService fcmService = FcmService(navigatorKey);

/// Tujuan navigasi hasil pembacaan payload `Custom data` dari FCM.
class FcmNavigationTarget {
  const FcmNavigationTarget({this.routeName, this.arguments, this.tabIndex});

  /// Named route tujuan (misal [AppRoutes.targetForm]).
  final String? routeName;

  /// Argumen yang diteruskan ke named route tujuan (misal `locationId`).
  final Object? arguments;

  /// Indeks tab pada `MainNavigationScreen` (0 Beranda, 1 Lokasi, 2 Biaya, 3 Penjualan, 4 Evaluasi).
  final int? tabIndex;

  bool get hasAction => routeName != null || tabIndex != null;
}

/// Handler pesan FCM saat aplikasi berada di background atau tertutup (Modul 3 Bab 3.13).
///
/// Memenuhi 4 aturan resmi FlutterFire:
/// 1. Bukan fungsi anonim.
/// 2. Fungsi top-level di luar class mana pun.
/// 3. Diberi anotasi `@pragma('vm:entry-point')` agar aman dari tree-shaking build rilis.
/// 4. Berjalan di isolate terpisah (tidak boleh menyentuh UI / `setState`).
@pragma('vm:entry-point')
Future<void> firebaseMessagingBackgroundHandler(RemoteMessage message) async {
  if (kDebugMode) {
    debugPrint('Pesan background diterima: ${message.messageId}');
    debugPrint('Data: ${message.data}');
  }
  AppLogger.info(
    'Pesan FCM background diterima: ${message.messageId}',
    tag: 'fcm.background',
    data: message.data,
  );
}

/// Layanan Push Notification Firebase Cloud Messaging (Modul Praktikum 3).
///
/// Dipisahkan dari `NotificationService` (`flutter_local_notifications`) agar
/// notifikasi lokal (FR-05, FR-10, FR-15, FR-20) dan push notification FCM
/// berjalan berdampingan tanpa saling menimpa.
class FcmService {
  FcmService(this.navigatorKey);

  final GlobalKey<NavigatorState> navigatorKey;

  /// Firebase Installation ID (FID) perangkat ini untuk pengiriman uji dari Firebase Console.
  final ValueNotifier<String?> installationId = ValueNotifier<String?>(null);

  /// Status izin notifikasi pengguna (`authorized`, `denied`, `notDetermined`, `provisional`).
  final ValueNotifier<AuthorizationStatus?> authorizationStatus =
      ValueNotifier<AuthorizationStatus?>(null);

  /// Penanda proses registrasi FID sedang berlangsung (agar UI test tidak memuat spinner tak henti).
  final ValueNotifier<bool> isRegistering = ValueNotifier<bool>(false);

  /// Permintaan pindah tab pada `MainNavigationScreen` dari payload notifikasi FCM.
  final ValueNotifier<int?> requestedTab = ValueNotifier<int?>(null);

  StreamSubscription<String>? _registrationSubscription;
  StreamSubscription<RemoteMessage>? _foregroundSubscription;
  StreamSubscription<RemoteMessage>? _openedAppSubscription;

  bool _initialized = false;
  bool _homeReady = false;
  Map<String, dynamic>? _pendingPayload;

  /// Akses lazy agar unit/widget test yang tidak menginisialisasi Firebase tetap aman.
  FirebaseMessaging get _messaging => FirebaseMessaging.instance;

  /// Inisialisasi FCM (panggil di `main()` setelah `Firebase.initializeApp()`).
  ///
  /// Urutan wajib sesuai Modul 3 Bab 3.6–3.12:
  /// 1. Minta izin notifikasi (`_requestPermission`).
  /// 2. Berlangganan `onRegistered` SEBELUM memanggil `register()`.
  /// 3. Panggil `register()` untuk mendapatkan Firebase Installation ID (FID).
  /// 4. Dengarkan `onMessage` (foreground) & `onMessageOpenedApp` (background).
  /// 5. Periksa `getInitialMessage()` (terminated).
  Future<void> init() async {
    if (_initialized || kIsWeb) return;
    _initialized = true;
    isRegistering.value = true;
    try {
      await _requestPermission();
      _listenRegistration();
      await _messaging.register();
      _listenMessages();
      await _handleInitialMessage();
    } catch (e, st) {
      isRegistering.value = false;
      AppLogger.error(
        'Gagal menginisialisasi FCM',
        tag: 'fcm',
        error: e,
        stackTrace: st,
      );
      if (kDebugMode) {
        debugPrint('Gagal menginisialisasi FCM: $e');
      }
    }
  }

  /// Meminta izin notifikasi runtime (Android 13+ / API 33+).
  Future<void> _requestPermission() async {
    final settings = await _messaging.requestPermission();
    authorizationStatus.value = settings.authorizationStatus;
    if (kDebugMode) {
      debugPrint('Status izin: ${settings.authorizationStatus}');
    }
  }

  /// Berlangganan stream `onRegistered` SEBELUM `register()` agar FID tidak terlewat.
  void _listenRegistration() {
    _registrationSubscription?.cancel();
    _registrationSubscription = _messaging.onRegistered.listen(
      (String id) {
        installationId.value = id;
        isRegistering.value = false;
        if (kDebugMode) {
          debugPrint('Firebase Installation ID: $id');
        }
      },
      onError: (Object error) {
        isRegistering.value = false;
        AppLogger.error('Gagal registrasi ke FCM', tag: 'fcm', error: error);
        if (kDebugMode) {
          debugPrint('Gagal registrasi ke FCM: $error');
        }
      },
    );
  }

  void _listenMessages() {
    // 1. Foreground: sistem tidak menampilkan notifikasi tray, jadi catat ke kotak masuk & tampilkan SnackBar.
    _foregroundSubscription?.cancel();
    _foregroundSubscription = FirebaseMessaging.onMessage.listen((
      RemoteMessage message,
    ) {
      if (kDebugMode) {
        debugPrint('Pesan foreground: ${message.messageId}');
        debugPrint('Data pesan: ${message.data}');
      }
      _recordMessage(message, isRead: false);
      _showInAppBanner(message);
    });

    // 2. Background: pengguna mengetuk notifikasi di tray Android.
    _openedAppSubscription?.cancel();
    _openedAppSubscription = FirebaseMessaging.onMessageOpenedApp.listen(
      _handleMessageTap,
    );
  }

  /// 3. Terminated: memeriksa apakah aplikasi dibuka dari penekanan notifikasi.
  Future<void> _handleInitialMessage() async {
    final RemoteMessage? initialMessage = await _messaging.getInitialMessage();
    if (initialMessage != null) {
      _handleMessageTap(initialMessage);
    }
  }

  /// Menampilkan SnackBar di dalam aplikasi saat pesan tiba di foreground,
  /// lengkap dengan tombol aksi "Lihat" bila payload memiliki tujuan navigasi.
  void _showInAppBanner(RemoteMessage message) {
    final overlayContext = navigatorKey.currentState?.overlay?.context;
    if (overlayContext == null) return;

    final title = message.notification?.title ?? 'Notifikasi baru';
    final body = message.notification?.body;
    final target = resolveTarget(message.data);
    final displayText = (body != null && body.trim().isNotEmpty)
        ? '$title — $body'
        : title;

    final messenger = ScaffoldMessenger.maybeOf(overlayContext);
    if (messenger == null) return;
    messenger.hideCurrentSnackBar();
    messenger.showSnackBar(
      SnackBar(
        content: Text(displayText),
        duration: const Duration(seconds: 6),
        action: target.hasAction
            ? SnackBarAction(
                label: 'Lihat',
                onPressed: () => handlePayload(message.data),
              )
            : null,
      ),
    );
  }

  void _recordMessage(RemoteMessage message, {required bool isRead}) {
    final title = message.notification?.title ?? 'Notifikasi baru';
    final body = message.notification?.body ?? '';
    final type = message.data['type']?.toString().trim();
    unawaited(
      notificationInboxService.addNotification(
        id: message.messageId,
        title: title,
        body: body,
        type: (type != null && type.isNotEmpty) ? type : 'umum',
        payload: message.data,
        isRead: isRead,
      ),
    );
  }

  void _handleMessageTap(RemoteMessage message) {
    _recordMessage(message, isRead: true);
    handlePayload(message.data);
  }

  /// Menerjemahkan `Custom data` FCM dari 4 modul LapakPindah menjadi tujuan navigasi.
  ///
  /// Fungsi murni (stateless) agar mudah diuji dengan unit test.
  static FcmNavigationTarget resolveTarget(Map<String, dynamic> data) {
    final type = data['type']?.toString().trim();
    final locationId = (data['locationId'] ?? data['itemId'])
        ?.toString()
        .trim();

    switch (type) {
      // Modul 4 — Evaluasi Lokasi (FR-18 / FR-20): buka form target laba atau tab Evaluasi.
      case 'target_laba':
        if (locationId != null && locationId.isNotEmpty) {
          return FcmNavigationTarget(
            tabIndex: 4,
            routeName: AppRoutes.targetForm,
            arguments: locationId,
          );
        }
        return const FcmNavigationTarget(tabIndex: 4);

      case 'evaluasi':
        return const FcmNavigationTarget(tabIndex: 4);

      // Modul 1 — Lokasi & Sesi (FR-05): arahkan ke tab Lokasi.
      case 'tutup_lapak':
        return const FcmNavigationTarget(tabIndex: 1);

      // Modul 2 — Pengeluaran (FR-10): arahkan ke tab Biaya.
      case 'batas_pengeluaran':
        return const FcmNavigationTarget(tabIndex: 2);

      // Modul 3 — Penjualan (FR-15): arahkan ke tab Penjualan.
      case 'balik_modal':
        return const FcmNavigationTarget(tabIndex: 3);

      default:
        return const FcmNavigationTarget();
    }
  }

  /// Menjalankan navigasi sesuai payload; jika layar utama belum terbuka (misal baru
  /// menyala dari kondisi terminated saat masih di halaman Login), payload ditahan
  /// sampai [markHomeReady] dipanggil oleh `MainNavigationScreen`.
  bool handlePayload(Map<String, dynamic> data) {
    final target = resolveTarget(data);
    if (!target.hasAction) {
      if (kDebugMode) {
        debugPrint('Notifikasi tanpa data navigasi: $data');
      }
      return false;
    }

    if (!_homeReady) {
      _pendingPayload = Map<String, dynamic>.from(data);
      return true;
    }

    if (target.tabIndex != null) {
      requestedTab.value = target.tabIndex;
    }
    if (target.routeName != null) {
      navigatorKey.currentState?.pushNamed(
        target.routeName!,
        arguments: target.arguments,
      );
    }
    return true;
  }

  /// Dipanggil `MainNavigationScreen` setelah login selesai & shell utama aktif.
  void markHomeReady() {
    _homeReady = true;
    final pending = _pendingPayload;
    if (pending != null) {
      _pendingPayload = null;
      handlePayload(pending);
    }
  }

  /// Dipanggil `MainNavigationScreen.dispose()` (misal saat pengguna logout).
  void markHomeClosed() {
    _homeReady = false;
  }

  void clearRequestedTab() {
    requestedTab.value = null;
  }

  void dispose() {
    _registrationSubscription?.cancel();
    _foregroundSubscription?.cancel();
    _openedAppSubscription?.cancel();
    installationId.dispose();
    authorizationStatus.dispose();
    isRegistering.dispose();
    requestedTab.dispose();
  }
}
