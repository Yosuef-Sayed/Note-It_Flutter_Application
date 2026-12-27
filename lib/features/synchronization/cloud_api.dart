import 'dart:io';

import 'package:supabase_flutter/supabase_flutter.dart';

/// Everything the app asks of the server. The engine and the tests know only
/// this.
abstract interface class CloudApi {
  /// The signed-in account, or null.
  String? get userId;

  Future<Map<String, dynamic>> push(String table, List<Map<String, Object?>> rows);

  /// Rows numbered higher than [after], lowest first.
  Future<List<Map<String, dynamic>>> pull(String table, {required int after, required int limit});
  Future<List<Map<String, dynamic>>> rows(String table, List<String> ids);

  Future<Map<String, dynamic>?> vault();
  Future<void> saveVault(Map<String, Object?> v);

  Future<Map<String, dynamic>> accountState();
  Future<Map<String, dynamic>> redeem(String code);

  Future<Map<String, dynamic>> beginUpload(String id, String sha256, int bytes);
  Future<void> upload(String key, File file, String mimeType);
  Future<Map<String, dynamic>> finishUpload(String key);
  Future<void> download(String key, File to);
  Future<void> remove(List<String> keys);
}

class SupabaseApi implements CloudApi {
  const SupabaseApi();
  SupabaseClient get _c => Supabase.instance.client;

  static const _bucket = 'media';

  @override
  String? get userId => _c.auth.currentUser?.id;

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
    'user_id': userId,
    'updated_at': DateTime.now().toUtc().toIso8601String(),
  }, onConflict: 'user_id');

  @override
  Future<Map<String, dynamic>> accountState() => _rpc('account_state');

  @override
  Future<Map<String, dynamic>> redeem(String code) => _rpc('redeem_code', {'p_code': code});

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
}
