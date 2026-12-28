import 'dart:async';
import 'dart:io';

import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

/// Build-time configuration, passed with --dart-define-from-file. The
/// publishable key is meant to be public (access is decided by the rules in
/// the database); the secret key is never part of the app.
abstract final class SupabaseConfig {
  static const url = String.fromEnvironment('SUPABASE_URL');
  static const key = String.fromEnvironment('SUPABASE_PUBLISHABLE_KEY');
  static bool get isConfigured => url.startsWith('https://') && key.isNotEmpty;
}

typedef CloudUser = ({String id, String email});

/// What went wrong, as far as it makes a difference to people.
enum CloudProblem { offline, wrongCode, tooOften, badEmail, other }

/// Everything the app asks of the server. The rest of the app and the tests
/// know only this.
abstract interface class CloudApi {
  bool get configured;
  Future<void> start();

  /// The signed-in account, or null.
  CloudUser? get user;
  Stream<CloudUser?> get users;

  /// Emails a one-time code. A new address gets an account with it.
  Future<void> sendCode(String email);
  Future<void> enterCode(String email, String code);
  Future<void> signOut({bool elsewhere = false});
  Future<void> deleteAccount();

  Future<Map<String, dynamic>?> profile();
  Future<void> saveProfile(Map<String, Object?> values);

  Future<Map<String, dynamic>> push(String table, List<Map<String, Object?>> rows);

  /// Rows numbered higher than [after], lowest first.
  Future<List<Map<String, dynamic>>> pull(String table, {required int after, required int limit});
  Future<List<Map<String, dynamic>>> rows(String table, List<String> ids);

  Future<Map<String, dynamic>?> vault();
  Future<void> saveVault(Map<String, Object?> v);

  Future<Map<String, dynamic>> accountState();

  /// How much the signed-in account holds, before this phone is connected.
  Future<Map<String, dynamic>> accountContents();

  /// A code for several plans asks which one before it is used up.
  Future<Map<String, dynamic>> redeem(String code, {String? plan});

  /// Has the server check a purchase with the store. Without [purchase] it
  /// looks again at those it knows.
  Future<Map<String, dynamic>> checkPurchase([Map<String, Object?>? purchase]);

  Future<Map<String, dynamic>> beginUpload(String id, String sha256, int bytes);
  Future<void> upload(String key, File file, String mimeType);
  Future<Map<String, dynamic>> finishUpload(String key);
  Future<void> download(String key, File to);
  Future<void> remove(List<String> keys);

  CloudProblem problem(Object error);
}

/// The session, in the platform's keystore instead of plain preferences.
class SecureSessionStorage extends LocalStorage {
  const SecureSessionStorage();
  static const _storage = FlutterSecureStorage();
  static const _key = 'noteit.supabase.session';

  @override
  Future<void> initialize() async {}
  @override
  Future<bool> hasAccessToken() async => (await _storage.read(key: _key)) != null;
  @override
  Future<String?> accessToken() => _storage.read(key: _key);
  @override
  Future<void> persistSession(String persistSessionString) => _storage.write(key: _key, value: persistSessionString);
  @override
  Future<void> removePersistedSession() => _storage.delete(key: _key);
}

class SupabaseApi implements CloudApi {
  const SupabaseApi();
  SupabaseClient get _c => Supabase.instance.client;

  static const _bucket = 'media';

  @override
  bool get configured => SupabaseConfig.isConfigured;

  @override
  Future<void> start() => Supabase.initialize(
    url: SupabaseConfig.url,
    publishableKey: SupabaseConfig.key,
    authOptions: const FlutterAuthClientOptions(localStorage: SecureSessionStorage(), detectSessionInUri: false),
    debug: false,
  );

  static CloudUser? _user(User? u) => u == null ? null : (id: u.id, email: u.email ?? '');

  @override
  CloudUser? get user => _user(_c.auth.currentUser);
  @override
  Stream<CloudUser?> get users => _c.auth.onAuthStateChange.map((s) => _user(s.session?.user));

  @override
  Future<void> sendCode(String email) => _c.auth.signInWithOtp(email: email);

  @override
  Future<void> enterCode(String email, String code) =>
      _c.auth.verifyOTP(type: OtpType.email, email: email, token: code);

  @override
  Future<void> signOut({bool elsewhere = false}) =>
      _c.auth.signOut(scope: elsewhere ? SignOutScope.others : SignOutScope.local);

  @override
  Future<void> deleteAccount() async {
    final r = await _c.functions.invoke('delete-account');
    if (r.status != 200) throw HttpException('status ${r.status}');
    await _c.auth.signOut(scope: SignOutScope.local);
  }

  @override
  Future<Map<String, dynamic>?> profile() => _c.from('profiles').select().maybeSingle();

  @override
  Future<void> saveProfile(Map<String, Object?> values) =>
      _c.from('profiles').upsert({...values, 'user_id': user!.id}, onConflict: 'user_id');

  Future<Map<String, dynamic>> _rpc(String name, [Map<String, Object?>? params]) async =>
      Map<String, dynamic>.from(await _c.rpc<Object?>(name, params: params) as Map);

  @override
  Future<Map<String, dynamic>> push(String table, List<Map<String, Object?>> rows) =>
      _rpc('push_changes', {'p_table': table, 'p_rows': rows});

  @override
  Future<List<Map<String, dynamic>>> pull(String table, {required int after, required int limit}) =>
      _c.from(table).select().gt('server_rev', after).order('server_rev', ascending: true).limit(limit);

  @override
  Future<List<Map<String, dynamic>>> rows(String table, List<String> ids) =>
      _c.from(table).select().inFilter('id', ids);

  @override
  Future<Map<String, dynamic>?> vault() => _c.from('vaults').select('id, v, recovery_salt, recovery').maybeSingle();

  @override
  Future<void> saveVault(Map<String, Object?> v) => _c.from('vaults').upsert({
    ...v,
    'user_id': user!.id,
    'updated_at': DateTime.now().toUtc().toIso8601String(),
  }, onConflict: 'user_id');

  @override
  Future<Map<String, dynamic>> accountState() => _rpc('account_state');

  @override
  Future<Map<String, dynamic>> accountContents() => _rpc('account_contents');

  @override
  Future<Map<String, dynamic>> redeem(String code, {String? plan}) =>
      _rpc('redeem_code', {'p_code': code, 'p_plan': plan});

  @override
  Future<Map<String, dynamic>> checkPurchase([Map<String, Object?>? purchase]) async {
    try {
      final r = await _c.functions.invoke('verify-purchase', body: purchase ?? const <String, Object?>{});
      return Map<String, dynamic>.from(r.data as Map);
    } on FunctionException catch (e) {
      if (e.details case final Map m when m['error'] is String) return Map<String, dynamic>.from(m);
      rethrow;
    }
  }

  @override
  Future<Map<String, dynamic>> beginUpload(String id, String sha256, int bytes) =>
      _rpc('begin_upload', {'p_id': id, 'p_sha256': sha256, 'p_bytes': bytes});

  @override
  Future<void> upload(String key, File file, String mimeType) =>
      _c.storage.from(_bucket).upload(key, file, fileOptions: FileOptions(contentType: mimeType));

  @override
  Future<Map<String, dynamic>> finishUpload(String key) => _rpc('finish_upload', {'p_key': key});

  /// Through a link that works for a few minutes, so that the file goes to
  /// disk as it arrives instead of being held in memory.
  @override
  Future<void> download(String key, File to) async {
    final url = await _c.storage.from(_bucket).createSignedUrl(key, 600);
    final client = HttpClient()..connectionTimeout = const Duration(seconds: 20);
    try {
      final response = await (await client.getUrl(Uri.parse(url))).close();
      if (response.statusCode != 200) throw HttpException('status ${response.statusCode}');
      await response.pipe(to.openWrite());
    } finally {
      client.close(force: true);
    }
  }

  @override
  Future<void> remove(List<String> keys) => _c.storage.from(_bucket).remove(keys);

  @override
  CloudProblem problem(Object error) => switch (error) {
    AuthRetryableFetchException() || SocketException() || TimeoutException() => CloudProblem.offline,
    AuthException(statusCode: '429') => CloudProblem.tooOften,
    AuthException(code: 'otp_expired' || 'invalid_credentials') => CloudProblem.wrongCode,
    AuthException(code: 'email_address_invalid' || 'validation_failed') => CloudProblem.badEmail,
    // The HTTP client's own type for a lost connection, whatever its package.
    _ when '$error'.contains('ClientException') || '$error'.contains('SocketException') => CloudProblem.offline,
    _ => CloudProblem.other,
  };
}
