import 'package:flutter/material.dart';

import 'package:lapakpindah/core/theme/app_spacing.dart';
import 'package:lapakpindah/core/utils/format_rupiah.dart';
import 'package:lapakpindah/core/utils/view_status.dart';
import 'package:lapakpindah/core/widgets/state_views.dart';
import 'package:lapakpindah/modules/pengeluaran/models/expense.dart';
import 'package:lapakpindah/modules/pengeluaran/repositories/pengeluaran_repository.dart';
import 'package:lapakpindah/modules/pengeluaran/views/widgets/expense_card.dart';

/// Tampilan tab Riwayat pengeluaran seluruh sesi (FR-06, filter lokasi & tanggal).
class ExpenseHistoryView extends StatefulWidget {
  const ExpenseHistoryView({
    super.key,
    required this.status,
    required this.groups,
    required this.errorMessage,
    required this.onRetry,
    required this.onTapExpense,
  });

  final ViewStatus status;
  final List<ExpenseHistoryGroup> groups;
  final String errorMessage;
  final VoidCallback onRetry;
  final ValueChanged<Expense> onTapExpense;

  @override
  State<ExpenseHistoryView> createState() => _ExpenseHistoryViewState();
}

class _ExpenseHistoryViewState extends State<ExpenseHistoryView> {
  String? _selectedLocation;
  DateTime? _selectedDate;

  Future<void> _pickDate() async {
    final now = DateTime.now();
    final picked = await showDatePicker(
      context: context,
      initialDate: _selectedDate ?? now,
      firstDate: DateTime(now.year - 2),
      lastDate: DateTime(now.year + 1),
    );
    if (picked != null && mounted) {
      setState(() => _selectedDate = picked);
    }
  }

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final colorScheme = Theme.of(context).colorScheme;

    if (widget.status == ViewStatus.loading) {
      return const LoadingView(message: 'Memuat riwayat...');
    }
    if (widget.status == ViewStatus.error) {
      return ErrorView(message: widget.errorMessage, onRetry: widget.onRetry);
    }
    if (widget.groups.isEmpty) {
      return const EmptyView(
        icon: Icons.history,
        message: 'Belum ada riwayat pengeluaran.',
      );
    }

    final locations =
        widget.groups.map((g) => g.session.locationName).toSet().toList()
          ..sort();
    final activeLocation =
        _selectedLocation != null && locations.contains(_selectedLocation)
        ? _selectedLocation
        : null;

    final filtered = widget.groups.where((g) {
      if (activeLocation != null && g.session.locationName != activeLocation) {
        return false;
      }
      if (_selectedDate != null) {
        final d = g.session.openTime;
        if (d.year != _selectedDate!.year ||
            d.month != _selectedDate!.month ||
            d.day != _selectedDate!.day) {
          return false;
        }
      }
      return true;
    }).toList();

    return ListView(
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.lg,
        AppSpacing.md,
        AppSpacing.lg,
        96,
      ),
      children: [
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(
            children: [
              FilterChip(
                label: const Text('Semua lokasi'),
                selected: activeLocation == null,
                onSelected: (_) => setState(() => _selectedLocation = null),
              ),
              for (final loc in locations) ...[
                const SizedBox(width: AppSpacing.sm),
                FilterChip(
                  label: Text(loc),
                  selected: activeLocation == loc,
                  onSelected: (_) => setState(() => _selectedLocation = loc),
                ),
              ],
              const SizedBox(width: AppSpacing.sm),
              ActionChip(
                avatar: const Icon(Icons.calendar_today_outlined, size: 16),
                label: Text(
                  _selectedDate == null
                      ? 'Pilih tanggal'
                      : _formatShortDate(_selectedDate!),
                ),
                onPressed: _pickDate,
              ),
              if (_selectedDate != null) ...[
                const SizedBox(width: AppSpacing.xs),
                ActionChip(
                  label: const Text('Reset tanggal'),
                  onPressed: () => setState(() => _selectedDate = null),
                ),
              ],
            ],
          ),
        ),
        const SizedBox(height: AppSpacing.md),
        if (filtered.isEmpty)
          const EmptyView(
            icon: Icons.filter_alt_off_outlined,
            message: 'Tidak ada riwayat sesuai filter lokasi/tanggal.',
          )
        else
          for (final group in filtered) ...[
            Container(
              padding: const EdgeInsets.all(AppSpacing.md),
              decoration: BoxDecoration(
                color: colorScheme.primaryContainer,
                borderRadius: BorderRadius.circular(12),
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          group.session.locationName,
                          style: textTheme.labelLarge?.copyWith(
                            fontWeight: FontWeight.w700,
                            color: colorScheme.onPrimaryContainer,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          _formatDate(group.session.openTime),
                          style: textTheme.bodySmall?.copyWith(
                            color: colorScheme.onPrimaryContainer,
                          ),
                        ),
                      ],
                    ),
                  ),
                  Text(
                    formatRupiah(group.total),
                    style: textTheme.titleSmall?.copyWith(
                      fontWeight: FontWeight.w700,
                      color: colorScheme.primary,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: AppSpacing.sm),
            for (final expense in group.expenses) ...[
              ExpenseCard(
                expense: expense,
                onTap: () => widget.onTapExpense(expense),
              ),
              const SizedBox(height: AppSpacing.sm),
            ],
            const SizedBox(height: AppSpacing.md),
          ],
      ],
    );
  }

  static String _formatShortDate(DateTime dt) =>
      '${dt.day.toString().padLeft(2, '0')}/${dt.month.toString().padLeft(2, '0')}/${dt.year}';

  static String _formatDate(DateTime dt) {
    const months = [
      'Jan',
      'Feb',
      'Mar',
      'Apr',
      'Mei',
      'Jun',
      'Jul',
      'Agu',
      'Sep',
      'Okt',
      'Nov',
      'Des',
    ];
    final hour = dt.hour.toString().padLeft(2, '0');
    final minute = dt.minute.toString().padLeft(2, '0');
    return '${dt.day} ${months[dt.month - 1]} ${dt.year} • $hour.$minute WIB';
  }
}
