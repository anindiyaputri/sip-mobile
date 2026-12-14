import 'dart:convert';
import 'dart:isolate';
import 'dart:math';

import 'package:crypto/crypto.dart';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite/sqflite.dart';

import 'library_database.dart';

const defaultPbkdf2Iterations = 10000;

enum UserRole {
  petugas,
  siswa;

  String get label => switch (this) {
    UserRole.petugas => 'Petugas',
    UserRole.siswa => 'Siswa',
  };

  static UserRole? tryParse(String? raw) {
    switch (raw) {
      case 'petugas':
      case 'admin':
        return UserRole.petugas;
      case 'siswa':
      case 'guru':
        return UserRole.siswa;
      default:
        return null;
    }
  }
}

class UserAccount {
  const UserAccount({
    required this.id,
    required this.login,
    required this.role,
    this.memberId,
  });

  final String id;
  final String login;
  final UserRole role;
  final int? memberId;
}

class AuthenticatedSession {
  const AuthenticatedSession._(this.account);

  final UserAccount account;

  String get userId => account.id;
  String get login => account.login;
  UserRole get role => account.role;
  int? get memberId => account.memberId;
}

class UserAccountStore {
  UserAccountStore({
    this.useIsolates = true,
    this.pbkdf2Iterations = defaultPbkdf2Iterations,
    this.databasePath,
    this.factory,
  });

  final bool useIsolates;
  final int pbkdf2Iterations;
  final String? databasePath;
  final DatabaseFactory? factory;

  static const _legacyStorageKey = 'sip_mobile_accounts_v1';
  static const _demoSeedKey = 'demo_accounts_seeded_v2';
  Future<Database>? _databaseFuture;

  Future<Database> get _database => _databaseFuture ??= openLibraryDatabase(
    databasePath: databasePath,
    factory: factory,
  );

  Future<bool> hasAccounts() async => (await _readAccounts()).isNotEmpty;

  Future<void> ensureDemoAccounts() async {
    final database = await _database;
    final seeded = await database.query(
      'app_metadata',
      where: 'key = ?',
      whereArgs: [_demoSeedKey],
      limit: 1,
    );
    if (seeded.isNotEmpty) return;

    final accounts = await _readAccounts();
    if (accounts.isEmpty) {
      const demoAccounts = [
        (
          login: 'petugas@email.com',
          password: 'petugas123',
          role: UserRole.petugas,
          memberId: null,
        ),
        (
          login: 'siswa@email.com',
          password: 'siswa123',
          role: UserRole.siswa,
          memberId: 2,
        ),
      ];

      for (final demo in demoAccounts) {
        final account = await _newAccount(
          login: demo.login,
          password: demo.password,
          role: demo.role,
          memberId: demo.memberId,
        );
        await database.insert('users', account.toRow());
      }
    }

    await database.insert(
      'app_metadata',
      {'key': _demoSeedKey, 'value': '1'},
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  Future<AuthenticatedSession> authenticate(
    String login,
    String password,
  ) async {
    final normalizedLogin = _normalizeLogin(login);
    final accounts = await _readAccounts();
    _StoredAccount? account;
    for (final candidate in accounts) {
      if (_normalizeLogin(candidate.login) == normalizedLogin) {
        account = candidate;
        break;
      }
    }

    if (account == null ||
        !_matchesPassword(
          account,
          await _deriveAccountPassword(
            password,
            account.salt,
            iterations: pbkdf2Iterations,
            useIsolate: _shouldUseIsolate,
          ),
        )) {
      throw const FormatException(
        'Email/username atau kata sandi tidak valid.',
      );
    }

    return AuthenticatedSession._(account.publicAccount);
  }

  Future<UserAccount> createInitialPetugas({
    required String login,
    required String password,
  }) async {
    final accounts = await _readAccounts();
    if (accounts.isNotEmpty) {
      throw StateError('Akun Petugas awal sudah dibuat.');
    }
    _validateCredentials(login, password);
    final account = await _newAccount(
      login: login,
      password: password,
      role: UserRole.petugas,
    );
    final database = await _database;
    await database.insert('users', account.toRow());
    return account.publicAccount;
  }

  Future<List<UserAccount>> listAccounts(AuthenticatedSession session) async {
    final accounts = await _readAccounts();
    _requirePetugas(session, accounts);
    return accounts.map((account) => account.publicAccount).toList();
  }

  Future<UserAccount> createAccount({
    required AuthenticatedSession session,
    required String login,
    required String password,
    required UserRole role,
    int? memberId,
  }) async {
    final accounts = await _readAccounts();
    _requirePetugas(session, accounts);
    _validateCredentials(login, password);
    if (accounts.any(
      (account) => _normalizeLogin(account.login) == _normalizeLogin(login),
    )) {
      throw const FormatException('Email/username sudah digunakan.');
    }
    if (memberId != null &&
        accounts.any((account) => account.memberId == memberId)) {
      throw const FormatException(
        'Anggota tersebut sudah ditautkan ke akun lain.',
      );
    }

    final account = await _newAccount(
      login: login,
      password: password,
      role: role,
      memberId: memberId,
    );
    final database = await _database;
    await database.insert('users', account.toRow());
    return account.publicAccount;
  }

  Future<void> updateAccount({
    required AuthenticatedSession session,
    required String userId,
    required UserRole role,
    required int? memberId,
    String? newPassword,
  }) async {
    final accounts = await _readAccounts();
    _requirePetugas(session, accounts);
    final index = accounts.indexWhere((account) => account.id == userId);
    if (index < 0) throw StateError('Akun tidak ditemukan.');
    if (session.userId == userId && role != UserRole.petugas) {
      throw StateError(
        'Peran akun Petugas yang sedang digunakan tidak dapat diubah.',
      );
    }
    if (memberId != null &&
        accounts.any(
          (account) => account.memberId == memberId && account.id != userId,
        )) {
      throw const FormatException(
        'Anggota tersebut sudah ditautkan ke akun lain.',
      );
    }
    if (accounts[index].role == UserRole.petugas &&
        role != UserRole.petugas &&
        accounts.where((account) => account.role == UserRole.petugas).length ==
            1) {
      throw StateError('Minimal satu akun Petugas harus tetap tersedia.');
    }

    var updated = accounts[index].withRoleAndMember(role, memberId);
    if (newPassword != null && newPassword.isNotEmpty) {
      _validatePassword(newPassword);
      updated = await updated.withPassword(
        newPassword,
        iterations: pbkdf2Iterations,
        useIsolate: _shouldUseIsolate,
      );
    }
    final database = await _database;
    await database.update(
      'users',
      updated.toRow(),
      where: 'id = ?',
      whereArgs: [userId],
    );
  }

  Future<void> changePassword({
    required AuthenticatedSession session,
    required String currentPassword,
    required String newPassword,
  }) async {
    final accounts = await _readAccounts();
    final index = accounts.indexWhere((account) => account.id == session.userId);
    if (index < 0) throw StateError('Akun tidak ditemukan.');
    final current = accounts[index];

    final currentHash = await _deriveAccountPassword(
      currentPassword,
      current.salt,
      iterations: pbkdf2Iterations,
      useIsolate: _shouldUseIsolate,
    );
    if (!_matchesPassword(current, currentHash)) {
      throw const FormatException('Kata sandi saat ini tidak sesuai.');
    }

    _validatePassword(newPassword);
    final updated = await current.withPassword(
      newPassword,
      iterations: pbkdf2Iterations,
      useIsolate: _shouldUseIsolate,
    );
    final database = await _database;
    await database.update(
      'users',
      updated.toRow(),
      where: 'id = ?',
      whereArgs: [current.id],
    );
  }

  Future<void> deleteAccount({
    required AuthenticatedSession session,
    required String userId,
  }) async {
    final accounts = await _readAccounts();
    _requirePetugas(session, accounts);
    if (session.userId == userId) {
      throw StateError('Akun yang sedang digunakan tidak dapat dihapus.');
    }
    final index = accounts.indexWhere((account) => account.id == userId);
    if (index < 0) throw StateError('Akun tidak ditemukan.');
    if (accounts[index].role == UserRole.petugas &&
        accounts.where((account) => account.role == UserRole.petugas).length ==
            1) {
      throw StateError('Minimal satu akun Petugas harus tetap tersedia.');
    }
    final database = await _database;
    await database.delete('users', where: 'id = ?', whereArgs: [userId]);
  }

  Future<String?> userIdForMember(int memberId) async {
    for (final account in await _readAccounts()) {
      if (account.memberId == memberId) return account.id;
    }
    return null;
  }

  Future<void> close() async {
    final future = _databaseFuture;
    _databaseFuture = null;
    if (future != null) await (await future).close();
  }

  bool get _shouldUseIsolate => useIsolates && !kIsWeb;

  Future<_StoredAccount> _newAccount({
    required String login,
    required String password,
    required UserRole role,
    int? memberId,
  }) async {
    final random = Random.secure();
    final salt = base64UrlEncode(
      List<int>.generate(16, (_) => random.nextInt(256)),
    );
    final normalizedLogin = login.trim();
    return _StoredAccount(
      id: 'usr_${List<int>.generate(16, (_) => random.nextInt(256)).map((byte) => byte.toRadixString(16).padLeft(2, '0')).join()}',
      login: normalizedLogin,
      role: role,
      memberId: memberId,
      salt: salt,
      passwordHash: await _deriveAccountPassword(
        password,
        salt,
        iterations: pbkdf2Iterations,
        useIsolate: _shouldUseIsolate,
      ),
    );
  }

  Future<List<_StoredAccount>> _readAccounts() async {
    final database = await _database;
    final rows = await database.query('users', orderBy: 'login');
    if (rows.isNotEmpty) {
      return rows.map(_StoredAccount.fromRow).toList();
    }

    // One-time migration from legacy SharedPreferences storage if present.
    final preferences = await SharedPreferences.getInstance();
    final legacyJson = preferences.getString(_legacyStorageKey);
    if (legacyJson == null) return [];

    try {
      final decoded = jsonDecode(legacyJson);
      if (decoded is Map<String, dynamic> && decoded['accounts'] is List) {
        final migrated = <_StoredAccount>[];
        for (final item in decoded['accounts'] as List) {
          if (item is Map<String, dynamic>) {
            final account = _StoredAccount.fromLegacyJson(item);
            if (account != null) migrated.add(account);
          }
        }
        if (migrated.isNotEmpty) {
          await database.transaction((txn) async {
            for (final acc in migrated) {
              await txn.insert(
                'users',
                acc.toRow(),
                conflictAlgorithm: ConflictAlgorithm.ignore,
              );
            }
          });
          await preferences.remove(_legacyStorageKey);
          final refreshed = await database.query('users', orderBy: 'login');
          return refreshed.map(_StoredAccount.fromRow).toList();
        }
      }
    } on FormatException {
      // Ignore corrupted legacy data and fall back to fresh SQLite state.
    }
    return [];
  }

  void _requirePetugas(
    AuthenticatedSession session,
    List<_StoredAccount> accounts,
  ) {
    final currentAccount = accounts.where(
      (account) => account.id == session.userId,
    );
    if (session.role != UserRole.petugas ||
        currentAccount.length != 1 ||
        currentAccount.single.role != UserRole.petugas) {
      throw StateError('Akses hanya tersedia untuk Petugas.');
    }
  }

  void _validateCredentials(String login, String password) {
    if (login.trim().isEmpty) {
      throw const FormatException('Email/username wajib diisi.');
    }
    _validatePassword(password);
  }

  void _validatePassword(String password) {
    if (password.length < 8) {
      throw const FormatException(
        'Kata sandi harus terdiri dari minimal 8 karakter.',
      );
    }
  }

  String _normalizeLogin(String login) => login.trim().toLowerCase();

  bool _matchesPassword(_StoredAccount account, String candidate) {
    final expectedBytes = base64Url.decode(account.passwordHash);
    final candidateBytes = base64Url.decode(candidate);
    if (expectedBytes.length != candidateBytes.length) return false;
    var difference = 0;
    for (var index = 0; index < expectedBytes.length; index++) {
      difference |= expectedBytes[index] ^ candidateBytes[index];
    }
    return difference == 0;
  }
}

class _StoredAccount {
  const _StoredAccount({
    required this.id,
    required this.login,
    required this.role,
    required this.salt,
    required this.passwordHash,
    this.memberId,
  });

  final String id;
  final String login;
  final UserRole role;
  final int? memberId;
  final String salt;
  final String passwordHash;

  UserAccount get publicAccount =>
      UserAccount(id: id, login: login, role: role, memberId: memberId);

  _StoredAccount withRoleAndMember(UserRole role, int? memberId) =>
      _StoredAccount(
        id: id,
        login: login,
        role: role,
        memberId: memberId,
        salt: salt,
        passwordHash: passwordHash,
      );

  Future<_StoredAccount> withPassword(
    String password, {
    required int iterations,
    required bool useIsolate,
  }) async {
    final random = Random.secure();
    final salt = base64UrlEncode(
      List<int>.generate(16, (_) => random.nextInt(256)),
    );
    final hash = await _deriveAccountPassword(
      password,
      salt,
      iterations: iterations,
      useIsolate: useIsolate,
    );
    return _StoredAccount(
      id: id,
      login: login,
      role: role,
      memberId: memberId,
      salt: salt,
      passwordHash: hash,
    );
  }

  Map<String, Object?> toRow() => {
    'id': id,
    'login': login,
    'role': role.name,
    'member_id': memberId,
    'salt': salt,
    'password_hash': passwordHash,
  };

  factory _StoredAccount.fromRow(Map<String, Object?> row) {
    final id = row['id']! as String;
    final login = row['login']! as String;
    final roleName = row['role']! as String;
    final memberId = row['member_id'] as int?;
    final salt = row['salt']! as String;
    final passwordHash = row['password_hash']! as String;
    final role = UserRole.tryParse(roleName);
    if (role == null) {
      throw const FormatException('Data akun lokal memiliki peran tidak valid.');
    }
    return _StoredAccount(
      id: id,
      login: login,
      role: role,
      memberId: memberId,
      salt: salt,
      passwordHash: passwordHash,
    );
  }

  static _StoredAccount? fromLegacyJson(Map<String, dynamic> json) {
    final id = json['id'];
    final login = json['login'];
    final roleName = json['role'];
    final memberId = json['memberId'];
    final salt = json['salt'];
    final passwordHash = json['passwordHash'];
    final role = UserRole.tryParse(roleName is String ? roleName : null);
    if (id is! String ||
        id.isEmpty ||
        login is! String ||
        login.trim().isEmpty ||
        role == null ||
        (memberId != null && memberId is! int) ||
        salt is! String ||
        passwordHash is! String) {
      return null;
    }
    return _StoredAccount(
      id: id,
      login: login,
      role: role,
      memberId: memberId as int?,
      salt: salt,
      passwordHash: passwordHash,
    );
  }
}

Future<String> _deriveAccountPassword(
  String password,
  String salt, {
  required int iterations,
  required bool useIsolate,
}) {
  if (!useIsolate) {
    return Future.value(
      _deriveAccountPasswordInIsolate(password, salt, iterations),
    );
  }
  return Isolate.run(
    () => _deriveAccountPasswordInIsolate(password, salt, iterations),
  );
}

String _deriveAccountPasswordInIsolate(
  String password,
  String salt,
  int iterations,
) {
  final hmac = Hmac(sha256, utf8.encode(password));
  final saltBytes = base64Url.decode(salt);
  var block = hmac.convert([...saltBytes, 0, 0, 0, 1]).bytes;
  final derived = List<int>.from(block);
  for (var iteration = 1; iteration < iterations; iteration++) {
    block = hmac.convert(block).bytes;
    for (var byte = 0; byte < derived.length; byte++) {
      derived[byte] ^= block[byte];
    }
  }
  return base64UrlEncode(derived);
}
