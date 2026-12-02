import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';

import '../auth/auth_controller.dart';
import '../widgets/google_button.dart';

const _background = Color(0xFF374151);
const _blue = Color(0xFF2563EB);

class LoginScreen extends StatelessWidget {
  const LoginScreen({super.key, required this.auth, this.onDemo});

  final AuthController auth;

  /// Tombol "Coba Mode Demo" (data dummy, tanpa login). Null = disembunyikan.
  final VoidCallback? onDemo;

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: _background,
    body: SafeArea(
      child: LayoutBuilder(
        builder: (context, _) => Center(
          child: FittedBox(
            fit: BoxFit.contain,
            child: SizedBox(
              width: 412,
              height: 917,
              child: Stack(
                children: [
                  const Positioned(
                    top: 57,
                    left: 0,
                    right: 0,
                    child: Text(
                      'WashTrace',
                      textAlign: TextAlign.center,
                      style: TextStyle(color: Colors.white, fontSize: 24),
                    ),
                  ),
                  const Positioned(
                    top: 91,
                    left: 0,
                    right: 0,
                    child: Text(
                      'Sistem Tracking laundry real-time',
                      textAlign: TextAlign.center,
                      style: TextStyle(color: Colors.white, fontSize: 13),
                    ),
                  ),
                  Positioned(
                    top: 412,
                    left: 74,
                    width: 264,
                    height: 54,
                    child: _GoogleLogin(auth: auth),
                  ),
                  Positioned(
                    top: 474,
                    left: 32,
                    right: 32,
                    child: Text(
                      auth.message ?? 'Pengguna baru otomatis terdaftar saat pertama kali masuk',
                      textAlign: TextAlign.center,
                      maxLines: 3,
                      style: TextStyle(
                        color: auth.message == null
                            ? const Color(0xFFF1F5F9)
                            : const Color(0xFFFFB4AB),
                        fontSize: 11,
                        fontStyle: FontStyle.italic,
                      ),
                    ),
                  ),
                  if (onDemo != null)
                    Positioned(
                      top: 540,
                      left: 74,
                      width: 264,
                      height: 40,
                      child: OutlinedButton.icon(
                        onPressed: auth.busy ? null : onDemo,
                        style: OutlinedButton.styleFrom(
                          foregroundColor: Colors.white,
                          side: const BorderSide(color: Color(0x99FFFFFF)),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(5),
                          ),
                        ),
                        icon: const Icon(Icons.science_outlined, size: 18),
                        label: const Text(
                          'Coba Mode Demo (data dummy)',
                          style: TextStyle(fontSize: 13),
                        ),
                      ),
                    ),
                  const Positioned(
                    bottom: 64,
                    left: 0,
                    right: 0,
                    child: Text(
                      'Akses staff dan owner :',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: 14,
                        fontStyle: FontStyle.italic,
                      ),
                    ),
                  ),
                  Positioned(
                    bottom: 24,
                    left: 105,
                    child: _RoleButton(
                      auth: auth,
                      label: 'Staff Kasir',
                      role: 'cashier',
                    ),
                  ),
                  Positioned(
                    bottom: 24,
                    left: 215,
                    child: _RoleButton(
                      auth: auth,
                      label: 'Owner',
                      role: 'owner',
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    ),
  );
}

class _GoogleLogin extends StatelessWidget {
  const _GoogleLogin({required this.auth});
  final AuthController auth;

  @override
  Widget build(BuildContext context) {
    if (kIsWeb) {
      if (auth.busy) return const Center(child: CircularProgressIndicator());
      return FutureBuilder<void>(
        future: auth.prepareGoogle(),
        builder: (context, snapshot) {
          if (snapshot.hasError) {
            return Center(
              child: Text(
                'Google Sign-In gagal disiapkan',
                textAlign: TextAlign.center,
                style: TextStyle(color: Colors.white),
              ),
            );
          }
          if (snapshot.connectionState != ConnectionState.done) {
            return const Center(child: CircularProgressIndicator());
          }
          return Center(child: buildWebGoogleButton());
        },
      );
    }
    return FilledButton(
      onPressed: auth.busy ? null : () => auth.signInWithGoogle(),
      style: FilledButton.styleFrom(
        backgroundColor: const Color(0xFFD9D9D9),
        foregroundColor: Colors.black87,
        disabledBackgroundColor: const Color(0xFFB8C0CC),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(5)),
      ),
      child: auth.busy
          ? const SizedBox(
              width: 22,
              height: 22,
              child: CircularProgressIndicator(strokeWidth: 2),
            )
          : Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                SvgPicture.asset(
                  'assets/figma/google_logo.svg',
                  width: 30,
                  height: 30,
                ),
                SizedBox(width: 12),
                Text('Masuk dengan google', style: TextStyle(fontSize: 15)),
              ],
            ),
    );
  }
}

class _RoleButton extends StatelessWidget {
  const _RoleButton({
    required this.auth,
    required this.label,
    required this.role,
  });
  final AuthController auth;
  final String label;
  final String role;

  @override
  Widget build(BuildContext context) => SizedBox(
    width: 75,
    height: 24,
    child: FilledButton(
      onPressed: auth.busy
          ? null
          : () => auth.signInWithGoogle(expectedRole: role),
      style: FilledButton.styleFrom(
        padding: EdgeInsets.zero,
        backgroundColor: _blue,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(5)),
      ),
      child: Text(label, style: const TextStyle(fontSize: 10)),
    ),
  );
}
