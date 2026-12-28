import 'dart:async';
import 'dart:io';

import 'package:nauta/features/synchronization/cloud_api.dart';

/// A cloud that is empty and says yes, for tests of screens. What the real
/// one does is tested in test/sync.
class FakeCloud implements CloudApi {
  FakeCloud({
    this.signedInAs,
    this.state = const {
      'plan': 'basic',
      'text_used': 1200000,
      'text_limit': 26214400,
      'media_used': 0,
      'media_limit': 52428800,
      'max_file': 52428800,
    },
  });

  String? signedInAs;
  Map<String, dynamic> state;

  /// The code that works.
  static const code = '12345678';
  final sent = <String>[];
  final saved = <Map<String, Object?>>[];
  final redeemed = <String>[];
  Map<String, dynamic> answer = const {'error': 'invalid'};

  /// Once a plan has been named.
  Map<String, dynamic>? answerFor;
  Map<String, dynamic> contents = const {'notes': 0, 'tasks': 0, 'cards': 0, 'others': 0};
  Object? fail;
  final _users = StreamController<CloudUser?>.broadcast();

  @override
  bool get configured => true;
  @override
  Future<void> start() async {}
  @override
  CloudUser? get user => signedInAs == null ? null : (id: 'user-1', email: signedInAs!);
  @override
  Stream<CloudUser?> get users => _users.stream;

  Future<void> _check() async {
    if (fail case final f?) throw f;
  }

  @override
  Future<void> sendCode(String email) async {
    await _check();
    sent.add(email);
  }

  @override
  Future<void> enterCode(String email, String code) async {
    await _check();
    if (code != FakeCloud.code) throw const FormatException('wrong');
    signedInAs = email;
    _users.add(user);
  }

  @override
  Future<void> signOut({bool elsewhere = false}) async {
    if (elsewhere) return;
    signedInAs = null;
    _users.add(null);
  }

  @override
  Future<void> deleteAccount() => signOut();
  @override
  Future<Map<String, dynamic>?> profile() async => {'email_daily': false, 'email_overdue': true};
  @override
  Future<void> saveProfile(Map<String, Object?> values) async {
    await _check();
    saved.add(values);
  }

  @override
  Future<Map<String, dynamic>> accountState() async => state;
  @override
  Future<Map<String, dynamic>> accountContents() async {
    await _check();
    return contents;
  }

  @override
  Future<Map<String, dynamic>> redeem(String code, {String? plan}) async {
    await _check();
    redeemed.add(plan == null ? code : '$code for $plan');
    return plan == null ? answer : answerFor ?? answer;
  }

  @override
  Future<Map<String, dynamic>> checkPurchase([Map<String, Object?>? purchase]) async => const {'ok': true};
  @override
  Future<Map<String, dynamic>> push(String table, List<Map<String, Object?>> rows) async => {
    'applied': [
      for (final (i, r) in rows.indexed) {'id': r['id'], 'rev': i + 1},
    ],
    'conflicts': const <Object?>[],
    'rejected': const <Object?>[],
  };
  @override
  Future<List<Map<String, dynamic>>> pull(String table, {required int after, required int limit}) async => const [];
  @override
  Future<List<Map<String, dynamic>>> rows(String table, List<String> ids) async => const [];
  @override
  Future<Map<String, dynamic>?> vault() async => null;
  @override
  Future<void> saveVault(Map<String, Object?> v) async {}
  @override
  Future<Map<String, dynamic>> beginUpload(String id, String sha256, int bytes) => throw UnimplementedError();
  @override
  Future<void> upload(String key, File file, String mimeType) => throw UnimplementedError();
  @override
  Future<Map<String, dynamic>> finishUpload(String key) => throw UnimplementedError();
  @override
  Future<void> download(String key, File to) => throw UnimplementedError();
  @override
  Future<void> remove(List<String> keys) async {}

  @override
  CloudProblem problem(Object error) => switch (error) {
    SocketException() => CloudProblem.offline,
    FormatException() => CloudProblem.wrongCode,
    _ => CloudProblem.other,
  };
}
