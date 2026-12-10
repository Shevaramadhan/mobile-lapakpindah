import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';

import 'package:lapakpindah/core/theme/app_spacing.dart';
import 'package:lapakpindah/core/utils/format_rupiah.dart';
import 'package:lapakpindah/modules/pengeluaran/models/expense.dart';
import 'package:lapakpindah/modules/pengeluaran/models/location_fixed_cost.dart';

/// Kumpulan dialog UI untuk Modul 2 (CRUD pengeluaran, batas anggaran, biaya tetap).
Future<void> showExpenseLimitWarningDialog(
  BuildContext context, {
  required double totalExpense,
  required double limitAmount,
}) {
  return showDialog<void>(
    context: context,
    builder: (dialogContext) => AlertDialog(
      icon: const Icon(
        Icons.warning_amber_rounded,
        color: Color(0xFFB91C1C),
        size: 40,
      ),
      title: const Text('Batas pengeluaran tercapai'),
      content: Text(
        'Total pengeluaran sesi ini sudah mencapai '
        '${formatRupiah(totalExpense)}, melewati batas '
        '${formatRupiah(limitAmount)}. '
        'Pertimbangkan untuk menekan biaya berikutnya.',
      ),
      actions: [
        FilledButton(
          onPressed: () => Navigator.pop(dialogContext),
          child: const Text('Mengerti'),
        ),
      ],
    ),
  );
}

Future<Map<String, dynamic>?> showEditExpenseDialog(
  BuildContext context,
  Expense expense,
) {
  final descController = TextEditingController(text: expense.description);
  final amountController = TextEditingController(
    text: expense.amount.toStringAsFixed(0),
  );
  final formKey = GlobalKey<FormState>();
  var selectedCategory = expense.category;
  String? currentReceiptPath = expense.receiptPhotoPath;

  return showDialog<Map<String, dynamic>>(
    context: context,
    builder: (dialogContext) => StatefulBuilder(
      builder: (dialogContext, setDialogState) => AlertDialog(
        title: const Text('Ubah pengeluaran'),
        content: Form(
          key: formKey,
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                TextFormField(
                  controller: descController,
                  maxLength: 60,
                  decoration: const InputDecoration(labelText: 'Keterangan'),
                  validator: (v) => (v == null || v.trim().isEmpty)
                      ? 'Keterangan wajib diisi'
                      : null,
                ),
                const SizedBox(height: AppSpacing.sm),
                DropdownButtonFormField<ExpenseCategory>(
                  initialValue: selectedCategory,
                  isExpanded: true,
                  decoration: const InputDecoration(labelText: 'Kategori'),
                  items: ExpenseCategory.values
                      .map(
                        (c) => DropdownMenuItem(value: c, child: Text(c.label)),
                      )
                      .toList(),
                  onChanged: (c) {
                    if (c != null) setDialogState(() => selectedCategory = c);
                  },
                ),
                const SizedBox(height: AppSpacing.sm),
                TextFormField(
                  controller: amountController,
                  keyboardType: TextInputType.number,
                  inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                  decoration: const InputDecoration(
                    labelText: 'Jumlah biaya',
                    prefixText: 'Rp  ',
                  ),
                  validator: (v) {
                    final parsed = double.tryParse(
                      (v ?? '').replaceAll('.', ''),
                    );
                    if (parsed == null || parsed <= 0) {
                      return 'Jumlah harus lebih dari Rp 0';
                    }
                    return null;
                  },
                ),
                const SizedBox(height: AppSpacing.md),
                Text(
                  'Bukti nota (FR-07)',
                  style: Theme.of(dialogContext).textTheme.labelMedium,
                ),
                const SizedBox(height: 6),
                if (currentReceiptPath != null &&
                    currentReceiptPath!.isNotEmpty)
                  _ReceiptEditPreview(
                    onReplace: () async {
                      final picked = await ImagePicker().pickImage(
                        source: ImageSource.camera,
                        maxWidth: 1600,
                        maxHeight: 1600,
                        imageQuality: 80,
                      );
                      if (picked != null) {
                        setDialogState(() => currentReceiptPath = picked.path);
                      }
                    },
                    onRemove: () {
                      setDialogState(() => currentReceiptPath = null);
                    },
                  )
                else
                  OutlinedButton.icon(
                    icon: const Icon(Icons.camera_alt_outlined, size: 16),
                    label: const Text(
                      'Ambil foto nota baru',
                      style: TextStyle(fontSize: 12),
                    ),
                    onPressed: () async {
                      final picked = await ImagePicker().pickImage(
                        source: ImageSource.camera,
                        maxWidth: 1600,
                        maxHeight: 1600,
                        imageQuality: 80,
                      );
                      if (picked != null) {
                        setDialogState(() => currentReceiptPath = picked.path);
                      }
                    },
                  ),
              ],
            ),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: const Text('Batal'),
          ),
          FilledButton(
            onPressed: () {
              if (formKey.currentState?.validate() ?? false) {
                Navigator.pop(dialogContext, {
                  'description': descController.text.trim(),
                  'amount': double.parse(
                    amountController.text.replaceAll('.', ''),
                  ),
                  'category': selectedCategory,
                  'receiptPhotoPath': currentReceiptPath,
                });
              }
            },
            child: const Text('Simpan'),
          ),
        ],
      ),
    ),
  );
}

class _ReceiptEditPreview extends StatelessWidget {
  const _ReceiptEditPreview({required this.onReplace, required this.onRemove});

  final VoidCallback onReplace;
  final VoidCallback onRemove;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: const Color(0xFFF9FAFB),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: Theme.of(context).colorScheme.outlineVariant),
      ),
      child: Row(
        children: [
          const Icon(Icons.receipt_long, color: Color(0xFF2563EB), size: 18),
          const SizedBox(width: 8),
          const Expanded(
            child: Text('Foto terpasang', style: TextStyle(fontSize: 12)),
          ),
          TextButton.icon(
            icon: const Icon(Icons.camera_alt_outlined, size: 14),
            label: const Text('Ganti', style: TextStyle(fontSize: 12)),
            onPressed: onReplace,
          ),
          IconButton(
            tooltip: 'Hapus foto',
            icon: const Icon(
              Icons.delete_outline,
              size: 18,
              color: Color(0xFFB91C1C),
            ),
            onPressed: onRemove,
          ),
        ],
      ),
    );
  }
}

Future<bool?> showDeleteExpenseDialog(BuildContext context, Expense expense) {
  return showDialog<bool>(
    context: context,
    builder: (dialogContext) => AlertDialog(
      icon: const Icon(
        Icons.delete_outline,
        color: Color(0xFFB91C1C),
        size: 36,
      ),
      title: const Text('Hapus pengeluaran?'),
      content: Text(
        'Catatan "${expense.description}" sebesar '
        '${formatRupiah(expense.amount)} akan dihapus permanen.',
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(dialogContext, false),
          child: const Text('Batal'),
        ),
        FilledButton(
          style: FilledButton.styleFrom(
            backgroundColor: const Color(0xFFB91C1C),
          ),
          onPressed: () => Navigator.pop(dialogContext, true),
          child: const Text('Hapus'),
        ),
      ],
    ),
  );
}

Future<double?> showEditLimitDialog(BuildContext context, double currentLimit) {
  final controller = TextEditingController(
    text: currentLimit > 0 ? currentLimit.toStringAsFixed(0) : '',
  );
  final formKey = GlobalKey<FormState>();

  return showDialog<double>(
    context: context,
    builder: (dialogContext) => AlertDialog(
      title: const Text('Ubah batas pengeluaran'),
      content: Form(
        key: formKey,
        child: TextFormField(
          controller: controller,
          keyboardType: TextInputType.number,
          autofocus: true,
          inputFormatters: [FilteringTextInputFormatter.digitsOnly],
          decoration: const InputDecoration(
            labelText: 'Batas anggaran sesi',
            prefixText: 'Rp  ',
          ),
          validator: (value) {
            final parsed = double.tryParse((value ?? '').replaceAll('.', ''));
            if (parsed == null || parsed <= 0) {
              return 'Batas harus lebih dari Rp 0';
            }
            return null;
          },
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(dialogContext),
          child: const Text('Batal'),
        ),
        FilledButton(
          onPressed: () {
            if (formKey.currentState?.validate() ?? false) {
              Navigator.pop(
                dialogContext,
                double.parse(controller.text.replaceAll('.', '')),
              );
            }
          },
          child: const Text('Simpan'),
        ),
      ],
    ),
  );
}

Future<Map<String, dynamic>?> showAddFixedCostDialog(
  BuildContext context, {
  required List<LocationOption> locations,
  String? preferredLocationId,
}) {
  var selectedLocation = locations.firstWhere(
    (loc) => loc.id == preferredLocationId,
    orElse: () => locations.first,
  );
  final descController = TextEditingController();
  final amountController = TextEditingController();
  final formKey = GlobalKey<FormState>();

  return showDialog<Map<String, dynamic>>(
    context: context,
    builder: (dialogContext) => StatefulBuilder(
      builder: (dialogContext, setDialogState) => AlertDialog(
        title: const Text('Tambah biaya tetap'),
        content: Form(
          key: formKey,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              DropdownButtonFormField<LocationOption>(
                initialValue: selectedLocation,
                isExpanded: true,
                decoration: const InputDecoration(labelText: 'Lokasi'),
                items: locations
                    .map(
                      (loc) =>
                          DropdownMenuItem(value: loc, child: Text(loc.name)),
                    )
                    .toList(),
                onChanged: (loc) {
                  if (loc != null) {
                    setDialogState(() => selectedLocation = loc);
                  }
                },
              ),
              const SizedBox(height: AppSpacing.sm),
              TextFormField(
                controller: descController,
                maxLength: 60,
                decoration: const InputDecoration(labelText: 'Keterangan'),
                validator: (v) => (v == null || v.trim().isEmpty)
                    ? 'Keterangan wajib diisi'
                    : null,
              ),
              const SizedBox(height: AppSpacing.sm),
              TextFormField(
                controller: amountController,
                keyboardType: TextInputType.number,
                inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                decoration: const InputDecoration(
                  labelText: 'Jumlah',
                  prefixText: 'Rp  ',
                ),
                validator: (v) {
                  final parsed = double.tryParse((v ?? '').replaceAll('.', ''));
                  if (parsed == null || parsed <= 0) {
                    return 'Jumlah harus lebih dari Rp 0';
                  }
                  return null;
                },
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: const Text('Batal'),
          ),
          FilledButton(
            onPressed: () {
              if (formKey.currentState?.validate() ?? false) {
                Navigator.pop(dialogContext, {
                  'location': selectedLocation,
                  'description': descController.text.trim(),
                  'amount': double.parse(
                    amountController.text.replaceAll('.', ''),
                  ),
                });
              }
            },
            child: const Text('Simpan'),
          ),
        ],
      ),
    ),
  );
}

Future<bool?> showDeleteFixedCostDialog(
  BuildContext context,
  LocationFixedCost item,
) {
  return showDialog<bool>(
    context: context,
    builder: (dialogContext) => AlertDialog(
      title: const Text('Hapus biaya tetap?'),
      content: Text(
        '"${item.description}" akan dihapus dari biaya tetap lokasi.',
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(dialogContext, false),
          child: const Text('Batal'),
        ),
        FilledButton(
          style: FilledButton.styleFrom(
            backgroundColor: const Color(0xFFB91C1C),
          ),
          onPressed: () => Navigator.pop(dialogContext, true),
          child: const Text('Hapus'),
        ),
      ],
    ),
  );
}
