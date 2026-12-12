import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';

import 'package:lapakpindah/core/theme/app_spacing.dart';
import 'package:lapakpindah/core/utils/format_rupiah.dart';
import 'package:lapakpindah/core/utils/rupiah_input_formatter.dart';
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
    builder: (dialogContext) {
      final colorScheme = Theme.of(dialogContext).colorScheme;
      return AlertDialog(
        icon: Icon(
          Icons.warning_amber_rounded,
          color: colorScheme.error,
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
      );
    },
  );
}

Future<Map<String, dynamic>?> showEditExpenseDialog(
  BuildContext context,
  Expense expense,
) {
  return showDialog<Map<String, dynamic>>(
    context: context,
    builder: (_) => _EditExpenseDialog(expense: expense),
  );
}

Future<bool?> showDeleteExpenseDialog(BuildContext context, Expense expense) {
  return showDialog<bool>(
    context: context,
    builder: (dialogContext) {
      final colorScheme = Theme.of(dialogContext).colorScheme;
      return AlertDialog(
        icon: Icon(Icons.delete_outline, color: colorScheme.error, size: 36),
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
              backgroundColor: colorScheme.error,
              foregroundColor: colorScheme.onError,
            ),
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text('Hapus'),
          ),
        ],
      );
    },
  );
}

Future<double?> showEditLimitDialog(BuildContext context, double currentLimit) {
  return showDialog<double>(
    context: context,
    builder: (_) => _EditLimitDialog(currentLimit: currentLimit),
  );
}

Future<Map<String, dynamic>?> showAddFixedCostDialog(
  BuildContext context, {
  required List<LocationOption> locations,
  String? preferredLocationId,
}) {
  return showDialog<Map<String, dynamic>>(
    context: context,
    builder: (_) => _FixedCostDialog.add(
      locations: locations,
      preferredLocationId: preferredLocationId,
    ),
  );
}

Future<Map<String, dynamic>?> showEditFixedCostDialog(
  BuildContext context,
  LocationFixedCost item,
) {
  return showDialog<Map<String, dynamic>>(
    context: context,
    builder: (_) => _FixedCostDialog.edit(item: item),
  );
}

Future<bool?> showDeleteFixedCostDialog(
  BuildContext context,
  LocationFixedCost item,
) {
  return showDialog<bool>(
    context: context,
    builder: (dialogContext) {
      final colorScheme = Theme.of(dialogContext).colorScheme;
      return AlertDialog(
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
              backgroundColor: colorScheme.error,
              foregroundColor: colorScheme.onError,
            ),
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text('Hapus'),
          ),
        ],
      );
    },
  );
}

double? _parseRupiahAmount(String? raw) {
  final digits = (raw ?? '').replaceAll('.', '').trim();
  if (digits.isEmpty) return null;
  return double.tryParse(digits);
}

String? _validatePositiveAmount(String? value, String emptyOrZeroMessage) {
  final parsed = _parseRupiahAmount(value);
  if (parsed == null || parsed <= 0) return emptyOrZeroMessage;
  return null;
}

class _EditExpenseDialog extends StatefulWidget {
  const _EditExpenseDialog({required this.expense});

  final Expense expense;

  @override
  State<_EditExpenseDialog> createState() => _EditExpenseDialogState();
}

class _EditExpenseDialogState extends State<_EditExpenseDialog> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _descController;
  late final TextEditingController _amountController;
  late ExpenseCategory _selectedCategory;
  String? _currentReceiptPath;
  String? _cameraError;

  @override
  void initState() {
    super.initState();
    _descController = TextEditingController(text: widget.expense.description);
    _amountController = TextEditingController(
      text: RupiahInputFormatter.formatAmount(widget.expense.amount.round()),
    );
    _selectedCategory = widget.expense.category;
    _currentReceiptPath = widget.expense.receiptPhotoPath;
  }

  @override
  void dispose() {
    _descController.dispose();
    _amountController.dispose();
    super.dispose();
  }

  Future<void> _pickReceipt() async {
    try {
      final picked = await ImagePicker().pickImage(
        source: ImageSource.camera,
        maxWidth: 1600,
        maxHeight: 1600,
        imageQuality: 80,
      );
      if (!mounted) return;
      setState(() => _cameraError = null);
      if (picked != null) {
        setState(() => _currentReceiptPath = picked.path);
      }
    } catch (_) {
      if (!mounted) return;
      setState(() => _cameraError = 'Gagal membuka kamera. Coba lagi.');
    }
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Ubah pengeluaran'),
      content: Form(
        key: _formKey,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              TextFormField(
                controller: _descController,
                maxLength: 60,
                decoration: const InputDecoration(labelText: 'Keterangan'),
                validator: (v) => (v == null || v.trim().isEmpty)
                    ? 'Keterangan wajib diisi'
                    : null,
              ),
              const SizedBox(height: AppSpacing.sm),
              DropdownButtonFormField<ExpenseCategory>(
                initialValue: _selectedCategory,
                isExpanded: true,
                decoration: const InputDecoration(labelText: 'Kategori'),
                items: ExpenseCategory.values
                    .map(
                      (c) => DropdownMenuItem(value: c, child: Text(c.label)),
                    )
                    .toList(),
                onChanged: (c) {
                  if (c != null) setState(() => _selectedCategory = c);
                },
              ),
              const SizedBox(height: AppSpacing.sm),
              TextFormField(
                controller: _amountController,
                keyboardType: TextInputType.number,
                inputFormatters: const [RupiahInputFormatter()],
                decoration: const InputDecoration(
                  labelText: 'Jumlah biaya',
                  prefixText: 'Rp  ',
                ),
                validator: (v) =>
                    _validatePositiveAmount(v, 'Jumlah harus lebih dari Rp 0'),
              ),
              const SizedBox(height: AppSpacing.md),
              Text(
                'Bukti nota (FR-07)',
                style: Theme.of(context).textTheme.labelMedium,
              ),
              const SizedBox(height: 6),
              if (_currentReceiptPath != null &&
                  _currentReceiptPath!.isNotEmpty)
                _ReceiptEditPreview(
                  onReplace: _pickReceipt,
                  onRemove: () => setState(() => _currentReceiptPath = null),
                )
              else
                OutlinedButton.icon(
                  icon: const Icon(Icons.camera_alt_outlined, size: 16),
                  label: const Text(
                    'Ambil foto nota baru',
                    style: TextStyle(fontSize: 12),
                  ),
                  onPressed: _pickReceipt,
                ),
              if (_cameraError != null) ...[
                const SizedBox(height: 6),
                Text(
                  _cameraError!,
                  style: Theme.of(context).textTheme.bodySmall
                      ?.copyWith(color: Theme.of(context).colorScheme.error),
                ),
              ],
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Batal'),
        ),
        FilledButton(
          onPressed: () {
            if (_formKey.currentState?.validate() ?? false) {
              Navigator.pop(context, {
                'description': _descController.text.trim(),
                'amount': _parseRupiahAmount(_amountController.text)!,
                'category': _selectedCategory,
                'receiptPhotoPath': _currentReceiptPath,
              });
            }
          },
          child: const Text('Simpan'),
        ),
      ],
    );
  }
}

class _ReceiptEditPreview extends StatelessWidget {
  const _ReceiptEditPreview({required this.onReplace, required this.onRemove});

  final VoidCallback onReplace;
  final VoidCallback onRemove;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: colorScheme.surfaceContainerLowest,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: colorScheme.outlineVariant),
      ),
      child: Row(
        children: [
          Icon(Icons.receipt_long, color: colorScheme.primary, size: 18),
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
            icon: Icon(
              Icons.delete_outline,
              size: 18,
              color: colorScheme.error,
            ),
            onPressed: onRemove,
          ),
        ],
      ),
    );
  }
}

class _EditLimitDialog extends StatefulWidget {
  const _EditLimitDialog({required this.currentLimit});

  final double currentLimit;

  @override
  State<_EditLimitDialog> createState() => _EditLimitDialogState();
}

class _EditLimitDialogState extends State<_EditLimitDialog> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _controller;

  @override
  void initState() {
    super.initState();
    _controller = TextEditingController(
      text: widget.currentLimit > 0
          ? RupiahInputFormatter.formatAmount(widget.currentLimit.round())
          : '',
    );
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Ubah batas pengeluaran'),
      content: Form(
        key: _formKey,
        child: TextFormField(
          controller: _controller,
          keyboardType: TextInputType.number,
          autofocus: true,
          inputFormatters: const [RupiahInputFormatter()],
          decoration: const InputDecoration(
            labelText: 'Batas anggaran sesi',
            prefixText: 'Rp  ',
          ),
          validator: (v) =>
              _validatePositiveAmount(v, 'Batas harus lebih dari Rp 0'),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Batal'),
        ),
        FilledButton(
          onPressed: () {
            if (_formKey.currentState?.validate() ?? false) {
              Navigator.pop(context, _parseRupiahAmount(_controller.text)!);
            }
          },
          child: const Text('Simpan'),
        ),
      ],
    );
  }
}

class _FixedCostDialog extends StatefulWidget {
  const _FixedCostDialog.add({
    required this.locations,
    this.preferredLocationId,
  }) : initialItem = null;

  const _FixedCostDialog.edit({required LocationFixedCost item})
    : locations = const [],
      preferredLocationId = null,
      initialItem = item;

  final List<LocationOption> locations;
  final String? preferredLocationId;
  final LocationFixedCost? initialItem;

  bool get isEdit => initialItem != null;

  @override
  State<_FixedCostDialog> createState() => _FixedCostDialogState();
}

class _FixedCostDialogState extends State<_FixedCostDialog> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _descController;
  late final TextEditingController _amountController;
  LocationOption? _selectedLocation;

  @override
  void initState() {
    super.initState();
    final item = widget.initialItem;
    if (item != null) {
      _descController = TextEditingController(text: item.description);
      _amountController = TextEditingController(
        text: RupiahInputFormatter.formatAmount(item.amount.round()),
      );
    } else {
      _descController = TextEditingController();
      _amountController = TextEditingController();
      _selectedLocation = widget.locations.firstWhere(
        (loc) => loc.id == widget.preferredLocationId,
        orElse: () => widget.locations.first,
      );
    }
  }

  @override
  void dispose() {
    _descController.dispose();
    _amountController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final item = widget.initialItem;
    return AlertDialog(
      title: Text(widget.isEdit ? 'Ubah biaya tetap' : 'Tambah biaya tetap'),
      content: Form(
        key: _formKey,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (widget.isEdit)
              Padding(
                padding: const EdgeInsets.only(bottom: AppSpacing.sm),
                child: Text(
                  'Lokasi: ${item!.locationName}',
                  style: Theme.of(context).textTheme.bodySmall,
                ),
              )
            else
              DropdownButtonFormField<LocationOption>(
                initialValue: _selectedLocation,
                isExpanded: true,
                decoration: const InputDecoration(labelText: 'Lokasi'),
                items: widget.locations
                    .map(
                      (loc) =>
                          DropdownMenuItem(value: loc, child: Text(loc.name)),
                    )
                    .toList(),
                onChanged: (loc) {
                  if (loc != null) setState(() => _selectedLocation = loc);
                },
              ),
            const SizedBox(height: AppSpacing.sm),
            TextFormField(
              controller: _descController,
              maxLength: 60,
              decoration: const InputDecoration(labelText: 'Keterangan'),
              validator: (v) => (v == null || v.trim().isEmpty)
                  ? 'Keterangan wajib diisi'
                  : null,
            ),
            const SizedBox(height: AppSpacing.sm),
            TextFormField(
              controller: _amountController,
              keyboardType: TextInputType.number,
              inputFormatters: const [RupiahInputFormatter()],
              decoration: const InputDecoration(
                labelText: 'Jumlah',
                prefixText: 'Rp  ',
              ),
              validator: (v) =>
                  _validatePositiveAmount(v, 'Jumlah harus lebih dari Rp 0'),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Batal'),
        ),
        FilledButton(
          onPressed: () {
            if (_formKey.currentState?.validate() ?? false) {
              Navigator.pop(context, {
                if (!widget.isEdit) 'location': _selectedLocation,
                'description': _descController.text.trim(),
                'amount': _parseRupiahAmount(_amountController.text)!,
              });
            }
          },
          child: const Text('Simpan'),
        ),
      ],
    );
  }
}
