import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:lapakpindah/modules/penjualan/models/product.dart';
import 'package:lapakpindah/modules/penjualan/view_models/sale_view_model.dart';
import 'package:lapakpindah/modules/penjualan/views/widgets/product_card.dart';
import 'package:lapakpindah/core/widgets/state_views.dart';
import 'package:lapakpindah/routes/app_routes.dart';
import 'package:lapakpindah/modules/penjualan/views/widgets/sale_feedback.dart';

/// Katalog Produk: lihat, tambah, ubah, aktif/nonaktif, dan hapus produk.
class ProductCatalogScreen extends StatelessWidget {
  const ProductCatalogScreen({super.key});

  Future<void> _openForm(BuildContext context, [Product? product]) async {
    final saved = await Navigator.pushNamed<bool>(
      context,
      AppRoutes.productForm,
      arguments: product,
    );
    if (context.mounted && saved == true) {
      SaleFeedback.show(context, message: 'Produk berhasil disimpan.');
    }
  }

  Future<void> _confirmDelete(BuildContext context, Product product) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Hapus produk?'),
        content: Text(
          'Hapus ${product.name}? '
          'Produk yang pernah terjual tidak dapat dihapus.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Batal'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text('Hapus'),
          ),
        ],
      ),
    );
    if (confirmed != true || !context.mounted) return;

    final vm = context.read<SaleViewModel>();
    final deleted = await vm.deleteProduct(product.id);
    if (!context.mounted) return;
    final hasSalesHistory = (vm.errorMessage ?? '').contains('riwayat penjualan');
    if (deleted) {
      SaleFeedback.show(context, message: 'Produk dihapus.');
    } else {
      SaleFeedback.show(
        context,
        message: hasSalesHistory
            ? 'Produk sudah memiliki riwayat penjualan. Nonaktifkan produk sebagai gantinya.'
            : vm.errorMessage ?? 'Produk gagal dihapus.',
        isError: true,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Theme.of(context).colorScheme.surface,
      appBar: AppBar(title: const Text('Katalog Produk')),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _openForm(context),
        icon: const Icon(Icons.add),
        label: const Text('Tambah Produk'),
        backgroundColor: Theme.of(context).colorScheme.primary,
      ),
      body: Consumer<SaleViewModel>(
        builder: (context, vm, _) {
          final items = vm.allProducts;
          if (items.isEmpty) {
            return const EmptyView(
              message: 'Belum ada produk. Tambahkan produk pertama.',
              icon: Icons.inventory_2_outlined,
            );
          }
          return ListView.separated(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 100),
            itemCount: items.length + (vm.errorMessage == null ? 0 : 1),
            separatorBuilder: (_, _) => const SizedBox(height: 12),
            itemBuilder: (context, index) {
              if (vm.errorMessage != null && index == 0) {
                return Padding(
                  padding: const EdgeInsets.only(bottom: 12),
                  child: Text(
                    vm.errorMessage!,
                    style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                          color: Theme.of(context).colorScheme.error,
                        ),
                  ),
                );
              }
              final productIndex = index - (vm.errorMessage == null ? 0 : 1);
              final product = items[productIndex];
              return ProductCard(
                product: product,
                specialPrice: vm.specialPriceFor(product.id),
                specialPriceLabel: 'Harga di ${vm.locationName}',
                onEdit: () => _openForm(context, product),
                onToggleActive: () => vm.setProductActive(
                  id: product.id,
                  isActive: !product.isActive,
                ),
                onDelete: () => _confirmDelete(context, product),
              );
            },
          );
        },
      ),
    );
  }
}
