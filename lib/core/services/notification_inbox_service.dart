import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Satu item notifikasi masuk yang ditampilkan di panel lonceng dalam aplikasi.
class InAppNotification {
  const InAppNotification({
    required this.id,
    required this.title,
    required this.body,
    required this.createdAt,
    this.type = 'umum',
    this.payload = const {},
    this.isRead = false,
  });

  final String id;
  final String title;
  final String body;

  /// Jenis notifikasi untuk menentukan ikon & tujuan navigasi:
  /// `tutup_lapak`, `batas_pengeluaran`, `balik_modal`, `evaluasi`, `target_laba`, atau `umum`.
  final String type;

  /// Payload navigasi yang kompatibel dengan `fcmService.handlePayload`.
  final Map<String, dynamic> payload;
  final DateTime createdAt;
  final bool isRead;

  InAppNotification copyWith({bool? isRead}) {
    return InAppNotification(
      id: id,
      title: title,
      body: body,
      type: type,
      payload: payload,
      createdAt: createdAt,
      isRead: isRead ?? this.isRead,
    );
  }

  Map<String, dynamic> toJson() => {
    'id': id,
    'title': title,
    'body': body,
    'type': type,
    'payload': payload,
    'createdAt': createdAt.toIso8601String(),
    'isRead': isRead,
  };

  factory InAppNotification.fromJson(Map<String, dynamic> json) {
    final rawPayload = json['payload'];
    final payloadMap = rawPayload is Map
        ? rawPayload.map((k, v) => MapEntry(k.toString(), v))
        : <String, dynamic>{};

    return InAppNotification(
      id: json['id']?.toString() ?? '',
      title: json['title']?.toString() ?? 'Notifikasi',
      body: json['body']?.toString() ?? '',
      type: json['type']?.toString() ?? 'umum',
      payload: payloadMap,
      createdAt:
          DateTime.tryParse(json['createdAt']?.toString() ?? '') ??
          DateTime.now(),
      isRead: json['isRead'] == true,
    );
  }
}

/// Service kotak masuk notifikasi dalam aplikasi (in-app inbox + counter badge merah).
///
/// Otomatis menampung notifikasi dari `FcmService` (push notification) maupun
/// `NotificationService` (notifikasi lokal FR-05, FR-10, FR-15, FR-20), lalu
/// menyimpannya secara ringan di `SharedPreferences`.
class NotificationInboxService extends ChangeNotifier {
  static const String storageKey = 'lapakpindah_notification_inbox_v1';
  static const int maxItems = 30;

  final List<InAppNotification> _items = [];
  bool _loaded = false;
  int _seq = 0;

  /// Daftar notifikasi terbaru (urutan terbaru di paling atas).
  List<InAppNotification> get items => List.unmodifiable(_items);

  /// Jumlah notifikasi yang belum dibaca (ditampilkan pada badge merah di AppBar).
  int get unreadCount => _items.where((item) => !item.isRead).length;

  bool get hasUnread => unreadCount > 0;

  /// Memuat riwayat notifikasi tersimpan dari `SharedPreferences`.
  Future<void> load() async {
    if (_loaded) return;
    _loaded = true;
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(storageKey);
      if (raw == null || raw.isEmpty) return;
      final decoded = jsonDecode(raw);
      if (decoded is! List) return;
      _items
        ..clear()
        ..addAll(
          decoded
              .whereType<Map>()
              .map(
                (entry) => InAppNotification.fromJson(
                  entry.map((k, v) => MapEntry(k.toString(), v)),
                ),
              )
              .take(maxItems),
        );
      notifyListeners();
    } catch (_) {
      // Abaikan jika penyimpanan lokal belum tersedia (mis. lingkungan test).
    }
  }

  /// Menambahkan notifikasi baru ke kotak masuk dan menaikkan counter badge merah.
  Future<void> addNotification({
    String? id,
    required String title,
    required String body,
    String type = 'umum',
    Map<String, dynamic> payload = const {},
    DateTime? createdAt,
    bool isRead = false,
  }) async {
    final now = createdAt ?? DateTime.now();
    final trimmedId = id?.trim();
    final effectiveId = (trimmedId != null && trimmedId.isNotEmpty)
        ? trimmedId
        : 'notif_${now.microsecondsSinceEpoch}_${++_seq}';

    // Hindari duplikasi jika pesan dengan ID yang sama diterima ulang (mis. FCM foreground -> tap).
    final existingIndex = _items.indexWhere((item) => item.id == effectiveId);
    if (existingIndex != -1) {
      if (isRead && !_items[existingIndex].isRead) {
        _items[existingIndex] = _items[existingIndex].copyWith(isRead: true);
        notifyListeners();
        await _persist();
      }
      return;
    }

    final normalizedPayload = Map<String, dynamic>.from(payload);
    if (type.isNotEmpty &&
        type != 'umum' &&
        !normalizedPayload.containsKey('type')) {
      normalizedPayload['type'] = type;
    }

    _items.insert(
      0,
      InAppNotification(
        id: effectiveId,
        title: title.trim().isEmpty ? 'Notifikasi baru' : title.trim(),
        body: body.trim(),
        type: type.trim().isEmpty ? 'umum' : type.trim(),
        payload: normalizedPayload,
        createdAt: now,
        isRead: isRead,
      ),
    );

    if (_items.length > maxItems) {
      _items.removeRange(maxItems, _items.length);
    }

    notifyListeners();
    await _persist();
  }

  /// Menandai satu notifikasi sebagai sudah dibaca.
  Future<void> markAsRead(String id) async {
    final index = _items.indexWhere((item) => item.id == id);
    if (index == -1 || _items[index].isRead) return;
    _items[index] = _items[index].copyWith(isRead: true);
    notifyListeners();
    await _persist();
  }

  /// Menandai seluruh notifikasi sebagai sudah dibaca (badge merah kembali 0).
  Future<void> markAllAsRead() async {
    if (!hasUnread) return;
    for (var i = 0; i < _items.length; i++) {
      if (!_items[i].isRead) {
        _items[i] = _items[i].copyWith(isRead: true);
      }
    }
    notifyListeners();
    await _persist();
  }

  /// Menghapus seluruh riwayat notifikasi di kotak masuk.
  Future<void> clearAll() async {
    if (_items.isEmpty) return;
    _items.clear();
    notifyListeners();
    await _persist();
  }

  Future<void> _persist() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final encoded = jsonEncode(_items.map((item) => item.toJson()).toList());
      await prefs.setString(storageKey, encoded);
    } catch (_) {
      // Abaikan kegagalan I/O pada lingkungan uji tanpa binding penyimpanan.
    }
  }

  /// Mengosongkan state memori untuk kebutuhan unit/widget test.
  @visibleForTesting
  void resetForTest() {
    _items.clear();
    _loaded = false;
    _seq = 0;
    notifyListeners();
  }
}

/// Instance global kotak masuk notifikasi LapakPindah.
final NotificationInboxService notificationInboxService =
    NotificationInboxService();
