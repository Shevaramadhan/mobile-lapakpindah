import 'package:flutter/foundation.dart';
import 'package:lapakpindah/core/utils/view_status.dart';
import 'package:lapakpindah/modules/home/models/dashboard_summary.dart';
import 'package:lapakpindah/modules/home/repositories/home_repository.dart';
import 'package:lapakpindah/modules/sesi_lokasi/models/sales_session.dart';

class HomeViewModel extends ChangeNotifier {
  HomeViewModel({HomeRepository? repository})
    : _repository = repository ?? HomeRepository();

  final HomeRepository _repository;

  ViewStatus _status = ViewStatus.loading;
  String _errorMessage = '';
  DashboardSummary _summary = DashboardSummary.closed;

  ViewStatus get status => _status;
  String get errorMessage => _errorMessage;
  DashboardSummary get summary => _summary;

  SalesSession? get activeSession => _repository.activeSession;

  Future<void> loadDashboard({bool simulateError = false}) async {

    _status = ViewStatus.loading;
    notifyListeners();

    try {

      _summary = await _repository.fetchSummary(simulateError: simulateError);
      _status = ViewStatus.success;
    } catch (e) {

      _errorMessage = e.toString().replaceFirst('Exception: ', '');
      _status = ViewStatus.error;
    }
    notifyListeners();
  }
}
