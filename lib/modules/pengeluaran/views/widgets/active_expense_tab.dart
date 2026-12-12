import 'package:flutter/material.dart';

import 'package:lapakpindah/core/theme/app_spacing.dart';
import 'package:lapakpindah/core/widgets/state_views.dart';
import 'package:lapakpindah/modules/pengeluaran/models/expense.dart';
import 'package:lapakpindah/modules/pengeluaran/models/session_info.dart';
import 'package:lapakpindah/modules/pengeluaran/views/widgets/active_session_bar.dart';
import 'package:lapakpindah/modules/pengeluaran/views/widgets/expense_card.dart';
import 'package:lapakpindah/modules/pengeluaran/views/widgets/expense_limit_card.dart';

/// Konten tab Sesi Aktif pada layar Pengeluaran (FR-06, FR-09).
class ActiveExpenseTab extends StatelessWidget {
  const ActiveExpenseTab({
    super.key,
    required this.session,
    required this.hasLimit,
    required this.limitAmount,
    required this.totalExpense,
    required this.remainingLimit,
    required this.usagePercent,
    required this.isLimitReached,
    required this.selectedCategory,
    required this.expenses,
    required this.onSelectCategory,
    required this.onEditLimit,
    required this.onTapExpense,
    required this.onEditExpense,
    required this.onDeleteExpense,
  });

  final SessionInfo session;
  final bool hasLimit;
  final double limitAmount;
  final double totalExpense;
  final double remainingLimit;
  final double usagePercent;
  final bool isLimitReached;
  final ExpenseCategory? selectedCategory;
  final List<Expense> expenses;
  final ValueChanged<ExpenseCategory?> onSelectCategory;
  final VoidCallback onEditLimit;
  final ValueChanged<Expense> onTapExpense;
  final ValueChanged<Expense> onEditExpense;
  final ValueChanged<Expense> onDeleteExpense;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    return ListView(
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.lg,
        AppSpacing.md,
        AppSpacing.lg,
        96,
      ),
      children: [
        ActiveSessionBar(session: session),
        const SizedBox(height: AppSpacing.md),
        if (hasLimit)
          ExpenseLimitCard(
            totalExpense: totalExpense,
            limitAmount: limitAmount,
            remainingLimit: remainingLimit,
            usagePercent: usagePercent,
            isLimitReached: isLimitReached,
            onEditLimit: onEditLimit,
          )
        else
          OutlinedButton.icon(
            onPressed: onEditLimit,
            icon: const Icon(Icons.tune, size: 18),
            label: const Text('Atur batas anggaran sesi'),
          ),
        const SizedBox(height: AppSpacing.md),
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(
            children: [
              FilterChip(
                label: const Text('Semua'),
                selected: selectedCategory == null,
                onSelected: (_) => onSelectCategory(null),
              ),
              for (final cat in ExpenseCategory.values) ...[
                const SizedBox(width: AppSpacing.sm),
                FilterChip(
                  label: Text(cat.label),
                  selected: selectedCategory == cat,
                  onSelected: (_) => onSelectCategory(cat),
                ),
              ],
            ],
          ),
        ),
        const SizedBox(height: AppSpacing.sm),
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(
              'Daftar pengeluaran',
              style: textTheme.labelLarge?.copyWith(
                fontWeight: FontWeight.w700,
              ),
            ),
            Text('${expenses.length} item', style: textTheme.bodySmall),
          ],
        ),
        const SizedBox(height: AppSpacing.sm),
        if (expenses.isEmpty)
          const EmptyView(
            icon: Icons.receipt_long_outlined,
            message: 'Tidak ada pengeluaran untuk kategori ini.',
          )
        else
          for (final expense in expenses) ...[
            ExpenseCard(
              expense: expense,
              onTap: () => onTapExpense(expense),
              onEdit: () => onEditExpense(expense),
              onDelete: () => onDeleteExpense(expense),
            ),
            const SizedBox(height: AppSpacing.sm),
          ],
      ],
    );
  }
}

/// Tampilan kosong ketika belum ada sesi jualan aktif dari Modul 1 (FR-06).
class NoActiveSessionView extends StatelessWidget {
  const NoActiveSessionView({super.key, this.onNavigateToLocationTab});

  final VoidCallback? onNavigateToLocationTab;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final colorScheme = Theme.of(context).colorScheme;
    return ListView(
      padding: const EdgeInsets.all(AppSpacing.lg),
      children: [
        Container(
          padding: const EdgeInsets.all(AppSpacing.md),
          decoration: BoxDecoration(
            color: colorScheme.primaryContainer,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: colorScheme.outlineVariant),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Belum ada sesi berjalan',
                style: textTheme.labelLarge?.copyWith(
                  fontWeight: FontWeight.w700,
                  color: colorScheme.onPrimaryContainer,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                'Pengeluaran hanya bisa dicatat saat lapak dibuka.',
                style: textTheme.bodySmall?.copyWith(
                  color: colorScheme.onPrimaryContainer,
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 72),
        Center(
          child: Container(
            width: 80,
            height: 80,
            decoration: BoxDecoration(
              color: colorScheme.primaryContainer,
              shape: BoxShape.circle,
            ),
            child: Icon(
              Icons.receipt_long_outlined,
              size: 36,
              color: colorScheme.primary,
            ),
          ),
        ),
        const SizedBox(height: AppSpacing.lg),
        Text(
          'Belum ada sesi berjalan',
          textAlign: TextAlign.center,
          style: textTheme.titleSmall?.copyWith(
            fontWeight: FontWeight.w700,
            color: colorScheme.onSurface,
          ),
        ),
        const SizedBox(height: AppSpacing.sm),
        Text(
          'Buka lapak terlebih dahulu di tab Lokasi untuk mulai\nmencatat pengeluaran.',
          textAlign: TextAlign.center,
          style: textTheme.bodySmall?.copyWith(
            color: colorScheme.onSurfaceVariant,
          ),
        ),
        const SizedBox(height: AppSpacing.lg),
        FilledButton(
          style: FilledButton.styleFrom(minimumSize: const Size(48, 48)),
          onPressed: onNavigateToLocationTab,
          child: const Text('Ke tab Lokasi'),
        ),
      ],
    );
  }
}
