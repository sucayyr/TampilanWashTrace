import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:google_sign_in/google_sign_in.dart';

import '../api/errors.dart';
import '../config.dart';
import 'api_client.dart';
import 'models.dart';
import 'token_store.dart';
import '../api/business_api.dart';

enum AuthStatus { restoring, signedOut, signedIn, restoreFailed }

class AuthController extends ChangeNotifier {
  AuthController({TokenStore? tokenStore})
    : tokens = tokenStore ?? TokenStore() {
    api = ApiClient(tokenStore: tokens);
    business = BusinessApi(api);
  }

  final TokenStore tokens;
  late final ApiClient api;
  late final BusinessApi business;

  AuthStatus status = AuthStatus.restoring;
  AppUser? user;
  Map<String, dynamic>? businessProfile;
  bool busy = false;

  /// Pesan untuk ditampilkan di UI (null bila tidak ada).
  String? message;

  Future<void>? _googleInit;
  StreamSubscription<GoogleSignInAuthenticationEvent>? _events;

  /// Role yang diminta tombol "Akses staff dan owner". Null = role apa pun
  /// (tombol Google utama); halaman dipilih dari role di `GET /me`.
  String? requestedRole;

  /// Role tampilan pilihan pengguna (tombol login atau ikon ganti role).
  /// Null = pakai role dari `GET /me`. Validasi role sengaja dilepas: akun
  /// apa pun bisa membuka halaman owner/staff; server tetap memeriksa izin
  /// tiap request.
  String? uiRole;

  Future<void> setUiRole(String? role) async {
    uiRole = _supportedRoles.contains(role) ? role : null;
    notifyListeners();
    try {
      await tokens.saveUiRole(uiRole);
    } catch (e) {
      debugPrint('Simpan role tampilan gagal: $e');
    }
  }

  static const supportedRoles = _supportedRoles;
  static const _supportedRoles = {
    'customer',
    'cashier',
    'operational',
    'owner',
  };

  /// Web: tombol Google resmi tidak bisa dipanggil dari kode, jadi tombol
  /// role hanya menandai role yang diharapkan untuk login berikutnya.
  void selectExpectedRole(String? role) {
    requestedRole = _supportedRoles.contains(role) ? role : null;
    message = role == null
        ? null
        : 'Masuk sebagai ${_roleLabel(role)}: tekan tombol Google di atas.';
    notifyListeners();
  }

  /// Inisialisasi Google Sign-In sekali. Web memakai `clientId` (tidak
  /// mendukung serverClientId); Android memakai `serverClientId`. Keduanya
  /// berisi Web Client ID yang sama dengan audience di backend.
  Future<void> prepareGoogle() => _googleInit ??= _initGoogle();

  Future<void> _initGoogle() async {
    final g = GoogleSignIn.instance;
    if (kIsWeb) {
      await g.initialize(clientId: googleWebClientId);
      // Di web login berasal dari tombol resmi Google; hasilnya lewat stream.
      _events = g.authenticationEvents.listen(
        (e) {
          if (e is GoogleSignInAuthenticationEventSignIn) {
            _loginWithIdToken(
              e.user.authentication.idToken,
              expectedRole: requestedRole,
            );
          }
        },
        onError: (Object e) {
          debugPrint('Google web error: $e');
          if (e is GoogleSignInException &&
              e.code == GoogleSignInExceptionCode.canceled) {
            return;
          }
          message = 'Login Google gagal: $e';
          notifyListeners();
        },
      );
    } else {
      await g.initialize(serverClientId: googleWebClientId);
    }
  }

  @override
  void dispose() {
    _events?.cancel();
    business.close();
    api.close();
    super.dispose();
  }

  void _set(
    AuthStatus s, {
    AppUser? u,
    Map<String, dynamic>? profile,
    String? msg,
  }) {
    status = s;
    user = u;
    businessProfile = profile;
    message = msg;
    notifyListeners();
  }

  /// Dipanggil saat app dibuka. Ada refresh token: tukar langsung lalu ambil profil.
  Future<void> restore() async {
    _set(AuthStatus.restoring);
    try {
      if (await tokens.refreshToken() == null) {
        _set(AuthStatus.signedOut);
        return;
      }
      await api.refreshOnce();
      // Profil auth + profil bisnis diambil paralel.
      final results = await Future.wait([api.me(), business.me()]);
      final appUser = results[0] as AppUser;
      final profile = results[1] as Map<String, dynamic>;
      try {
        final saved = await tokens.uiRole();
        uiRole = _supportedRoles.contains(saved) ? saved : null;
      } catch (_) {
        uiRole = null;
      }
      _set(AuthStatus.signedIn, u: appUser, profile: profile);
    } on ApiException catch (e) {
      _handleSessionError(e);
    } catch (e, st) {
      debugPrint('Session restore error: $e\n$st');
      _set(
        AuthStatus.restoreFailed,
        msg: 'Sesi belum bisa dipulihkan. Periksa koneksi lalu coba lagi.',
      );
    }
  }

  void _handleSessionError(ApiException e) {
    if (e.isTransient) {
      // Token tidak dihapus; tawarkan coba lagi.
      _set(AuthStatus.restoreFailed, msg: apiErrorText(e));
    } else {
      if (e.code == 'ACCOUNT_DISABLED') {
        _set(AuthStatus.signedOut, msg: 'Akun ini tidak dapat digunakan.');
      } else {
        // Sesi tidak valid: hapus sesi lokal.
        tokens.clear();
        _set(
          AuthStatus.signedOut,
          msg: 'Sesi berakhir. Silakan login kembali.',
        );
      }
    }
  }

  /// Android/iOS. Di web login dipicu tombol Google (lihat [prepareGoogle]).
  /// [expectedRole] null = terima role apa pun dari `GET /me`.
  Future<void> signInWithGoogle({String? expectedRole}) async {
    if (busy) return;
    if (expectedRole != null && !_supportedRoles.contains(expectedRole)) {
      message = 'Peran login tidak valid.';
      notifyListeners();
      return;
    }
    if (kIsWeb) {
      // authenticate() tidak didukung di web; login lewat tombol Google resmi.
      selectExpectedRole(expectedRole);
      return;
    }
    busy = true;
    message = null;
    notifyListeners();
    try {
      await prepareGoogle();
      final account = await GoogleSignIn.instance.authenticate();
      await _exchange(
        account.authentication.idToken,
        expectedRole: expectedRole,
      );
    } on GoogleSignInException catch (e) {
      debugPrint(
        'GoogleSignInException: code=${e.code}, '
        'description=${e.description}, details=${e.details}',
      );
      if (e.code == GoogleSignInExceptionCode.canceled) {
        // Android sering melaporkan konfigurasi OAuth yang salah sebagai
        // "canceled", jadi jangan diam-diam diabaikan.
        message =
            'Login dibatalkan atau tidak ada akun yang bisa dipakai. '
            'Jika Anda tidak membatalkan, periksa package name dan SHA-1 '
            'OAuth client Android di Google Cloud.\n'
            '(${e.description ?? 'tanpa detail'})';
      } else if ((e.description ?? '').contains('No credential')) {
        message =
            'Belum ada akun Google di perangkat ini. Tambahkan lewat '
            'Settings > Accounts, lalu coba lagi.';
      } else {
        message = 'Login Google gagal (${e.code.name}): ${e.description}';
      }
    } catch (e, st) {
      _handleLoginError(e, st);
    } finally {
      busy = false;
      notifyListeners();
    }
  }

  Future<void> _loginWithIdToken(
    String? idToken, {
    required String? expectedRole,
  }) async {
    if (busy) return;
    busy = true;
    message = null;
    notifyListeners();
    try {
      await _exchange(idToken, expectedRole: expectedRole);
    } catch (e, st) {
      _handleLoginError(e, st);
    } finally {
      busy = false;
      notifyListeners();
    }
  }

  Future<void> _exchange(
    String? idToken, {
    required String? expectedRole,
  }) async {
    if (idToken == null) {
      throw StateError('ID token kosong: periksa client ID');
    }
    final res = await api.loginWithGoogle(
      idToken: idToken,
      deviceName: _deviceName(),
    );
    await tokens.save(res.tokens);
    try {
      final profile = await business.me();
      // Tanpa validasi role: tombol yang dipilih menentukan halaman.
      requestedRole = null;
      await setUiRole(expectedRole);
      _set(AuthStatus.signedIn, u: res.user, profile: profile);
    } catch (_) {
      // Login sudah membuat sesi di auth service. Cabut jika profil gagal
      // dibaca.
      await _revokeLocalSession(refreshToken: res.tokens.refreshToken);
      rethrow;
    }
  }

  /// Cabut sesi di server (best effort), hapus token lokal, keluar Google.
  Future<void> _revokeLocalSession({String? refreshToken}) async {
    try {
      final refresh = refreshToken ?? await tokens.refreshToken();
      if (refresh != null) await api.logout(refresh);
    } catch (_) {}
    try {
      await tokens.clear();
    } catch (_) {}
    try {
      await GoogleSignIn.instance.signOut();
    } catch (_) {}
  }

  String _roleLabel(String role) => switch (role) {
    'customer' => 'Pelanggan',
    'cashier' => 'Staff Kasir',
    'operational' => 'Staff Operasional',
    'owner' => 'Owner',
    _ => role,
  };

  void _handleLoginError(Object e, StackTrace st) {
    debugPrint('Login error: $e\n$st');
    if (e is ApiException) {
      message = apiErrorText(e);
    } else if (e is StateError) {
      message = e.message;
    } else {
      message = 'Login gagal: $e';
    }
  }

  Future<void> logout() async {
    if (busy) return;
    busy = true;
    notifyListeners();
    String? msg;
    try {
      final refresh = await tokens.refreshToken();
      if (refresh != null) await api.logout(refresh); // 204
    } catch (e, st) {
      debugPrint('Logout server error: $e\n$st');
      // Sesi server belum terkonfirmasi dicabut; jangan klaim sebaliknya.
      msg =
          'Keluar dari perangkat ini. Server tidak terjangkau, '
          'sesi di server belum terkonfirmasi dicabut.';
    }
    try {
      await tokens.clear();
    } catch (e, st) {
      debugPrint('Logout clear error: $e\n$st');
    }
    try {
      await prepareGoogle();
      await GoogleSignIn.instance.signOut();
    } catch (e, st) {
      debugPrint('Google signOut error: $e\n$st');
    }
    busy = false;
    uiRole = null;
    _set(AuthStatus.signedOut, msg: msg);
  }

  String _deviceName() =>
      kIsWeb ? 'Flutter Web' : 'Flutter ${defaultTargetPlatform.name}';
}
