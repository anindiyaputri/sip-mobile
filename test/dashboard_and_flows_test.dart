import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_application_1/main.dart';
import 'package:flutter_application_1/services/user_account_store.dart';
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
      'sip-dashboard-flows-test-',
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
    await accountStore.ensureDemoAccounts();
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

  Future<void> loginAs(
    WidgetTester tester,
    String login,
    String password,
  ) async {
    await tester.pumpWidget(
      SipMobileApp(
        accountStore: accountStore,
        provisionDemoAccounts: false,
        libraryStore: libraryStore,
      ),
    );
    await tester.pump(const Duration(milliseconds: 700));
    await waitForFinder(tester, find.byKey(const Key('login_email_field')));

    await tester.enterText(find.byKey(const Key('login_email_field')), login);
    await tester.enterText(
      find.byKey(const Key('login_password_field')),
      password,
    );
    await tester.tap(find.byKey(const Key('login_submit_button')));
    await waitForFinder(tester, find.text('Ringkasan'));
  }

  testWidgets('Petugas navigates all 6 tabs, manages books, members, and loans', (
    WidgetTester tester,
  ) async {
    await loginAs(tester, 'petugas@email.com', 'petugas123');

    // Dashboard shows Petugas summary
    expect(find.text('Ringkasan'), findsOneWidget);
    expect(find.text('31'), findsOneWidget);
    expect(find.text('Judul Buku'), findsOneWidget);

    // Go to Buku and add a book
    await tester.tap(find.byKey(const Key('bottom_navigation_Buku')));
    await tester.pumpAndSettle();
    expect(find.text('Data Buku'), findsOneWidget);
    await tester.tap(find.text('Tambah Buku'));
    await tester.pumpAndSettle();

    final bookFields = find.descendant(
      of: find.byType(AlertDialog),
      matching: find.byType(TextFormField),
    );
    await tester.enterText(bookFields.at(0), 'Pemrograman Flutter');
    await tester.enterText(bookFields.at(1), 'Tim SIP');
    await tester.enterText(bookFields.at(2), 'RPL');
    await tester.enterText(bookFields.at(3), '2');
    await tester.tap(find.text('Simpan'));
    await waitForFinder(tester, find.text('Buku berhasil ditambahkan.'));
    await tester.pump(const Duration(seconds: 5));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField).first, 'Pemrograman Flutter');
    await tester.pumpAndSettle();
    expect(find.text('Pemrograman Flutter'), findsWidgets);

    // Go to Anggota and verify memberType + kelas fields
    await tester.tap(find.byKey(const Key('bottom_navigation_Anggota')));
    await tester.pumpAndSettle();
    expect(find.text('Data Anggota'), findsOneWidget);
    expect(find.textContaining('Siswa • X RPL 1'), findsOneWidget);

    await tester.tap(find.text('Tambah Anggota'));
    await tester.pumpAndSettle();
    final memberFields = find.descendant(
      of: find.byType(AlertDialog),
      matching: find.byType(TextFormField),
    );
    await tester.enterText(memberFields.at(0), 'Rina Wati');
    await tester.enterText(memberFields.at(1), 'XI TKJ 1');
    await tester.enterText(memberFields.at(2), '081234560000');
    await tester.enterText(memberFields.at(3), 'rina@school.test');
    await tester.tap(find.text('Simpan'));
    await waitForFinder(tester, find.text('Anggota berhasil ditambahkan.'));
    await tester.pump(const Duration(seconds: 5));
    await tester.pumpAndSettle();
    expect(find.text('Rina Wati'), findsOneWidget);
    expect(find.textContaining('XI TKJ 1'), findsOneWidget);

    // Go to Transaksi, record a loan, then return it
    await tester.tap(find.byKey(const Key('bottom_navigation_Transaksi')));
    await tester.pumpAndSettle();
    expect(find.text('Transaksi'), findsWidgets);
    await tester.tap(find.text('Pinjam Buku'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Simpan'));
    await waitForFinder(tester, find.text('Sedang Dipinjam (1)'));
    expect(find.text('Sedang Dipinjam (1)'), findsOneWidget);

    await tester.tap(find.byTooltip('Proses pengembalian').first);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Ya, Kembalikan'));
    await waitForFinder(tester, find.text('Sudah Dikembalikan (1)'));
    expect(find.text('Sedang Dipinjam (0)'), findsOneWidget);
    expect(find.text('Sudah Dikembalikan (1)'), findsOneWidget);

    // Go to Laporan
    await tester.tap(find.byKey(const Key('bottom_navigation_Laporan')));
    await tester.pumpAndSettle();
    expect(find.text('Ringkasan Harian'), findsOneWidget);
  });

  testWidgets('Siswa is read-only for books and status per Proposal UC-08..UC-10', (
    WidgetTester tester,
  ) async {
    // First seed a loan for Siti Rahma (memberId 2, linked to siswa@email.com)
    final books = (await libraryStore.initialize(
      initialBooks: const [
        Book(
          id: 1,
          title: 'Informatika Kelas X',
          author: 'Kusmadi',
          category: 'Informatika',
          copies: 3,
        ),
      ],
      initialMembers: const [
        Member(
          id: 1,
          name: 'Andi Saputra',
          phone: '081234567890',
          email: 'andi@email.com',
          memberType: 'Guru',
          kelas: 'Pengajar',
        ),
        Member(
          id: 2,
          name: 'Siti Rahma',
          phone: '081298765432',
          email: 'siti@email.com',
          memberType: 'Siswa',
          kelas: 'X RPL 1',
        ),
      ],
    )).books;

    final siswaSession = (await tester.runAsync(
      () => accountStore.authenticate('siswa@email.com', 'siswa123'),
    ))!;
    await libraryStore.createLoan(
      memberId: 2,
      bookId: books.first.id,
      borrowedAt: DateTime.now(),
      dueAt: DateTime.now().add(const Duration(days: 7)),
      quantity: 1,
      ownerUserId: siswaSession.userId,
      recordedBy: 'Petugas Perpus',
    );

    await loginAs(tester, 'siswa@email.com', 'siswa123');

    // Siswa Dashboard shows active loan card
    expect(find.text('Buku Sedang Dipinjam'), findsOneWidget);
    expect(find.text('Informatika Kelas X'), findsWidgets);

    // Siswa Buku page has search & details, NO Pinjam Buku button
    await tester.tap(find.byKey(const Key('bottom_navigation_Buku')));
    await tester.pumpAndSettle();
    expect(find.text('Katalog Buku'), findsOneWidget);
    expect(find.text('Pinjam Buku'), findsNothing);
    expect(find.text('Tambah Buku'), findsNothing);

    // Siswa Status page shows their loan, NO Kembalikan Buku & NO Pinjam Buku FAB
    await tester.tap(find.byKey(const Key('bottom_navigation_Status')));
    await tester.pumpAndSettle();
    expect(find.text('Status Peminjaman'), findsOneWidget);
    expect(find.text('Sedang Dipinjam (1)'), findsOneWidget);
    expect(find.text('Kembalikan Buku'), findsNothing);
    expect(find.text('Pinjam Buku'), findsNothing);
  });
}
