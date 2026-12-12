import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/utils/rupiah_input_formatter.dart';
import '../../../core/utils/validators.dart';
import '../../../core/utils/view_status.dart';
import '../../../core/widgets/custom_button.dart';
import '../../../core/widgets/skeleton_widgets.dart';
import '../../../core/widgets/state_views.dart';
import '../../../routes/app_routes.dart';
import '../models/profit_target.dart';
import '../view_models/profit_target_view_model.dart';
import 'widgets/evaluation_widgets.dart';
import 'widgets/profit_target_form_widgets.dart';

/// FR-18: input -> validasi -> simpan -> feedback -> halaman hasil.
///
/// Layar ini berfokus pada siklus hidup form, validasi, dan navigasi;
/// potongan komponen visual dipisahkan ke `profit_target_form_widgets.dart` (KISS).
class ProfitTargetFormScreen extends StatefulWidget {
  const ProfitTargetFormScreen({super.key});

  @override
  State<ProfitTargetFormScreen> createState() => _ProfitTargetFormScreenState();
}

class _ProfitTargetFormScreenState extends State<ProfitTargetFormScreen> {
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
    if (!(_formKey.currentState?.validate() ?? false)) return;
    FocusScope.of(context).unfocus();
    final saved = await vm.save();
    if (!mounted || saved == null) return;
    _savedDuringVisit = saved.target;
    setState(() => _showSuccess = true);
    await Future.delayed(const Duration(milliseconds: 650));
    if (!mounted) return;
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

  Future<void> _openAddLocation() async {
    await Navigator.pushNamed(context, AppRoutes.locationForm);
    if (mounted) await _load(null);
  }

  @override
  void dispose() {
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
                ViewStatus.loading => const FormSkeletonView(
                  message: 'Memuat lokasi dan target...',
                ),
                ViewStatus.error => ErrorView(
                  message: 'Form gagal dimuat.',
                  onRetry: () => _load(_initialLocation),
                ),
                ViewStatus.success =>
                  vm.locations.isEmpty
                      ? EmptyLocationsTargetView(
                          onAddLocation: _openAddLocation,
                        )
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
                                LocationTargetSelector(
                                  locations: vm.locations,
                                  selectedLocationId: vm.locationId,
                                  enabled: !vm.isSaving,
                                  onSelected: (id) {
                                    vm.selectLocation(id);
                                    _amount.text = vm.amountText;
                                  },
                                ),
                                const SizedBox(height: 14),
                                Row(
                                  children: [
                                    Expanded(
                                      child: Text(
                                        'Nominal Target per Sesi',
                                        style: textTheme.labelLarge?.copyWith(
                                          color: amountInvalid
                                              ? colorScheme.error
                                              : colorScheme.onSurface,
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
                                QuickAmountChips(
                                  currentAmountText: vm.amountText,
                                  enabled: !vm.isSaving,
                                  onSelectAmount: (amount) {
                                    _amount.text =
                                        RupiahInputFormatter.formatAmount(
                                          amount,
                                        );
                                  },
                                ),
                                const SizedBox(height: 14),
                                Text(
                                  'Berlaku untuk',
                                  style: textTheme.labelLarge,
                                ),
                                const SizedBox(height: 6),
                                const TargetPeriodBadge(),
                                if (amountInvalid) ...[
                                  const SizedBox(height: AppSpacing.lg),
                                  const TargetMinAmountHint(),
                                ],
                                if (vm.saveError != null) ...[
                                  const SizedBox(height: AppSpacing.lg),
                                  ErrorBanner(message: vm.saveError!),
                                ],
                                if (_showSuccess) ...[
                                  const SizedBox(height: AppSpacing.lg),
                                  const TargetSuccessBanner(),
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
}
