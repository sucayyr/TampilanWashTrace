import 'dart:math' as math;

import 'package:flutter/material.dart';

import 'api/business_api.dart';
import 'api/models.dart';
import 'auth/auth_controller.dart';
import 'screens/cashier_screen.dart';
import 'screens/history_screen.dart';
import 'screens/login_screen.dart' as auth_screen;
import 'screens/order_status_screen.dart';
import 'screens/owner_screen.dart';
import 'preview/mock_backend.dart';
import 'screens/staff_screen.dart';
import 'ui/common.dart';

void main() => runApp(const WashTraceApp());

/// Tombol "Coba Mode Demo" di halaman login. Matikan untuk rilis produksi:
/// flutter build apk --dart-define=WT_DEMO=false
const demoModeEnabled = bool.fromEnvironment('WT_DEMO', defaultValue: true);

ThemeData washTraceTheme() => ThemeData(
  useMaterial3: true,
  fontFamily: 'Inter',
  scaffoldBackgroundColor: navy,
  colorScheme: ColorScheme.fromSeed(seedColor: const Color(0xFF2563EB)),
  inputDecorationTheme: const InputDecorationTheme(
    filled: true,
    fillColor: Color(0x66334155),
    hintStyle: TextStyle(color: Color(0x99FFFFFF), fontSize: 14),
    contentPadding: EdgeInsets.symmetric(horizontal: 13, vertical: 10),
    border: OutlineInputBorder(
      borderSide: BorderSide.none,
      borderRadius: BorderRadius.all(Radius.circular(5)),
    ),
  ),
);

class WashTraceApp extends StatefulWidget {
  const WashTraceApp({super.key});
  @override
  State<WashTraceApp> createState() => _WashTraceAppState();
}

class _WashTraceAppState extends State<WashTraceApp> {
  final AuthController _auth = AuthController();

  // Mode demo: backend tiruan di memori, tanpa login dan tanpa server.
  MockBackend? _demoBackend;
  BusinessApi? _demoApi;
  String? _demoRole;

  Future<void> _startDemo(BuildContext context) async {
    final role = await pickRole(context, title: 'Mode Demo: masuk sebagai');
    if (role != null) _setDemoRole(role);
  }

  void _setDemoRole(String role) => setState(() {
    _demoBackend ??= MockBackend();
    _demoApi = _demoBackend!.apiFor(role);
    _demoRole = role;
  });

  void _stopDemo() => setState(() {
    _demoRole = null;
    _demoApi = null;
  });

  @override
  void initState() {
    super.initState();
    _auth.restore();
  }

  @override
  void dispose() {
    _auth.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => MaterialApp(
    debugShowCheckedModeBanner: false,
    title: 'WashTrace',
    theme: washTraceTheme(),
    home: ListenableBuilder(
      listenable: _auth,
      builder: (context, _) {
        if (_demoRole != null) {
          return SignedInHome(
            key: ValueKey('demo/$_demoRole'),
            api: _demoApi!,
            profile: Profile.fromJson(
              Map<String, dynamic>.from(MockBackend.profiles[_demoRole]!),
            ),
            demo: true,
            onLogout: _stopDemo,
            onSwitchRole: _setDemoRole,
          );
        }
        switch (_auth.status) {
          case AuthStatus.restoring:
            return const Scaffold(
              backgroundColor: navy,
              body: Center(child: CircularProgressIndicator()),
            );
          case AuthStatus.restoreFailed:
            return Scaffold(
              backgroundColor: navy,
              body: Center(
                child: Padding(
                  padding: const EdgeInsets.all(24),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        _auth.message ?? 'Sesi gagal dipulihkan.',
                        textAlign: TextAlign.center,
                        style: const TextStyle(color: Colors.white),
                      ),
                      const SizedBox(height: 16),
                      FilledButton(
                        onPressed: _auth.restore,
                        child: const Text('Coba lagi'),
                      ),
                      TextButton(
                        onPressed: _auth.logout,
                        child: const Text('Keluar'),
                      ),
                    ],
                  ),
                ),
              ),
            );
          case AuthStatus.signedOut:
            return auth_screen.LoginScreen(
              auth: _auth,
              onDemo: demoModeEnabled ? () => _startDemo(context) : null,
            );
          case AuthStatus.signedIn:
            // Validasi role dilepas: role pilihan pengguna (tombol login /
            // ikon ganti role) menimpa role dari server untuk tampilan.
            final profile = Profile.fromJson({
              ...?_auth.businessProfile,
              if (_auth.uiRole != null) 'role': _auth.uiRole,
            });
            return SignedInHome(
              // Role berubah = mulai dari halaman awal role itu.
              key: ValueKey('${profile.id}/${profile.role}'),
              api: _auth.business,
              profile: profile,
              busy: _auth.busy,
              onLogout: _auth.logout,
              onSwitchRole: _auth.setUiRole,
            );
        }
      },
    ),
  );
}

/// Navigasi halaman setelah login, sama seperti upstream: satu halaman per
/// role, ikon keluar di kanan atas dan ikon riwayat di bawahnya.
class SignedInHome extends StatefulWidget {
  const SignedInHome({
    super.key,
    required this.api,
    required this.profile,
    required this.onLogout,
    this.busy = false,
    this.demo = false,
    this.onSwitchRole,
  });

  final BusinessApi api;
  final bool demo;

  /// Ganti role tampilan (owner/kasir/operasional/pelanggan). Null = ikon
  /// ganti role disembunyikan.
  final ValueChanged<String>? onSwitchRole;
  final Profile? profile;
  final VoidCallback onLogout;
  final bool busy;

  @override
  State<SignedInHome> createState() => _SignedInHomeState();
}

class _SignedInHomeState extends State<SignedInHome> {
  late int page = homePageFor(_role);
  String? _orderId;
  final List<(int, String?)> _history = [];

  Role get _role => widget.profile?.role ?? Role.unknown;
  int get _home => homePageFor(_role);

  void _go(int value, {String? orderId}) => setState(() {
    _history.add((page, _orderId));
    page = value;
    _orderId = orderId;
  });

  void _openOrder(String id) => _go(Pages.status, orderId: id);

  void _back() => setState(() {
    if (_history.isNotEmpty) {
      final (prevPage, prevOrder) = _history.removeLast();
      page = prevPage;
      _orderId = prevOrder;
    } else if (page != _home) {
      page = _home;
      _orderId = null;
    } else if (_role == Role.customer) {
      // Halaman awal customer = status cucian; kembali = riwayat.
      page = Pages.history;
    }
  });

  Widget _screen() {
    final api = widget.api;
    final role = _role;
    return switch (page) {
      Pages.owner when role == Role.owner => OwnerScreen(api: api),
      Pages.staff when role == Role.operational => StaffScreen(
        api: api,
        profile: widget.profile,
        onOpen: _openOrder,
      ),
      Pages.cashier when role == Role.cashier => CashierScreen(api: api),
      Pages.history when role != Role.unknown => HistoryScreen(
        api: api,
        role: role,
        onOpen: _openOrder,
      ),
      Pages.status when role != Role.unknown => OrderStatusScreen(
        api: api,
        role: role,
        orderId: _orderId,
        onBack: _back,
      ),
      _ => _RoleUnavailable(profile: widget.profile),
    };
  }

  @override
  Widget build(BuildContext context) => PopScope(
    canPop: page == _home && _history.isEmpty,
    onPopInvokedWithResult: (didPop, _) {
      if (!didPop) _back();
    },
    child: ScreenShell(
      // Halaman status punya tombol kembali sendiri (desain upstream).
      showBack: page != _home && page != Pages.status,
      onBack: _back,
      actions: [
        if (widget.demo)
          Padding(
            padding: const EdgeInsets.only(right: 4),
            child: Text(
              'MODE DEMO',
              style: txt(11, color: yellow, weight: FontWeight.w600),
            ),
          ),
        if (widget.onSwitchRole != null)
          IconButton(
            tooltip: 'Ganti role',
            color: Colors.white,
            onPressed: () async {
              final role = await pickRole(context, title: 'Masuk sebagai');
              if (role != null) widget.onSwitchRole!(role);
            },
            icon: const Icon(Icons.swap_horiz),
          ),
        if (_role != Role.unknown)
          IconButton(
            tooltip: 'Riwayat Cucian',
            color: Colors.white,
            onPressed: () {
              if (page != Pages.history) _go(Pages.history);
            },
            icon: const Icon(Icons.history),
          ),
        IconButton(
          tooltip: 'Keluar',
          color: Colors.white,
          onPressed: widget.busy ? null : widget.onLogout,
          icon: const Icon(Icons.logout),
        ),
      ],
      child: KeyedSubtree(key: ValueKey('$page/$_orderId'), child: _screen()),
    ),
  );
}

class _RoleUnavailable extends StatelessWidget {
  const _RoleUnavailable({required this.profile});
  final Profile? profile;
  @override
  Widget build(BuildContext context) => Center(
    child: Padding(
      padding: const EdgeInsets.all(24),
      child: Text(
        'Role akun tidak dikenali: ${profile?.raw['role'] ?? '-'}',
        textAlign: TextAlign.center,
        style: const TextStyle(color: Colors.white),
      ),
    ),
  );
}

class ScreenShell extends StatelessWidget {
  const ScreenShell({
    super.key,
    required this.child,
    required this.onBack,
    this.showBack = true,
    this.actions = const [],
  });
  final Widget child;
  final VoidCallback onBack;
  final bool showBack;

  /// Ikon riwayat dan keluar. Ditaruh di bar tipis di atas halaman agar
  /// tidak menutupi isi halaman (sebelumnya melayang di atas konten).
  final List<Widget> actions;

  @override
  Widget build(BuildContext context) => Scaffold(
    body: SafeArea(
      child: Column(
        children: [
          if (actions.isNotEmpty)
            SizedBox(
              height: 44,
              child: Row(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [...actions, const SizedBox(width: 4)],
              ),
            ),
          Expanded(child: _canvas()),
        ],
      ),
    ),
  );

  Widget _canvas() => LayoutBuilder(
    builder: (context, constraints) {
      // Lebar desain 412 diskalakan ke lebar layar; tinggi kanvas mengikuti
      // layar sehingga tiap halaman menggulir sendiri tanpa scroll ganda.
      final scale = math.min(constraints.maxWidth / 412, 1.0);
      return Center(
        child: SingleChildScrollView(
          physics: const NeverScrollableScrollPhysics(),
          child: SizedBox(
            width: 412 * scale,
            height: constraints.maxHeight,
            child: FittedBox(
              fit: BoxFit.contain,
              child: SizedBox(
                width: 412,
                height: constraints.maxHeight / scale,
                child: Stack(
                  children: [
                    Positioned.fill(child: child),
                    if (showBack)
                      Positioned(
                        left: 6,
                        top: 6,
                        child: IconButton(
                          onPressed: onBack,
                          color: Colors.white,
                          icon: const Icon(Icons.arrow_back),
                          tooltip: 'Kembali',
                        ),
                      ),
                  ],
                ),
              ),
            ),
          ),
        ),
      );
    },
  );
}

/// Dialog pilih role tampilan. Null bila dibatalkan.
Future<String?> pickRole(BuildContext context, {required String title}) {
  const roles = [
    ('owner', 'Owner'),
    ('cashier', 'Staff Kasir'),
    ('operational', 'Staff Operasional'),
    ('customer', 'Pelanggan'),
  ];
  return showDialog<String>(
    context: context,
    builder: (ctx) => SimpleDialog(
      title: Text(title),
      children: [
        for (final (id, label) in roles)
          SimpleDialogOption(
            onPressed: () => Navigator.pop(ctx, id),
            child: Text(label),
          ),
      ],
    ),
  );
}
