import 'dart:convert';
import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';

import '../controllers/library_controller.dart';
import '../models/library_models.dart';
import '../models/user_profile.dart';
import '../services/library_local_store.dart';
import '../services/user_account_store.dart';
import '../utils/date_formatter.dart';
import '../utils/error_helper.dart';
import '../widgets/dashboard_widgets.dart';
import '../widgets/library_form_dialogs.dart';
import 'books_page.dart';
import 'loan_reports_page.dart';
import 'loans_page.dart';
import 'login_page.dart';
import 'members_page.dart';
import 'profile_page.dart';
import 'user_accounts_page.dart';

class DashboardPage extends StatefulWidget {
  const DashboardPage({
    super.key,
    required this.session,
    required this.userProfile,
    required this.accountStore,
    this.libraryStore,
  });

  final AuthenticatedSession session;
  final UserProfile userProfile;
  final UserAccountStore accountStore;
  final LibraryLocalStore? libraryStore;

  @override
  State<DashboardPage> createState() => _DashboardPageState();
}

class _DashboardPageState extends State<DashboardPage> {
  int _selectedIndex = 0;
  late final LibraryController _controller;

  @override
  void initState() {
    super.initState();
    _controller = LibraryController(
      session: widget.session,
      initialProfile: widget.userProfile,
      accountStore: widget.accountStore,
      libraryStore: widget.libraryStore,
    );
    _controller.addListener(_onControllerChanged);
    _initLibrary();
  }

  void _onControllerChanged() {
    if (mounted) setState(() {});
  }

  Future<void> _initLibrary() async {
    try {
      await _controller.loadLibrary();
    } catch (error) {
      if (mounted) {
        _showMessage(
          'Data perpustakaan gagal dimuat: ${friendlyErrorMessage(error)}',
        );
      }
    }
  }

  @override
  void dispose() {
    _controller.removeListener(_onControllerChanged);
    _controller.dispose();
    super.dispose();
  }

  bool get _isPetugas => _controller.isPetugas;

  void _showMessage(String message) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }

  Future<bool> _saveProfile(UserProfile profile) async {
    try {
      return await _controller.saveProfile(profile);
    } catch (error) {
      if (mounted) _showMessage(friendlyErrorMessage(error));
      return false;
    }
  }

  Future<void> _addBook() async {
    final book = await showBookForm(context);
    if (!mounted || book == null) return;
    try {
      await _controller.addBook(book);
      if (mounted) _showMessage('Buku berhasil ditambahkan.');
    } catch (error) {
      if (mounted) {
        _showMessage('Buku gagal disimpan: ${friendlyErrorMessage(error)}');
      }
    }
  }

  Future<void> _editBook(Book existing) async {
    final updated = await showBookForm(context, existing: existing);
    if (!mounted || updated == null) return;
    try {
      await _controller.updateBook(
        Book(
          id: existing.id,
          title: updated.title,
          author: updated.author,
          category: updated.category,
          copies: updated.copies,
        ),
      );
      if (mounted) _showMessage('Data buku berhasil diperbarui.');
    } catch (error) {
      if (mounted) {
        _showMessage('Buku gagal diperbarui: ${friendlyErrorMessage(error)}');
      }
    }
  }

  Future<void> _deleteBook(Book book) async {
    final confirmed = await showDeleteConfirmation(
      context,
      title: 'Hapus buku?',
      message: 'Buku "${book.title}" akan dihapus dari daftar perpustakaan.',
    );
    if (!mounted || !confirmed) return;
    try {
      await _controller.deleteBook(book.id);
      if (mounted) _showMessage('Buku berhasil dihapus.');
    } catch (error) {
      if (mounted) {
        _showMessage('Buku gagal dihapus: ${friendlyErrorMessage(error)}');
      }
    }
  }

  Future<void> _addMember() async {
    final member = await showMemberForm(context);
    if (!mounted || member == null) return;
    try {
      await _controller.addMember(member);
      if (mounted) _showMessage('Anggota berhasil ditambahkan.');
    } catch (error) {
      if (mounted) {
        _showMessage('Anggota gagal disimpan: ${friendlyErrorMessage(error)}');
      }
    }
  }

  Future<void> _editMember(Member existing) async {
    final updated = await showMemberForm(context, existing: existing);
    if (!mounted || updated == null) return;
    try {
      await _controller.updateMember(
        Member(
          id: existing.id,
          name: updated.name,
          phone: updated.phone,
          email: updated.email,
          memberType: updated.memberType,
          kelas: updated.kelas,
        ),
      );
      if (mounted) _showMessage('Data anggota berhasil diperbarui.');
    } catch (error) {
      if (mounted) {
        _showMessage(
          'Anggota gagal diperbarui: ${friendlyErrorMessage(error)}',
        );
      }
    }
  }

  Future<void> _deleteMember(Member member) async {
    final confirmed = await showDeleteConfirmation(
      context,
      title: 'Hapus anggota?',
      message: 'Data anggota "${member.name}" akan dihapus dari sistem.',
    );
    if (!mounted || !confirmed) return;
    try {
      await _controller.deleteMember(member.id);
      if (mounted) _showMessage('Anggota berhasil dihapus.');
    } catch (error) {
      if (mounted) {
        _showMessage('Anggota gagal dihapus: ${friendlyErrorMessage(error)}');
      }
    }
  }

  Future<void> _addLoan() async {
    if (!_isPetugas || _controller.isSavingTransaction) return;
    if (_controller.members.isEmpty || _controller.books.isEmpty) {
      _showMessage(
        _controller.members.isEmpty
            ? 'Tambahkan anggota sebelum mencatat peminjaman.'
            : 'Tambahkan buku sebelum mencatat peminjaman.',
      );
      return;
    }

    final loan = await showLoanForm(
      context,
      _controller.books,
      _controller.members,
      _controller.availableCopies,
    );
    if (!mounted || loan == null) return;
    try {
      await _controller.createLoan(loan);
      if (mounted) _showMessage('Peminjaman berhasil disimpan.');
    } catch (error) {
      if (mounted) {
        _showMessage(
          'Peminjaman gagal disimpan: ${friendlyErrorMessage(error)}',
        );
      }
    }
  }

  Future<void> _returnLoan(Loan loan) async {
    if (!_isPetugas || _controller.isSavingTransaction) return;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Konfirmasi pengembalian'),
        content: Text('Kembalikan buku "${loan.bookTitle}"?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Batal'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text('Ya, Kembalikan'),
          ),
        ],
      ),
    );
    if (!mounted || confirmed != true) return;
    try {
      await _controller.returnLoan(loan);
      if (mounted) _showMessage('${loan.bookTitle} berhasil dikembalikan.');
    } catch (error) {
      if (mounted) {
        _showMessage(
          'Pengembalian gagal disimpan: ${friendlyErrorMessage(error)}',
        );
      }
    }
  }

  Future<void> _exportBackup() async {
    try {
      final json = await _controller.exportBackupJson();
      final now = DateTime.now();
      final stamp =
          '${now.year}${now.month.toString().padLeft(2, '0')}${now.day.toString().padLeft(2, '0')}';
      final uri = await FilePicker.saveFile(
        dialogTitle: 'Simpan cadangan database SIP Mobile',
        fileName: 'sip_mobile_backup_$stamp.json',
        bytes: utf8.encode(json),
        mimeType: 'application/json',
      );
      if (!mounted) return;
      if (uri != null) {
        _showMessage('Cadangan database berhasil disimpan.');
      }
    } catch (error) {
      if (mounted) {
        _showMessage('Ekspor cadangan gagal: ${friendlyErrorMessage(error)}');
      }
    }
  }

  Future<void> _importBackup() async {
    try {
      final picked = await FilePicker.pickFile(
        dialogTitle: 'Pilih file cadangan SIP Mobile (.json)',
        type: FileType.custom,
        allowedExtensions: const ['json'],
      );
      if (picked == null || !mounted) return;

      final confirmed = await showDialog<bool>(
        context: context,
        builder: (dialogContext) => AlertDialog(
          title: const Text('Pulihkan cadangan data?'),
          content: const Text(
            'Data buku, anggota, transaksi, dan akun di perangkat ini akan '
            'digantikan oleh isi file cadangan yang dipilih.',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext, false),
              child: const Text('Batal'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(dialogContext, true),
              child: const Text('Ya, Pulihkan'),
            ),
          ],
        ),
      );
      if (confirmed != true || !mounted) return;

      String content;
      final path = picked.path;
      if (path != null && path.isNotEmpty) {
        content = await File(path).readAsString();
      } else {
        throw const FormatException('Lokasi file cadangan tidak dapat dibaca.');
      }

      await _controller.importBackupJson(content);
      if (mounted) _showMessage('Cadangan database berhasil dipulihkan.');
    } catch (error) {
      if (mounted) {
        _showMessage(
          'Pemulihan cadangan gagal: ${friendlyErrorMessage(error)}',
        );
      }
    }
  }

  void _selectTab(int index) {
    final tabCount = _isPetugas ? 6 : 4;
    if (index < 0 || index >= tabCount) return;
    setState(() => _selectedIndex = index);
    if (index == 0 && _isPetugas) {
      _controller.refreshAccountCount().catchError((_) {});
    }
  }

  Widget _buildCurrentPage() {
    if (_controller.isLoading) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }
    if (_isPetugas) {
      switch (_selectedIndex) {
        case 1:
          return BooksPage(
            session: _controller.session,
            books: _controller.books,
            availableCopies: _controller.availableCopies,
            searchQuery: _controller.bookSearch,
            onSearchChanged: _controller.setBookSearch,
            onAdd: _addBook,
            onEdit: _editBook,
            onDelete: _deleteBook,
          );
        case 2:
          return MembersPage(
            session: _controller.session,
            members: _controller.members,
            onAdd: _addMember,
            onEdit: _editMember,
            onDelete: _deleteMember,
          );
        case 3:
          return LoansPage(
            session: _controller.session,
            loans: _controller.visibleLoans,
            onAdd: _addLoan,
            onReturn: _returnLoan,
            isSavingTransaction: _controller.isSavingTransaction,
          );
        case 4:
          return LoanReportsPage(
            session: _controller.session,
            loans: _controller.loans,
            books: _controller.books,
            members: _controller.members,
          );
        case 5:
          return _buildProfilePage();
        case 6:
          return UserAccountsPage(
            session: _controller.session,
            members: _controller.members,
            accountStore: _controller.accountStore,
          );
      }
    } else {
      switch (_selectedIndex) {
        case 1:
          return BooksPage(
            session: _controller.session,
            books: _controller.books,
            availableCopies: _controller.availableCopies,
            searchQuery: _controller.bookSearch,
            onSearchChanged: _controller.setBookSearch,
          );
        case 2:
          return LoansPage(
            session: _controller.session,
            loans: _controller.visibleLoans,
            onAdd: _addLoan,
            onReturn: _returnLoan,
            isSavingTransaction: _controller.isSavingTransaction,
          );
        case 3:
          return _buildProfilePage();
      }
    }

    return DashboardContent(
      books: _controller.books,
      members: _isPetugas ? _controller.members : const [],
      loans: _controller.visibleLoans,
      isPetugas: _isPetugas,
      role: _controller.session.role,
      userName: _controller.userProfile.name?.trim().isNotEmpty == true
          ? _controller.userProfile.name!.trim()
          : _controller.session.login,
      accountCount: _controller.accountCount,
      availableCopies: _controller.totalAvailableCopies,
      availableBookCopies: _controller.availableCopies,
      loansTabIndex: _isPetugas ? 3 : 2,
      onManageUsers: _isPetugas
          ? () => setState(() => _selectedIndex = 6)
          : null,
      onSelectTab: _selectTab,
      onSearch: _controller.setBookSearch,
      onNotification: () => _showMessage('Belum ada notifikasi baru.'),
    );
  }

  Widget _buildProfilePage() {
    return ProfilePage(
      session: _controller.session,
      userProfile: _controller.userProfile,
      accountStore: _controller.accountStore,
      onProfileUpdated: _saveProfile,
      onExportBackup: _isPetugas ? _exportBackup : null,
      onImportBackup: _isPetugas ? _importBackup : null,
      onLogout: () {
        Navigator.of(context).pushAndRemoveUntil<void>(
          MaterialPageRoute<void>(
            builder: (_) => LoginPage(
              accountStore: _controller.accountStore,
              libraryStore: _controller.libraryStore,
            ),
          ),
          (route) => false,
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final destinations = _isPetugas
        ? const [
            (
              icon: Icons.home_outlined,
              selectedIcon: Icons.home,
              label: 'Beranda',
            ),
            (
              icon: Icons.menu_book_outlined,
              selectedIcon: Icons.menu_book,
              label: 'Buku',
            ),
            (
              icon: Icons.people_outline,
              selectedIcon: Icons.people,
              label: 'Anggota',
            ),
            (
              icon: Icons.swap_horiz,
              selectedIcon: Icons.swap_horiz,
              label: 'Transaksi',
            ),
            (
              icon: Icons.assessment_outlined,
              selectedIcon: Icons.assessment,
              label: 'Laporan',
            ),
            (
              icon: Icons.person_outline,
              selectedIcon: Icons.person,
              label: 'Profil',
            ),
          ]
        : const [
            (
              icon: Icons.home_outlined,
              selectedIcon: Icons.home,
              label: 'Beranda',
            ),
            (
              icon: Icons.menu_book_outlined,
              selectedIcon: Icons.menu_book,
              label: 'Buku',
            ),
            (
              icon: Icons.history,
              selectedIcon: Icons.history,
              label: 'Status',
            ),
            (
              icon: Icons.person_outline,
              selectedIcon: Icons.person,
              label: 'Profil',
            ),
          ];

    return PopScope(
      canPop: _selectedIndex == 0,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop && _selectedIndex != 0) {
          setState(() => _selectedIndex = 0);
        }
      },
      child: Scaffold(
        body: _buildCurrentPage(),
        bottomNavigationBar: Container(
          decoration: BoxDecoration(
            color: colorScheme.surface,
            border: Border(top: BorderSide(color: colorScheme.outlineVariant)),
          ),
          child: SafeArea(
            top: false,
            child: SizedBox(
              key: const Key('main_bottom_navigation'),
              height: 72,
              child: Row(
                children: [
                  for (var index = 0; index < destinations.length; index++)
                    Expanded(
                      child: _buildNavigationItem(
                        icon: destinations[index].icon,
                        selectedIcon: destinations[index].selectedIcon,
                        label: destinations[index].label,
                        selected: _selectedIndex == index,
                        onTap: () => _selectTab(index),
                        colorScheme: colorScheme,
                      ),
                    ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildNavigationItem({
    required IconData icon,
    required IconData selectedIcon,
    required String label,
    required bool selected,
    required VoidCallback onTap,
    required ColorScheme colorScheme,
  }) {
    final itemColor = selected
        ? colorScheme.primary
        : colorScheme.onSurfaceVariant;

    return Semantics(
      button: true,
      selected: selected,
      label: label,
      child: InkWell(
        key: ValueKey('bottom_navigation_$label'),
        onTap: onTap,
        child: SizedBox.expand(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 11,
                  vertical: 5,
                ),
                decoration: BoxDecoration(
                  color: selected
                      ? colorScheme.primary.withValues(alpha: 0.12)
                      : Colors.transparent,
                  borderRadius: BorderRadius.circular(16),
                ),
                child: Icon(
                  selected ? selectedIcon : icon,
                  size: 22,
                  color: itemColor,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                label,
                maxLines: 1,
                softWrap: false,
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: itemColor,
                  fontSize: 10,
                  fontWeight: selected ? FontWeight.w500 : FontWeight.normal,
                  height: 1.1,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class DashboardContent extends StatelessWidget {
  const DashboardContent({
    super.key,
    required this.books,
    required this.members,
    required this.loans,
    required this.isPetugas,
    required this.loansTabIndex,
    this.role,
    this.userName = '',
    this.accountCount,
    this.availableCopies = 0,
    this.availableBookCopies,
    this.onManageUsers,
    required this.onSelectTab,
    required this.onSearch,
    required this.onNotification,
  });

  final List<Book> books;
  final List<Member> members;
  final List<Loan> loans;
  final bool isPetugas;
  final int loansTabIndex;
  final UserRole? role;
  final String userName;
  final int? accountCount;
  final int availableCopies;
  final int Function(Book)? availableBookCopies;
  final VoidCallback? onManageUsers;
  final ValueChanged<int> onSelectTab;
  final ValueChanged<String> onSearch;
  final VoidCallback onNotification;

  @override
  Widget build(BuildContext context) {
    final activeLoans = loans.where((loan) => loan.returnedAt == null).toList()
      ..sort((a, b) => b.borrowedAt.compareTo(a.borrowedAt));
    final recentLoans = [...loans]
      ..sort(
        (a, b) => (b.returnedAt ?? b.borrowedAt).compareTo(
          a.returnedAt ?? a.borrowedAt,
        ),
      );
    final recentActivity = isPetugas
        ? recentLoans
        : recentLoans.where((loan) => loan.returnedAt != null).toList();
    final returnedCount = loans.where((loan) => loan.returnedAt != null).length;
    final today = DateTime.now();
    final roleLabel = role?.label ?? (isPetugas ? 'Petugas' : 'Siswa');
    final displayName = userName.trim().isEmpty ? roleLabel : userName.trim();
    final availableTitles = books
        .where((book) => (availableBookCopies?.call(book) ?? book.copies) > 0)
        .take(3)
        .toList();

    return SafeArea(
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 760),
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(18, 18, 18, 28),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Container(
                      width: 44,
                      height: 44,
                      decoration: BoxDecoration(
                        color: Theme.of(context).colorScheme.primary,
                        borderRadius: BorderRadius.circular(14),
                      ),
                      child: const Icon(
                        Icons.local_library_rounded,
                        color: Colors.white,
                        size: 24,
                      ),
                    ),
                    const SizedBox(width: 11),
                    const Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'SIP Mobile',
                            style: TextStyle(
                              fontSize: 19,
                              fontWeight: FontWeight.w700,
                              letterSpacing: -0.3,
                            ),
                          ),
                          SizedBox(height: 2),
                          Text(
                            'Sistem Informasi Perpustakaan',
                            style: TextStyle(
                              fontSize: 12,
                              color: Color(0xFF667085),
                            ),
                          ),
                        ],
                      ),
                    ),
                    IconButton(
                      tooltip: 'Notifikasi',
                      onPressed: onNotification,
                      icon: const Icon(Icons.notifications_none_rounded),
                    ),
                  ],
                ),
                const SizedBox(height: 26),
                Text(
                  isPetugas
                      ? 'Selamat Datang, $displayName'
                      : 'Hai, $displayName',
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 24,
                    height: 1.2,
                    fontWeight: FontWeight.w700,
                    letterSpacing: -0.45,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  isPetugas
                      ? 'Pusat pengelolaan perpustakaan · $roleLabel'
                      : 'Jelajahi koleksi dan pantau status peminjaman · Siswa',
                  style: const TextStyle(
                    fontSize: 13,
                    height: 1.4,
                    color: Color(0xFF667085),
                  ),
                ),
                const SizedBox(height: 20),
                TextField(
                  onChanged: onSearch,
                  onSubmitted: (_) => onSelectTab(1),
                  textInputAction: TextInputAction.search,
                  decoration: const InputDecoration(
                    hintText: 'Cari judul, pengarang, atau kategori',
                    prefixIcon: Icon(Icons.search_rounded),
                  ),
                ),
                const SizedBox(height: 24),
                const DashboardSectionTitle(title: 'Ringkasan'),
                const SizedBox(height: 11),
                LayoutBuilder(
                  builder: (context, constraints) {
                    final columns = constraints.maxWidth >= 560 ? 3 : 2;
                    final width =
                        (constraints.maxWidth - 12 * (columns - 1)) / columns;
                    final statistics = isPetugas
                        ? [
                            StatisticCard(
                              icon: Icons.menu_book_rounded,
                              title: 'Judul Buku',
                              value: '${books.length}',
                            ),
                            StatisticCard(
                              icon: Icons.people_alt_outlined,
                              title: 'Anggota',
                              value: '${members.length}',
                            ),
                            StatisticCard(
                              icon: Icons.manage_accounts_outlined,
                              title: 'Pengguna',
                              value: accountCount?.toString() ?? '—',
                            ),
                            StatisticCard(
                              icon: Icons.bookmark_border_rounded,
                              title: 'Peminjaman Aktif',
                              value: '${activeLoans.length}',
                            ),
                            StatisticCard(
                              icon: Icons.assignment_return_outlined,
                              title: 'Pengembalian',
                              value: '$returnedCount',
                            ),
                          ]
                        : [
                            StatisticCard(
                              icon: Icons.menu_book_rounded,
                              title: 'Buku Tersedia',
                              value: '$availableCopies',
                            ),
                            StatisticCard(
                              icon: Icons.bookmark_border_rounded,
                              title: 'Peminjaman Saya',
                              value: '${activeLoans.length}',
                            ),
                          ];
                    return Wrap(
                      spacing: 12,
                      runSpacing: 12,
                      children: statistics
                          .map((card) => SizedBox(width: width, child: card))
                          .toList(),
                    );
                  },
                ),
                const SizedBox(height: 24),
                DashboardSectionTitle(
                  title: isPetugas ? 'Akses Cepat' : 'Mulai Membaca',
                ),
                const SizedBox(height: 11),
                LayoutBuilder(
                  builder: (context, constraints) {
                    final width = (constraints.maxWidth - 10) / 2;
                    final actions = isPetugas
                        ? [
                            DashboardActionCard(
                              icon: Icons.menu_book_outlined,
                              title: 'Data Buku',
                              onTap: () => onSelectTab(1),
                            ),
                            DashboardActionCard(
                              icon: Icons.people_outline_rounded,
                              title: 'Data Anggota',
                              onTap: () => onSelectTab(2),
                            ),
                            DashboardActionCard(
                              icon: Icons.swap_horiz_rounded,
                              title: 'Transaksi',
                              onTap: () => onSelectTab(3),
                            ),
                            DashboardActionCard(
                              icon: Icons.assessment_outlined,
                              title: 'Laporan',
                              onTap: () => onSelectTab(4),
                            ),
                            if (onManageUsers != null)
                              DashboardActionCard(
                                icon: Icons.manage_accounts_outlined,
                                title: 'Kelola Akun Pengguna',
                                onTap: onManageUsers!,
                              ),
                          ]
                        : [
                            DashboardActionCard(
                              icon: Icons.search_rounded,
                              title: 'Cari Buku',
                              onTap: () => onSelectTab(1),
                            ),
                            DashboardActionCard(
                              icon: Icons.history_rounded,
                              title: 'Status Peminjaman',
                              onTap: () => onSelectTab(loansTabIndex),
                            ),
                          ];
                    return Wrap(
                      spacing: 10,
                      runSpacing: 10,
                      children: actions
                          .map(
                            (action) => SizedBox(width: width, child: action),
                          )
                          .toList(),
                    );
                  },
                ),
                if (!isPetugas) ...[
                  const SizedBox(height: 24),
                  Row(
                    children: [
                      const Expanded(
                        child: DashboardSectionTitle(
                          title: 'Buku Sedang Dipinjam',
                        ),
                      ),
                      TextButton(
                        onPressed: () => onSelectTab(loansTabIndex),
                        child: const Text('Lihat Semua'),
                      ),
                    ],
                  ),
                  const SizedBox(height: 7),
                  if (activeLoans.isEmpty)
                    const DashboardEmptyState(
                      icon: Icons.menu_book_outlined,
                      message: 'Tidak ada buku yang sedang dipinjam.',
                    )
                  else
                    ...activeLoans
                        .take(3)
                        .map(
                          (loan) => Padding(
                            padding: const EdgeInsets.only(bottom: 9),
                            child: BorrowedBookCard(
                              title: loan.bookTitle,
                              borrower: loan.memberName,
                              dueDate: formatDashboardDate(loan.dueAt),
                              status: isLoanOverdueOn(loan.dueAt, today)
                                  ? 'Terlambat'
                                  : 'Dipinjam',
                            ),
                          ),
                        ),
                  const SizedBox(height: 18),
                  const DashboardSectionTitle(title: 'Rekomendasi Buku'),
                  const SizedBox(height: 9),
                  if (availableTitles.isEmpty)
                    const DashboardEmptyState(
                      icon: Icons.search_off_rounded,
                      message: 'Belum ada buku yang tersedia saat ini.',
                    )
                  else
                    ...availableTitles.map(
                      (book) => RecommendationBookCard(
                        book: book,
                        available:
                            availableBookCopies?.call(book) ?? book.copies,
                        onTap: () => onSelectTab(1),
                      ),
                    ),
                  const SizedBox(height: 16),
                  const DashboardSectionTitle(title: 'Aktivitas Terbaru'),
                  const SizedBox(height: 9),
                  if (recentActivity.isEmpty)
                    const DashboardEmptyState(
                      icon: Icons.history_rounded,
                      message: 'Riwayat pengembalian akan muncul di sini.',
                    )
                  else
                    ...recentActivity
                        .take(3)
                        .map(
                          (loan) => LoanActivityCard(
                            loan: loan,
                            showBorrower: false,
                          ),
                        ),
                ] else ...[
                  const SizedBox(height: 18),
                  const DashboardSectionTitle(
                    title: 'Aktivitas Transaksi Terbaru',
                  ),
                  const SizedBox(height: 9),
                  if (recentActivity.isEmpty)
                    const DashboardEmptyState(
                      icon: Icons.history_rounded,
                      message: 'Aktivitas transaksi akan muncul di sini.',
                    )
                  else
                    ...recentActivity
                        .take(3)
                        .map((loan) => LoanActivityCard(loan: loan)),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}
