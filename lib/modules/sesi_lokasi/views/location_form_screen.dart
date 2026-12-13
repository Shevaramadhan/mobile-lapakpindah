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

/// Layar Form Tambah / Ubah Lokasi (Figma M1·2, FR-01) dengan koordinat GPS
/// (FR-02).
///
/// - Tambah: `Navigator.pushNamed(context, AppRoutes.locationForm)`.
/// - Ubah: kirim lokasinya lewat `arguments`, isian terisi data lama.
///
/// Workflow: isi form → validasi → simpan (loading) →
/// berhasil: kembali sambil membawa lokasi yang disimpan (result) /
/// gagal: pesan error, tetap di form.
/// Kembali saat isian sudah diubah → dialog konfirmasi (PopScope).
class LocationFormScreen extends StatefulWidget {
  const LocationFormScreen({super.key, this.location});

  /// Lokasi yang diubah. null = mode Tambah (atau dikirim lewat `arguments`).
  final Location? location;

  @override
  State<LocationFormScreen> createState() => _LocationFormScreenState();
}

class _LocationFormScreenState extends State<LocationFormScreen> {
  // ── Aturan isian ──
  static const int _nameMinLength = 3;
  static const int _nameMaxLength = 50;
  static const int _noteMaxLength = 100;

  // ── State form (M4: Form + GlobalKey + TextEditingController) ──
  final _formKey = GlobalKey<FormState>();
  final _nameController = TextEditingController();
  final _noteController = TextEditingController();

  /// Lokasi yang sedang diubah; null = mode Tambah.
  Location? _editing;
  bool _initialized = false;
  bool _askingToLeave = false; // cegah dialog keluar muncul dua kali

  bool get _isEdit => _editing != null;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_initialized) return;
    _initialized = true;

    // Mode Ubah: lokasi dari konstruktor atau dari `arguments` route.
    // (ModalRoute dibaca di sini, bukan di initState, karena butuh context.)
    final args = ModalRoute.of(context)?.settings.arguments;
    _editing = widget.location ?? (args is Location ? args : null);
    final editing = _editing;
    if (editing != null) {
      _nameController.text = editing.name;
      _noteController.text = editing.note ?? '';
    }
    // Setiap ketikan menggambar ulang layar, agar PopScope tahu form berubah.
    _nameController.addListener(_onInputChanged);
    _noteController.addListener(_onInputChanged);

    // Siapkan state form di ViewModel (koordinat lama / kosong, pesan gagal
    // dihapus). Setelah frame pertama, karena notifyListeners tidak boleh
    // dipanggil saat build.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        context.read<LocationViewModel>().resetForm(editing: _editing);
      }
    });
  }

  void _onInputChanged() => setState(() {});

  @override
  void dispose() {
    // Controller wajib dibuang saat layar ditutup agar tidak memory leak
    _nameController.removeListener(_onInputChanged);
    _noteController.removeListener(_onInputChanged);
    _nameController.dispose();
    _noteController.dispose();
    super.dispose();
  }

  // ── Isian sudah diubah? (dibandingkan isian awal) ──
  // Tambah: awalnya kosong. Ubah: awalnya data lokasi lama.
  bool _isDirty(LocationViewModel vm) {
    final editing = _editing;
    return _nameController.text.trim() != (editing?.name ?? '') ||
        _noteController.text.trim() != (editing?.note ?? '') ||
        vm.pickedCoordinates?.latitude != editing?.latitude ||
        vm.pickedCoordinates?.longitude != editing?.longitude;
  }

  // ── Event: tombol Back saat isian sudah diubah ──
  Future<void> _confirmLeave() async {
    final vm = context.read<LocationViewModel>();
    // Saat menyimpan, tombol Back diabaikan agar simpan tidak terputus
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
        // Gaya tombol sama dengan dialog "Hapus lokasi?" agar muat satu baris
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
    Navigator.pop(context); // keluar tanpa menyimpan (result = null)
  }

  // ── Validasi nama tempat ──
  // Satu aturan satu langkah; berhenti di aturan pertama yang dilanggar.
  // return null = valid, return 'pesan' = tidak valid (pesan tampil di bawah isian).
  String? _validateName(String? value) {
    const field = 'Nama tempat';

    // Aturan 1: wajib diisi & minimal 3 karakter
    final minError = Validators.minLength(
      value,
      _nameMinLength,
      fieldName: field,
    );
    if (minError != null) return minError;

    // Aturan 2: maksimal 50 karakter
    final maxError = Validators.maxLength(
      value,
      _nameMaxLength,
      fieldName: field,
    );
    if (maxError != null) return maxError;

    // Aturan 3: belum dipakai lokasi lain
    // (saat Ubah, nama lokasi ini sendiri boleh tetap dipakai)
    if (context.read<LocationViewModel>().isNameTaken(
      value!,
      exceptId: _editing?.id,
    )) {
      return 'Nama tempat sudah dipakai lokasi lain';
    }
    return null;
  }

  // ── Event: tombol "Ambil lokasi saat ini" (FR-02) ──
  Future<void> _takeLocation() async {
    final vm = context.read<LocationViewModel>();
    final success = await vm.takeCurrentLocation();

    // Setelah await, pastikan layar masih ada sebelum memakai context
    if (!mounted) return;
    final messenger = ScaffoldMessenger.of(context)..hideCurrentSnackBar();

    if (success) {
      messenger.showSnackBar(
        const SnackBar(content: Text('Koordinat lokasi berhasil diambil')),
      );
      return;
    }

    // Gagal: pesan dari LocationService + tindakan sesuai penyebabnya
    final error = vm.locationError;
    if (error == null) return;
    messenger.showSnackBar(
      SnackBar(
        content: Text(error.message),
        action: switch (error.code) {
          // GPS mati → buka pengaturan lokasi perangkat
          LocationErrorCode.serviceDisabled => SnackBarAction(
            label: 'Pengaturan',
            onPressed: vm.openLocationSettings,
          ),
          // Ditolak permanen → izin hanya bisa diubah dari pengaturan aplikasi
          LocationErrorCode.permissionDeniedForever => SnackBarAction(
            label: 'Buka Pengaturan',
            onPressed: vm.openAppSettings,
          ),
          // Waktu habis / gagal lain → tawarkan coba lagi
          LocationErrorCode.timeout || LocationErrorCode.unknown =>
            SnackBarAction(label: 'Coba lagi', onPressed: _takeLocation),
          // Ditolak sekali → cukup pesan; tombol GPS bisa ditekan lagi
          LocationErrorCode.permissionDenied => null,
        },
      ),
    );
  }

  // ── Event: tombol Simpan ditekan ──
  Future<void> _save() async {
    FocusScope.of(context).unfocus(); // tutup keyboard

    // 1. Validasi semua field; berhenti jika ada yang salah (tetap di form)
    final isValid = _formKey.currentState!.validate();
    if (!isValid) return;

    // 2. Simpan lewat ViewModel (loading & error dikelola ViewModel)
    final vm = context.read<LocationViewModel>();
    final editing = _editing;
    final saved = editing == null
        ? await vm.addLocation(_nameController.text, _noteController.text)
        : await vm.updateLocation(
            editing,
            _nameController.text,
            _noteController.text,
          );

    // 3. Setelah await, pastikan layar masih ada sebelum memakai context
    if (!mounted) return;

    // 4. Berhasil → tutup form dan kirim lokasi tersimpan ke layar sebelumnya.
    //    Gagal → saved = null, pesan error tampil lewat ErrorBanner.
    if (saved != null) {
      Navigator.pop(context, saved);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Consumer<LocationViewModel>(
      builder: (context, vm, _) {
        // PopScope: Back langsung keluar jika form belum diubah; jika sudah
        // diubah (atau sedang menyimpan), tanya dulu lewat _confirmLeave.
        return PopScope<Location>(
          canPop: !vm.isSaving && !_isDirty(vm),
          onPopInvokedWithResult: (didPop, result) {
            if (!didPop) _confirmLeave();
          },
          child: Scaffold(
            // Tombol kembali muncul otomatis; gaya dari appBarTheme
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
                    // Feedback gagal dari proses simpan (misal nama sudah ada)
                    if (vm.saveError != null) ...[
                      ErrorBanner(message: vm.saveError!),
                      const SizedBox(height: AppSpacing.lg),
                    ],

                    // Isian 1: nama tempat (wajib)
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

                    // Isian 2: catatan (opsional)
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

                    // Bagian 3: koordinat GPS (opsional)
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

            // ── Bar bawah: tombol Simpan (Figma: "Bar Bawah") ──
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
                  // Tunggu GPS selesai agar koordinat ikut tersimpan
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
