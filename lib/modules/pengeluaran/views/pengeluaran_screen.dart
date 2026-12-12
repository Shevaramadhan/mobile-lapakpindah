import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import 'package:lapakpindah/core/theme/app_colors.dart';
import 'package:lapakpindah/core/theme/app_spacing.dart';
import 'package:lapakpindah/core/utils/format_rupiah.dart';
import 'package:lapakpindah/core/utils/view_status.dart';
import 'package:lapakpindah/core/widgets/notification_bell_button.dart';
import 'package:lapakpindah/core/widgets/state_views.dart';
import 'package:lapakpindah/modules/pengeluaran/models/expense.dart';
import 'package:lapakpindah/modules/pengeluaran/models/location_fixed_cost.dart';
import 'package:lapakpindah/modules/pengeluaran/view_models/pengeluaran_view_model.dart';
import 'package:lapakpindah/modules/pengeluaran/views/widgets/active_expense_tab.dart';
import 'package:lapakpindah/modules/pengeluaran/views/widgets/expense_detail_sheet.dart';
import 'package:lapakpindah/modules/pengeluaran/views/widgets/expense_dialogs.dart';
import 'package:lapakpindah/modules/pengeluaran/views/widgets/expense_history_view.dart';
import 'package:lapakpindah/modules/pengeluaran/views/widgets/fixed_cost_list_view.dart';
import 'package:lapakpindah/routes/app_routes.dart';

/// Screen Daftar Pengeluaran (Tab Biaya, Modul 2 — MVVM).
class PengeluaranScreen extends StatefulWidget {
  const PengeluaranScreen({
    super.key,
    this.onNavigateToLocationTab,
    this.isActive = true,
  });

  final VoidCallback? onNavigateToLocationTab;
  final bool isActive;

  @override
  State<PengeluaranScreen> createState() => _PengeluaranScreenState();
}

class _PengeluaranScreenState extends State<PengeluaranScreen> {
  /// 0 = Sesi Aktif, 1 = Riwayat Semua Sesi, 2 = Biaya Tetap.
  int _viewIndex = 0;

  @override
  void initState() {
    super.initState();
    if (widget.isActive) _scheduleLoad();
  }

  @override
  void didUpdateWidget(covariant PengeluaranScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.isActive && !oldWidget.isActive) {
      _scheduleLoad();
    }
  }

  void _scheduleLoad() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || !widget.isActive) return;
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

    final result = await Navigator.pushNamed<Expense>(
      context,
      AppRoutes.expenseForm,
      arguments: sessionId,
    );
    if (!mounted || result == null) return;

    vm.applyNewExpense(result);
    vm.loadHistory();

    final colorScheme = Theme.of(context).colorScheme;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        behavior: SnackBarBehavior.floating,
        backgroundColor: colorScheme.inverseSurface,
        content: Row(
          children: [
            const Icon(Icons.check_circle, color: AppColors.success, size: 20),
            const SizedBox(width: AppSpacing.sm),
            Text(
              'Pengeluaran ditambahkan!',
              style: Theme.of(context).textTheme.labelLarge
                  ?.copyWith(color: colorScheme.onInverseSurface),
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
    final colorScheme = Theme.of(context).colorScheme;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        behavior: SnackBarBehavior.floating,
        backgroundColor: ok ? AppColors.success : colorScheme.error,
        content: Text(message),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (!widget.isActive) return const SizedBox.shrink();
    return Scaffold(
      appBar: AppBar(
        automaticallyImplyLeading: false,
        title: const Text('Pengeluaran'),
        actions: const [
          Padding(
            padding: EdgeInsets.only(right: AppSpacing.md),
            child: NotificationBellButton(size: 40),
          ),
        ],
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
              _buildViewSwitcher(vm),
              Expanded(
                child: switch (_viewIndex) {
                  0 =>
                    vm.hasActiveSession
                        ? ActiveExpenseTab(
                            session: vm.activeSession!,
                            hasLimit: vm.hasLimit,
                            limitAmount: vm.limit?.limitAmount ?? 0,
                            totalExpense: vm.totalExpense,
                            remainingLimit: vm.remainingLimit,
                            usagePercent: vm.usagePercent,
                            isLimitReached: vm.isLimitReached,
                            selectedCategory: vm.selectedCategory,
                            expenses: vm.filteredExpenses,
                            onSelectCategory: vm.setCategoryFilter,
                            onEditLimit: () =>
                                _editLimit(vm.limit?.limitAmount ?? 0),
                            onTapExpense: _showExpenseDetail,
                            onEditExpense: _editExpense,
                            onDeleteExpense: _confirmDelete,
                          )
                        : NoActiveSessionView(
                            onNavigateToLocationTab:
                                widget.onNavigateToLocationTab,
                          ),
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

  Widget _buildViewSwitcher(PengeluaranViewModel vm) {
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
          if (next == 1) vm.loadHistory();
          if (next == 2) vm.loadFixedCosts();
        },
        showSelectedIcon: false,
      ),
    );
  }
}
