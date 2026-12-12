import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../services/fcm_service.dart';
import '../theme/app_colors.dart';
import '../theme/app_spacing.dart';

/// Kartu status izin notifikasi dan Firebase Installation ID (FID) perangkat
/// (Modul Praktikum 3 Bab 3.8).
///
/// Nilai FID disalin ke Firebase Console -> Messaging -> Send test message
/// untuk menguji push notification per modul di perangkat Android.
///
/// Set [initiallyExpanded] = `false` pada Beranda agar tampilan tetap ringkas,
/// namun pengguna cukup mengetuk 1 kali untuk menyalin FID saat pengujian.
class FcmRegistrationCard extends StatefulWidget {
  const FcmRegistrationCard({
    super.key,
    this.service,
    this.initiallyExpanded = true,
  });

  final FcmService? service;
  final bool initiallyExpanded;

  @override
  State<FcmRegistrationCard> createState() => _FcmRegistrationCardState();
}

class _FcmRegistrationCardState extends State<FcmRegistrationCard> {
  late bool _expanded;

  @override
  void initState() {
    super.initState();
    _expanded = widget.initiallyExpanded;
  }

  @override
  Widget build(BuildContext context) {
    final activeService = widget.service ?? fcmService;
    final colorScheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;

    return Card(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          InkWell(
            onTap: () => setState(() => _expanded = !_expanded),
            child: Padding(
              padding: const EdgeInsets.symmetric(
                horizontal: AppSpacing.lg,
                vertical: AppSpacing.md,
              ),
              child: Row(
                children: [
                  Container(
                    width: 34,
                    height: 34,
                    decoration: BoxDecoration(
                      color: colorScheme.primaryContainer,
                      borderRadius: BorderRadius.circular(
                        AppSpacing.borderRadius,
                      ),
                    ),
                    alignment: Alignment.center,
                    child: Icon(
                      Icons.notifications_active_outlined,
                      size: 18,
                      color: colorScheme.onPrimaryContainer,
                    ),
                  ),
                  const SizedBox(width: AppSpacing.md),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Status Perangkat FCM',
                          style: textTheme.titleSmall?.copyWith(fontSize: 14),
                        ),
                        ValueListenableBuilder<String?>(
                          valueListenable: activeService.installationId,
                          builder: (context, id, _) => Text(
                            id != null
                                ? 'Siap terima notifikasi · Ketuk untuk FID'
                                : 'Pengaturan & uji push notification',
                            style: textTheme.labelMedium,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                      ],
                    ),
                  ),
                  ValueListenableBuilder<AuthorizationStatus?>(
                    valueListenable: activeService.authorizationStatus,
                    builder: (context, status, _) {
                      final active = status == AuthorizationStatus.authorized;
                      if (!active) return const SizedBox.shrink();
                      return Container(
                        margin: const EdgeInsets.only(right: AppSpacing.xs),
                        padding: const EdgeInsets.symmetric(
                          horizontal: AppSpacing.sm,
                          vertical: 3,
                        ),
                        decoration: BoxDecoration(
                          color: AppColors.successContainer,
                          borderRadius: BorderRadius.circular(
                            AppSpacing.borderRadiusPill,
                          ),
                        ),
                        child: Text(
                          'Aktif',
                          style: textTheme.labelSmall?.copyWith(
                            fontSize: 10,
                            color: AppColors.success,
                          ),
                        ),
                      );
                    },
                  ),
                  Icon(
                    _expanded ? Icons.expand_less : Icons.expand_more,
                    color: colorScheme.onSurfaceVariant,
                  ),
                ],
              ),
            ),
          ),
          if (_expanded) ...[
            const Divider(),
            Padding(
              padding: const EdgeInsets.all(AppSpacing.lg),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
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
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2,
                                  ),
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
                          Container(
                            width: double.infinity,
                            padding: const EdgeInsets.all(AppSpacing.sm),
                            decoration: BoxDecoration(
                              color: colorScheme.surfaceContainer,
                              borderRadius: BorderRadius.circular(
                                AppSpacing.borderRadius,
                              ),
                            ),
                            child: SelectableText(
                              id,
                              style: textTheme.bodySmall,
                            ),
                          ),
                          const SizedBox(height: AppSpacing.sm),
                          OutlinedButton.icon(
                            onPressed: () async {
                              await Clipboard.setData(ClipboardData(text: id));
                              if (!context.mounted) return;
                              final messenger = ScaffoldMessenger.of(context);
                              messenger.hideCurrentSnackBar();
                              messenger.showSnackBar(
                                const SnackBar(
                                  content: Text(
                                    'Installation ID berhasil disalin',
                                  ),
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
          ],
        ],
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
