// This is a basic Flutter widget test.
//
// To perform an interaction with a widget in your test, use the WidgetTester
// utility in the flutter_test package. For example, you can send tap and scroll
// gestures. You can also use WidgetTester to find child widgets in the widget
// tree, read text, and verify that the values of widget properties are correct.

import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:flutter_application_1/main.dart';
import 'package:flutter_application_1/models/user_profile.dart';
import 'package:flutter_application_1/pages/loan_reports_page.dart';
import 'package:flutter_application_1/pages/user_accounts_page.dart';
import 'package:flutter_application_1/services/library_local_store.dart';
import 'package:flutter_application_1/services/user_account_store.dart';
import 'package:flutter_application_1/services/user_profile_photo_store.dart';
import 'package:flutter_application_1/services/user_profile_local_store.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

class _ImmediateLibraryStore extends LibraryLocalStore {
  LibrarySnapshot _snapshot = LibrarySnapshot(
    books: const [],
    members: const [],
    loans: const [],
  );

  @override
  Future<LibrarySnapshot> initialize({
    required List<Book> initialBooks,
    required List<Member> initialMembers,
  }) async {
    _snapshot = LibrarySnapshot(
      books: initialBooks,
      members: initialMembers,
      loans: const [],
    );
    return _snapshot;
  }

  @override
  Future<LibrarySnapshot> load() async => _snapshot;
}

void main() {
  late UserAccountStore accountStore;
  late Directory libraryDirectory;
  late LibraryLocalStore libraryStore;
  AuthenticatedSession? adminSession;

  setUpAll(() {
    sqfliteFfiInit();
  });

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    accountStore = const UserAccountStore(useIsolates: false);
    adminSession = null;
    libraryDirectory = await Directory.systemTemp.createTemp(
      'sip-library-widget-test-',
    );
    libraryStore = LibraryLocalStore(
      databasePath:
          '${libraryDirectory.path}${Platform.pathSeparator}library.db',
      factory: databaseFactoryFfi,
    );
  });

  tearDown(() async {
    await libraryStore.close();
    await libraryDirectory.delete(recursive: true);
  });

  Future<void> pumpApp(
    WidgetTester tester, {
    bool provisionDemoAccounts = false,
    LibraryLocalStore? appLibraryStore,
  }) async {
    await tester.pumpWidget(
      SipMobileApp(
        accountStore: accountStore,
        provisionDemoAccounts: provisionDemoAccounts,
        libraryStore: appLibraryStore ?? libraryStore,
      ),
    );
    await tester.pump(const Duration(milliseconds: 800));
    await tester.pumpAndSettle();
  }

  Future<void> pumpUntilFound(WidgetTester tester, Finder finder) async {
    for (var frame = 0; frame < 100 && finder.evaluate().isEmpty; frame++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
  }

  Future<AuthenticatedSession> ensureTestAdmin() async {
    if (adminSession != null) return adminSession!;
    if (!await accountStore.hasAccounts()) {
      await accountStore.createInitialAdmin(
        login: 'admin@email.com',
        password: 'password123',
      );
    }
    adminSession = await accountStore.authenticate(
      'admin@email.com',
      'password123',
    );
    return adminSession!;
  }

  Future<UserAccount> createTestAccount(
    String login,
    UserRole role, {
    int? memberId,
    String? name,
  }) async {
    final admin = await ensureTestAdmin();
    final account = await accountStore.createAccount(
      session: admin,
      login: login,
      password: 'password123',
      role: role,
      memberId: memberId,
    );
    if (name != null) {
      await UserProfileLocalStore().save(
        UserProfile(
          id: account.id,
          email: account.login,
          name: name,
          role: role.label,
        ),
      );
    }
    return account;
  }

  test('profile storage normalizes email and isolates accounts', () async {
    final store = UserProfileLocalStore();
    final saved = await store.save(
      const UserProfile(
        email: '  Akun@SIP.id ',
        name: 'Nama Akun',
        phone: '081234567890',
      ),
    );

    expect(saved, isTrue);
    final sameAccount = await store.load('akun@sip.id');
    expect(sameAccount.name, 'Nama Akun');
    expect(sameAccount.phone, '081234567890');

    final otherAccount = await store.load('akun-lain@sip.id');
    expect(otherAccount.name, isNull);
    expect(otherAccount.phone, isNull);
  });

  test('login does not infer profile or role from the login text', () async {
    final store = UserProfileLocalStore();

    final adminProfile = await store.loadForLogin('  ADMIN@gmail.com ');
    expect(adminProfile.email, 'ADMIN@gmail.com');
    expect(adminProfile.name, isNull);
    expect(adminProfile.role, isNull);

    await store.save(
      const UserProfile(
        email: 'admin@gmail.com',
        name: 'Nama belum diisi',
        phone: '081234567890',
      ),
    );
    final placeholderProfile = await store.loadForLogin('admin@gmail.com');
    expect(placeholderProfile.name, 'Nama belum diisi');
    expect(placeholderProfile.phone, '081234567890');

    await store.save(
      const UserProfile(email: 'admin@gmail.com', name: 'Nama Pilihan'),
    );
    final customizedProfile = await store.loadForLogin('admin@gmail.com');
    expect(customizedProfile.name, 'Nama Pilihan');
  });

  test(
    'profile photo is copied locally and stays with the account profile',
    () async {
      final temporaryDirectory = await Directory.systemTemp.createTemp(
        'sip-profile-photo-test-',
      );
      try {
        final sourceFile = File(
          '${temporaryDirectory.path}${Platform.pathSeparator}selected.png',
        );
        await sourceFile.writeAsBytes([1, 2, 3, 4]);
        final photoStore = UserProfilePhotoStore(
          documentsDirectoryProvider: () async => temporaryDirectory,
        );
        final photoPath = await photoStore.savePickedImage(
          email: '  ADMIN@gmail.com ',
          sourcePath: sourceFile.path,
        );
        expect(photoPath, isNot(sourceFile.path));
        expect(await File(photoPath).readAsBytes(), [1, 2, 3, 4]);

        final replacementFile = File(
          '${temporaryDirectory.path}${Platform.pathSeparator}replacement.png',
        );
        await replacementFile.writeAsBytes([5, 6, 7, 8]);
        final replacementPath = await photoStore.savePickedImage(
          email: 'admin@gmail.com',
          sourcePath: replacementFile.path,
        );
        expect(replacementPath, isNot(photoPath));
        expect(await File(replacementPath).readAsBytes(), [5, 6, 7, 8]);

        final localStore = UserProfileLocalStore();
        await localStore.save(
          const UserProfile(email: 'admin@gmail.com', name: 'Admin'),
        );
        final profile = await localStore.loadForLogin('admin@gmail.com');
        final profileWithPhoto = profile.withProfilePhoto(replacementPath);
        expect(await localStore.save(profileWithPhoto), isTrue);

        final reloaded = await localStore.loadForLogin(' ADMIN@gmail.com ');
        expect(reloaded.name, 'Admin');
        expect(reloaded.photoPath, replacementPath);

        final edited = reloaded.withEditableDetails(
          name: 'Admin SIP',
          phone: '081234567890',
        );
        expect(edited.photoPath, replacementPath);
        expect(await localStore.save(edited), isTrue);
        expect(
          (await localStore.load('admin@gmail.com')).photoPath,
          replacementPath,
        );
      } finally {
        await temporaryDirectory.delete(recursive: true);
      }
    },
  );

  testWidgets('admin name is saved and shown on profile and account settings', (
    WidgetTester tester,
  ) async {
    await createTestAccount('admin@gmail.com', UserRole.admin, name: 'Admin');
    await pumpApp(tester);
    await tester.enterText(
      find.byType(TextFormField).at(0),
      '  ADMIN@gmail.com ',
    );
    await tester.enterText(find.byType(TextFormField).at(1), 'password123');
    await tester.tap(find.byKey(const Key('login_submit_button')));
    await pumpUntilFound(
      tester,
      find.byKey(const Key('bottom_navigation_Beranda')),
    );

    await tester.tap(find.text('Profil').last);
    await tester.pumpAndSettle();
    expect(find.text('Admin'), findsNWidgets(4));
    expect(find.byKey(const Key('profile_photo_button')), findsOneWidget);
    await tester.tap(find.byKey(const Key('profile_photo_button')));
    await tester.pumpAndSettle();
    expect(find.text('Ambil foto menggunakan kamera'), findsOneWidget);
    expect(find.text('Pilih foto dari galeri'), findsOneWidget);
    expect(find.text('Pilih foto dari perangkat'), findsOneWidget);
    Navigator.of(tester.element(find.text('Ambil foto menggunakan kamera')))
        .pop();
    await tester.pumpAndSettle();

    final savedProfile = await UserProfileLocalStore().load('admin@gmail.com');
    expect(savedProfile.name, 'Admin');

    await tester.scrollUntilVisible(
      find.byKey(const Key('profile_account_settings')),
      240,
    );
    await tester.tap(find.byKey(const Key('profile_account_settings')));
    await tester.pumpAndSettle();
    expect(
      tester
          .widget<TextFormField>(
            find.byKey(const Key('account_settings_name_field')),
          )
          .controller!
          .text,
      'Admin',
    );

    await tester.tap(find.byTooltip('Kembali ke Profil'));
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(
      find.byKey(const Key('profile_logout_button')),
      240,
    );
    await tester.tap(find.byKey(const Key('profile_logout_button')));
    await tester.pumpAndSettle();
    await tester.tap(
      find.descendant(
        of: find.byType(AlertDialog),
        matching: find.text('Keluar'),
      ),
    );
    await tester.pumpAndSettle();

    await tester.enterText(find.byType(TextFormField).at(0), 'admin@gmail.com');
    await tester.enterText(find.byType(TextFormField).at(1), 'password123');
    await tester.tap(find.byKey(const Key('login_submit_button')));
    await pumpUntilFound(
      tester,
      find.byKey(const Key('bottom_navigation_Beranda')),
    );
    await tester.tap(find.text('Profil').last);
    await tester.pumpAndSettle();
    expect(find.text('Admin'), findsNWidgets(4));
  });

  testWidgets('login opens the dashboard after valid input', (
    WidgetTester tester,
  ) async {
    await ensureTestAdmin();
    await pumpApp(tester, appLibraryStore: _ImmediateLibraryStore());

    expect(find.text('Selamat Datang Kembali'), findsOneWidget);
    expect(find.text('SIP Mobile'), findsOneWidget);
    expect(find.text('Sistem Informasi Perpustakaan'), findsOneWidget);
    expect(
      find.text('Masuk untuk mengelola perpustakaan Anda'),
      findsOneWidget,
    );
    expect(find.text('Masuk'), findsOneWidget);

    await tester.enterText(
      find.byKey(const Key('login_email_field')),
      'admin@email.com',
    );
    await tester.enterText(
      find.byKey(const Key('login_password_field')),
      'password123',
    );
    await tester.tap(find.byKey(const Key('login_submit_button')));
    await tester.pumpAndSettle();

    expect(find.byType(DashboardPage), findsOneWidget);
    expect(find.text('Aktivitas Transaksi Terbaru'), findsOneWidget);
  });

  testWidgets('login fields accept input, show keyboard, and move focus', (
    WidgetTester tester,
  ) async {
    await ensureTestAdmin();
    await pumpApp(tester);

    final emailField = find.byKey(const Key('login_email_field'));
    final passwordField = find.byKey(const Key('login_password_field'));
    final emailEditable = find.descendant(
      of: emailField,
      matching: find.byType(EditableText),
    );
    final passwordEditable = find.descendant(
      of: passwordField,
      matching: find.byType(EditableText),
    );

    await tester.tap(emailField);
    await tester.pump();
    expect(
      tester.widget<EditableText>(emailEditable).focusNode.hasFocus,
      isTrue,
    );
    expect(tester.testTextInput.isVisible, isTrue);
    await tester.enterText(emailField, 'admin@email.com');
    expect(
      tester.widget<TextFormField>(emailField).controller!.text,
      'admin@email.com',
    );

    await tester.testTextInput.receiveAction(TextInputAction.next);
    await tester.pump();
    expect(
      tester.widget<EditableText>(passwordEditable).focusNode.hasFocus,
      isTrue,
    );
    expect(tester.testTextInput.isVisible, isTrue);
    await tester.enterText(passwordField, 'password123');
    expect(
      tester.widget<TextFormField>(passwordField).controller!.text,
      'password123',
    );
    expect(tester.widget<EditableText>(passwordEditable).obscureText, isTrue);

    await tester.tap(find.byTooltip('Tampilkan kata sandi'));
    await tester.pump();
    expect(tester.widget<EditableText>(passwordEditable).obscureText, isFalse);
    expect(
      tester.widget<TextFormField>(passwordField).controller!.text,
      'password123',
    );

    await tester.tap(find.byTooltip('Sembunyikan kata sandi'));
    await tester.pump();
    expect(tester.widget<EditableText>(passwordEditable).obscureText, isTrue);
  });

  testWidgets('login validates empty fields before authentication', (
    WidgetTester tester,
  ) async {
    await pumpApp(tester);
    await tester.tap(find.byKey(const Key('login_submit_button')));
    await tester.pump();

    expect(find.text('Email atau username wajib diisi'), findsOneWidget);
    expect(find.text('Kata sandi wajib diisi'), findsOneWidget);
    expect(find.byType(DashboardPage), findsNothing);
  });

  testWidgets('demo accounts open dashboards with role-specific menus', (
    WidgetTester tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    await pumpApp(tester, provisionDemoAccounts: true);

    const demoAccounts = [
      (login: 'admin@email.com', password: 'admin123', role: UserRole.admin),
      (login: 'guru@email.com', password: 'guru123', role: UserRole.guru),
      (login: 'siswa@email.com', password: 'siswa123', role: UserRole.siswa),
    ];
    for (final demo in demoAccounts) {
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pumpAndSettle();
      await pumpApp(
        tester,
        provisionDemoAccounts: true,
        appLibraryStore: _ImmediateLibraryStore(),
      );
      await tester.enterText(find.byType(TextFormField).at(0), demo.login);
      await tester.enterText(find.byType(TextFormField).at(1), demo.password);
      await tester.tap(find.byKey(const Key('login_submit_button')));
      await tester.pumpAndSettle();

      expect(
        find.byKey(const Key('bottom_navigation_Beranda')),
        findsOneWidget,
      );
      expect(find.byKey(const Key('bottom_navigation_Buku')), findsOneWidget);
      if (demo.role == UserRole.admin) {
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
          find.byKey(const Key('bottom_navigation_Riwayat')),
          findsNothing,
        );
      } else {
        expect(
          find.byKey(const Key('bottom_navigation_Riwayat')),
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
    }
  });

  testWidgets(
    'first use provisions an Admin and login rejects invalid credentials',
    (WidgetTester tester) async {
      SharedPreferences.setMockInitialValues({});
      await pumpApp(tester);
      await tester.pumpAndSettle();

      expect(find.text('Buat akun Admin pertama'), findsOneWidget);
      await tester.tap(find.text('Buat akun Admin pertama'));
      await tester.pumpAndSettle();
      await tester.enterText(
        find.byType(TextFormField).at(2),
        'Petugas Sekolah',
      );
      await tester.enterText(
        find.byType(TextFormField).at(3),
        'kepala.sekolah',
      );
      await tester.enterText(
        find.byType(TextFormField).at(4),
        'password-admin',
      );
      await tester.enterText(
        find.byType(TextFormField).at(5),
        'password-admin',
      );
      await tester.tap(find.text('Buat Admin'));
      await tester.pumpAndSettle();

      final storedAdmin = await accountStore.authenticate(
        'KEPALA.SEKOLAH',
        'password-admin',
      );
      expect(storedAdmin.role, UserRole.admin);
      expect(find.text('Buat akun Admin pertama'), findsNothing);

      await tester.enterText(find.byType(TextFormField).at(0), 'unknown.user');
      await tester.enterText(
        find.byType(TextFormField).at(1),
        'wrong-password',
      );
      await tester.tap(find.byKey(const Key('login_submit_button')));
      await pumpUntilFound(
        tester,
        find.text('Email/username atau kata sandi tidak valid.'),
      );
      expect(
        find.text('Email/username atau kata sandi tidak valid.'),
        findsOneWidget,
      );
      expect(find.text('Beranda'), findsNothing);
    },
  );

  testWidgets('bottom navigation fits and opens all six pages', (
    WidgetTester tester,
  ) async {
    await ensureTestAdmin();
    tester.view.physicalSize = const Size(360, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await pumpApp(tester);
    expect(tester.takeException(), isNull, reason: 'Login screen');
    await tester.enterText(find.byType(TextFormField).at(0), 'admin@email.com');
    await tester.enterText(find.byType(TextFormField).at(1), 'password123');
    await tester.tap(find.byKey(const Key('login_submit_button')));
    await pumpUntilFound(
      tester,
      find.byKey(const Key('bottom_navigation_Beranda')),
    );

    expect(
      tester.getSize(find.byKey(const Key('main_bottom_navigation'))).height,
      72,
    );

    const destinations = [
      (label: 'Beranda', pageTitle: 'Ringkasan'),
      (label: 'Buku', pageTitle: 'Data Buku'),
      (label: 'Anggota', pageTitle: 'Data Anggota'),
      (label: 'Transaksi', pageTitle: 'Pinjam Buku'),
      (label: 'Laporan', pageTitle: 'Ringkasan Harian'),
      (label: 'Profil', pageTitle: 'Informasi Akun'),
    ];

    for (final destination in destinations) {
      final item = find.byKey(Key('bottom_navigation_${destination.label}'));
      expect(tester.getSize(item).width, 60);

      await tester.tap(item);
      await tester.pumpAndSettle();

      expect(find.text(destination.pageTitle), findsOneWidget);
      expect(tester.takeException(), isNull, reason: destination.label);
    }

    await tester.tap(find.text('Beranda').last);
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('Kelola Akun Pengguna'));
    await tester.tap(find.text('Kelola Akun Pengguna'));
    await tester.pumpAndSettle();
    expect(find.text('Data User'), findsOneWidget);
    expect(find.text('Tambah Akun'), findsOneWidget);
  });

  testWidgets('Guru and Siswa see only their own history and permitted pages', (
    WidgetTester tester,
  ) async {
    final guru = await createTestAccount(
      'guru@sip.id',
      UserRole.guru,
      memberId: 1,
    );
    final siswa = await createTestAccount(
      'siswa@sip.id',
      UserRole.siswa,
      memberId: 2,
    );
    final catalog = await libraryStore.initialize(
      initialBooks: const [
        Book(
          id: 1,
          title: 'Buku Riwayat Uji',
          author: 'Pengarang Uji',
          category: 'Uji',
          copies: 4,
        ),
      ],
      initialMembers: const [
        Member(
          id: 1,
          name: 'Andi Saputra',
          phone: '081234567890',
          email: 'andi@email.com',
        ),
        Member(
          id: 2,
          name: 'Siti Rahma',
          phone: '081298765432',
          email: 'siti@email.com',
        ),
      ],
    );
    for (final account in [guru, siswa]) {
      await libraryStore.createLoan(
        memberId: account.memberId!,
        bookId: catalog.books.single.id,
        borrowedAt: DateTime(2026, 1, 1),
        dueAt: DateTime(2026, 1, 8),
        quantity: 1,
        ownerUserId: account.id,
      );
    }

    for (final account in [guru, siswa]) {
      final session = await accountStore.authenticate(
        account.login,
        'password123',
      );
      await pumpApp(tester);
      await tester.enterText(find.byType(TextFormField).at(0), account.login);
      await tester.enterText(find.byType(TextFormField).at(1), 'password123');
      await tester.tap(find.byKey(const Key('login_submit_button')));
      await pumpUntilFound(
        tester,
        find.byKey(const Key('bottom_navigation_Beranda')),
      );

      expect(find.text('Beranda'), findsOneWidget);
      expect(find.text('Buku'), findsOneWidget);
      expect(find.text('Riwayat'), findsOneWidget);
      expect(find.text('Profil'), findsOneWidget);
      expect(find.text('Anggota'), findsNothing);
      expect(find.text('Transaksi'), findsNothing);
      expect(find.text('Laporan'), findsNothing);
      expect(find.text('Tambah Buku'), findsNothing);

      await tester.tap(find.text('Buku').last);
      await tester.pumpAndSettle();
      expect(find.text('Pinjam Buku'), findsOneWidget);
      expect(find.text('Kembalikan Buku'), findsNothing);
      await tester.tap(find.text('Pinjam Buku'));
      await tester.pumpAndSettle();
      expect(find.text('Konfirmasi peminjaman'), findsOneWidget);
      expect(find.textContaining('Stok tersedia:'), findsOneWidget);
      await tester.tap(find.text('Pinjam').last);
      await tester.pumpAndSettle();
      expect(find.text('Buku Riwayat Uji berhasil dipinjam.'), findsOneWidget);
      final updatedLibrary = await libraryStore.load();
      expect(
        updatedLibrary.loans.where(
          (loan) => loan.ownerUserId == session.userId,
        ),
        hasLength(2),
      );

      await tester.tap(find.text('Riwayat'));
      await tester.pumpAndSettle();
      expect(find.text('Riwayat Peminjaman'), findsOneWidget);
      if (session.memberId == 1) {
        expect(find.text('Andi Saputra'), findsOneWidget);
        expect(find.text('Siti Rahma'), findsNothing);
      } else {
        expect(find.text('Siti Rahma'), findsOneWidget);
        expect(find.text('Andi Saputra'), findsNothing);
      }
      expect(find.text('Kembalikan Buku'), findsNWidgets(2));
      expect(find.byType(FloatingActionButton), findsNothing);

      await tester.tap(find.text('Kembalikan Buku').first);
      await tester.pumpAndSettle();
      expect(find.text('Konfirmasi pengembalian'), findsOneWidget);
      expect(find.textContaining('Buku Riwayat Uji'), findsOneWidget);
      await tester.tap(find.text('Batal'));
      await tester.pumpAndSettle();
      expect(
        (await libraryStore.load()).loans
            .where(
              (loan) =>
                  loan.ownerUserId == session.userId && loan.returnedAt != null,
            )
            .length,
        0,
      );

      await tester.tap(find.text('Kembalikan Buku').first);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Ya, Kembalikan'));
      await tester.pumpAndSettle();
      expect(
        find.text('Buku Riwayat Uji berhasil dikembalikan.'),
        findsOneWidget,
      );
      final afterReturn = await libraryStore.load();
      final returnedLoan = afterReturn.loans.firstWhere(
        (loan) => loan.ownerUserId == session.userId && loan.returnedAt != null,
      );
      expect(returnedLoan.status, 'Dikembalikan');
      expect(returnedLoan.returnedAt, isNotNull);
      expect(find.text('Kembalikan Buku'), findsOneWidget);
      await tester.tap(find.text('Buku').last);
      await tester.pumpAndSettle();
      expect(find.text('Tersedia 2 dari 4'), findsOneWidget);
      await tester.tap(find.text('Riwayat').last);
      await tester.pumpAndSettle();

      final ownLoan = Loan(
        id: 11,
        bookId: 1,
        memberId: account.memberId!,
        bookTitle: 'Transaksi milik sendiri',
        memberName: account.login,
        borrowedAt: DateTime(2026, 1, 1),
        dueAt: DateTime(2026, 1, 8),
        ownerUserId: session.userId,
      );
      final otherLoan = Loan(
        id: 12,
        bookId: 12,
        memberId: 2,
        bookTitle: 'Transaksi milik pengguna lain',
        memberName: 'Pengguna lain',
        borrowedAt: DateTime(2026, 1, 1),
        dueAt: DateTime(2026, 1, 8),
        ownerUserId: 'unrelated-user-id',
      );
      await tester.pumpWidget(
        MaterialApp(
          home: LoansPage(
            session: session,
            loans: [ownLoan, otherLoan],
            onAdd: () {},
            onReturn: (_) {},
          ),
        ),
      );
      expect(find.text('Transaksi milik sendiri'), findsOneWidget);
      expect(find.text('Transaksi milik pengguna lain'), findsNothing);

      await tester.pumpWidget(
        MaterialApp(
          home: MembersPage(
            session: session,
            members: const [
              Member(id: 1, name: 'Data Privat', phone: '123', email: 'x@y.z'),
            ],
            onAdd: () {},
            onEdit: (_) {},
            onDelete: (_) {},
          ),
        ),
      );
      expect(
        find.text('Akses halaman ini tidak tersedia untuk akun Anda.'),
        findsOneWidget,
      );
      expect(find.text('Data Privat'), findsNothing);

      await tester.pumpWidget(
        MaterialApp(
          home: LoanReportsPage(session: session, loans: const []),
        ),
      );
      expect(
        find.text('Akses halaman ini tidak tersedia untuk akun Anda.'),
        findsOneWidget,
      );
      expect(find.text('Ringkasan Harian'), findsNothing);

      await tester.pumpWidget(
        MaterialApp(
          home: UserAccountsPage(
            session: session,
            members: const [],
            accountStore: accountStore,
          ),
        ),
      );
      expect(
        find.text('Akses halaman ini tidak tersedia untuk akun Anda.'),
        findsOneWidget,
      );
    }
  });

  testWidgets('dashboard shows at most three active loan cards', (
    WidgetTester tester,
  ) async {
    var selectedTab = -1;
    final loans = [
      Loan(
        id: 1,
        bookId: 1,
        memberId: 1,
        bookTitle:
            'Judul buku panjang untuk memastikan teks mendapat dua baris penuh',
        memberName: 'Anggota Pertama',
        borrowedAt: DateTime(2025, 1, 1),
        dueAt: DateTime(2025, 1, 2),
      ),
      Loan(
        id: 2,
        bookId: 2,
        memberId: 2,
        bookTitle: 'Buku Kedua',
        memberName: 'Anggota Kedua',
        borrowedAt: DateTime(2025, 1, 1),
        dueAt: DateTime(2099, 1, 2),
      ),
      Loan(
        id: 3,
        bookId: 3,
        memberId: 3,
        bookTitle: 'Buku Ketiga',
        memberName: 'Anggota Ketiga',
        borrowedAt: DateTime(2025, 1, 1),
        dueAt: DateTime(2099, 1, 2),
      ),
      Loan(
        id: 4,
        bookId: 4,
        memberId: 4,
        bookTitle: 'Buku Keempat',
        memberName: 'Anggota Keempat',
        borrowedAt: DateTime(2025, 1, 1),
        dueAt: DateTime(2099, 1, 2),
      ),
      Loan(
        id: 5,
        bookId: 5,
        memberId: 5,
        bookTitle: 'Buku yang sudah dikembalikan',
        memberName: 'Anggota Kelima',
        borrowedAt: DateTime(2025, 1, 1),
        dueAt: DateTime(2025, 1, 2),
        returnedAt: DateTime(2025, 1, 3),
      ),
    ];

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: DashboardContent(
            books: const [],
            members: const [],
            loans: loans,
            isAdmin: false,
            role: UserRole.siswa,
            loansTabIndex: 2,
            onSelectTab: (index) => selectedTab = index,
            onSearch: (_) {},
            onNotification: () {},
          ),
        ),
      ),
    );

    expect(find.byType(BorrowedBookCard), findsNWidgets(3));
    expect(find.text('Terlambat'), findsOneWidget);
    expect(find.text('Buku Keempat'), findsNothing);
    expect(find.text('Buku yang sudah dikembalikan'), findsOneWidget);
    expect(find.text('Anggota Pertama'), findsOneWidget);
    final title = tester.widget<Text>(
      find.text(
        'Judul buku panjang untuk memastikan teks mendapat dua baris penuh',
      ),
    );
    expect(title.maxLines, 2);
    expect(title.style?.fontSize, 15);

    await tester.ensureVisible(find.text('Lihat Semua'));
    await tester.tap(find.text('Lihat Semua'));
    expect(selectedTab, 2);
  });

  testWidgets('Guru and Siswa dashboards share the style but differ by role', (
    WidgetTester tester,
  ) async {
    tester.view.physicalSize = const Size(360, 780);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    for (final role in [UserRole.guru, UserRole.siswa]) {
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: DashboardContent(
              books: const [
                Book(
                  id: 1,
                  title: 'Buku Rekomendasi',
                  author: 'Penulis',
                  category: 'Umum',
                  copies: 2,
                ),
              ],
              members: const [],
              loans: const [],
              isAdmin: false,
              role: role,
              userName: 'Ayu',
              availableCopies: 2,
              availableBookCopies: (_) => 2,
              loansTabIndex: 2,
              onSelectTab: (_) {},
              onSearch: (_) {},
              onNotification: () {},
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Buku Rekomendasi'), findsOneWidget);
      expect(find.text('Buku Sedang Dipinjam'), findsOneWidget);
      if (role == UserRole.guru) {
        expect(find.text('Selamat beraktivitas, Ayu'), findsOneWidget);
        expect(find.text('Koleksi untuk Guru'), findsOneWidget);
      } else {
        expect(find.text('Hai, Ayu'), findsOneWidget);
        expect(find.text('Rekomendasi Buku'), findsOneWidget);
      }
      expect(tester.takeException(), isNull);
    }
  });

  testWidgets('Admin dashboard uses current library and account summaries', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: DashboardContent(
            books: const [
              Book(
                id: 1,
                title: 'Buku Aktif',
                author: 'Penulis',
                category: 'Umum',
                copies: 2,
              ),
            ],
            members: const [
              Member(
                id: 1,
                name: 'Anggota Uji',
                phone: '',
                email: 'anggota@example.test',
              ),
            ],
            loans: [
              Loan(
                id: 1,
                bookId: 1,
                memberId: 1,
                bookTitle: 'Buku Aktif',
                memberName: 'Anggota Uji',
                borrowedAt: DateTime(2026, 11, 1),
                dueAt: DateTime(2026, 11, 8),
              ),
              Loan(
                id: 2,
                bookId: 1,
                memberId: 1,
                bookTitle: 'Buku Selesai',
                memberName: 'Anggota Uji',
                borrowedAt: DateTime(2026, 10, 1),
                dueAt: DateTime(2026, 10, 8),
                returnedAt: DateTime(2026, 10, 7),
              ),
            ],
            isAdmin: true,
            role: UserRole.admin,
            userName: 'Admin SIP',
            accountCount: 3,
            loansTabIndex: 3,
            onManageUsers: () {},
            onSelectTab: (_) {},
            onSearch: (_) {},
            onNotification: () {},
          ),
        ),
      ),
    );

    expect(find.text('Pusat pengelolaan perpustakaan · Admin'), findsOneWidget);
    expect(find.text('Judul Buku'), findsOneWidget);
    expect(find.text('Anggota'), findsOneWidget);
    expect(find.text('Pengguna'), findsOneWidget);
    expect(find.text('Peminjaman Aktif'), findsOneWidget);
    expect(find.text('Pengembalian'), findsOneWidget);
    expect(find.text('Buku Selesai'), findsOneWidget);
    expect(find.text('Kelola Akun Pengguna'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('book catalog search preserves the borrow action', (
    WidgetTester tester,
  ) async {
    final session = await ensureTestAdmin();
    tester.view.physicalSize = const Size(360, 780);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    var query = '';
    const books = [
      Book(
        id: 1,
        title: 'Jaringan Komputer',
        author: 'Penulis A',
        category: 'TKJ',
        copies: 2,
      ),
      Book(
        id: 2,
        title: 'Desain Visual',
        author: 'Penulis B',
        category: 'Multimedia',
        copies: 1,
      ),
    ];

    await tester.pumpWidget(
      MaterialApp(
        home: StatefulBuilder(
          builder: (context, setState) => BooksPage(
            session: session,
            books: books,
            availableCopies: (book) => book.copies,
            searchQuery: query,
            onSearchChanged: (value) => setState(() => query = value),
            onBorrow: (_) {},
          ),
        ),
      ),
    );

    expect(find.text('Jaringan Komputer'), findsOneWidget);
    expect(find.text('Desain Visual'), findsOneWidget);
    expect(find.text('Pinjam Buku'), findsNWidgets(2));
    await tester.enterText(find.byType(TextField), 'Multimedia');
    await tester.pumpAndSettle();
    expect(find.text('Desain Visual'), findsOneWidget);
    expect(find.text('Jaringan Komputer'), findsNothing);
    expect(find.text('Pinjam Buku'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('admin can search the locally stored user accounts', (
    WidgetTester tester,
  ) async {
    final session = await ensureTestAdmin();
    await accountStore.createAccount(
      session: session,
      login: 'guru@example.test',
      password: 'password123',
      role: UserRole.guru,
    );
    tester.view.physicalSize = const Size(360, 780);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      MaterialApp(
        home: UserAccountsPage(
          session: session,
          members: const [],
          accountStore: accountStore,
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('admin@email.com'), findsOneWidget);
    expect(find.text('guru@example.test'), findsOneWidget);

    await tester.enterText(find.byType(TextField), 'guru');
    await tester.pumpAndSettle();
    expect(find.text('admin@email.com'), findsNothing);
    expect(find.text('guru@example.test'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('book list contains searchable TKJ, RPL, and Multimedia titles', (
    WidgetTester tester,
  ) async {
    await ensureTestAdmin();
    await pumpApp(tester);
    await tester.enterText(find.byType(TextFormField).at(0), 'admin@email.com');
    await tester.enterText(find.byType(TextFormField).at(1), 'password123');
    await tester.tap(find.byKey(const Key('login_submit_button')));
    await pumpUntilFound(
      tester,
      find.byKey(const Key('bottom_navigation_Beranda')),
    );

    final searches = [
      (
        'TKJ',
        'Dasar-Dasar Teknik Jaringan Komputer dan Telekomunikasi untuk SMK/MAK Kelas X',
      ),
      (
        'RPL',
        'Dasar-Dasar Pengembangan Perangkat Lunak dan Gim untuk SMK/MAK Kelas X',
      ),
      (
        'Multimedia',
        'Dasar - dasar Desain Komunikasi Visual untuk SMK/MAK Kelas X Semester 1',
      ),
    ];

    for (var index = 0; index < searches.length; index++) {
      if (index > 0) {
        await tester.tap(find.text('Beranda').last);
        await tester.pumpAndSettle();
      }
      await tester.enterText(find.byType(TextField).first, searches[index].$1);
      await tester.tap(find.text('Buku').last);
      await tester.pumpAndSettle();

      expect(find.text(searches[index].$2), findsOneWidget);
      expect(find.text('Buku tidak ditemukan.'), findsNothing);
      if (index == 0) {
        final title = tester.widget<Text>(find.text(searches[index].$2));
        expect(title.maxLines, 2);
        expect(title.style?.fontSize, 15);
        expect(find.text('Tambah Buku'), findsOneWidget);
        expect(find.byType(FloatingActionButton), findsNothing);
      }
    }
  });

  testWidgets('menus add books and process loan returns', (
    WidgetTester tester,
  ) async {
    await ensureTestAdmin();
    await pumpApp(tester);
    await tester.enterText(find.byType(TextFormField).at(0), 'admin@email.com');
    await tester.enterText(find.byType(TextFormField).at(1), 'password123');
    await tester.tap(find.byKey(const Key('login_submit_button')));
    await pumpUntilFound(
      tester,
      find.byKey(const Key('bottom_navigation_Beranda')),
    );

    await tester.tap(find.text('Buku').last);
    await tester.pumpAndSettle();
    expect(find.text('Data Buku'), findsOneWidget);
    await tester.tap(find.text('Tambah Buku'));
    await tester.pumpAndSettle();

    await tester.enterText(find.byType(TextFormField).at(0), 'Buku Tes');
    await tester.enterText(find.byType(TextFormField).at(1), 'Penulis Tes');
    await tester.enterText(find.byType(TextFormField).at(2), 'Umum');
    await tester.enterText(find.byType(TextFormField).at(3), '2');
    await tester.tap(find.text('Simpan'));
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(find.text('Buku Tes'), 240);
    expect(find.text('Buku Tes'), findsOneWidget);

    await tester.tap(find.text('Transaksi').last);
    await tester.pumpAndSettle();
    expect(find.text('Sedang Dipinjam (0)'), findsOneWidget);
    await tester.tap(find.text('Pinjam Buku'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Simpan'));
    await tester.pumpAndSettle();
    expect(find.text('Sedang Dipinjam (1)'), findsOneWidget);
    expect((await libraryStore.load()).loans, hasLength(1));

    await tester.tap(find.byTooltip('Proses pengembalian').first);
    await tester.pumpAndSettle();
    expect(find.text('Konfirmasi pengembalian'), findsOneWidget);
    await tester.tap(find.text('Ya, Kembalikan'));
    await tester.pumpAndSettle();
    expect(find.text('Sudah Dikembalikan (1)'), findsOneWidget);
    expect(find.text('Sedang Dipinjam (0)'), findsOneWidget);
    expect((await libraryStore.load()).loans.single.status, 'Dikembalikan');

    await tester.pump(const Duration(seconds: 5));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Pinjam Buku'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Simpan'));
    await tester.pumpAndSettle();
    expect(find.text('Sedang Dipinjam (1)'), findsOneWidget);
    expect((await libraryStore.load()).loans, hasLength(2));
  });

  testWidgets('profile shows entered email and confirms logout', (
    WidgetTester tester,
  ) async {
    await createTestAccount('petugas@sip.id', UserRole.guru);
    await pumpApp(tester);
    await tester.enterText(find.byType(TextFormField).at(0), 'petugas@sip.id');
    await tester.enterText(find.byType(TextFormField).at(1), 'password123');
    await tester.tap(find.byKey(const Key('login_submit_button')));
    await pumpUntilFound(
      tester,
      find.byKey(const Key('bottom_navigation_Beranda')),
    );

    await tester.tap(find.text('Profil').last);
    await tester.pumpAndSettle();
    expect(find.text('Nama belum diisi'), findsNWidgets(2));
    expect(find.text('Nomor telepon belum diisi'), findsOneWidget);
    expect(find.text('petugas@sip.id'), findsNWidgets(2));
    expect(find.text('Guru'), findsNWidgets(2));
    await tester.scrollUntilVisible(
      find.byKey(const Key('profile_account_settings')),
      240,
    );
    expect(find.text('Edit Profil'), findsNothing);
    expect(find.byIcon(Icons.edit_outlined), findsNothing);
    expect(find.text('Pengaturan Akun'), findsOneWidget);
    expect(find.text('Tentang SIP Mobile'), findsOneWidget);
    await tester.scrollUntilVisible(find.text('Versi Aplikasi'), 240);
    expect(find.text('1.0.0+1'), findsOneWidget);

    await tester.scrollUntilVisible(
      find.byKey(const Key('profile_logout_button')),
      240,
    );
    await tester.tap(find.byKey(const Key('profile_logout_button')));
    await tester.pumpAndSettle();
    expect(find.text('Keluar dari akun?'), findsOneWidget);
    await tester.tap(find.text('Batal'));
    await tester.pumpAndSettle();
    expect(find.text('Profil'), findsWidgets);

    await tester.scrollUntilVisible(
      find.byKey(const Key('profile_logout_button')),
      240,
    );
    await tester.tap(find.byKey(const Key('profile_logout_button')));
    await tester.pumpAndSettle();
    await tester.tap(
      find.descendant(
        of: find.byType(AlertDialog),
        matching: find.text('Keluar'),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Selamat Datang Kembali'), findsOneWidget);
  });

  testWidgets('profile email follows each locally validated login', (
    WidgetTester tester,
  ) async {
    await createTestAccount('pertama@sip.id', UserRole.guru, memberId: 1);
    await createTestAccount('kedua@sip.id', UserRole.siswa, memberId: 2);
    await pumpApp(tester);

    Future<void> loginWith(String login) async {
      await tester.enterText(find.byType(TextFormField).at(0), login);
      await tester.enterText(find.byType(TextFormField).at(1), 'password123');
      await tester.tap(find.byKey(const Key('login_submit_button')));
      await pumpUntilFound(
        tester,
        find.byKey(const Key('bottom_navigation_Beranda')),
      );
    }

    Future<void> logout() async {
      await tester.tap(find.text('Profil').last);
      await tester.pumpAndSettle();
      await tester.scrollUntilVisible(
        find.byKey(const Key('profile_logout_button')),
        240,
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('profile_logout_button')));
      await tester.pumpAndSettle();
      await tester.tap(
        find.descendant(
          of: find.byType(AlertDialog),
          matching: find.text('Keluar'),
        ),
      );
      await tester.pumpAndSettle();
    }

    await loginWith('pertama@sip.id');
    await tester.tap(find.text('Buku').last);
    await tester.pumpAndSettle();
    expect(find.text('Tambah Buku'), findsNothing);
    expect(find.text('Anggota'), findsNothing);
    expect(find.text('Laporan'), findsNothing);
    await tester.tap(find.text('Riwayat').last);
    await tester.pumpAndSettle();
    expect(find.text('Andi Saputra'), findsOneWidget);
    expect(find.text('Siti Rahma'), findsNothing);
    await tester.tap(find.text('Profil').last);
    await tester.pumpAndSettle();
    expect(find.text('pertama@sip.id'), findsNWidgets(2));

    await logout();
    expect(find.text('Selamat Datang Kembali'), findsOneWidget);

    await loginWith('kedua@sip.id');
    expect(find.text('Guru'), findsNothing);
    expect(find.text('Laporan'), findsNothing);
    await tester.tap(find.text('Profil').last);
    await tester.pumpAndSettle();
    expect(find.text('kedua@sip.id'), findsNWidgets(2));
    expect(find.text('pertama@sip.id'), findsNothing);
  });

  testWidgets(
    'account settings updates profile details and returns to profile page',
    (WidgetTester tester) async {
      await createTestAccount('akun@sip.id', UserRole.siswa);
      await pumpApp(tester);
      await tester.enterText(find.byType(TextFormField).at(0), 'akun@sip.id');
      await tester.enterText(find.byType(TextFormField).at(1), 'password123');
      await tester.tap(find.byKey(const Key('login_submit_button')));
      await pumpUntilFound(
        tester,
        find.byKey(const Key('bottom_navigation_Beranda')),
      );

      await tester.tap(find.text('Profil').last);
      await tester.pumpAndSettle();
      await tester.scrollUntilVisible(
        find.byKey(const Key('profile_account_settings')),
        240,
      );
      await tester.ensureVisible(
        find.byKey(const Key('profile_account_settings')),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('profile_account_settings')));
      await tester.pumpAndSettle();

      expect(find.text('Email/Username Login'), findsOneWidget);
      expect(find.text('akun@sip.id'), findsOneWidget);
      expect(
        find.text('Identitas login tidak dapat diubah melalui pengaturan ini.'),
        findsOneWidget,
      );
      expect(find.text('Pengaturan Akun'), findsOneWidget);
      expect(find.text('Data Profil'), findsOneWidget);
      expect(find.text('Edit Profil'), findsNothing);
      expect(find.byType(TextFormField), findsNWidgets(2));
      expect(
        tester
            .widget<TextFormField>(
              find.byKey(const Key('account_settings_name_field')),
            )
            .controller!
            .text,
        isEmpty,
      );

      await tester.enterText(
        find.byKey(const Key('account_settings_name_field')),
        'Nama Sementara',
      );
      await tester.tap(find.text('Batal'));
      await tester.pumpAndSettle();
      expect(
        tester
            .widget<TextFormField>(
              find.byKey(const Key('account_settings_name_field')),
            )
            .controller!
            .text,
        isEmpty,
      );

      await tester.tap(find.text('Simpan'));
      await tester.pumpAndSettle();
      expect(find.text('Nama lengkap wajib diisi'), findsOneWidget);

      await tester.enterText(
        find.byKey(const Key('account_settings_name_field')),
        'Rani Aulia',
      );
      await tester.tap(find.byKey(const Key('account_settings_phone_field')));
      await tester.pump();
      expect(
        tester
            .widget<EditableText>(
              find.descendant(
                of: find.byKey(const Key('account_settings_phone_field')),
                matching: find.byType(EditableText),
              ),
            )
            .focusNode
            .hasFocus,
        isTrue,
      );
      expect(tester.testTextInput.isVisible, isTrue);
      await tester.enterText(
        find.byKey(const Key('account_settings_phone_field')),
        '081234567890',
      );
      await tester.testTextInput.receiveAction(TextInputAction.done);
      await tester.pump();
      await tester.drag(find.byType(ListView).last, const Offset(0, -200));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Simpan'));
      await tester.pumpAndSettle();
      expect(
        find.text('Pengaturan akun disimpan di perangkat ini.'),
        findsOneWidget,
      );

      await tester.tap(find.byTooltip('Kembali ke Profil'));
      await tester.pumpAndSettle();
      expect(find.text('rani'), findsNothing);
      await tester.drag(find.byType(ListView).first, const Offset(0, 900));
      await tester.pumpAndSettle();
      expect(find.text('Rani Aulia'), findsWidgets);
      expect(find.text('akun@sip.id'), findsWidgets);
      await tester.scrollUntilVisible(find.text('081234567890'), 240);
      expect(find.text('081234567890'), findsOneWidget);

      final savedProfile = await UserProfileLocalStore().load('akun@sip.id');
      expect(savedProfile.name, 'Rani Aulia');
      expect(savedProfile.phone, '081234567890');

      await tester.scrollUntilVisible(
        find.byKey(const Key('profile_account_settings')),
        240,
      );
      await tester.tap(find.byKey(const Key('profile_account_settings')));
      await tester.pumpAndSettle();
      expect(
        tester
            .widget<TextFormField>(
              find.byKey(const Key('account_settings_name_field')),
            )
            .controller!
            .text,
        'Rani Aulia',
      );
      expect(
        tester
            .widget<TextFormField>(
              find.byKey(const Key('account_settings_phone_field')),
            )
            .controller!
            .text,
        '081234567890',
      );
      await tester.tap(find.byTooltip('Kembali ke Profil'));
      await tester.pumpAndSettle();

      await tester.scrollUntilVisible(
        find.byKey(const Key('profile_logout_button')),
        240,
      );
      await tester.tap(find.byKey(const Key('profile_logout_button')));
      await tester.pumpAndSettle();
      expect(find.text('Keluar dari akun?'), findsOneWidget);
      await tester.tap(
        find.descendant(
          of: find.byType(AlertDialog),
          matching: find.text('Keluar'),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('Selamat Datang Kembali'), findsOneWidget);

      final profileAfterLogout = await UserProfileLocalStore().load(
        'akun@sip.id',
      );
      expect(profileAfterLogout.name, 'Rani Aulia');
      expect(profileAfterLogout.phone, '081234567890');

      await tester.enterText(find.byType(TextFormField).at(0), 'akun@sip.id');
      await tester.enterText(find.byType(TextFormField).at(1), 'password123');
      await tester.tap(find.byKey(const Key('login_submit_button')));
      await pumpUntilFound(
        tester,
        find.byKey(const Key('bottom_navigation_Beranda')),
      );

      await tester.tap(find.text('Profil').last);
      await tester.pumpAndSettle();
      expect(find.text('Rani Aulia'), findsNWidgets(2));
      expect(find.text('081234567890'), findsOneWidget);
      await tester.scrollUntilVisible(
        find.byKey(const Key('profile_account_settings')),
        240,
      );
      await tester.tap(find.byKey(const Key('profile_account_settings')));
      await tester.pumpAndSettle();
      expect(
        tester
            .widget<TextFormField>(
              find.byKey(const Key('account_settings_name_field')),
            )
            .controller!
            .text,
        'Rani Aulia',
      );
      expect(
        tester
            .widget<TextFormField>(
              find.byKey(const Key('account_settings_phone_field')),
            )
            .controller!
            .text,
        '081234567890',
      );
    },
  );
}
