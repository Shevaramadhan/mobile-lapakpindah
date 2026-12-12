import 'package:flutter/material.dart';

import '../services/fcm_service.dart';
import '../services/notification_inbox_service.dart';
import '../theme/app_spacing.dart';

/// Tombol lonceng notifikasi di AppBar dengan badge merah jumlah belum dibaca.
///
/// Dipasang tepat di sebelah kiri ikon profil. Saat ditekan, membuka bottom sheet
/// daftar notifikasi masuk (dari FCM maupun notifikasi lokal Modul 1–4).
class NotificationBellButton extends StatelessWidget {
  const NotificationBellButton({
    super.key,
    this.size = 40,
    this.inboxService,
    this.onItemTap,
  });

  /// Diameter lingkaran tombol (default 40 di Beranda, 36 di Evaluasi).
  final double size;

  /// Opsional untuk dependency injection saat pengujian; default memakai instance global.
  final NotificationInboxService? inboxService;

  /// Callback opsional saat item notifikasi ditekan (default memanggil `fcmService.handlePayload`).
  final void Function(InAppNotification item)? onItemTap;

  @override
  Widget build(BuildContext context) {
    final service = inboxService ?? notificationInboxService;
    final colorScheme = Theme.of(context).colorScheme;

    return ListenableBuilder(
      listenable: service,
      builder: (context, _) {
        final unread = service.unreadCount;
        final badgeLabel = unread > 9 ? '9+' : '$unread';
        final semanticLabel = unread > 0
            ? 'Notifikasi, $unread belum dibaca'
            : 'Notifikasi';

        return Semantics(
          button: true,
          label: semanticLabel,
          child: Tooltip(
            message: 'Notifikasi',
            child: InkWell(
              key: const Key('notification_bell_button'),
              onTap: () => _openInboxSheet(context, service),
              customBorder: const CircleBorder(),
              child: ConstrainedBox(
                // Area sentuh minimal 44x44dp agar nyaman ditekan.
                constraints: const BoxConstraints(minWidth: 44, minHeight: 44),
                child: Center(
                  child: Stack(
                    clipBehavior: Clip.none,
                    children: [
                      Container(
                        width: size,
                        height: size,
                        decoration: BoxDecoration(
                          color: colorScheme.surfaceContainer,
                          shape: BoxShape.circle,
                          border: Border.all(color: colorScheme.outlineVariant),
                        ),
                        child: Icon(
                          unread > 0
                              ? Icons.notifications_active_outlined
                              : Icons.notifications_none_rounded,
                          size: size <= 36 ? 20 : 22,
                          color: colorScheme.onSurfaceVariant,
                        ),
                      ),
                      if (unread > 0)
                        Positioned(
                          top: -3,
                          right: -3,
                          child: Container(
                            key: const Key('notification_unread_badge'),
                            constraints: const BoxConstraints(
                              minWidth: 18,
                              minHeight: 18,
                            ),
                            padding: const EdgeInsets.symmetric(horizontal: 4),
                            decoration: BoxDecoration(
                              color: const Color(0xFFDC2626),
                              borderRadius: BorderRadius.circular(999),
                              border: Border.all(
                                color: colorScheme.surface,
                                width: 1.5,
                              ),
                            ),
                            alignment: Alignment.center,
                            child: Text(
                              badgeLabel,
                              style: const TextStyle(
                                color: Colors.white,
                                fontSize: 10,
                                fontWeight: FontWeight.w700,
                                height: 1.0,
                              ),
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        );
      },
    );
  }

  void _openInboxSheet(BuildContext context, NotificationInboxService service) {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: Theme.of(context).colorScheme.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (sheetContext) => _NotificationInboxSheet(
        service: service,
        onItemTap: (item) {
          service.markAsRead(item.id);
          Navigator.pop(sheetContext);
          if (onItemTap != null) {
            onItemTap!(item);
          } else if (item.payload.isNotEmpty) {
            fcmService.handlePayload(item.payload);
          }
        },
      ),
    );
  }
}

class _NotificationInboxSheet extends StatelessWidget {
  const _NotificationInboxSheet({
    required this.service,
    required this.onItemTap,
  });

  final NotificationInboxService service;
  final void Function(InAppNotification item) onItemTap;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;

    return ListenableBuilder(
      listenable: service,
      builder: (context, _) {
        final items = service.items;
        final unread = service.unreadCount;

        return ConstrainedBox(
          constraints: BoxConstraints(
            maxHeight: MediaQuery.sizeOf(context).height * 0.72,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const SizedBox(height: 10),
              // Handle bar
              Container(
                width: 36,
                height: 4,
                decoration: BoxDecoration(
                  color: colorScheme.outlineVariant,
                  borderRadius: BorderRadius.circular(999),
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(
                  AppSpacing.lg,
                  AppSpacing.md,
                  AppSpacing.sm,
                  AppSpacing.sm,
                ),
                child: Row(
                  children: [
                    Text(
                      'Notifikasi',
                      style: textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    if (unread > 0) ...[
                      const SizedBox(width: AppSpacing.sm),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 2,
                        ),
                        decoration: BoxDecoration(
                          color: const Color(0xFFFEE2E2),
                          borderRadius: BorderRadius.circular(999),
                        ),
                        child: Text(
                          '$unread baru',
                          style: textTheme.labelSmall?.copyWith(
                            color: const Color(0xFFB91C1C),
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    ],
                    const Spacer(),
                    if (unread > 0)
                      TextButton(
                        onPressed: service.markAllAsRead,
                        child: const Text('Tandai dibaca'),
                      ),
                    if (items.isNotEmpty)
                      IconButton(
                        tooltip: 'Bersihkan notifikasi',
                        onPressed: service.clearAll,
                        icon: Icon(
                          Icons.delete_outline_rounded,
                          size: 20,
                          color: colorScheme.onSurfaceVariant,
                        ),
                      ),
                  ],
                ),
              ),
              Divider(
                height: 1,
                color: colorScheme.outlineVariant.withValues(alpha: 0.7),
              ),
              if (items.isEmpty)
                Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: AppSpacing.xl,
                    vertical: AppSpacing.xl,
                  ),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Container(
                        width: 56,
                        height: 56,
                        decoration: BoxDecoration(
                          color: colorScheme.surfaceContainer,
                          shape: BoxShape.circle,
                        ),
                        child: Icon(
                          Icons.notifications_off_outlined,
                          size: 28,
                          color: colorScheme.onSurfaceVariant,
                        ),
                      ),
                      const SizedBox(height: AppSpacing.md),
                      Text(
                        'Belum ada notifikasi',
                        style: textTheme.titleSmall?.copyWith(
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      const SizedBox(height: AppSpacing.xs),
                      Text(
                        'Pengingat tutup lapak, batas pengeluaran, balik modal, dan evaluasi mingguan akan tampil di sini.',
                        textAlign: TextAlign.center,
                        style: textTheme.bodySmall?.copyWith(
                          color: colorScheme.onSurfaceVariant,
                        ),
                      ),
                    ],
                  ),
                )
              else
                Flexible(
                  child: ListView.separated(
                    shrinkWrap: true,
                    padding: const EdgeInsets.symmetric(
                      vertical: AppSpacing.xs,
                    ),
                    itemCount: items.length,
                    separatorBuilder: (_, _) => Divider(
                      height: 1,
                      indent: 68,
                      color: colorScheme.outlineVariant.withValues(alpha: 0.5),
                    ),
                    itemBuilder: (context, index) {
                      final item = items[index];
                      return _NotificationTile(
                        item: item,
                        onTap: () => onItemTap(item),
                      );
                    },
                  ),
                ),
              const SizedBox(height: AppSpacing.sm),
            ],
          ),
        );
      },
    );
  }
}

class _NotificationTile extends StatelessWidget {
  const _NotificationTile({required this.item, required this.onTap});

  final InAppNotification item;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;
    final style = _styleForType(item.type, colorScheme);

    return Material(
      color: item.isRead
          ? Colors.transparent
          : colorScheme.primaryContainer.withValues(alpha: 0.28),
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(
            horizontal: AppSpacing.lg,
            vertical: AppSpacing.md,
          ),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(
                  color: style.background,
                  shape: BoxShape.circle,
                ),
                child: Icon(style.icon, size: 20, color: style.foreground),
              ),
              const SizedBox(width: AppSpacing.md),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(
                          child: Text(
                            item.title,
                            style: textTheme.bodyMedium?.copyWith(
                              fontWeight: item.isRead
                                  ? FontWeight.w500
                                  : FontWeight.w700,
                              color: colorScheme.onSurface,
                            ),
                          ),
                        ),
                        if (!item.isRead) ...[
                          const SizedBox(width: AppSpacing.sm),
                          Container(
                            width: 8,
                            height: 8,
                            margin: const EdgeInsets.only(top: 5),
                            decoration: const BoxDecoration(
                              color: Color(0xFFDC2626),
                              shape: BoxShape.circle,
                            ),
                          ),
                        ],
                      ],
                    ),
                    if (item.body.isNotEmpty) ...[
                      const SizedBox(height: 2),
                      Text(
                        item.body,
                        maxLines: 3,
                        overflow: TextOverflow.ellipsis,
                        style: textTheme.bodySmall?.copyWith(
                          color: colorScheme.onSurfaceVariant,
                        ),
                      ),
                    ],
                    const SizedBox(height: 4),
                    Text(
                      _formatRelativeTime(item.createdAt),
                      style: textTheme.labelSmall?.copyWith(
                        color: colorScheme.onSurfaceVariant.withValues(
                          alpha: 0.8,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  _NotificationTypeStyle _styleForType(String type, ColorScheme colorScheme) {
    switch (type) {
      case 'batas_pengeluaran':
        return const _NotificationTypeStyle(
          icon: Icons.warning_amber_rounded,
          background: Color(0xFFFEE2E2),
          foreground: Color(0xFFB91C1C),
        );
      case 'balik_modal':
        return const _NotificationTypeStyle(
          icon: Icons.check_circle_outline_rounded,
          background: Color(0xFFDCFCE7),
          foreground: Color(0xFF15803D),
        );
      case 'tutup_lapak':
        return const _NotificationTypeStyle(
          icon: Icons.storefront_outlined,
          background: Color(0xFFFEF3C7),
          foreground: Color(0xFFB45309),
        );
      case 'evaluasi':
      case 'target_laba':
        return _NotificationTypeStyle(
          icon: Icons.bar_chart_rounded,
          background: colorScheme.primaryContainer,
          foreground: colorScheme.onPrimaryContainer,
        );
      default:
        return _NotificationTypeStyle(
          icon: Icons.notifications_outlined,
          background: colorScheme.surfaceContainer,
          foreground: colorScheme.onSurfaceVariant,
        );
    }
  }

  String _formatRelativeTime(DateTime createdAt) {
    final diff = DateTime.now().difference(createdAt);
    if (diff.inSeconds < 60) return 'Baru saja';
    if (diff.inMinutes < 60) return '${diff.inMinutes} mnt lalu';
    if (diff.inHours < 24) return '${diff.inHours} jam lalu';
    if (diff.inDays < 7) return '${diff.inDays} hari lalu';
    final day = createdAt.day.toString().padLeft(2, '0');
    final month = createdAt.month.toString().padLeft(2, '0');
    return '$day/$month/${createdAt.year}';
  }
}

class _NotificationTypeStyle {
  const _NotificationTypeStyle({
    required this.icon,
    required this.background,
    required this.foreground,
  });

  final IconData icon;
  final Color background;
  final Color foreground;
}
