import 'package:flutter/foundation.dart';
import 'package:lapakpindah/modules/auth/models/app_user.dart';
import 'package:lapakpindah/modules/auth/repositories/auth_repository.dart';

class AuthViewModel extends ChangeNotifier {

  final _repository = AuthRepository();

  bool _isLoading = false;
  AppUser? _user;
  String? _errorMessage;
  bool _rememberDevice = true;

  bool get isLoading => _isLoading;
  bool get isLoggedIn => _user != null;
  AppUser? get user => _user;
  String? get userName => _user?.displayName;
  String? get errorMessage => _errorMessage;
  bool get rememberDevice => _rememberDevice;

  static String get demoPhone => AuthRepository.demoPhone;
  static String get demoEmail => AuthRepository.demoEmail;
  static String get demoPin => AuthRepository.demoPin;

  void toggleRememberDevice(bool value) {
    _rememberDevice = value;
    notifyListeners();
  }

  Future<bool> login(String identifier, String pin) async {

    _isLoading = true;
    _errorMessage = null;
    notifyListeners();

    try {

      _user = await _repository.login(identifier: identifier, pin: pin);

      if (_rememberDevice) {
        await _repository.rememberAccount(identifier);
      } else {
        await _repository.forgetAccount();
      }
      return true;
    } on AuthException catch (e) {

      _errorMessage = e.message;
      return false;
    } catch (_) {

      _errorMessage = 'Terjadi kesalahan. Coba lagi nanti.';
      return false;
    } finally {

      _isLoading = false;
      notifyListeners();
    }
  }

  Future<void> logout() async {
    _user = null;
    await _repository.logout();
    notifyListeners();
  }

  Future<bool> checkSavedSession() async {
    _user = await _repository.getRememberedAccount();
    notifyListeners();
    return _user != null;
  }
}
