import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/utils/rupiah_input_formatter.dart';
import '../../../core/utils/validators.dart';
import '../../../core/utils/view_status.dart';
import '../../../core/widgets/custom_button.dart';
import '../../../core/widgets/state_views.dart';
import '../../../routes/app_routes.dart';
import '../models/profit_target.dart';
import '../view_models/profit_target_view_model.dart';
import 'widgets/evaluation_widgets.dart';

/// FR-18: input -> validasi -> simpan -> feedback -> halaman hasil.
///
/// Target berlaku per sesi untuk lokasi yang dipilih. Seluruh warna dan
/// tipografi membaca `Theme.of(context)` (Material 3 Design System).
class ProfitTargetFormScreen extends StatefulWidget {
  const ProfitTargetFormScreen({super.key});

  @override
  State<ProfitTargetFormScreen> createState() => _ProfitTargetFormScreenState();
}

class _ProfitTargetFormScreenState extends State<ProfitTargetFormScreen> {
  static const _quickAmounts = {
    500000: '500rb',
    1000000: '1jt',
    2000000: '2jt',
    5000000: '5jt',
  };

  // State lokal untuk Form, teks, dialog kembali, dan feedback singkat.
  final _formKey = GlobalKey<FormState>();
  final _amount = TextEditingController();
  bool _started = false;
  bool _leaving = false;
  bool _attempted = false;
  bool _showSuccess = false;
  String? _initialLocation;
  ProfitTarget? _savedDuringVisit;

  @override
  void initState() {
    super.initState();
    // Setiap ketikan di controller menjadi event perubahan state ViewModel.
    _amount.addListener(() {
      if (mounted) {
        context.read<ProfitTargetViewModel>().changeAmount(_amount.text);
      }
    });
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_started) return;
    _started = true;
    // Saat mengubah target, Evaluasi mengirim ID lokasi lewat route.
    final args = ModalRoute.of(context)?.settings.arguments;
    _initialLocation = args is String ? args : null;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _load(_initialLocation);
    });
  }

  /// Isi form dari repository; target lama ditampilkan saat mode ubah.
  Future<void> _load(String? location) async {
    final vm = context.read<ProfitTargetViewModel>();
    await vm.begin(location);
    if (!mounted) return;
    _amount.text = vm.amountText;
    setState(() {
      _attempted = false;
      _showSuccess = false;
    });
  }

  /// Cegah perubahan yang belum disimpan hilang tanpa konfirmasi.
  Future<void> _leave() async {
    final vm = context.read<ProfitTargetViewModel>();
    if (vm.isSaving || _leaving) return;
    _leaving = true;
    if (vm.dirty) {
      final discard = await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: const Text('Batalkan perubahan?'),
          content: const Text('Perubahan target belum disimpan.'),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Lanjut mengisi'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: const Text('Buang perubahan'),
            ),
          ],
        ),
      );
      if (!mounted) return;
      if (discard != true) {
        _leaving = false;
        return;
      }
    }
    if (mounted) Navigator.pop(context, _savedDuringVisit);
  }

  /// Event tombol Simpan: validasi -> simpan -> hasil -> Evaluasi.
  Future<void> _submit() async {
    final vm = context.read<ProfitTargetViewModel>();
    if (vm.isSaving) return;
    setState(() => _attempted = true);
    // Validator Flutter mengembalikan null jika semua field valid.
    if (!(_formKey.currentState?.validate() ?? false)) return;
    FocusScope.of(context).unfocus();
    final saved = await vm.save();
    if (!mounted || saved == null) return;
    _savedDuringVisit = saved.target;
    setState(() => _showSuccess = true);
    await Future.delayed(const Duration(milliseconds: 650));
    if (!mounted) return;
    // Data SavedTarget dikirim ke layar hasil; aksi dari layar itu dikembalikan.
    final action = await Navigator.pushNamed<TargetResultAction>(
      context,
      AppRoutes.targetResult,
      arguments: saved,
    );
    if (!mounted) return;
    if (action == TargetResultAction.another) {
      _formKey.currentState?.reset();
      await _load(null);
    } else {
      Navigator.pop(context, saved.target);
    }
  }

  @override
  void dispose() {
    // Controller dilepas bersama layar agar listener tidak tertinggal.
    _amount.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final vm = context.watch<ProfitTargetViewModel>();
    final colorScheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;
    final amountInvalid =
        _attempted && Validators.profitTarget(vm.amountText) != null;
    final labelColor = amountInvalid
        ? colorScheme.error
        : colorScheme.onSurface;

    return PopScope<ProfitTarget>(
      canPop: !vm.isSaving && !vm.dirty,
      onPopInvokedWithResult: (didPop, result) {
        if (!didPop) _leave();
      },
      child: Scaffold(
        appBar: AppBar(
          title: const Text('Kelola Target Laba'),
          leading: IconButton(
            tooltip: 'Kembali',
            onPressed: vm.isSaving ? null : _leave,
            icon: const EvaluationAsset('form_back'),
          ),
        ),
        body: SafeArea(
          child: Align(
            alignment: Alignment.topCenter,
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 600),
              child: switch (vm.status) {
                ViewStatus.loading => const LoadingView(
                  message: 'Memuat lokasi dan target...',
                ),
                ViewStatus.error => ErrorView(
                  message: 'Form gagal dimuat.',
                  onRetry: () => _load(_initialLocation),
                ),
                ViewStatus.success =>
                  vm.locations.isEmpty
                      ? _buildEmptyLocations()
                      : SingleChildScrollView(
                          padding: const EdgeInsets.fromLTRB(
                            AppSpacing.lg,
                            AppSpacing.md,
                            AppSpacing.lg,
                            AppSpacing.lg,
                          ),
                          child: Form(
                            key: _formKey,
                            autovalidateMode:
                                AutovalidateMode.onUserInteraction,
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                Text(
                                  'Pilih Lokasi',
                                  style: textTheme.labelLarge,
                                ),
                                const SizedBox(height: 6),
                                _buildLocationSelector(vm),
                                const SizedBox(height: 14),
                                Row(
                                  children: [
                                    Expanded(
                                      child: Text(
                                        'Nominal Target per Sesi',
                                        style: textTheme.labelLarge?.copyWith(
                                          color: labelColor,
                                        ),
                                      ),
                                    ),
                                    Text(
                                      amountInvalid
                                          ? 'Wajib valid'
                                          : 'IDR (Rupiah)',
                                      style: textTheme.labelSmall?.copyWith(
                                        color: amountInvalid
                                            ? colorScheme.error
                                            : colorScheme.onSurfaceVariant,
                                      ),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 5),
                                _buildAmountField(vm, amountInvalid),
                                const SizedBox(height: AppSpacing.lg),
                                Text(
                                  'PILIHAN CEPAT NOMINAL',
                                  style: textTheme.labelSmall?.copyWith(
                                    letterSpacing: 0.25,
                                  ),
                                ),
                                const SizedBox(height: 6),
                                _buildQuickAmountChips(vm),
                                const SizedBox(height: 14),
                                Text(
                                  'Berlaku untuk',
                                  style: textTheme.labelLarge,
                                ),
                                const SizedBox(height: 6),
                                _buildPeriodBadge(context),
                                if (amountInvalid) ...[
                                  const SizedBox(height: AppSpacing.lg),
                                  _buildMinAmountHint(context),
                                ],
                                if (vm.saveError != null) ...[
                                  const SizedBox(height: AppSpacing.lg),
                                  ErrorBanner(message: vm.saveError!),
                                ],
                                if (_showSuccess) ...[
                                  const SizedBox(height: AppSpacing.lg),
                                  _buildSuccessBanner(context),
                                ],
                              ],
                            ),
                          ),
                        ),
              },
            ),
          ),
        ),
        bottomNavigationBar:
            vm.status == ViewStatus.success && vm.locations.isNotEmpty
            ? SafeArea(
                top: false,
                child: Container(
                  color: colorScheme.surface,
                  padding: const EdgeInsets.fromLTRB(
                    AppSpacing.lg,
                    AppSpacing.sm,
                    AppSpacing.lg,
                    AppSpacing.lg,
                  ),
                  child: Center(
                    heightFactor: 1,
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 600),
                      child: LapakPrimaryButton(
                        label: vm.isSaving ? 'Menyimpan...' : 'Simpan Target',
                        iconWidget: const EvaluationAsset('form_save'),
                        isLoading: vm.isSaving,
                        onPressed: _submit,
                      ),
                    ),
                  ),
                ),
              )
            : null,
      ),
    );
  }

  /// Dropdown lokasi jualan menggunakan [PopupMenuButton] dengan validasi [FormField].
  Widget _buildLocationSelector(ProfitTargetViewModel vm) {
    final colorScheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;

    return FormField<String>(
      key: ValueKey(vm.locationId),
      initialValue: vm.locationId,
      validator: (id) => id == null ? 'Pilih lokasi terlebih dahulu' : null,
      builder: (field) => LayoutBuilder(
        builder: (context, constraints) => Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            PopupMenuButton<String>(
              enabled: !vm.isSaving,
              tooltip: 'Pilih lokasi jualan',
              position: PopupMenuPosition.under,
              offset: const Offset(0, 4),
              color: colorScheme.surface,
              elevation: 4,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(
                  AppSpacing.borderRadiusCard,
                ),
                side: BorderSide(color: colorScheme.outlineVariant),
              ),
              constraints: BoxConstraints(
                minWidth: constraints.maxWidth,
                maxWidth: constraints.maxWidth,
                maxHeight: 240,
              ),
              onSelected: (id) {
                field.didChange(id);
                vm.selectLocation(id);
                _amount.text = vm.amountText;
              },
              itemBuilder: (_) => [
                for (final location in vm.locations)
                  PopupMenuItem<String>(
                    value: location.id,
                    height: 42,
                    child: Row(
                      children: [
                        const EvaluationAsset('form_imgcontainer'),
                        const SizedBox(width: AppSpacing.sm),
                        Expanded(
                          child: Text(
                            location.name,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: textTheme.bodyMedium?.copyWith(
                              fontWeight: FontWeight.w600,
                              color: colorScheme.onSurface,
                            ),
                          ),
                        ),
                        if (field.value == location.id)
                          Icon(
                            Icons.check,
                            size: 16,
                            color: colorScheme.onPrimaryContainer,
                          ),
                      ],
                    ),
                  ),
              ],
              child: Container(
                height: 48,
                padding: const EdgeInsets.symmetric(horizontal: 13),
                decoration: BoxDecoration(
                  color: colorScheme.surface,
                  borderRadius: BorderRadius.circular(
                    AppSpacing.borderRadiusCard,
                  ),
                  border: Border.all(
                    color: field.hasError
                        ? colorScheme.error
                        : colorScheme.outlineVariant,
                  ),
                ),
                child: Row(
                  children: [
                    const EvaluationAsset('form_imgcontainer'),
                    const SizedBox(width: AppSpacing.sm),
                    Expanded(
                      child: Text(
                        vm.locations
                                .where((location) => location.id == field.value)
                                .firstOrNull
                                ?.name ??
                            'Pilih lokasi jualan',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: textTheme.bodyMedium?.copyWith(
                          fontWeight: FontWeight.w600,
                          color: field.value == null
                              ? colorScheme.onSurfaceVariant
                              : colorScheme.onSurface,
                        ),
                      ),
                    ),
                    const EvaluationAsset('form_chevron'),
                  ],
                ),
              ),
            ),
            if (field.hasError) ...[
              const SizedBox(height: 6),
              Padding(
                padding: const EdgeInsets.only(left: AppSpacing.md),
                child: Text(
                  field.errorText!,
                  style: textTheme.bodySmall?.copyWith(
                    color: colorScheme.error,
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  /// Input nominal rupiah dengan [RupiahInputFormatter] dan validasi minimal.
  Widget _buildAmountField(ProfitTargetViewModel vm, bool amountInvalid) {
    final colorScheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;

    return TextFormField(
      controller: _amount,
      keyboardType: TextInputType.number,
      inputFormatters: const [RupiahInputFormatter()],
      textInputAction: TextInputAction.done,
      enabled: !vm.isSaving,
      style: textTheme.bodyLarge?.copyWith(fontWeight: FontWeight.w700),
      decoration: InputDecoration(
        hintText: 'Minimal 100.000',
        prefixText: 'Rp ',
        filled: true,
        fillColor: amountInvalid
            ? colorScheme.errorContainer.withValues(alpha: 0.2)
            : colorScheme.surface,
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 14,
          vertical: 14,
        ),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(AppSpacing.borderRadiusCard),
        ),
        suffixIcon: _showSuccess
            ? const Icon(Icons.check_circle, color: AppColors.success, size: 20)
            : null,
      ),
      validator: Validators.profitTarget,
      onFieldSubmitted: (_) => _submit(),
    );
  }

  /// Pilihan cepat nominal memakai [ChoiceChip] agar selaras dengan Material 3.
  Widget _buildQuickAmountChips(ProfitTargetViewModel vm) {
    final textTheme = Theme.of(context).textTheme;

    return Row(
      children: [
        for (final entry in _quickAmounts.entries) ...[
          if (entry.key != 500000) const SizedBox(width: AppSpacing.xs),
          Expanded(
            child: SizedBox(
              height: 44,
              child: ChoiceChip(
                label: Center(
                  child: Text(entry.value, style: textTheme.labelLarge),
                ),
                selected: Validators.parseRupiah(vm.amountText) == entry.key,
                showCheckmark: false,
                labelPadding: EdgeInsets.zero,
                padding: EdgeInsets.zero,
                onSelected: vm.isSaving
                    ? null
                    : (_) {
                        _amount.text = RupiahInputFormatter.formatAmount(
                          entry.key,
                        );
                      },
              ),
            ),
          ),
        ],
      ],
    );
  }

  Widget _buildPeriodBadge(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;

    return Container(
      height: 48,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: colorScheme.surfaceContainer,
        border: Border.all(color: colorScheme.outlineVariant),
        borderRadius: BorderRadius.circular(AppSpacing.borderRadiusCard),
      ),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 8),
        decoration: BoxDecoration(
          color: colorScheme.onPrimaryContainer,
          borderRadius: BorderRadius.circular(AppSpacing.borderRadius),
        ),
        child: Text(
          'Setiap sesi jualan',
          style: textTheme.labelLarge?.copyWith(
            fontWeight: FontWeight.w700,
            color: colorScheme.onPrimary,
          ),
        ),
      ),
    );
  }

  Widget _buildMinAmountHint(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;

    return Container(
      padding: const EdgeInsets.all(AppSpacing.md),
      decoration: BoxDecoration(
        color: colorScheme.surfaceContainer,
        border: Border.all(color: colorScheme.outlineVariant),
        borderRadius: BorderRadius.circular(AppSpacing.borderRadiusCard),
      ),
      child: Row(
        children: [
          Icon(
            Icons.info_outline,
            size: 16,
            color: colorScheme.onSurfaceVariant,
          ),
          const SizedBox(width: AppSpacing.sm),
          Expanded(
            child: Text(
              'Target minimal Rp 100.000 untuk setiap sesi jualan.',
              style: textTheme.bodySmall?.copyWith(
                color: colorScheme.onSurface,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSuccessBanner(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppColors.success,
        borderRadius: BorderRadius.circular(AppSpacing.borderRadiusCard),
      ),
      child: Row(
        children: [
          Icon(Icons.check_circle, color: colorScheme.onPrimary, size: 22),
          const SizedBox(width: AppSpacing.sm),
          Expanded(
            child: Text(
              'Target berhasil disimpan!',
              style: textTheme.labelLarge?.copyWith(
                fontWeight: FontWeight.w700,
                color: colorScheme.onPrimary,
              ),
            ),
          ),
          Text(
            'Baru saja',
            style: textTheme.labelMedium?.copyWith(
              color: colorScheme.onPrimary,
            ),
          ),
        ],
      ),
    );
  }

  /// Feedback saat belum ada lokasi, plus jalan ke form tambah lokasi.
  Widget _buildEmptyLocations() => Column(
    mainAxisAlignment: MainAxisAlignment.center,
    children: [
      const EmptyView(
        message: 'Belum ada lokasi. Tambahkan lokasi jualan sebelum mengatur target.',
        icon: Icons.location_off_outlined,
      ),
      FilledButton.icon(
        onPressed: () async {
          await Navigator.pushNamed(context, AppRoutes.locationForm);
          if (mounted) await _load(null);
        },
        icon: const Icon(Icons.add_location_alt_outlined),
        label: const Text('Tambah Lokasi'),
      ),
    ],
  );
}
