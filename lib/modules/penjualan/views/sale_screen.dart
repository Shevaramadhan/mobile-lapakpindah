
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import 'package:lapakpindah/core/theme/app_colors.dart';
import 'package:lapakpindah/core/theme/app_spacing.dart';
import 'package:lapakpindah/core/theme/app_text_styles.dart';
import 'package:lapakpindah/core/utils/format_rupiah.dart';
import 'package:lapakpindah/core/utils/view_status.dart';
import 'package:lapakpindah/core/widgets/custom_button.dart';
import 'package:lapakpindah/core/widgets/custom_text_field.dart';
import 'package:lapakpindah/core/widgets/notification_bell_button.dart';
import 'package:lapakpindah/core/widgets/state_views.dart';
import 'package:lapakpindah/modules/penjualan/models/product.dart';
import 'package:lapakpindah/modules/penjualan/view_models/sale_view_model.dart';
import 'package:lapakpindah/modules/penjualan/views/widgets/break_even_card.dart';
import 'package:lapakpindah/modules/penjualan/views/widgets/sale_feedback.dart';
import 'package:lapakpindah/routes/app_routes.dart';

/// View untuk satu workflow pencatatan penjualan.
/// State bisnis dan penyimpanan ditangani oleh SaleViewModel.
class SaleScreen extends StatefulWidget {
  const SaleScreen({super.key});

  @override
  State<SaleScreen> createState() => _SaleScreenState();
}

class _SaleScreenState extends State<SaleScreen> {
  final TextEditingController _quantityController = TextEditingController();
  final GlobalKey<FormState> _saleFormKey = GlobalKey<FormState>();

  @override
  void initState() {
    super.initState();
    _quantityController.addListener(_onQuantityChanged);
  }

  void _onQuantityChanged() {
    context.read<SaleViewModel>().updateQuantity(_quantityController.text);
  }

  @override
  void dispose() {
    _quantityController.dispose();
    super.dispose();
  }

  // Menunggu hasil penyimpanan dari ViewModel.
  Future<void> _saveSale() async {
    final vm = context.read<SaleViewModel>();

    // Tampilkan validasi tepat di bawah field sebelum mengirim ke repository/API.
    if (!(_saleFormKey.currentState?.validate() ?? false)) return;

    // Mencegah pemanggilan ulang ketika sedang menyimpan.
    if (vm.isSaving) return;

    final saved = await vm.saveSale();

    if (!mounted) return;

    final message = saved ? vm.successMessage : vm.errorMessage;

    if (saved) {
      _quantityController.clear();
    }

    SaleFeedback.show(
      context,
      message: message ?? 'Proses penjualan tidak dapat diselesaikan.',
      isError: !saved,
    );
  }

  // Membuka riwayat dengan instance SaleViewModel yang sama.
  void _openSaleHistory() {
    context.read<SaleViewModel>().loadHistory();

    Navigator.pushNamed(context, AppRoutes.saleHistory);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.surfaceBackground,
      appBar: AppBar(
        automaticallyImplyLeading: false,
        backgroundColor: AppColors.surfaceCard,
        title: Text(
          'Pencatatan Penjualan',
          style: AppTextStyles.titleLarge(),
        ),
        actions: [
          const Padding(
            padding: EdgeInsets.only(right: AppSpacing.xs),
            child: NotificationBellButton(size: 40),
          ),
          IconButton(
            tooltip: 'Perbarui sesi dan data',
            icon: const Icon(Icons.refresh),
            onPressed: () => context.read<SaleViewModel>().refreshSessionData(),
          ),
          IconButton(
            tooltip: 'Riwayat Penjualan',
            icon: const Icon(Icons.history),
            onPressed: _openSaleHistory,
          ),
        ],
      ),
      body: Consumer<SaleViewModel>(
        builder: (context, vm, _) {
          return SafeArea(
            child: ListView(
              padding: const EdgeInsets.all(AppSpacing.lg),
              children: [
                Text(
                  'Catat produk yang terjual pada sesi berjualan.',
                  style: AppTextStyles.bodyMedium(),
                ),
                const SizedBox(height: AppSpacing.lg),

                // Informasi sesi aktif dari Modul 1.
                _sectionCard(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Lokasi Berjualan',
                        style: AppTextStyles.titleSmall(),
                      ),
                      const SizedBox(height: AppSpacing.sm),
                      Row(
                        children: [
                          const Icon(
                            Icons.location_on_outlined,
                            color: AppColors.primaryDark,
                          ),
                          const SizedBox(width: AppSpacing.sm),
                          Expanded(
                            child: Text(
                              vm.locationName,
                              style: AppTextStyles.bodyMedium(),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: AppSpacing.xs),
                      Text(
                        vm.isSessionLoading
                            ? 'Memuat sesi aktif...'
                            : vm.sessionLabel,
                        style: AppTextStyles.bodySmall(),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: AppSpacing.lg),

                if (!vm.hasActiveSession && !vm.isSessionLoading)
                  Container(
                    padding: const EdgeInsets.all(AppSpacing.md),
                    decoration: BoxDecoration(
                      color: AppColors.warningContainer,
                      borderRadius: BorderRadius.circular(AppSpacing.borderRadiusCard),
                    ),
                    child: Text(
                      'Belum ada sesi jualan aktif. Buka sesi melalui tab Lokasi sebelum mencatat penjualan.',
                      style: AppTextStyles.bodyMedium(),
                    ),
                  ),
                if (vm.isSessionLoading)
                  const LinearProgressIndicator(),
                if (vm.historyStatus == ViewStatus.error && vm.errorMessage != null)
                  ErrorBanner(message: vm.errorMessage!),
                if (vm.hasActiveSession) ...[
                  Text('Kasir Cepat', style: AppTextStyles.titleSmall()),
                  const SizedBox(height: AppSpacing.sm),
                  Text(
                    'Ketuk produk untuk langsung mencatat 1 item terjual.',
                    style: AppTextStyles.bodySmall(),
                  ),
                  const SizedBox(height: AppSpacing.sm),
                  LayoutBuilder(
                    builder: (context, constraints) {
                      final columns = constraints.maxWidth >= 900
                          ? 4
                          : constraints.maxWidth >= 600
                              ? 3
                              : 2;
                      return GridView.builder(
                        shrinkWrap: true,
                        physics: const NeverScrollableScrollPhysics(),
                        itemCount: vm.products.length,
                        gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                          crossAxisCount: columns,
                          crossAxisSpacing: AppSpacing.sm,
                          mainAxisSpacing: AppSpacing.sm,
                          childAspectRatio: 1.35,
                        ),
                        itemBuilder: (context, index) {
                          final product = vm.products[index];
                          return Card(
                            clipBehavior: Clip.antiAlias,
                            child: InkWell(
                              onTap: vm.isSaving
                                  ? null
                                  : () async {
                                      final saved = await vm.quickTapSale(product);
                                      if (!context.mounted) return;
                                      SaleFeedback.show(
                                        context,
                                        message: saved
                                            ? vm.successMessage ?? 'Penjualan dicatat.'
                                            : vm.errorMessage ?? 'Gagal mencatat penjualan.',
                                        isError: !saved,
                                      );
                                    },
                              child: Padding(
                                padding: const EdgeInsets.all(AppSpacing.md),
                                child: Column(
                                  mainAxisAlignment: MainAxisAlignment.center,
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Expanded(
                                      child: Text(
                                        product.name,
                                        maxLines: 2,
                                        overflow: TextOverflow.ellipsis,
                                        style: AppTextStyles.titleSmall(),
                                      ),
                                    ),
                                    Text(
                                      formatRupiah(vm.priceFor(product)),
                                      style: AppTextStyles.bodySmall(),
                                    ),
                                    const SizedBox(height: AppSpacing.xs),
                                    Row(
                                      mainAxisAlignment: MainAxisAlignment.end,
                                      children: [
                                        Icon(Icons.add_circle, color: Theme.of(context).colorScheme.primary),
                                        const SizedBox(width: AppSpacing.xs),
                                        Text('+1', style: AppTextStyles.labelMedium()),
                                      ],
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          );
                        },
                      );
                    },
                  ),
                  const SizedBox(height: AppSpacing.lg),
                ],
                // Form input produk dan jumlah untuk koreksi jumlah sekaligus.
                _sectionCard(
                  child: Form(
                    key: _saleFormKey,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                      Text(
                        'Produk terjual',
                        style: AppTextStyles.labelMedium(),
                      ),
                      const SizedBox(height: AppSpacing.sm),
                      DropdownButtonFormField<int>(
                        key: ValueKey(vm.selectedProduct?.id),
                        initialValue: vm.selectedProduct?.id,
                        isExpanded: true,
                        decoration: const InputDecoration(
                          hintText: 'Pilih produk',
                          border: OutlineInputBorder(),
                        ),
                        autovalidateMode: AutovalidateMode.onUserInteraction,
                        validator: (id) => id == null ? 'Produk wajib dipilih.' : null,
                        items: vm.products.map((Product product) {
                          return DropdownMenuItem<int>(
                            value: product.id,
                            child: Text(
                              '${product.name} — '
                              '${formatRupiah(vm.priceFor(product))}',
                              overflow: TextOverflow.ellipsis,
                            ),
                          );
                        }).toList(),
                        onChanged: (vm.isSaving || !vm.hasActiveSession || vm.isSessionLoading)
                            ? null
                            : (id) {
                                Product? selected;

                                for (final product in vm.products) {
                                  if (product.id == id) {
                                    selected = product;
                                    break;
                                  }
                                }

                                vm.selectProduct(selected);
                              },
                      ),
                      if (vm.selectedProduct != null &&
                          vm.specialPriceFor(vm.selectedProduct!.id) != null)
                        Padding(
                          padding: const EdgeInsets.only(top: AppSpacing.xs),
                          child: Text(
                            'Memakai harga khusus ${vm.locationName}',
                            style: AppTextStyles.bodySmall(color: AppColors.success),
                          ),
                        ),
                      Wrap(
                        spacing: AppSpacing.sm,
                        children: [
                          TextButton.icon(
                            onPressed: () => Navigator.pushNamed(context, AppRoutes.productForm),
                            icon: const Icon(Icons.add_circle_outline),
                            label: const Text('Input Produk'),
                          ),
                          TextButton.icon(
                            onPressed: () => Navigator.pushNamed(context, AppRoutes.productCatalog),
                            icon: const Icon(Icons.inventory_2_outlined),
                            label: const Text('Kelola Produk'),
                          ),
                        ],
                      ),
                      const SizedBox(height: AppSpacing.lg),
                      LapakTextField(
                        label: 'Jumlah terjual',
                        hintText: 'Masukkan jumlah produk',
                        controller: _quantityController,
                        enabled: vm.hasActiveSession && !vm.isSaving && !vm.isSessionLoading,
                        prefixIcon: Icons.numbers,
                        keyboardType: TextInputType.number,
                        inputFormatters: [
                          FilteringTextInputFormatter.digitsOnly,
                        ],
                        autovalidateMode: AutovalidateMode.onUserInteraction,
                        validator: (value) {
                          if (value == null || value.trim().isEmpty) {
                            return 'Jumlah terjual wajib diisi.';
                          }
                          final amount = int.tryParse(value.trim());
                          if (amount == null || amount <= 0) {
                            return 'Jumlah harus berupa angka minimal 1.';
                          }
                          return null;
                        },
                      ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: AppSpacing.lg),

                // Total selalu berasal dari getter ViewModel.
                _sectionCard(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Total Penjualan',
                        style: AppTextStyles.bodySmall(),
                      ),
                      const SizedBox(height: AppSpacing.xs),
                      Text(
                        formatRupiah(vm.total),
                        style: AppTextStyles.heading2(
                          color: AppColors.primaryDark,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: AppSpacing.lg),

                // Ringkasan sesi: total penjualan, pengeluaran, selisih (FR-14).
                BreakEvenCard(
                  totalSales: vm.totalSales,
                  totalExpense: vm.sessionExpense,
                  balance: vm.balance,
                  hasActiveSession: vm.hasActiveSession,
                ),
                const SizedBox(height: AppSpacing.lg),

                // Loading tampil selama proses penyimpanan.
                if (vm.isSaving)
                  const Center(
                    child: Padding(
                      padding: EdgeInsets.symmetric(
                        vertical: AppSpacing.md,
                      ),
                      child: CircularProgressIndicator(),
                    ),
                  ),

                // Tombol tidak dapat diproses berulang saat loading.
                LapakPrimaryButton(
                  label: vm.isSaving
                      ? 'Menyimpan...'
                      : 'Simpan Penjualan',
                  icon: Icons.save_outlined,
                  onPressed: (vm.isSaving || !vm.hasActiveSession || vm.isSessionLoading) ? null : _saveSale,
                ),
              ],
            ),
          );
        },
      ),
    );
  }

  Widget _sectionCard({required Widget child}) {
    return Container(
      padding: const EdgeInsets.all(AppSpacing.lg),
      decoration: BoxDecoration(
        color: AppColors.surfaceCard,
        border: Border.all(color: AppColors.inputBorder),
        borderRadius: BorderRadius.circular(
          AppSpacing.borderRadiusCard,
        ),
      ),
      child: child,
    );
  }
}
