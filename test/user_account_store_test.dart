import 'dart:io';

import 'package:flutter_application_1/services/user_account_store.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

void main() {
  late Directory tempDir;
  late UserAccountStore store;
  late AuthenticatedSession petugas;

  setUpAll(() {
    sqfliteFfiInit();
  });

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    tempDir = await Directory.systemTemp.createTemp('sip-account-store-test-');
    store = UserAccountStore(
      useIsolates: false,
      pbkdf2Iterations: 100,
      databasePath: '${tempDir.path}${Platform.pathSeparator}accounts.db',
      factory: databaseFactoryFfi,
    );
    final account = await store.createInitialPetugas(
      login: 'petugas@school.test',
      password: 'petugas-pass-123',
    );
    petugas = await store.authenticate(account.login, 'petugas-pass-123');
  });

  tearDown(() async {
    await store.close();
    if (await tempDir.exists()) {
      await tempDir.delete(recursive: true);
    }
  });

  test('account credentials persist roles and stable generated IDs', () async {
    final student = await store.createAccount(
      session: petugas,
      login: 'siswa.satu',
      password: 'student-pass-123',
      role: UserRole.siswa,
      memberId: 8,
    );

    final authenticatedStudent = await store.authenticate(
      ' SISWA.SATU ',
      'student-pass-123',
    );

    expect(authenticatedStudent.userId, student.id);
    expect(authenticatedStudent.role, UserRole.siswa);
    expect(authenticatedStudent.memberId, 8);
    expect(await store.hasAccounts(), isTrue);
  });

  test(
    'demo accounts authenticate with Petugas and Siswa roles and are not overwritten',
    () async {
      final demoDir = await Directory.systemTemp.createTemp('sip-demo-test-');
      final demoStore = UserAccountStore(
        useIsolates: false,
        pbkdf2Iterations: 100,
        databasePath: '${demoDir.path}${Platform.pathSeparator}demo.db',
        factory: databaseFactoryFfi,
      );
      try {
        await demoStore.ensureDemoAccounts();

        const demoAccounts = [
          (
            login: 'petugas@email.com',
            password: 'petugas123',
            role: UserRole.petugas,
          ),
          (
            login: 'siswa@email.com',
            password: 'siswa123',
            role: UserRole.siswa,
          ),
        ];
        for (final demo in demoAccounts) {
          final session = await demoStore.authenticate(
            demo.login,
            demo.password,
          );
          expect(session.role, demo.role);
          await expectLater(
            demoStore.authenticate(demo.login, 'wrong-password'),
            throwsFormatException,
          );
        }

        // Change password on demo account and verify ensureDemoAccounts() does not reset it.
        final petugasSession = await demoStore.authenticate(
          'petugas@email.com',
          'petugas123',
        );
        await demoStore.changePassword(
          session: petugasSession,
          currentPassword: 'petugas123',
          newPassword: 'new-petugas-999',
        );
        await demoStore.ensureDemoAccounts();
        final reauth = await demoStore.authenticate(
          'petugas@email.com',
          'new-petugas-999',
        );
        expect(reauth.role, UserRole.petugas);
      } finally {
        await demoStore.close();
        if (await demoDir.exists()) await demoDir.delete(recursive: true);
      }
    },
  );

  test(
    'invalid credentials fail and first Petugas cannot be provisioned twice',
    () async {
      await expectLater(
        store.authenticate('unknown.user', 'petugas-pass-123'),
        throwsFormatException,
      );
      await expectLater(
        store.authenticate('petugas@school.test', 'wrong-password'),
        throwsFormatException,
      );
      await expectLater(
        store.createInitialPetugas(
          login: 'another-petugas',
          password: 'another-pass-123',
        ),
        throwsStateError,
      );
    },
  );

  test(
    'only Petugas can manage accounts and cannot demote or delete self',
    () async {
      final student = await store.createAccount(
        session: petugas,
        login: 'student.only',
        password: 'student-pass-123',
        role: UserRole.siswa,
      );
      final studentSession = await store.authenticate(
        student.login,
        'student-pass-123',
      );

      await expectLater(
        store.listAccounts(studentSession),
        throwsStateError,
      );
      await expectLater(
        store.updateAccount(
          session: petugas,
          userId: petugas.userId,
          role: UserRole.siswa,
          memberId: null,
        ),
        throwsStateError,
      );
      await expectLater(
        store.deleteAccount(session: petugas, userId: petugas.userId),
        throwsStateError,
      );
    },
  );

  test('linked member IDs cannot be assigned to multiple accounts', () async {
    await store.createAccount(
      session: petugas,
      login: 'siswa.satu',
      password: 'student-pass-123',
      role: UserRole.siswa,
      memberId: 5,
    );

    await expectLater(
      store.createAccount(
        session: petugas,
        login: 'siswa.dua',
        password: 'student-pass-123',
        role: UserRole.siswa,
        memberId: 5,
      ),
      throwsFormatException,
    );
  });
}
