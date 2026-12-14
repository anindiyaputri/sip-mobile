import 'package:flutter/foundation.dart';

import '../data/seed_data.dart';
import '../models/library_models.dart';
import '../models/user_profile.dart';
import '../services/library_local_store.dart';
import '../services/user_account_store.dart';
import '../services/user_profile_local_store.dart';

class LibraryController extends ChangeNotifier {
  LibraryController({
    required this.session,
    required UserProfile initialProfile,
    required this.accountStore,
    LibraryLocalStore? libraryStore,
    UserProfileLocalStore? profileStore,
  }) : _userProfile = initialProfile,
       _libraryStore = libraryStore ?? LibraryLocalStore(),
       _profileStore = profileStore ?? UserProfileLocalStore();

  final AuthenticatedSession session;
  final UserAccountStore accountStore;
  final LibraryLocalStore _libraryStore;
  final UserProfileLocalStore _profileStore;

  UserProfile _userProfile;
  bool _isLoading = true;
  bool _isSavingTransaction = false;
  String _bookSearch = '';
  int? _accountCount;
  List<Book> _books = [];
  List<Member> _members = [];
  List<Loan> _loans = [];

  UserProfile get userProfile => _userProfile;
  LibraryLocalStore get libraryStore => _libraryStore;
  bool get isPetugas => session.role == UserRole.petugas;
  bool get isLoading => _isLoading;
  bool get isSavingTransaction => _isSavingTransaction;
  String get bookSearch => _bookSearch;
  int? get accountCount => _accountCount;
  List<Book> get books => _books;
  List<Member> get members => _members;
  List<Loan> get loans => _loans;

  List<Loan> get visibleLoans {
    if (isPetugas) return _loans;
    return _loans
        .where(
          (loan) =>
              loan.ownerUserId == session.userId ||
              (session.memberId != null && loan.memberId == session.memberId),
        )
        .toList();
  }

  int activeLoansForBook(int bookId) => _loans
      .where((loan) => loan.bookId == bookId && loan.returnedAt == null)
      .fold(0, (total, loan) => total + loan.quantity);

  int availableCopies(Book book) => book.copies - activeLoansForBook(book.id);

  int get totalAvailableCopies =>
      _books.fold<int>(0, (total, book) => total + availableCopies(book));

  void setBookSearch(String query) {
    _bookSearch = query;
    notifyListeners();
  }

  Future<void> loadLibrary() async {
    try {
      final snapshot = await _libraryStore.initialize(
        initialBooks: initialSeedBooks,
        initialMembers: initialSeedMembers,
      );
      _books = snapshot.books;
      _members = snapshot.members;
      _loans = snapshot.loans;
      _isLoading = false;
      notifyListeners();
      if (isPetugas) await refreshAccountCount();
    } catch (_) {
      _isLoading = false;
      notifyListeners();
      rethrow;
    }
  }

  Future<void> reloadLibrary() async {
    final snapshot = await _libraryStore.load();
    _books = snapshot.books;
    _members = snapshot.members;
    _loans = snapshot.loans;
    notifyListeners();
  }

  Future<void> refreshAccountCount() async {
    if (!isPetugas) return;
    final accounts = await accountStore.listAccounts(session);
    _accountCount = accounts.length;
    notifyListeners();
  }

  Future<bool> saveProfile(UserProfile profile) async {
    if (profile.id != session.userId) {
      throw StateError('Profil hanya dapat diubah oleh pemilik akun.');
    }
    final normalized = UserProfile(
      id: session.userId,
      email: session.login,
      name: profile.name,
      phone: profile.phone,
      photoPath: profile.photoPath,
      role: session.role.label,
    );
    final saved = await _profileStore.save(normalized);
    if (saved) {
      _userProfile = normalized;
      notifyListeners();
    }
    return saved;
  }

  Future<void> addBook(Book book) async {
    _requirePetugas('Hanya Petugas yang dapat mengelola buku.');
    await _libraryStore.addBook(book);
    await reloadLibrary();
  }

  Future<void> updateBook(Book book) async {
    _requirePetugas('Hanya Petugas yang dapat mengelola buku.');
    await _libraryStore.updateBook(book);
    await reloadLibrary();
  }

  Future<void> deleteBook(int bookId) async {
    _requirePetugas('Hanya Petugas yang dapat mengelola buku.');
    await _libraryStore.deleteBook(bookId);
    await reloadLibrary();
  }

  Future<void> addMember(Member member) async {
    _requirePetugas('Hanya Petugas yang dapat mengelola anggota.');
    await _libraryStore.addMember(member);
    await reloadLibrary();
  }

  Future<void> updateMember(Member member) async {
    _requirePetugas('Hanya Petugas yang dapat mengelola anggota.');
    await _libraryStore.updateMember(member);
    await reloadLibrary();
  }

  Future<void> deleteMember(int memberId) async {
    _requirePetugas('Hanya Petugas yang dapat mengelola anggota.');
    if (await accountStore.userIdForMember(memberId) != null) {
      throw StateError(
        'Anggota yang ditautkan ke akun pengguna tidak dapat dihapus.',
      );
    }
    await _libraryStore.deleteMember(memberId);
    await reloadLibrary();
  }

  Future<void> createLoan(Loan draft) async {
    _requirePetugas('Hanya Petugas yang dapat mencatat peminjaman.');
    if (_isSavingTransaction) return;
    _isSavingTransaction = true;
    notifyListeners();
    try {
      final ownerUserId = await accountStore.userIdForMember(draft.memberId);
      final recorder = _userProfile.name?.trim().isNotEmpty == true
          ? _userProfile.name!.trim()
          : session.login;
      await _libraryStore.createLoan(
        memberId: draft.memberId,
        bookId: draft.bookId,
        borrowedAt: draft.borrowedAt,
        dueAt: draft.dueAt,
        quantity: draft.quantity,
        ownerUserId: ownerUserId,
        recordedBy: recorder,
      );
      await reloadLibrary();
    } finally {
      _isSavingTransaction = false;
      notifyListeners();
    }
  }

  Future<void> returnLoan(Loan loan) async {
    _requirePetugas('Hanya Petugas yang dapat mencatat pengembalian.');
    if (loan.returnedAt != null) {
      throw StateError('Buku ini sudah dikembalikan.');
    }
    if (_isSavingTransaction) return;
    _isSavingTransaction = true;
    notifyListeners();
    try {
      await _libraryStore.returnLoan(loan.id, DateTime.now());
      await reloadLibrary();
    } finally {
      _isSavingTransaction = false;
      notifyListeners();
    }
  }

  Future<String> exportBackupJson() async {
    _requirePetugas('Hanya Petugas yang dapat mengekspor cadangan.');
    return _libraryStore.exportBackupJson();
  }

  Future<void> importBackupJson(String jsonContent) async {
    _requirePetugas('Hanya Petugas yang dapat memulihkan cadangan.');
    await _libraryStore.importBackupJson(jsonContent);
    await reloadLibrary();
    await refreshAccountCount();
  }

  void _requirePetugas(String message) {
    if (!isPetugas) throw StateError(message);
  }
}
