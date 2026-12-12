/// Satu kali berjualan di sebuah lokasi, dari lapak dibuka sampai ditutup
/// (FR-03). Penjualan (Modul 3) dan pengeluaran (Modul 2) menempel ke sesi ini
/// lewat [id], dan Modul 4 menghitung laba per lokasi lewat [locationId].
class SalesSession {
  final String id;
  final String locationId;
  final DateTime openTime; // tanggal sesi = tanggal jam buka
  final DateTime plannedCloseTime;
  final DateTime? closeTime; // null = sesi masih berjalan

  const SalesSession({
    required this.id,
    required this.locationId,
    required this.openTime,
    required this.plannedCloseTime,
    this.closeTime,
  });

  /// true jika lapak masih buka (status "aktif"); false = "selesai".
  bool get isActive => closeTime == null;

  /// Lama berjualan. Sesi aktif dihitung sampai [now].
  Duration duration(DateTime now) => (closeTime ?? now).difference(openTime);

  /// Salinan sesi dengan sebagian nilai diganti (objek tetap immutable).
  SalesSession copyWith({
    DateTime? openTime,
    DateTime? plannedCloseTime,
    DateTime? closeTime,
  }) {
    return SalesSession(
      id: id,
      locationId: locationId,
      openTime: openTime ?? this.openTime,
      plannedCloseTime: plannedCloseTime ?? this.plannedCloseTime,
      closeTime: closeTime ?? this.closeTime,
    );
  }
}
