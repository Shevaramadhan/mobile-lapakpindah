import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:lapakpindah/core/services/location_service.dart';
import 'package:lapakpindah/core/theme/app_spacing.dart';
import 'package:lapakpindah/core/utils/validators.dart';
import 'package:lapakpindah/core/widgets/custom_button.dart';
import 'package:lapakpindah/core/widgets/custom_text_field.dart';
import 'package:lapakpindah/core/widgets/state_views.dart';
import 'package:lapakpindah/modules/sesi_lokasi/models/location.dart';
import 'package:lapakpindah/modules/sesi_lokasi/view_models/location_view_model.dart';
import 'package:lapakpindah/modules/sesi_lokasi/views/widgets/coordinate_section.dart';

class LocationFormScreen extends StatefulWidget {
  const LocationFormScreen({super.key, this.location});

  final Location? location;

  @override
  State<LocationFormScreen> createState() => _LocationFormScreenState();
}

class _LocationFormScreenState extends State<LocationFormScreen> {

  static const int _nameMinLength = 3;
  static const int _nameMaxLength = 50;
  static const int _noteMaxLength = 100;

  final _formKey = GlobalKey<FormState>();
  final _nameController = TextEditingController();
  final _noteController = TextEditingController();

  Location? _editing;
  bool _initialized = false;
  bool _askingToLeave = false;

  bool get _isEdit => _editing != null;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_initialized) return;
    _initialized = true;

    final args = ModalRoute.of(context)?.settings.arguments;
    _editing = widget.location ?? (args is Location ? args : null);
    final editing = _editing;
    if (editing != null) {
      _nameController.text = editing.name;
      _noteController.text = editing.note ?? '';
    }

    _nameController.addListener(_onInputChanged);
    _noteController.addListener(_onInputChanged);

    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        context.read<LocationViewModel>().resetForm(editing: _editing);
      }
    });
  }

  void _onInputChanged() => setState(() {});

  @override
  void dispose() {

    _nameController.removeListener(_onInputChanged);
    _noteController.removeListener(_onInputChanged);
    _nameController.dispose();
    _noteController.dispose();
    super.dispose();
  }

  bool _isDirty(LocationViewModel vm) {
    final editing = _editing;
    return _nameController.text.trim() != (editing?.name ?? '') ||
        _noteController.text.trim() != (editing?.note ?? '') ||
        vm.pickedCoordinates?.latitude != editing?.latitude ||
        vm.pickedCoordinates?.longitude != editing?.longitude;
  }

  Future<void> _confirmLeave() async {
    final vm = context.read<LocationViewModel>();

    if (vm.isSaving || _askingToLeave) return;
    _askingToLeave = true;

    final discard = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Buang perubahan?'),
        content: Text(
          _isEdit
              ? 'Perubahan lokasi belum disimpan.'
              : 'Lokasi baru belum disimpan.',
        ),

        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Lanjut mengisi'),
          ),
          TextButton(
            style: TextButton.styleFrom(
              foregroundColor: Theme.of(dialogContext).colorScheme.error,
            ),
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text('Buang'),
          ),
        ],
      ),
    );

    _askingToLeave = false;
    if (!mounted || discard != true) return;
    Navigator.pop(context);
  }

  String? _validateName(String? value) {
    const field = 'Nama tempat';

    final minError = Validators.minLength(
      value,
      _nameMinLength,
      fieldName: field,
    );
    if (minError != null) return minError;

    final maxError = Validators.maxLength(
      value,
      _nameMaxLength,
      fieldName: field,
    );
    if (maxError != null) return maxError;

    if (context.read<LocationViewModel>().isNameTaken(
      value!,
      exceptId: _editing?.id,
    )) {
      return 'Nama tempat sudah dipakai lokasi lain';
    }
    return null;
  }

  Future<void> _takeLocation() async {
    final vm = context.read<LocationViewModel>();
    final success = await vm.takeCurrentLocation();

    if (!mounted) return;
    final messenger = ScaffoldMessenger.of(context)..hideCurrentSnackBar();

    if (success) {
      messenger.showSnackBar(
        const SnackBar(content: Text('Koordinat lokasi berhasil diambil')),
      );
      return;
    }

    final error = vm.locationError;
    if (error == null) return;
    messenger.showSnackBar(
      SnackBar(
        content: Text(error.message),
        action: switch (error.code) {

          LocationErrorCode.serviceDisabled => SnackBarAction(
            label: 'Pengaturan',
            onPressed: vm.openLocationSettings,
          ),

          LocationErrorCode.permissionDeniedForever => SnackBarAction(
            label: 'Buka Pengaturan',
            onPressed: vm.openAppSettings,
          ),

          LocationErrorCode.timeout || LocationErrorCode.unknown =>
            SnackBarAction(label: 'Coba lagi', onPressed: _takeLocation),

          LocationErrorCode.permissionDenied => null,
        },
      ),
    );
  }

  Future<void> _save() async {
    FocusScope.of(context).unfocus();

    final isValid = _formKey.currentState!.validate();
    if (!isValid) return;

    final vm = context.read<LocationViewModel>();
    final editing = _editing;
    final saved = editing == null
        ? await vm.addLocation(_nameController.text, _noteController.text)
        : await vm.updateLocation(
            editing,
            _nameController.text,
            _noteController.text,
          );

    if (!mounted) return;

    if (saved != null) {
      Navigator.pop(context, saved);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Consumer<LocationViewModel>(
      builder: (context, vm, _) {

        return PopScope<Location>(
          canPop: !vm.isSaving && !_isDirty(vm),
          onPopInvokedWithResult: (didPop, result) {
            if (!didPop) _confirmLeave();
          },
          child: Scaffold(

            appBar: AppBar(
              title: Text(_isEdit ? 'Ubah Lokasi' : 'Tambah Lokasi'),
            ),
            body: SingleChildScrollView(
              padding: const EdgeInsets.all(AppSpacing.lg),
              child: Form(
                key: _formKey,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [

                    if (vm.saveError != null) ...[
                      ErrorBanner(message: vm.saveError!),
                      const SizedBox(height: AppSpacing.lg),
                    ],

                    LapakTextField(
                      label: 'Nama tempat',
                      hintText: 'Contoh: CFD Jam Gadang',
                      controller: _nameController,
                      enabled: !vm.isSaving,
                      textInputAction: TextInputAction.next,
                      autovalidateMode: AutovalidateMode.onUserInteraction,
                      validator: _validateName,
                    ),
                    const SizedBox(height: AppSpacing.lg),

                    LapakTextField(
                      label: 'Catatan (opsional)',
                      hintText: 'Contoh: Dekat pintu masuk, ramai pagi',
                      controller: _noteController,
                      enabled: !vm.isSaving,
                      maxLines: 3,
                      keyboardType: TextInputType.multiline,
                      autovalidateMode: AutovalidateMode.onUserInteraction,
                      validator: (value) => Validators.maxLength(
                        value,
                        _noteMaxLength,
                        fieldName: 'Catatan',
                      ),
                    ),
                    const SizedBox(height: AppSpacing.lg),

                    CoordinateSection(
                      latitude: vm.pickedCoordinates?.latitude,
                      longitude: vm.pickedCoordinates?.longitude,
                      isLocating: vm.isLocating,
                      onTakeLocation: vm.isSaving ? null : _takeLocation,
                    ),
                  ],
                ),
              ),
            ),

            bottomNavigationBar: Container(
              decoration: BoxDecoration(
                color: Theme.of(context).colorScheme.surface,
                border: Border(
                  top: BorderSide(
                    color: Theme.of(context).colorScheme.outlineVariant,
                  ),
                ),
              ),
              padding: const EdgeInsets.fromLTRB(
                AppSpacing.lg,
                AppSpacing.md,
                AppSpacing.lg,
                AppSpacing.lg,
              ),
              child: SafeArea(
                top: false,
                child: LapakPrimaryButton(
                  label: _isEdit ? 'Simpan perubahan' : 'Simpan lokasi',
                  isLoading: vm.isSaving,

                  onPressed: vm.isLocating ? null : _save,
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}
