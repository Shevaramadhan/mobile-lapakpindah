import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:provider/provider.dart';
import 'package:lapakpindah/core/theme/app_colors.dart';
import 'package:lapakpindah/core/theme/app_spacing.dart';
import 'package:lapakpindah/core/utils/rupiah_input_formatter.dart';
import 'package:lapakpindah/core/widgets/custom_button.dart';
import 'package:lapakpindah/core/widgets/custom_text_field.dart';
import 'package:lapakpindah/core/widgets/state_views.dart';
import 'package:lapakpindah/modules/pengeluaran/models/expense.dart';
import 'package:lapakpindah/modules/pengeluaran/view_models/tambah_pengeluaran_view_model.dart';

/// Form Tambah Pengeluaran (Figma Frame 2, 7, 8, 9).
///
/// Flow: isi form → validasi → simpan (loading) → kembalikan [Expense]
/// baru sebagai result ke layar Daftar. Jika gagal: ErrorBanner ditampilkan
/// dan tombol menjadi "Coba simpan lagi".
class TambahPengeluaranScreen extends StatefulWidget {
  const TambahPengeluaranScreen({super.key, required this.sessionId});

  final String sessionId;

  @override
  State<TambahPengeluaranScreen> createState() =>
      _TambahPengeluaranScreenState();
}

class _TambahPengeluaranScreenState extends State<TambahPengeluaranScreen> {
  static const int _descriptionMaxLength = 60;

  final _formKey = GlobalKey<FormState>();
  final _descriptionController = TextEditingController();
  final _amountController = TextEditingController();

  /// true saat kedua isian sudah terisi (tombol Simpan jadi aktif, Frame 7).
  bool _canSave = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback(
      (_) => context.read<TambahPengeluaranViewModel>().clearSaveError(),
    );
  }

  @override
  void dispose() {
    _descriptionController.dispose();
    _amountController.dispose();
    super.dispose();
  }

  // ═══ [INPUT/EVENT] User mengetik keterangan ═══
  // ── Handlers isi form (sinkronkan ke ViewModel + tombol Simpan) ──

  void _onDescriptionChanged(String value) {
    final vm = context.read<TambahPengeluaranViewModel>();
    vm.setDescription(value);
    _updateCanSave(vm);
  }

  // ═══ [INPUT/EVENT] User mengetik nominal ═══
  void _onAmountChanged(String value) {
    final vm = context.read<TambahPengeluaranViewModel>();
    vm.setAmountText(value);
    _updateCanSave(vm);
  }

  // [SINKRONISASI STATE REAKTIF]
  // Mengevaluasi getter vm.canSave ke state lokal _canSave via setState().
  // Memicu build() untuk mengubah status tombol LapakPrimaryButton (disabled/enabled).
  void _updateCanSave(TambahPengeluaranViewModel vm) {
    final next = vm.canSave;
    if (next != _canSave) setState(() => _canSave = next);
  }

  // ═══ [EVENT] User tekan tombol Simpan ═══
  // ── Event: tombol Simpan ditekan ──

  Future<void> _save(TambahPengeluaranViewModel vm) async {
    FocusScope.of(context).unfocus();
    final isValid = _formKey.currentState?.validate() ?? false;
    if (!isValid) return;

    final saved = await vm.save();
    if (!mounted) return;

    if (saved != null) {
      // ═══ [NAVIGATION/RESULT] Kembali + kirim objek Expense ke layar sebelumnya ═══
      Navigator.pop(context, saved);
    }
  }

  Future<bool> _confirmDiscard() async {
    final result = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Buang pengeluaran?'),
        content: const Text(
          'Isian pengeluaran belum disimpan. Yakin ingin keluar?',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Batal'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text('Keluar'),
          ),
        ],
      ),
    );
    return result ?? false;
  }

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    return Consumer<TambahPengeluaranViewModel>(
      builder: (context, vm, _) {
        return PopScope<Expense?>(
          canPop: !vm.hasUnsavedInput && !vm.isSaving,
          onPopInvokedWithResult: (didPop, result) async {
            if (didPop || vm.isSaving) return;
            final navigator = Navigator.of(context);
            final shouldLeave = await _confirmDiscard();
            if (shouldLeave && mounted) navigator.pop();
          },
          child: Scaffold(
            appBar: AppBar(title: const Text('Tambah pengeluaran')),
            body: SafeArea(
              child: Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 600),
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.all(AppSpacing.lg),
                    child: Form(
                      key: _formKey,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          LapakTextField(
                            label: 'Keterangan pengeluaran',
                            hintText: 'Contoh: beli es batu',
                            controller: _descriptionController,
                            maxLength: _descriptionMaxLength,
                            enabled: !vm.isSaving,
                            autovalidateMode:
                                AutovalidateMode.onUserInteraction,
                            // ═══ [VALIDATION] Validator keterangan dipasang ke field ═══
                            validator: vm.validateDescription,
                            onChanged: _onDescriptionChanged,
                            onFieldSubmitted: (_) =>
                                FocusScope.of(context).nextFocus(),
                          ),
                          const SizedBox(height: AppSpacing.md),
                          Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Expanded(child: _buildCategoryDropdown(vm)),
                              const SizedBox(width: AppSpacing.md),
                              Expanded(child: _buildAmountField(vm, textTheme)),
                            ],
                          ),
                          const SizedBox(height: AppSpacing.md),
                          _buildReceiptBox(vm),
                          const SizedBox(height: AppSpacing.md),
                          _buildHintBanner(textTheme),
                          if (vm.saveError != null) ...[
                            const SizedBox(height: AppSpacing.md),
                            // ═══ [FEEDBACK] Banner error jika gagal simpan ═══
                            ErrorBanner(message: vm.saveError!),
                          ],
                          const SizedBox(height: AppSpacing.xl),
                          // onPressed bernilai null jika _canSave false (otomatis disabled abu-abu).
                          LapakPrimaryButton(
                            label: vm.isSaving
                                ? 'Menyimpan...'
                                : vm.saveError != null
                                ? 'Coba simpan lagi'
                                : 'Simpan pengeluaran',
                            isLoading: vm.isSaving,
                            onPressed: _canSave && !vm.isSaving
                                ? () => _save(vm)
                                : null,
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _buildAmountField(TambahPengeluaranViewModel vm, TextTheme textTheme) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text('Jumlah biaya', style: textTheme.labelLarge),
        const SizedBox(height: 6),
        TextFormField(
          controller: _amountController,
          enabled: !vm.isSaving,
          keyboardType: TextInputType.number,
          textInputAction: TextInputAction.done,
          onChanged: _onAmountChanged,
          autovalidateMode: AutovalidateMode.onUserInteraction,
          // ═══ [VALIDATION] Validator nominal dipasang ke field ═══
          validator: vm.validateAmount,
          inputFormatters: const [RupiahInputFormatter()],
          decoration: const InputDecoration(hintText: '0', prefixText: 'Rp  '),
        ),
      ],
    );
  }

  Widget _buildHintBanner(TextTheme textTheme) {
    final colorScheme = Theme.of(context).colorScheme;
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: AppColors.warningContainer,
        borderRadius: BorderRadius.circular(8),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(Icons.lightbulb_outline, size: 18, color: colorScheme.onSurface),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              'Foto nota membantu pencocokan biaya.',
              style: textTheme.bodySmall?.copyWith(
                color: colorScheme.onSurface,
              ),
            ),
          ),
        ],
      ),
    );
  }

  // ═══ [INPUT/EVENT + DEVICE] Ambil foto nota via Kamera (FR-07) ═══
  // ── Event: ambil foto nota (FR-07 Device Kamera) ──

  Future<void> _pickReceiptPhoto(TambahPengeluaranViewModel vm) async {
    try {
      final picked = await ImagePicker().pickImage(
        source: ImageSource.camera,
        maxWidth: 1600,
        maxHeight: 1600,
        imageQuality: 80,
      );
      if (picked == null) return; // user batal
      if (!mounted) return;
      vm.setReceiptPhotoPath(picked.path);
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Foto nota berhasil diambil')),
      );
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Gagal membuka kamera. Coba lagi.')),
      );
    }
  }

  Widget _buildReceiptBox(TambahPengeluaranViewModel vm) {
    final textTheme = Theme.of(context).textTheme;
    final colorScheme = Theme.of(context).colorScheme;
    final hasPhoto = vm.receiptPhotoPath != null;
    return GestureDetector(
      onTap: vm.isSaving ? null : () => _pickReceiptPhoto(vm),
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 16),
        decoration: BoxDecoration(
          color: colorScheme.surfaceContainerLowest,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
            color: hasPhoto ? colorScheme.primary : colorScheme.outlineVariant,
            width: 1.5,
          ),
        ),
        child: hasPhoto
            ? Column(
                children: [
                  const Icon(
                    Icons.check_circle,
                    size: 28,
                    color: AppColors.success,
                  ),
                  const SizedBox(height: 8),
                  Text('Foto nota terpasang', style: textTheme.labelLarge),
                  const SizedBox(height: 4),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      TextButton.icon(
                        icon: const Icon(Icons.camera_alt_outlined, size: 16),
                        label: const Text(
                          'Ganti foto',
                          style: TextStyle(fontSize: 12),
                        ),
                        onPressed: vm.isSaving
                            ? null
                            : () => _pickReceiptPhoto(vm),
                      ),
                      const SizedBox(width: 8),
                      TextButton.icon(
                        icon: Icon(
                          Icons.delete_outline,
                          size: 16,
                          color: colorScheme.error,
                        ),
                        label: Text(
                          'Hapus foto',
                          style: TextStyle(
                            fontSize: 12,
                            color: colorScheme.error,
                          ),
                        ),
                        onPressed: vm.isSaving
                            ? null
                            : () => vm.setReceiptPhotoPath(null),
                      ),
                    ],
                  ),
                ],
              )
            : Column(
                children: [
                  Icon(
                    Icons.camera_alt_outlined,
                    size: 28,
                    color: colorScheme.onSurfaceVariant,
                  ),
                  const SizedBox(height: 8),
                  Text('Bukti nota (opsional)', style: textTheme.labelLarge),
                  const SizedBox(height: 2),
                  Text(
                    'Tekan untuk mengambil foto',
                    style: textTheme.bodySmall,
                  ),
                ],
              ),
      ),
    );
  }

  Widget _buildCategoryDropdown(TambahPengeluaranViewModel vm) {
    final textTheme = Theme.of(context).textTheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text('Kategori pengeluaran', style: textTheme.labelLarge),
        const SizedBox(height: 6),
        DropdownButtonFormField<ExpenseCategory>(
          initialValue: vm.category,
          isExpanded: true,
          decoration: const InputDecoration(border: OutlineInputBorder()),
          items: ExpenseCategory.values.map((cat) {
            return DropdownMenuItem(
              value: cat,
              child: Text(cat.label, overflow: TextOverflow.ellipsis),
            );
          }).toList(),
          onChanged: vm.isSaving
              ? null
              : (cat) {
                  if (cat != null) vm.setCategory(cat);
                },
        ),
      ],
    );
  }
}
