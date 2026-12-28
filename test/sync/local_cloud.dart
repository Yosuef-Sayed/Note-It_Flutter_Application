import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:nauta/features/synchronization/cloud_api.dart';
import 'package:path/path.dart' as p;
import 'package:uuid/uuid.dart';

/// The real database of the cloud (migrations, access rules and all) on a
/// throwaway Postgres on this computer. Needs `psql`, `initdb` and `pg_ctl`.
class LocalCloud {
  LocalCloud._(this.dir);
  final String dir;

  static final available =
      Process.runSync('sh', ['-c', 'command -v psql && command -v initdb && command -v pg_ctl']).exitCode == 0;

  static Future<LocalCloud> start() async {
    final r = await Process.run('sh', ['supabase/tests/server.sh', 'start']);
    if (r.exitCode != 0) throw StateError('${r.stderr}');
    return LocalCloud._('${r.stdout}'.trim());
  }

  Future<void> stop() => Process.run('sh', ['supabase/tests/server.sh', 'stop', dir]);

  /// Runs [sql] as the owner of the database, or as a signed-in person the
  /// way the API does it.
  Future<String> sql(String sql, {String? as}) async {
    final run = await Process.start('psql', [
      ...['-X', '-q', '-A', '-t', '-v', 'ON_ERROR_STOP=1', '--single-transaction', '-h', dir],
      ...['-U', 'postgres', '-d', 'postgres', '-f', '-'],
    ]);
    if (as != null) {
      run.stdin.writeln("set local role authenticated; set local request.jwt.claims = '{\"sub\":\"$as\"}';");
    }
    run.stdin.writeln(sql);
    await run.stdin.close();
    final out = run.stdout.transform(utf8.decoder).join(), err = run.stderr.transform(utf8.decoder).join();
    if (await run.exitCode != 0) throw StateError(await err);
    return (await out).trim();
  }

  Future<String> newUser() async {
    final id = const Uuid().v4();
    await sql("insert into auth.users (id, email, email_confirmed_at) values ('$id', '$id@example.com', now())");
    return id;
  }

  Future<void> givePlan(String user, String plan) => sql(
    "select public.srv_apply_purchase('google_play', 'token-$user-$plan', '$user', 'nauta_$plan', 'active', true, "
    "now(), now() + interval '30 days', null, null, null, false)",
  );

  Directory get _objects => Directory(p.join(dir, 'objects'));
  File object(String key) => File(p.join(_objects.path, key.replaceAll('/', '_')));
}

/// One device's connection to it.
class LocalApi implements CloudApi {
  LocalApi(this.cloud, this.userId);
  final LocalCloud cloud;

  String? userId;
  final _users = StreamController<CloudUser?>.broadcast();

  @override
  bool get configured => true;
  @override
  Future<void> start() async {}
  @override
  CloudUser? get user => userId == null ? null : (id: userId!, email: '$userId@example.com');
  @override
  Stream<CloudUser?> get users => _users.stream;

  void signIn(String id) {
    userId = id;
    _users.add(user);
  }

  /// What the library reports once a session can't be renewed.
  void lose() {
    userId = null;
    _users.add(null);
  }

  // Codes and sessions are Supabase's own; the screens are tested apart.
  @override
  Future<void> sendCode(String email) => throw UnimplementedError();
  @override
  Future<void> enterCode(String email, String code) => throw UnimplementedError();

  @override
  Future<void> signOut({bool elsewhere = false}) async {
    if (elsewhere) return;
    userId = null;
    _users.add(null);
  }

  @override
  Future<void> deleteAccount() async {
    if (offline) throw const SocketException('offline');
    await cloud.sql("delete from auth.users where id = '$userId'");
    await signOut();
  }

  @override
  Future<Map<String, dynamic>?> profile() async => (await _list('select * from public.profiles')).firstOrNull;

  @override
  Future<void> saveProfile(Map<String, Object?> values) => throw UnimplementedError();

  @override
  Future<Map<String, dynamic>> checkPurchase([Map<String, Object?>? purchase]) => throw UnimplementedError();

  @override
  CloudProblem problem(Object error) => error is SocketException ? CloudProblem.offline : CloudProblem.other;

  /// Called on the way to the server, to have something happen meanwhile.
  Future<void> Function()? during;
  bool offline = false;
  int calls = 0;

  static String _q(String s) => "'${s.replaceAll("'", "''")}'";
  static String _json(Object v) => '${_q(jsonEncode(v))}::jsonb';

  Future<Object?> _ask(String sql) async {
    if (offline) throw const SocketException('offline');
    calls++;
    final answer = await cloud.sql(sql, as: userId);
    final f = during;
    during = null;
    await f?.call();
    return answer.isEmpty ? null : jsonDecode(answer);
  }

  Future<Map<String, dynamic>> _map(String sql) async => Map<String, dynamic>.from((await _ask(sql))! as Map);
  Future<List<Map<String, dynamic>>> _list(String sql) async => [
    for (final r in (await _ask("select coalesce(json_agg(t), '[]') from ($sql) t"))! as List)
      Map<String, dynamic>.from(r as Map),
  ];

  @override
  Future<Map<String, dynamic>> push(String table, List<Map<String, Object?>> rows) =>
      _map('select public.push_changes(${_q(table)}, ${_json(rows)})');

  @override
  Future<List<Map<String, dynamic>>> pull(String table, {required int after, required int limit}) =>
      _list('select * from public.$table where server_rev > $after order by server_rev limit $limit');

  @override
  Future<List<Map<String, dynamic>>> rows(String table, List<String> ids) =>
      _list('select * from public.$table where id in (${ids.map(_q).join(',')})');

  @override
  Future<Map<String, dynamic>?> vault() async =>
      (await _list('select id, v, recovery_salt, recovery from public.vaults')).firstOrNull;

  @override
  Future<void> saveVault(Map<String, Object?> v) async => await cloud.sql(
    'insert into public.vaults (user_id, id, v, recovery_salt, recovery) '
    "values ('$userId', ${_q('${v['id']}')}, ${v['v']}, ${_q('${v['recovery_salt']}')}, ${_q('${v['recovery']}')}) "
    'on conflict (user_id) do update set id = excluded.id, v = excluded.v, '
    'recovery_salt = excluded.recovery_salt, recovery = excluded.recovery',
    as: userId,
  );

  @override
  Future<Map<String, dynamic>> accountState() => _map('select public.account_state()');
  @override
  Future<Map<String, dynamic>> accountContents() => _map('select public.account_contents()');
  @override
  Future<Map<String, dynamic>> redeem(String code, {String? plan}) =>
      _map('select public.redeem_code(${_q(code)}, ${plan == null ? 'null' : _q(plan)})');
  @override
  Future<Map<String, dynamic>> beginUpload(String id, String sha256, int bytes) =>
      _map('select public.begin_upload(${_q(id)}, ${_q(sha256)}, $bytes)');
  @override
  Future<Map<String, dynamic>> finishUpload(String key) => _map('select public.finish_upload(${_q(key)})');

  @override
  Future<void> upload(String key, File file, String mimeType) async {
    if (offline) throw const SocketException('offline');
    await cloud.sql(
      "insert into storage.objects (bucket_id, name, metadata) values ('media', ${_q(key)}, "
      '${_json({'size': await file.length()})})',
      as: userId,
    );
    final to = cloud.object(key);
    await to.parent.create(recursive: true);
    await file.copy(to.path);
  }

  @override
  Future<void> download(String key, File to) async {
    if (offline) throw const SocketException('offline');
    final found = await _list("select name from storage.objects where bucket_id = 'media' and name = ${_q(key)}");
    if (found.isEmpty) throw const HttpException('not found');
    await cloud.object(key).copy(to.path);
  }

  @override
  Future<void> remove(List<String> keys) async {
    for (final k in keys) {
      await cloud.sql("delete from storage.objects where bucket_id = 'media' and name = ${_q(k)}", as: userId);
      if (await cloud.object(k).exists()) await cloud.object(k).delete();
    }
  }
}

/// Matches when the server refused.
final Matcher isRefused = isA<StateError>();
