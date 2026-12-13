import 'dart:async';

import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import '../../routes/app_routes.dart';
import '../utils/app_logger.dart';
import 'notification_inbox_service.dart';

final GlobalKey<NavigatorState> navigatorKey = GlobalKey<NavigatorState>();

final FcmService fcmService = FcmService(navigatorKey);

class FcmNavigationTarget {
  const FcmNavigationTarget({this.routeName, this.arguments, this.tabIndex});

  final String? routeName;

  final Object? arguments;

  final int? tabIndex;

  bool get hasAction => routeName != null || tabIndex != null;
}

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

class FcmService {
  FcmService(this.navigatorKey);

  final GlobalKey<NavigatorState> navigatorKey;

  final ValueNotifier<String?> installationId = ValueNotifier<String?>(null);

  final ValueNotifier<AuthorizationStatus?> authorizationStatus =
      ValueNotifier<AuthorizationStatus?>(null);

  final ValueNotifier<bool> isRegistering = ValueNotifier<bool>(false);

  final ValueNotifier<int?> requestedTab = ValueNotifier<int?>(null);

  StreamSubscription<String>? _registrationSubscription;
  StreamSubscription<RemoteMessage>? _foregroundSubscription;
  StreamSubscription<RemoteMessage>? _openedAppSubscription;

  bool _initialized = false;
  bool _homeReady = false;
  Map<String, dynamic>? _pendingPayload;

  FirebaseMessaging get _messaging => FirebaseMessaging.instance;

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

  Future<void> _requestPermission() async {
    final settings = await _messaging.requestPermission();
    authorizationStatus.value = settings.authorizationStatus;
    if (kDebugMode) {
      debugPrint('Status izin: ${settings.authorizationStatus}');
    }
  }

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

    _openedAppSubscription?.cancel();
    _openedAppSubscription = FirebaseMessaging.onMessageOpenedApp.listen(
      _handleMessageTap,
    );
  }

  Future<void> _handleInitialMessage() async {
    final RemoteMessage? initialMessage = await _messaging.getInitialMessage();
    if (initialMessage != null) {
      _handleMessageTap(initialMessage);
    }
  }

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

  static FcmNavigationTarget resolveTarget(Map<String, dynamic> data) {
    final type = data['type']?.toString().trim();
    final locationId = (data['locationId'] ?? data['itemId'])
        ?.toString()
        .trim();

    switch (type) {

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

      case 'tutup_lapak':
        return const FcmNavigationTarget(tabIndex: 1);

      case 'batas_pengeluaran':
        return const FcmNavigationTarget(tabIndex: 2);

      case 'balik_modal':
        return const FcmNavigationTarget(tabIndex: 3);

      default:
        return const FcmNavigationTarget();
    }
  }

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

  void markHomeReady() {
    _homeReady = true;
    final pending = _pendingPayload;
    if (pending != null) {
      _pendingPayload = null;
      handlePayload(pending);
    }
  }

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
