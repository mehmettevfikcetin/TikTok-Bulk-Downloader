import 'package:file_picker/file_picker.dart';

import 'browser_login.dart';
import 'python_service.dart';
import 'settings_store.dart';

enum CookieStatus { missing, valid, aging, expired }

/// The login to TikTok. The cookies themselves are kept by the backend, where
/// Windows encrypts them; see python/cookie_file.py.
class CookieService {
  CookieService({
    SettingsStore? store,
    PythonService? python,
    Future<String?> Function()? openLogin,
    Future<String?> Function()? pickFile,
  })  : _store = store ?? settings,
        _python = python ?? PythonService(),
        _openLogin = openLogin ?? (() => BrowserLogin().run()),
        _pickFile = pickFile ?? _pickCookieFile;

  static const String _kLoggedInAt = 'logged_in_at';
  static const String _kLoginSkipped = 'login_skipped';
  static const String _kTourSeen = 'tour_seen';

  static const int _agingDays = 7;
  static const int _expiredDays = 30;

  final SettingsStore _store;
  final PythonService _python;
  final Future<String?> Function() _openLogin;
  final Future<String?> Function() _pickFile;

  static Future<String?> _pickCookieFile() async {
    final result = await FilePicker.platform.pickFiles(
      type: FileType.custom,
      allowedExtensions: ['txt'],
    );
    return result?.files.single.path;
  }

  /// Returns false when the user picked no file.
  Future<bool> importCookieFile() async {
    final path = await _pickFile();
    if (path == null) return false;
    await _python.importLogin(path);
    _remember();
    return true;
  }

  /// Opens TikTok's login page. Returns false when the user closed it without
  /// logging in.
  Future<bool> logIn() async {
    final cookies = await _openLogin();
    if (cookies == null) return false;
    await _python.saveLogin(cookies);
    _remember();
    return true;
  }

  void _remember() =>
      _store.write(_kLoggedInAt, DateTime.now().toIso8601String());

  /// The user wants to use the app without a login.
  void skipLogin() => _store.write(_kLoginSkipped, '1');

  /// Whether the user has logged in or chosen to go on without.
  bool get isSetUp =>
      _store.read(_kLoggedInAt) != null || _store.read(_kLoginSkipped) != null;

  /// The exercise for beginners is shown once, not after every logout.
  bool get isTourSeen => _store.read(_kTourSeen) != null;

  void rememberTour() => _store.write(_kTourSeen, '1');

  int? get cookieAgeDays {
    final since = DateTime.tryParse(_store.read(_kLoggedInAt) ?? '');
    return since == null ? null : DateTime.now().difference(since).inDays;
  }

  Future<CookieStatus> getStatus() async {
    final age = cookieAgeDays;
    if (age == null || !await _python.hasLogin()) return CookieStatus.missing;
    if (age < _agingDays) return CookieStatus.valid;
    if (age <= _expiredDays) return CookieStatus.aging;
    return CookieStatus.expired;
  }

  Future<void> clearCookie() async {
    await _python.clearLogin();
    _store
      ..delete(_kLoggedInAt)
      ..delete(_kLoginSkipped);
  }
}
