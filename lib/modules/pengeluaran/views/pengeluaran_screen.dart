import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import 'package:lapakpindah/core/theme/app_colors.dart';
import 'package:lapakpindah/core/theme/app_spacing.dart';
import 'package:lapakpindah/core/utils/format_rupiah.dart';
import 'package:lapakpindah/core/utils/view_status.dart';
import 'package:lapakpindah/core/widgets/state_views.dart';
import 'package:lapakpindah/modules/pengeluaran/models/expense.dart';
import 'package:lapakpindah/modules/pengeluaran/models/location_fixed_cost.dart';
import 'package:lapakpindah/modules/pengeluaran/view_models/pengeluaran_view_model.dart';
import 'package:lapakpindah/modules/pengeluaran/view_models/tambah_pengeluaran_view_model.dart';
import 'package:lapakpindah/modules/pengeluaran/views/tambah_pengeluaran_screen.dart';
import 'package:lapakpindah/modules/pengeluaran/views/widgets/active_session_bar.dart';
import 'package:lapakpindah/modules/pengeluaran/views/widgets/expense_card.dart';
import 'package:lapakpindah/modules/pengeluaran/views/widgets/expense_detail_sheet.dart';
import 'package:lapakpindah/modules/pengeluaran/views/widgets/expense_dialogs.dart';
import 'package:lapakpindah/modules/pengeluaran/views/widgets/expense_history_view.dart';
import 'package:lapakpindah/modules/pengeluaran/views/widgets/expense_limit_card.dart';
import 'package:lapakpindah/modules/pengeluaran/views/widgets/fixed_cost_list_view.dart';

/// Screen Daftar Pengeluaran (Tab Biaya, Modul 2 — MVVM).
class PengeluaranScreen extends StatefulWidget {
  const PengeluaranScreen({super.key, this.onNavigateToLocationTab});

  final VoidCallback? onNavigateToLocationTab;

  @override
  State<PengeluaranScreen> createState() => _PengeluaranScreenState();
}

class _PengeluaranScreenState extends State<PengeluaranScreen> {
  /// 0 = Sesi Aktif, 1 = Riwayat Semua Sesi, 2 = Biaya Tetap.
  int _viewIndex = 0;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final vm = context.read<PengeluaranViewModel>();
      vm.loadData();
      vm.loadHistory();
    });
  }

  Future<void> _openAddForm() async {
    final vm = context.read<PengeluaranViewModel>();
    final sessionId = vm.activeSessionId;
    if (sessionId == null) return;
    final wasLimitReached = vm.isLimitReached;

    final result = await Navigator.of(context).push<Expense>(
      MaterialPageRoute(
        builder: (_) => ChangeNotifierProvider(
          create: (_) => TambahPengeluaranViewModel(sessionId: sessionId),
          child: TambahPengeluaranScreen(sessionId: sessionId),
        ),
      ),
    );
    if (!mounted || result == null) return;

    vm.applyNewExpense(result);
    vm.loadHistory();

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        behavior: SnackBarBehavior.floating,
        backgroundColor: AppColors.textPrimary,
        content: Row(
          children: [
            const Icon(Icons.check_circle, color: Color(0xFF16A34A), size: 20),
            const SizedBox(width: AppSpacing.sm),
            Text(
              'Pengeluaran ditambahkan!',
              style: Theme.of(context).textTheme.labelLarge
                  ?.copyWith(color: Colors.white),
            ),
          ],
        ),
      ),
    );

    if (!wasLimitReached && vm.isLimitReached) {
      vm.markLimitNotifiedIfNeeded();
      await showExpenseLimitWarningDialog(
        context,
        totalExpense: vm.totalExpense,
        limitAmount: vm.limit?.limitAmount ?? 0,
      );
    }
  }

  void _showExpenseDetail(Expense expense, {bool allowModify = true}) {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => ExpenseDetailSheet(
        expense: expense,
        onEdit: allowModify ? () => _editExpense(expense) : null,
        onDelete: allowModify ? () => _confirmDelete(expense) : null,
      ),
    );
  }

  Future<void> _editExpense(Expense expense) async {
    final vm = context.read<PengeluaranViewModel>();
    final result = await showEditExpenseDialog(context, expense);
    if (result == null || !mounted) return;

    final wasLimitReached = vm.isLimitReached;
    final ok = await vm.updateExpense(
      id: expense.id,
      description: result['description'] as String,
      amount: result['amount'] as double,
      category: result['category'] as ExpenseCategory,
      receiptPhotoPath: result['receiptPhotoPath'] as String?,
    );
    if (!mounted) return;

    if (ok) {
      vm.loadHistory();
      if (!wasLimitReached && vm.isLimitReached) {
        vm.markLimitNotifiedIfNeeded();
        await showExpenseLimitWarningDialog(
          context,
          totalExpense: vm.totalExpense,
          limitAmount: vm.limit?.limitAmount ?? 0,
        );
      }
    }
    if (!mounted) return;
    _showStatusSnackBar(
      ok: ok,
      message: ok
          ? 'Pengeluaran diperbarui.'
          : (vm.errorMessage.isNotEmpty
                ? vm.errorMessage
                : 'Gagal memperbarui pengeluaran.'),
    );
  }

  Future<void> _confirmDelete(Expense expense) async {
    final vm = context.read<PengeluaranViewModel>();
    final confirmed = await showDeleteExpenseDialog(context, expense);
    if (confirmed != true || !mounted) return;

    final ok = await vm.deleteExpense(expense.id);
    if (!mounted) return;
    _showStatusSnackBar(
      ok: ok,
      message: ok ? 'Pengeluaran dihapus.' : vm.errorMessage,
    );
    vm.loadHistory();
  }

  Future<void> _editLimit(double currentLimit) async {
    final vm = context.read<PengeluaranViewModel>();
    final newValue = await showEditLimitDialog(context, currentLimit);
    if (newValue == null || !mounted) return;

    final wasLimitReached = vm.isLimitReached;
    final ok = await vm.setLimit(newValue);
    if (!mounted) return;

    if (ok && !wasLimitReached && vm.isLimitReached) {
      vm.markLimitNotifiedIfNeeded();
      await showExpenseLimitWarningDialog(
        context,
        totalExpense: vm.totalExpense,
        limitAmount: vm.limit?.limitAmount ?? 0,
      );
    }
    if (!mounted) return;
    _showStatusSnackBar(
      ok: ok,
      message: ok
          ? 'Batas pengeluaran diubah menjadi ${formatRupiah(newValue)}'
          : (vm.errorMessage.isNotEmpty
                ? vm.errorMessage
                : 'Gagal mengubah batas pengeluaran.'),
    );
  }

  Future<void> _addFixedCost() async {
    final vm = context.read<PengeluaranViewModel>();
    var locations = <LocationOption>[];
    try {
      locations = await vm.fetchLocations();
    } catch (_) {}
    if (locations.isEmpty &&
        vm.activeSession != null &&
        vm.activeSession!.locationId.isNotEmpty) {
      locations = [
        LocationOption(
          id: vm.activeSession!.locationId,
          name: vm.activeSession!.locationName,
        ),
      ];
    }
    if (!mounted) return;
    if (locations.isEmpty) {
      _showStatusSnackBar(
        ok: false,
        message: 'Tambahkan lokasi terlebih dahulu di tab Lokasi.',
      );
      return;
    }

    final result = await showAddFixedCostDialog(
      context,
      locations: locations,
      preferredLocationId: vm.activeSession?.locationId,
    );
    if (result == null || !mounted) return;

    final location = result['location'] as LocationOption;
    final ok = await vm.addFixedCost(
      locationId: location.id,
      locationName: location.name,
      description: result['description'] as String,
      amount: result['amount'] as double,
    );
    if (!mounted) return;
    _showStatusSnackBar(
      ok: ok,
      message: ok ? 'Biaya tetap ditambahkan.' : vm.errorMessage,
    );
  }

  Future<void> _editFixedCost(LocationFixedCost item) async {
    final vm = context.read<PengeluaranViewModel>();
    final result = await showEditFixedCostDialog(context, item);
    if (result == null || !mounted) return;

    final ok = await vm.updateFixedCost(
      id: item.id,
      description: result['description'] as String,
      amount: result['amount'] as double,
    );
    if (!mounted) return;
    _showStatusSnackBar(
      ok: ok,
      message: ok
          ? 'Biaya tetap diperbarui.'
          : (vm.errorMessage.isNotEmpty
                ? vm.errorMessage
                : 'Gagal memperbarui biaya tetap.'),
    );
  }

  Future<void> _confirmDeleteFixedCost(LocationFixedCost item) async {
    final vm = context.read<PengeluaranViewModel>();
    final confirmed = await showDeleteFixedCostDialog(context, item);
    if (confirmed != true || !mounted) return;

    final ok = await vm.deleteFixedCost(item.id);
    if (!mounted) return;
    _showStatusSnackBar(
      ok: ok,
      message: ok ? 'Biaya tetap dihapus.' : vm.errorMessage,
    );
  }

  void _showStatusSnackBar({required bool ok, required String message}) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        behavior: SnackBarBehavior.floating,
        backgroundColor: ok ? const Color(0xFF15803D) : const Color(0xFFB91C1C),
        content: Text(message),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        automaticallyImplyLeading: false,
        title: const Text('Pengeluaran'),
      ),
      body: Consumer<PengeluaranViewModel>(
        builder: (context, vm, _) {
          if (vm.status == ViewStatus.loading) {
            return const LoadingView(message: 'Memuat pengeluaran...');
          }
          if (vm.status == ViewStatus.error) {
            return ErrorView(message: vm.errorMessage, onRetry: vm.loadData);
          }
          return Column(
            children: [
              _buildViewSwitcher(),
              Expanded(
                child: switch (_viewIndex) {
                  0 =>
                    vm.hasActiveSession
                        ? _buildWithSession(vm)
                        : _buildNoSession(),
                  1 => ExpenseHistoryView(
                    status: vm.historyStatus,
                    groups: vm.historyGroups,
                    errorMessage: vm.errorMessage,
                    onRetry: vm.loadHistory,
                    onTapExpense: (e) =>
                        _showExpenseDetail(e, allowModify: false),
                  ),
                  _ => FixedCostListView(
                    status: vm.fixedCostsStatus,
                    fixedCosts: vm.fixedCosts,
                    errorMessage: vm.errorMessage,
                    onRetry: vm.loadFixedCosts,
                    onAdd: _addFixedCost,
                    onEdit: _editFixedCost,
                    onDelete: _confirmDeleteFixedCost,
                  ),
                },
              ),
            ],
          );
        },
      ),
      floatingActionButton: Consumer<PengeluaranViewModel>(
        builder: (context, vm, _) {
          if (vm.status != ViewStatus.success || !vm.hasActiveSession) {
            return const SizedBox.shrink();
          }
          return FloatingActionButton(
            heroTag: 'fab-pengeluaran',
            tooltip: 'Tambah pengeluaran',
            onPressed: _openAddForm,
            child: const Icon(Icons.add),
          );
        },
      ),
    );
  }

  Widget _buildViewSwitcher() {
    return Padding(
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.lg,
        AppSpacing.sm,
        AppSpacing.lg,
        0,
      ),
      child: SegmentedButton<int>(
        segments: const [
          ButtonSegment(
            value: 0,
            label: Text('Sesi Aktif'),
            icon: Icon(Icons.play_circle_outline, size: 18),
          ),
          ButtonSegment(
            value: 1,
            label: Text('Riwayat'),
            icon: Icon(Icons.history, size: 18),
          ),
          ButtonSegment(
            value: 2,
            label: Text('Biaya Tetap'),
            icon: Icon(Icons.push_pin_outlined, size: 18),
          ),
        ],
        selected: {_viewIndex},
        onSelectionChanged: (s) {
          final next = s.first;
          setState(() => _viewIndex = next);
          if (next == 2) {
            context.read<PengeluaranViewModel>().loadFixedCosts();
          }
        },
        showSelectedIcon: false,
      ),
    );
  }

  Widget _buildCategoryFilter(PengeluaranViewModel vm) {
    final selected = vm.selectedCategory;
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(
        children: [
          FilterChip(
            label: const Text('Semua'),
            selected: selected == null,
            onSelected: (_) => vm.setCategoryFilter(null),
          ),
          for (final cat in ExpenseCategory.values) ...[
            const SizedBox(width: AppSpacing.sm),
            FilterChip(
              label: Text(cat.label),
              selected: selected == cat,
              onSelected: (_) => vm.setCategoryFilter(cat),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildWithSession(PengeluaranViewModel vm) {
    final session = vm.activeSession!;
    final limitAmount = vm.limit?.limitAmount ?? 0;
    final filtered = vm.filteredExpenses;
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
        if (vm.hasLimit)
          ExpenseLimitCard(
            totalExpense: vm.totalExpense,
            limitAmount: limitAmount,
            remainingLimit: vm.remainingLimit,
            usagePercent: vm.usagePercent,
            isLimitReached: vm.isLimitReached,
            onEditLimit: () => _editLimit(limitAmount),
          )
        else
          OutlinedButton.icon(
            onPressed: () => _editLimit(0),
            icon: const Icon(Icons.tune, size: 18),
            label: const Text('Atur batas anggaran sesi'),
          ),
        const SizedBox(height: AppSpacing.md),
        _buildCategoryFilter(vm),
        const SizedBox(height: AppSpacing.sm),
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(
              'Daftar pengeluaran',
              style: Theme.of(context).textTheme.labelLarge
                  ?.copyWith(fontWeight: FontWeight.w700),
            ),
            Text(
              '${filtered.length} item',
              style: Theme.of(context).textTheme.bodySmall,
            ),
          ],
        ),
        const SizedBox(height: AppSpacing.sm),
        if (filtered.isEmpty)
          const EmptyView(
            icon: Icons.receipt_long_outlined,
            message: 'Tidak ada pengeluaran untuk kategori ini.',
          )
        else
          for (final expense in filtered) ...[
            ExpenseCard(
              expense: expense,
              onTap: () => _showExpenseDetail(expense),
              onEdit: () => _editExpense(expense),
              onDelete: () => _confirmDelete(expense),
            ),
            const SizedBox(height: AppSpacing.sm),
          ],
      ],
    );
  }

  Widget _buildNoSession() {
    final textTheme = Theme.of(context).textTheme;
    final colorScheme = Theme.of(context).colorScheme;
    return ListView(
      padding: const EdgeInsets.all(AppSpacing.lg),
      children: [
        Container(
          padding: const EdgeInsets.all(AppSpacing.md),
          decoration: BoxDecoration(
            color: const Color(0xFFEEF2FF),
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: const Color(0xFFC7D2FE)),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Belum ada sesi berjalan',
                style: textTheme.labelLarge?.copyWith(
                  fontWeight: FontWeight.w700,
                  color: const Color(0xFF3730A3),
                ),
              ),
              const SizedBox(height: 4),
              Text(
                'Pengeluaran hanya bisa dicatat saat lapak dibuka.',
                style: textTheme.bodySmall?.copyWith(
                  color: const Color(0xFF3730A3),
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
            decoration: const BoxDecoration(
              color: AppColors.primarySoft,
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
            color: AppColors.textPrimary,
          ),
        ),
        const SizedBox(height: AppSpacing.sm),
        Text(
          'Buka lapak di tab Lokasi untuk mulai\nmencatat pengeluaran.',
          textAlign: TextAlign.center,
          style: textTheme.bodySmall?.copyWith(color: AppColors.textSecondary),
        ),
        const SizedBox(height: AppSpacing.lg),
        FilledButton(
          onPressed: widget.onNavigateToLocationTab,
          child: const Text('Ke tab Lokasi'),
        ),
      ],
    );
  }
}
