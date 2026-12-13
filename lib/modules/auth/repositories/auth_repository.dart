import 'package:shared_preferences/shared_preferences.dart';
import 'package:lapakpindah/core/network/api_client.dart';
import 'package:lapakpindah/core/network/api_exception.dart';
import 'package:lapakpindah/modules/auth/models/app_user.dart';

class AuthException implements Exception {
  final String message;
  const AuthException(this.message);

  @override
  String toString() => message;
}

class AuthRepository {
  AuthRepository({ApiClient? api}) : _api = api ?? ApiClient.shared;

  final ApiClient? _api;

  static const String _keyRememberedIdentifier = 'logged_in_identifier';

  static const String demoPhone = '081234567890';
  static const String demoEmail = 'radit@gmail.com';
  static const String demoPin = '123456';

  static const AppUser _demoUser = AppUser(
    id: 1,
    displayName: 'Bang Radit',
    phone: demoPhone,
    email: demoEmail,
  );

  Future<AppUser> login({
    required String identifier,
    required String pin,
  }) async {
    final api = _api;
    if (api != null) {
      try {
        final json = await api.post(
          'auth/login',
          body: {'identifier': identifier, 'pin': pin},
        ) as Map<String, dynamic>;
        api.setToken(json['token'] as String);
        return _userFromJson(json['user'] as Map<String, dynamic>);
      } on ApiException catch (e) {

        throw AuthException(e.message);
      }
    }

    await Future.delayed(const Duration(milliseconds: 800));

    final user = await findByIdentifier(identifier);
    if (user == null || pin != demoPin) {
      throw const AuthException('Nomor/email atau PIN salah.');
    }
    return user;
  }

  static AppUser _userFromJson(Map<String, dynamic> json) => AppUser(
    id: json['id'] as int,
    displayName: json['displayName'] as String,
    phone: json['phone'] as String,
    email: json['email'] as String? ?? '',
  );

  Future<AppUser?> findByIdentifier(String identifier) async {
    final normalized = normalizeIdentifier(identifier);
    final isMatch =
        normalized == _demoUser.phone || normalized == _demoUser.email;
    return isMatch ? _demoUser : null;
  }

  Future<void> rememberAccount(String identifier) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_keyRememberedIdentifier, identifier);
    await _api?.persistToken();
  }

  Future<void> forgetAccount() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_keyRememberedIdentifier);
    await _api?.forgetPersistedToken();
  }

  Future<void> logout() async {
    await forgetAccount();
    await _api?.clearToken();
  }

  Future<AppUser?> getRememberedAccount() async {
    final api = _api;
    if (api != null) {
      if (!await api.restoreToken()) return null;
      try {
        final json = await api.get('auth/me') as Map<String, dynamic>;
        return _userFromJson(json);
      } on ApiException catch (e) {

        if (e.isUnauthorized) await api.clearToken();
        return null;
      }
    }

    final prefs = await SharedPreferences.getInstance();
    final identifier = prefs.getString(_keyRememberedIdentifier);
    if (identifier == null) return null;
    return findByIdentifier(identifier);
  }

  static String normalizeIdentifier(String input) {
    final value = input.trim();
    if (value.contains('@')) return value.toLowerCase();

    var digits = value.replaceAll(RegExp(r'[\s\-]'), '');
    if (digits.startsWith('+62')) {
      digits = '0${digits.substring(3)}';
    } else if (digits.startsWith('62')) {
      digits = '0${digits.substring(2)}';
    }
    return digits;
  }
}
