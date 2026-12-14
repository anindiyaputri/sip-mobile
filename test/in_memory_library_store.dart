import 'dart:convert';

import 'package:flutter_application_1/models/library_models.dart';
import 'package:flutter_application_1/services/library_local_store.dart';

class InMemoryLibraryStore extends LibraryLocalStore {
  InMemoryLibraryStore() : super();

  final List<Book> _books = [];
  final List<Member> _members = [];
  final List<Loan> _loans = [];
  bool _seeded = false;
  int _nextBookId = 1;
  int _nextMemberId = 1;
  int _nextLoanId = 1;

  @override
  Future<LibrarySnapshot> initialize({
    required List<Book> initialBooks,
    required List<Member> initialMembers,
  }) async {
    if (!_seeded) {
      _seeded = true;
      for (final b in initialBooks) {
        _books.add(
          Book(
            id: _nextBookId++,
            title: b.title,
            author: b.author,
            category: b.category,
            copies: b.copies,
          ),
        );
      }
      for (final m in initialMembers) {
        _members.add(
          Member(
            id: _nextMemberId++,
            name: m.name,
            phone: m.phone,
            email: m.email,
            memberType: m.memberType,
            kelas: m.kelas,
          ),
        );
      }
    }
    return load();
  }

  @override
  Future<LibrarySnapshot> load() async => LibrarySnapshot(
    books: List.of(_books),
    members: List.of(_members),
    loans: List.of(_loans),
  );

  @override
  Future<Book> addBook(Book book) async {
    final created = Book(
      id: _nextBookId++,
      title: book.title.trim(),
      author: book.author.trim(),
      category: book.category.trim(),
      copies: book.copies,
    );
    _books.add(created);
    return created;
  }

  @override
  Future<void> updateBook(Book book) async {
    final idx = _books.indexWhere((b) => b.id == book.id);
    if (idx < 0) throw StateError('Buku tidak ditemukan.');
    _books[idx] = book;
  }

  @override
  Future<void> deleteBook(int bookId) async {
    if (_loans.any((l) => l.bookId == bookId)) {
      throw StateError(
        'Buku yang memiliki riwayat transaksi tidak dapat dihapus.',
      );
    }
    _books.removeWhere((b) => b.id == bookId);
  }

  @override
  Future<Member> addMember(Member member) async {
    final created = Member(
      id: _nextMemberId++,
      name: member.name.trim(),
      phone: member.phone.trim(),
      email: member.email.trim(),
      memberType: member.memberType,
      kelas: member.kelas.trim(),
    );
    _members.add(created);
    return created;
  }

  @override
  Future<void> updateMember(Member member) async {
    final idx = _members.indexWhere((m) => m.id == member.id);
    if (idx < 0) throw StateError('Anggota tidak ditemukan.');
    _members[idx] = member;
  }

  @override
  Future<void> deleteMember(int memberId) async {
    if (_loans.any((l) => l.memberId == memberId)) {
      throw StateError(
        'Anggota yang memiliki riwayat transaksi tidak dapat dihapus.',
      );
    }
    _members.removeWhere((m) => m.id == memberId);
  }

  @override
  Future<Loan> createLoan({
    required int memberId,
    required int bookId,
    required DateTime borrowedAt,
    required DateTime dueAt,
    required int quantity,
    required String? ownerUserId,
    String? recordedBy,
  }) async {
    final book = _books.firstWhere((b) => b.id == bookId);
    final member = _members.firstWhere((m) => m.id == memberId);
    final active = _loans
        .where((l) => l.bookId == bookId && l.returnedAt == null)
        .fold(0, (sum, l) => sum + l.quantity);
    if (active + quantity > book.copies) {
      throw const FormatException('Buku tidak tersedia karena stok sudah habis.');
    }
    final created = Loan(
      id: _nextLoanId++,
      bookId: book.id,
      memberId: member.id,
      bookTitle: book.title,
      memberName: member.name,
      borrowedAt: borrowedAt,
      dueAt: dueAt,
      quantity: quantity,
      ownerUserId: ownerUserId,
      recordedBy: recordedBy,
    );
    _loans.add(created);
    return created;
  }

  @override
  Future<Loan> returnLoan(
    int loanId,
    DateTime returnedAt, {
    String? ownerUserId,
  }) async {
    final idx = _loans.indexWhere((l) => l.id == loanId);
    if (idx < 0) throw StateError('Transaksi tidak ditemukan.');
    final current = _loans[idx];
    if (current.returnedAt != null) {
      throw StateError('Transaksi ini sudah dikembalikan.');
    }
    final updated = Loan(
      id: current.id,
      bookId: current.bookId,
      memberId: current.memberId,
      bookTitle: current.bookTitle,
      memberName: current.memberName,
      borrowedAt: current.borrowedAt,
      dueAt: current.dueAt,
      quantity: current.quantity,
      returnedAt: returnedAt,
      ownerUserId: current.ownerUserId,
      recordedBy: current.recordedBy,
    );
    _loans[idx] = updated;
    return updated;
  }

  @override
  Future<String> exportBackupJson() async => jsonEncode({'backupVersion': 1});

  @override
  Future<void> importBackupJson(String jsonContent) async {}

  @override
  Future<void> close() async {}
}

