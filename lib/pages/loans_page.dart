import 'package:flutter/material.dart';

import '../models/library_models.dart';
import '../services/user_account_store.dart';
import '../utils/date_formatter.dart';

class LoansPage extends StatelessWidget {
  const LoansPage({
    super.key,
    required this.session,
    required this.loans,
    required this.onAdd,
    required this.onReturn,
    this.isSavingTransaction = false,
  });

  final AuthenticatedSession session;
  final List<Loan> loans;
  final VoidCallback onAdd;
  final ValueChanged<Loan> onReturn;
  final bool isSavingTransaction;

  @override
  Widget build(BuildContext context) {
    final isPetugas = session.role == UserRole.petugas;
    final visibleLoans = isPetugas
        ? loans
        : loans
              .where(
                (loan) =>
                    loan.ownerUserId == session.userId ||
                    (session.memberId != null &&
                        loan.memberId == session.memberId),
              )
              .toList();
    final activeLoans = visibleLoans
        .where((loan) => loan.returnedAt == null)
        .toList();
    final returnedLoans = visibleLoans
        .where((loan) => loan.returnedAt != null)
        .toList()
        .reversed
        .toList();

    return Scaffold(
      appBar: AppBar(
        title: Text(isPetugas ? 'Transaksi' : 'Status Peminjaman'),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(14, 8, 14, 100),
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  'Sedang Dipinjam (${activeLoans.length})',
                  style: const TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          if (activeLoans.isEmpty)
            const Card(
              child: ListTile(title: Text('Tidak ada peminjaman aktif.')),
            )
          else
            ...activeLoans.map(
              (loan) => _loanCard(
                context,
                loan,
                isReturned: false,
                isPetugas: isPetugas,
              ),
            ),
          const SizedBox(height: 24),
          Text(
            'Sudah Dikembalikan (${returnedLoans.length})',
            style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 8),
          if (returnedLoans.isEmpty)
            const Card(
              child: ListTile(title: Text('Belum ada buku yang dikembalikan.')),
            )
          else
            ...returnedLoans.map(
              (loan) => _loanCard(
                context,
                loan,
                isReturned: true,
                isPetugas: isPetugas,
              ),
            ),
        ],
      ),
      floatingActionButton: isPetugas
          ? FloatingActionButton.extended(
              onPressed: onAdd,
              icon: const Icon(Icons.add),
              label: const Text('Pinjam Buku'),
            )
          : null,
    );
  }

  Widget _loanCard(
    BuildContext context,
    Loan loan, {
    required bool isReturned,
    required bool isPetugas,
  }) {
    final primaryColor = Theme.of(context).colorScheme.primary;
    final overdue = !isReturned && isLoanOverdueOn(loan.dueAt, DateTime.now());
    final statusText = isReturned
        ? 'Status: Dikembalikan'
        : overdue
        ? 'Status: Terlambat'
        : 'Status: Dipinjam';
    final statusColor = isReturned
        ? const Color(0xFF27845A)
        : overdue
        ? const Color(0xFFB54708)
        : primaryColor;

    return Card(
      margin: const EdgeInsets.only(bottom: 9),
      elevation: 1,
      shadowColor: const Color(0x1417233D),
      color: Theme.of(context).colorScheme.surface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
        side: const BorderSide(color: Color(0xFFE8EDF5)),
      ),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(11, 10, 5, 10),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            CircleAvatar(
              radius: 19,
              backgroundColor: Theme.of(context).colorScheme.primaryContainer,
              child: Icon(
                isReturned ? Icons.assignment_return : Icons.menu_book_rounded,
                size: 21,
                color: primaryColor,
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Padding(
                padding: const EdgeInsets.only(top: 1),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      loan.bookTitle,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 15,
                        height: 1.2,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      '${loan.memberName} (${loan.quantity} eks.)',
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 12.5,
                        height: 1.25,
                        color: Color(0xFF647087),
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      'Dipinjam: ${formatShortDate(loan.borrowedAt)}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 12,
                        height: 1.25,
                        color: Color(0xFF667085),
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      isReturned
                          ? 'Dikembalikan: ${formatShortDate(loan.returnedAt!)}'
                          : 'Batas pengembalian: ${formatShortDate(loan.dueAt)}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 12,
                        height: 1.25,
                        color: Color(0xFF667085),
                      ),
                    ),
                    if (loan.recordedBy != null &&
                        loan.recordedBy!.isNotEmpty) ...[
                      const SizedBox(height: 3),
                      Text(
                        'Petugas: ${loan.recordedBy}',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 11.5,
                          height: 1.25,
                          color: Color(0xFF667085),
                        ),
                      ),
                    ],
                    const SizedBox(height: 3),
                    Text(
                      statusText,
                      style: TextStyle(
                        fontSize: 12,
                        height: 1.25,
                        color: statusColor,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ],
                ),
              ),
            ),
            if (!isReturned && isPetugas)
              IconButton(
                padding: EdgeInsets.zero,
                constraints: const BoxConstraints(minWidth: 40, minHeight: 40),
                tooltip: 'Proses pengembalian',
                icon: const Icon(
                  Icons.assignment_turned_in_outlined,
                  color: Color(0xFF3157D5),
                ),
                onPressed: isSavingTransaction ? null : () => onReturn(loan),
              ),
          ],
        ),
      ),
    );
  }
}
