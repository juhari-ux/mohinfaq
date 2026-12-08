import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

/// Sesi semasa (null jika belum login). Dikemas kini bila status auth berubah.
final authSessionProvider = StreamProvider<Session?>((ref) async* {
  final auth = Supabase.instance.client.auth;
  yield auth.currentSession;
  await for (final change in auth.onAuthStateChange) {
    yield change.session;
  }
});

final isLoggedInProvider = Provider<bool>((ref) {
  final session = ref.watch(authSessionProvider);
  return session.valueOrNull != null ||
      (session.isLoading &&
          Supabase.instance.client.auth.currentSession != null);
});

class AuthService {
  AuthService(this._auth);
  final GoTrueClient _auth;

  /// Pulangkan null jika berjaya, atau mesej ralat BM.
  Future<String?> signIn(String email, String password) async {
    try {
      await _auth.signInWithPassword(email: email.trim(), password: password);
      return null;
    } on AuthException catch (e) {
      final msg = e.message.toLowerCase();
      if (e.code == 'email_not_confirmed' || msg.contains('not confirmed')) {
        return 'E-mel belum disahkan. Sila semak e-mel anda dan klik pautan pengesahan.';
      }
      if (e.code == 'invalid_credentials' ||
          e.statusCode == '400' ||
          e.statusCode == '401' ||
          msg.contains('invalid')) {
        return 'E-mel atau kata laluan salah';
      }
      return 'Log masuk gagal. Sila cuba lagi.';
    } catch (_) {
      return 'Tiada sambungan internet. Sila cuba lagi.';
    }
  }

  /// Pulangkan null jika berjaya, atau mesej ralat BM.
  Future<String?> signUp(String fullName, String email, String password) async {
    try {
      final res = await _auth.signUp(
        email: email.trim(),
        password: password,
        data: {'full_name': fullName.trim()},
      );
      // Supabase pulang pengguna tanpa identiti bagi e-mel yang sudah wujud
      // (elak pendedahan akaun).
      final identities = res.user?.identities;
      if (identities != null && identities.isEmpty) {
        return 'E-mel ini sudah didaftarkan. Sila log masuk.';
      }
      return null;
    } on AuthException catch (e) {
      final msg = e.message.toLowerCase();
      if (e.code == 'user_already_exists' || msg.contains('already')) {
        return 'E-mel ini sudah didaftarkan. Sila log masuk.';
      }
      if (e.code == 'weak_password' || msg.contains('password')) {
        return 'Kata laluan terlalu pendek (minimum 6 aksara).';
      }
      if (e.code == 'email_address_invalid' || msg.contains('email')) {
        return 'Alamat e-mel tidak sah.';
      }
      return 'Pendaftaran gagal. Sila cuba lagi.';
    } catch (_) {
      return 'Tiada sambungan internet. Sila cuba lagi.';
    }
  }

  Future<void> signOut() => _auth.signOut();
}

final authServiceProvider = Provider<AuthService>((ref) {
  return AuthService(Supabase.instance.client.auth);
});

/// Profil pengguna semasa. Null jika belum login atau baris profil tiada.
class UserProfile {
  const UserProfile({required this.role, this.fullName});
  final String role;
  final String? fullName;

  bool get canEdit => role == 'editor' || role == 'admin';
  bool get isAdmin => role == 'admin';
}

final userProfileProvider = FutureProvider<UserProfile?>((ref) async {
  final session = ref.watch(authSessionProvider).valueOrNull ??
      Supabase.instance.client.auth.currentSession;
  final uid = session?.user.id;
  if (uid == null) return null;
  final row = await Supabase.instance.client
      .from('profiles')
      .select('role, full_name')
      .eq('id', uid)
      .maybeSingle();
  if (row == null) return null;
  return UserProfile(
    role: (row['role'] as String?) ?? 'pending',
    fullName: row['full_name'] as String?,
  );
});
