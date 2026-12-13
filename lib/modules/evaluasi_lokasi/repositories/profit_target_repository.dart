import '../../../core/database/db_helper.dart';
import '../../../core/network/api_client.dart';
import '../../../core/utils/validators.dart';
import '../../sesi_lokasi/models/location.dart';
import '../models/profit_target.dart';
import 'remote_profit_target_repository.dart';
import 'sqlite_profit_target_cache.dart';

class ProfitTargetRepository {
  ProfitTargetRepository();

  factory ProfitTargetRepository.auto({ApiClient? api, DbHelper? dbHelper}) {
    final client = api ?? ApiClient.shared;
    if (client != null) {
      return RemoteProfitTargetRepository(
        client,
        cache: SqliteProfitTargetCache(dbHelper: dbHelper),
      );
    }
    return ProfitTargetRepository();
  }

  bool get isRemote => false;

  Future<List<Location>?> fetchLocations() async => null;

  final Map<String, ProfitTarget> _targets = {};
  int _nextId = 1;

  Future<List<ProfitTarget>> fetchAll() async =>
      List.unmodifiable(_targets.values);

  Future<ProfitTarget> save(String locationId, int amount) async {

    if (locationId.isEmpty ||
        amount < Validators.minProfitTargetAmount ||
        amount > 999999999999) {
      throw ArgumentError('Data target tidak valid');
    }

    await Future.delayed(const Duration(milliseconds: 250));

    final target = ProfitTarget(
      id: _targets[locationId]?.id ?? _nextId++,
      locationId: locationId,
      amount: amount,
    );
    _targets[locationId] = target;
    return target;
  }

  Future<void> delete(int id) async {
    _targets.removeWhere((_, target) => target.id == id);
  }
}
