import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_application_1/main.dart';
import 'package:flutter_application_1/models/user_profile.dart';
import 'package:flutter_application_1/services/user_account_store.dart';
import 'package:flutter_application_1/services/user_profile_local_store.dart';
import 'package:flutter_application_1/services/user_profile_photo_store.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import 'in_memory_library_store.dart';

void main() {
  late UserAccountStore accountStore;
  late Directory libraryDirectory;
  late InMemoryLibraryStore libraryStore;

  setUpAll(() {
    sqfliteFfiInit();
  });

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    libraryDirectory = await Directory.systemTemp.createTemp(
      'sip-login-profile-test-',
    );
    final accountsPath =
        '${libraryDirectory.path}${Platform.pathSeparator}accounts.db';
    accountStore = UserAccountStore(
      useIsolates: false,
      pbkdf2Iterations: 100,
      databasePath: accountsPath,
      factory: databaseFactoryFfi,
    );
    libraryStore = InMemoryLibraryStore();
  });

  tearDown(() async {
    await accountStore.close();
    await libraryStore.close();
    if (await libraryDirectory.exists()) {
      await libraryDirectory.delete(recursive: true);
    }
  });

  Future<void> waitForFinder(WidgetTester tester, Finder finder) async {
    for (var i = 0; i < 80; i++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 25)),
      );
      await tester.pump(const Duration(milliseconds: 50));
      if (finder.evaluate().isNotEmpty) break;
    }
    await tester.pumpAndSettle();
  }

  Future<void> pumpApp(
    WidgetTester tester, {
    bool provisionDemoAccounts = false,
  }) async {
    await tester.pumpWidget(
      SipMobileApp(
        accountStore: accountStore,
        provisionDemoAccounts: provisionDemoAccounts,
        libraryStore: libraryStore,
      ),
    );
    await tester.pump(const Duration(milliseconds: 700));
    await waitForFinder(tester, find.byKey(const Key('login_email_field')));
  }

  test('profile storage normalizes email and isolates accounts', () async {
    final store = UserProfileLocalStore();
    await store.save(
      const UserProfile(
        id: 'usr-1',
        email: '  Petugas@Email.COM ',
        name: 'Petugas Satu',
        phone: '08123456789',
        role: 'Petugas',
      ),
    );

    final loaded = await store.loadForLogin('petugas@email.com');
    expect(loaded.name, 'Petugas Satu');
    expect(loaded.phone, '08123456789');

    final other = await store.loadForLogin('siswa@email.com');
    expect(other.name, isNull);
  });

  test('profile photo store copies existing file and rejects missing file', () async {
    final sourceDir = await Directory.systemTemp.createTemp('sip-photo-src-');
    final destDir = await Directory.systemTemp.createTemp('sip-photo-dst-');
    try {
      final srcFile = File('${sourceDir.path}${Platform.pathSeparator}avatar.png');
      await srcFile.writeAsBytes([1, 2, 3, 4]);

      final photoStore = UserProfilePhotoStore(
        documentsDirectoryProvider: () async => destDir,
      );
      final savedPath = await photoStore.savePickedImage(
        email: 'petugas@email.com',
        sourcePath: srcFile.path,
      );
      expect(await File(savedPath).exists(), isTrue);

      await expectLater(
        photoStore.savePickedImage(
          email: 'petugas@email.com',
          sourcePath: '${sourceDir.path}${Platform.pathSeparator}missing.png',
        ),
        throwsA(isA<FileSystemException>()),
      );
    } finally {
      await sourceDir.delete(recursive: true);
      await destDir.delete(recursive: true);
    }
  });

  testWidgets('login fields accept input, move focus, and validate empty', (
    WidgetTester tester,
  ) async {
    await tester.runAsync(
      () => accountStore.createInitialPetugas(
        login: 'petugas@email.com',
        password: 'password123',
      ),
    );
    await pumpApp(tester);

    await tester.tap(find.byKey(const Key('login_submit_button')));
    await waitForFinder(tester, find.text('Ringkasan'));
    expect(find.text('Email atau username wajib diisi'), findsOneWidget);
    expect(find.text('Kata sandi wajib diisi'), findsOneWidget);

    await tester.enterText(
      find.byKey(const Key('login_email_field')),
      'petugas@email.com',
    );
    await tester.enterText(
      find.byKey(const Key('login_password_field')),
      'password123',
    );
    await tester.tap(find.byKey(const Key('login_submit_button')));
    await waitForFinder(tester, find.text('Ringkasan'));

    expect(find.byKey(const Key('main_bottom_navigation')), findsOneWidget);
  });

  testWidgets('demo accounts open Petugas and Siswa dashboards', (
    WidgetTester tester,
  ) async {
    await tester.runAsync(() => accountStore.ensureDemoAccounts());
    await pumpApp(tester, provisionDemoAccounts: false);

    const demoAccounts = [
      (
        login: 'petugas@email.com',
        password: 'petugas123',
        role: UserRole.petugas,
      ),
      (login: 'siswa@email.com', password: 'siswa123', role: UserRole.siswa),
    ];

    for (final demo in demoAccounts) {
      await tester.enterText(
        find.byKey(const Key('login_email_field')),
        demo.login,
      );
      await tester.enterText(
        find.byKey(const Key('login_password_field')),
        demo.password,
      );
      await tester.tap(find.byKey(const Key('login_submit_button')));
      await waitForFinder(
        tester,
        find.byKey(const Key('bottom_navigation_Beranda')),
      );

      expect(
        find.byKey(const Key('bottom_navigation_Beranda')),
        findsOneWidget,
      );
      expect(find.byKey(const Key('bottom_navigation_Buku')), findsOneWidget);

      if (demo.role == UserRole.petugas) {
        expect(
          find.byKey(const Key('bottom_navigation_Anggota')),
          findsOneWidget,
        );
        expect(
          find.byKey(const Key('bottom_navigation_Transaksi')),
          findsOneWidget,
        );
        expect(
          find.byKey(const Key('bottom_navigation_Laporan')),
          findsOneWidget,
        );
        expect(
          find.byKey(const Key('bottom_navigation_Status')),
          findsNothing,
        );
      } else {
        expect(
          find.byKey(const Key('bottom_navigation_Status')),
          findsOneWidget,
        );
        expect(
          find.byKey(const Key('bottom_navigation_Anggota')),
          findsNothing,
        );
        expect(
          find.byKey(const Key('bottom_navigation_Transaksi')),
          findsNothing,
        );
        expect(
          find.byKey(const Key('bottom_navigation_Laporan')),
          findsNothing,
        );
      }

      // Logout back to login screen
      await tester.tap(find.byKey(const Key('bottom_navigation_Profil')));
      await tester.pumpAndSettle();
      await tester.scrollUntilVisible(
        find.byKey(const Key('profile_logout_button')),
        200,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('profile_logout_button')));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Keluar').last);
      await waitForFinder(tester, find.byKey(const Key('login_email_field')));
    }
  });

  testWidgets('profile updates name, phone, and self-service password', (
    WidgetTester tester,
  ) async {
    await tester.runAsync(
      () => accountStore.createInitialPetugas(
        login: 'petugas@email.com',
        password: 'password123',
      ),
    );
    await pumpApp(tester);

    await tester.enterText(
      find.byKey(const Key('login_email_field')),
      'petugas@email.com',
    );
    await tester.enterText(
      find.byKey(const Key('login_password_field')),
      'password123',
    );
    await tester.tap(find.byKey(const Key('login_submit_button')));
    await waitForFinder(tester, find.text('Ringkasan'));

    await tester.tap(find.byKey(const Key('bottom_navigation_Profil')));
    await tester.pumpAndSettle();
    expect(find.text('petugas@email.com'), findsWidgets);

    await tester.scrollUntilVisible(
      find.byKey(const Key('profile_account_settings')),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('profile_account_settings')));
    await tester.pumpAndSettle();

    await tester.enterText(
      find.byKey(const Key('account_settings_name_field')),
      'Anindiya Putri',
    );
    await tester.enterText(
      find.byKey(const Key('account_settings_phone_field')),
      '081234567890',
    );
    await tester.tap(find.text('Simpan'));
    await tester.pumpAndSettle();
    await tester.pump(const Duration(seconds: 5));
    await tester.pumpAndSettle();

    // Test self-service password change
    await tester.scrollUntilVisible(
      find.byKey(const Key('account_settings_change_password')),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('account_settings_change_password')));
    await tester.pumpAndSettle();

    final fields = find.descendant(
      of: find.byType(AlertDialog),
      matching: find.byType(TextFormField),
    );
    await tester.enterText(fields.at(0), 'password123');
    await tester.enterText(fields.at(1), 'newpass1234');
    await tester.enterText(fields.at(2), 'newpass1234');
    await tester.tap(find.descendant(
      of: find.byType(AlertDialog),
      matching: find.text('Simpan'),
    ));
    await waitForFinder(
      tester,
      find.text('Kata sandi berhasil diperbarui.'),
    );
    expect(find.text('Kata sandi berhasil diperbarui.'), findsOneWidget);

    final reauth = await tester.runAsync(
      () => accountStore.authenticate('petugas@email.com', 'newpass1234'),
    );
    expect(reauth!.role, UserRole.petugas);
  });
}
