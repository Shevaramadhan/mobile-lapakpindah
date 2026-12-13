import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import 'package:lapakpindah/core/utils/validators.dart';
import 'package:lapakpindah/modules/penjualan/models/product.dart';
import 'package:lapakpindah/modules/penjualan/view_models/sale_view_model.dart';
import 'package:lapakpindah/modules/penjualan/views/widgets/sale_feedback.dart';

/// Form tambah/ubah produk dan harga khusus pada lokasi sesi aktif (FR-11/13).
class ProductFormScreen extends StatefulWidget {
  final Product? product;
  const ProductFormScreen({super.key, this.product});

  @override
  State<ProductFormScreen> createState() => _ProductFormScreenState();
}

class _ProductFormScreenState extends State<ProductFormScreen> {
  final _formKey = GlobalKey<FormState>();
  final _nameController = TextEditingController();
  final _priceController = TextEditingController();
  final _specialPriceController = TextEditingController();

  bool get _isEdit => widget.product != null;
  bool _allowPop = false;
  String? _formWarning;
  bool get _isDirty {
    final product = widget.product;
    if (product == null) {
      return _nameController.text.trim().isNotEmpty ||
          _priceController.text.trim().isNotEmpty ||
          _specialPriceController.text.trim().isNotEmpty;
    }
    final originalSpecial = context.read<SaleViewModel>().specialPriceFor(product.id)?.toString() ?? '';
    return _nameController.text.trim() != product.name ||
        _priceController.text.trim() != product.sellingPrice.toString() ||
        _specialPriceController.text.trim() != originalSpecial;
  }

  @override
  void initState() {
    super.initState();
    final product = widget.product;
    if (product != null) {
      _nameController.text = product.name;
      _priceController.text = product.sellingPrice.toString();
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        final special = context.read<SaleViewModel>().specialPriceFor(product.id);
        _specialPriceController.text = special?.toString() ?? '';
      });
    }
    _nameController.addListener(_onChanged);
    _priceController.addListener(_onChanged);
    _specialPriceController.addListener(_onChanged);
  }

  void _onChanged() {
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    _nameController.removeListener(_onChanged);
    _priceController.removeListener(_onChanged);
    _specialPriceController.removeListener(_onChanged);
    _nameController.dispose();
    _priceController.dispose();
    _specialPriceController.dispose();
    super.dispose();
  }

  String? _validateName(String? value) => Validators.requiredField(
        value,
        fieldName: 'Nama produk',
      );

  String? _validatePrice(String? value) {
    if (value == null || value.trim().isEmpty) return 'Harga jual wajib diisi';
    final price = Validators.parseRupiah(value);
    if (price == null || price <= 0) return 'Masukkan harga lebih dari Rp0';
    return null;
  }

  String? _validateSpecialPrice(String? value) {
    if (value == null || value.trim().isEmpty) return null;
    final price = Validators.parseRupiah(value);
    if (price == null || price <= 0) return 'Harga khusus harus lebih dari Rp0';
    return null;
  }

  Future<void> _confirmLeave(bool didPop, Object? result) async {
    if (didPop || !_isDirty) return;
    final leave = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Buang perubahan?'),
        content: const Text('Perubahan produk yang belum disimpan akan hilang.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Tetap di sini'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text('Keluar'),
          ),
        ],
      ),
    );
    if (leave == true && mounted) {
      setState(() => _allowPop = true);
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) Navigator.of(context).pop();
      });
    }
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;
    final vm = context.read<SaleViewModel>();
    final specialText = _specialPriceController.text.trim();
    if (specialText.isNotEmpty && !vm.hasActiveSession) {
      setState(() {
        _formWarning = 'Buka sesi jualan terlebih dahulu untuk mengatur harga khusus lokasi.';
      });
      return;
    }

    final price = Validators.parseRupiah(_priceController.text)!;
    final special = specialText.isEmpty ? null : Validators.parseRupiah(specialText);
    final saved = _isEdit
        ? await vm.updateProduct(
            id: widget.product!.id,
            name: _nameController.text,
            sellingPrice: price,
            specialPrice: special,
          )
        : await vm.addProduct(
            name: _nameController.text,
            sellingPrice: price,
            specialPrice: special,
          );

    if (!mounted) return;
    if (saved) {
      SaleFeedback.show(
        context,
        message: vm.successMessage ?? 'Produk berhasil disimpan.',
      );
      setState(() {
        _allowPop = true;
        _formWarning = null;
      });
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) Navigator.pop(context, true);
      });
    } else {
      setState(() {
        _formWarning = vm.errorMessage ?? 'Gagal menyimpan produk.';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final vm = context.watch<SaleViewModel>();
    return PopScope<Object?>(
      canPop: _allowPop || !_isDirty,
      onPopInvokedWithResult: _confirmLeave,
      child: Scaffold(
        appBar: AppBar(title: Text(_isEdit ? 'Edit Produk' : 'Tambah Produk')),
        body: SafeArea(
          child: LayoutBuilder(
            builder: (context, _) => SingleChildScrollView(
              padding: const EdgeInsets.all(20),
              child: Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 600),
                  child: Form(
                    key: _formKey,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Icon(Icons.inventory_2_outlined, size: 52, color: colorScheme.primary),
                        const SizedBox(height: 16),
                        Text('Informasi Produk', style: Theme.of(context).textTheme.headlineSmall),
                        const SizedBox(height: 24),
                        TextFormField(
                          controller: _nameController,
                          maxLength: 80,
                          textCapitalization: TextCapitalization.words,
                          decoration: const InputDecoration(
                            labelText: 'Nama Produk',
                            hintText: 'Contoh: Es Teh Manis',
                            border: OutlineInputBorder(),
                          ),
                          validator: _validateName,
                        ),
                        const SizedBox(height: 16),
                        TextFormField(
                          controller: _priceController,
                          keyboardType: TextInputType.number,
                          inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                          decoration: const InputDecoration(
                            labelText: 'Harga Jual',
                            prefixText: 'Rp ',
                            border: OutlineInputBorder(),
                          ),
                          validator: _validatePrice,
                        ),
                        const SizedBox(height: 16),
                        TextFormField(
                          controller: _specialPriceController,
                          keyboardType: TextInputType.number,
                          inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                          decoration: InputDecoration(
                            labelText: 'Harga Khusus di ${vm.locationName} (opsional)',
                            helperText: vm.hasActiveSession
                                ? 'Kosongkan untuk memakai harga jual normal'
                                : 'Buka sesi jualan terlebih dahulu untuk mengatur harga khusus lokasi',
                            prefixText: 'Rp ',
                            border: const OutlineInputBorder(),
                          ),
                          validator: _validateSpecialPrice,
                        ),
                        if (!vm.hasActiveSession)
                          Padding(
                            padding: const EdgeInsets.only(top: 8),
                            child: Text(
                              'Buka sesi jualan terlebih dahulu untuk mengatur harga khusus lokasi.',
                              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                                    color: colorScheme.error,
                                  ),
                            ),
                          ),
                        if (_formWarning != null)
                          Padding(
                            padding: const EdgeInsets.only(top: 8),
                            child: Text(
                              _formWarning!,
                              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                                    color: colorScheme.error,
                                    fontWeight: FontWeight.w500,
                                  ),
                            ),
                          ),
                        const SizedBox(height: 28),
                        SizedBox(
                          height: 52,
                          child: FilledButton.icon(
                            onPressed: _save,
                            icon: const Icon(Icons.save_outlined),
                            label: Text(_isEdit ? 'Simpan Perubahan' : 'Simpan Produk'),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
