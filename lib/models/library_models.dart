class Book {
  const Book({
    required this.id,
    required this.title,
    required this.author,
    required this.category,
    required this.copies,
  });

  final int id;
  final String title;
  final String author;
  final String category;
  final int copies;
}

class Member {
  const Member({
    required this.id,
    required this.name,
    required this.phone,
    required this.email,
    this.memberType = 'Siswa',
    this.kelas = '',
  });

  final int id;
  final String name;
  final String phone;
  final String email;
  final String memberType;
  final String kelas;
}

class Loan {
  const Loan({
    required this.id,
    required this.bookId,
    required this.memberId,
    required this.bookTitle,
    required this.memberName,
    required this.borrowedAt,
    required this.dueAt,
    this.quantity = 1,
    this.returnedAt,
    this.ownerUserId,
    this.recordedBy,
  });

  final int id;
  final int bookId;
  final int memberId;
  final String bookTitle;
  final String memberName;
  final DateTime borrowedAt;
  final DateTime dueAt;
  final int quantity;
  final DateTime? returnedAt;
  final String? ownerUserId;
  final String? recordedBy;

  String get status => returnedAt == null ? 'Dipinjam' : 'Dikembalikan';
}
