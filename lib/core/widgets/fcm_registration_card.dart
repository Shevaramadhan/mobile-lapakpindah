import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../services/fcm_service.dart';
import '../theme/app_spacing.dart';

/// Kartu status izin notifikasi dan Firebase Installation ID (FID) perangkat
/// (Modul Praktikum 3 Bab 3.8).
///
/// Nilai FID disalin ke Firebase Console -> Messaging -> Send test message
/// untuk menguji push notification per modul di perangkat Android.
class FcmRegistrationCard extends StatelessWidget {
  const FcmRegistrationCard({super.key, this.service});

  final FcmService? service;

  @override
  Widget build(BuildContext context) {
    final activeService = service ?? fcmService;
    final colorScheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.lg),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(
                  Icons.notifications_active_outlined,
                  size: 20,
                  color: colorScheme.onPrimaryContainer,
                ),
                const SizedBox(width: AppSpacing.sm),
                Expanded(
                  child: Text(
                    'Status Perangkat FCM',
                    style: textTheme.titleSmall,
                  ),
                ),
              ],
            ),
            const SizedBox(height: AppSpacing.sm),
            ValueListenableBuilder<AuthorizationStatus?>(
              valueListenable: activeService.authorizationStatus,
              builder: (context, status, _) {
                return Text(
                  'Izin notifikasi: ${_formatStatus(status)}',
                  style: textTheme.bodySmall,
                );
              },
            ),
            const SizedBox(height: AppSpacing.md),
            ValueListenableBuilder<String?>(
              valueListenable: activeService.installationId,
              builder: (context, id, _) {
                if (id == null) {
                  return ValueListenableBuilder<bool>(
                    valueListenable: activeService.isRegistering,
                    builder: (context, registering, _) {
                      if (!registering) {
                        return Text(
                          'Installation ID tersedia saat aplikasi dijalankan di perangkat Android.',
                          style: textTheme.bodySmall,
                        );
                      }
                      return Row(
                        children: [
                          const SizedBox(
                            height: 16,
                            width: 16,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          ),
                          const SizedBox(width: AppSpacing.md),
                          Expanded(
                            child: Text(
                              'Mendaftarkan perangkat ke FCM...',
                              style: textTheme.bodySmall,
                            ),
                          ),
                        ],
                      );
                    },
                  );
                }
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Installation ID (FID):',
                      style: textTheme.labelMedium,
                    ),
                    const SizedBox(height: AppSpacing.xs),
                    SelectableText(id, style: textTheme.bodySmall),
                    const SizedBox(height: AppSpacing.sm),
                    OutlinedButton.icon(
                      onPressed: () async {
                        await Clipboard.setData(ClipboardData(text: id));
                        if (!context.mounted) return;
                        final messenger = ScaffoldMessenger.of(context);
                        messenger.hideCurrentSnackBar();
                        messenger.showSnackBar(
                          const SnackBar(
                            content: Text('Installation ID berhasil disalin'),
                          ),
                        );
                      },
                      icon: const Icon(Icons.copy, size: 18),
                      label: const Text('Salin Installation ID'),
                    ),
                  ],
                );
              },
            ),
          ],
        ),
      ),
    );
  }

  static String _formatStatus(AuthorizationStatus? status) => switch (status) {
    AuthorizationStatus.authorized => 'Diizinkan (authorized)',
    AuthorizationStatus.denied => 'Ditolak (denied)',
    AuthorizationStatus.deniedPermanently =>
      'Ditolak permanen (aktifkan di Pengaturan)',
    AuthorizationStatus.notDetermined => 'Belum ditentukan (notDetermined)',
    AuthorizationStatus.provisional => 'Sementara (provisional)',
    null => 'Belum diketahui',
  };
}
