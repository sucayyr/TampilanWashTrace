import '../auth/models.dart';

/// Pesan ramah pengguna untuk error auth service + WashTrace API.
/// Error selain [ApiException] tidak ditampilkan mentah ke pengguna.
String apiErrorText(Object e) {
  if (e is! ApiException) return 'Terjadi kesalahan. Coba lagi.';
  final rid = e.requestId == null ? '' : '\n(ID: ${e.requestId})';
  switch (e.code) {
    case ApiException.network:
      return 'Tidak dapat terhubung ke server. Periksa koneksi lalu coba lagi.';
    case 'GOOGLE_TOKEN_INVALID':
      return 'Login Google tidak dapat diverifikasi. Silakan coba lagi.';
    case 'ACCOUNT_DISABLED':
      return 'Akun ini tidak dapat digunakan.';
    case 'UNAUTHENTICATED':
    case 'REFRESH_TOKEN_INVALID':
      return 'Sesi berakhir. Silakan login kembali.';
    case 'FORBIDDEN':
      return 'Server menolak: akun ini belum terdaftar dengan peran yang '
          'dibutuhkan untuk data/aksi ini.';
    case 'RATE_LIMITED':
      return 'Terlalu banyak percobaan. Tunggu sebentar lalu coba lagi.';
    case 'AUTH_PROVIDER_UNAVAILABLE':
    case 'AUTH_SERVICE_UNAVAILABLE':
    case 'SERVICE_UNAVAILABLE':
      return 'Layanan sedang sibuk. Coba lagi nanti.';
    case 'VALIDATION_ERROR':
      final f = e.fields;
      if (f != null && f.isNotEmpty) {
        return 'Data tidak valid:\n'
            '${f.entries.map((x) => '• ${x.key}: ${x.value}').join('\n')}';
      }
      return 'Data tidak valid. ${e.message}';
    case 'ORDER_NOT_FOUND':
      return 'Pesanan tidak ditemukan.';
    case 'SERVICE_NOT_FOUND':
      return 'Layanan tidak ditemukan atau tidak aktif.';
    case 'ORDER_VERSION_CONFLICT':
      return 'Pesanan sudah diubah petugas lain. Muat ulang lalu coba lagi.';
    case 'INVALID_STATUS_TRANSITION':
      return 'Perubahan status tidak sesuai alur layanan.';
    case 'ORDER_FINALIZED':
      return 'Pesanan sudah selesai dan tidak bisa diubah.';
    case 'PAYMENT_ALREADY_RECORDED':
      return 'Pelunasan sudah tercatat.';
    case 'PAYMENT_AMOUNT_MISMATCH':
      return 'Nominal pembayaran tidak sama dengan total pesanan.';
    case 'CUSTOMER_LINK_INVALID':
      return 'Kode penghubung akun tidak valid atau kedaluwarsa.';
    case 'CUSTOMER_ALREADY_LINKED':
      return 'Pesanan sudah tertaut ke akun pelanggan.';
    case 'LINK_CODE_REISSUE_REQUIRED':
      return 'Kode sebelumnya masih aktif. Terbitkan ulang kode.';
    case 'IDEMPOTENCY_KEY_REUSED':
      return 'Permintaan ganda terdeteksi. Ulangi dari awal.';
    case 'ROLE_MISMATCH':
    case 'ROLE_MISSING':
    case 'ROLE_UNKNOWN':
      return e.message;
    default:
      return '${e.message} (${e.code})$rid';
  }
}
