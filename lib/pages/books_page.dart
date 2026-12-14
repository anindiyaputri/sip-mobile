import 'package:flutter/material.dart';

import '../models/library_models.dart';
import '../services/user_account_store.dart';
import '../widgets/dashboard_widgets.dart';

class BooksPage extends StatefulWidget {
  const BooksPage({
    super.key,
    required this.session,
    required this.books,
    required this.availableCopies,
    required this.searchQuery,
    this.onSearchChanged,
    this.onAdd,
    this.onEdit,
    this.onDelete,
  });

  final AuthenticatedSession session;
  final List<Book> books;
  final int Function(Book) availableCopies;
  final String searchQuery;
  final ValueChanged<String>? onSearchChanged;
  final VoidCallback? onAdd;
  final ValueChanged<Book>? onEdit;
  final ValueChanged<Book>? onDelete;

  @override
  State<BooksPage> createState() => _BooksPageState();
}

class _BooksPageState extends State<BooksPage> {
  late final TextEditingController _searchController = TextEditingController(
    text: widget.searchQuery,
  );

  @override
  void didUpdateWidget(covariant BooksPage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.searchQuery != _searchController.text) {
      _searchController.value = TextEditingValue(
        text: widget.searchQuery,
        selection: TextSelection.collapsed(offset: widget.searchQuery.length),
      );
    }
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final isPetugas = widget.session.role == UserRole.petugas;
    final query = widget.searchQuery.trim().toLowerCase();
    final filteredBooks = widget.books.where((book) {
      return query.isEmpty ||
          book.title.toLowerCase().contains(query) ||
          book.author.toLowerCase().contains(query) ||
          book.category.toLowerCase().contains(query);
    }).toList();

    return Scaffold(
      appBar: AppBar(title: Text(isPetugas ? 'Data Buku' : 'Katalog Buku')),
      body: Padding(
        padding: const EdgeInsets.fromLTRB(16, 10, 16, 0),
        child: Column(
          children: [
            TextField(
              controller: _searchController,
              onChanged: widget.onSearchChanged,
              textInputAction: TextInputAction.search,
              decoration: const InputDecoration(
                hintText: 'Cari judul, pengarang, atau kategori',
                prefixIcon: Icon(Icons.search_rounded),
              ),
            ),
            const SizedBox(height: 12),
            Expanded(
              child: filteredBooks.isEmpty
                  ? Center(
                      child: DashboardEmptyState(
                        icon: Icons.search_off_rounded,
                        message: query.isEmpty
                            ? 'Belum ada data buku.'
                            : 'Buku tidak ditemukan.',
                      ),
                    )
                  : ListView.builder(
                      padding: const EdgeInsets.only(bottom: 96),
                      itemCount: filteredBooks.length,
                      itemBuilder: (context, index) {
                        final book = filteredBooks[index];
                        final available = widget.availableCopies(book);
                        return Card(
                          margin: const EdgeInsets.only(bottom: 9),
                          elevation: 1,
                          shadowColor: const Color(0x1417233D),
                          color: Theme.of(context).colorScheme.surface,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(14),
                            side: const BorderSide(color: Color(0xFFE8EDF5)),
                          ),
                          child: InkWell(
                            borderRadius: BorderRadius.circular(14),
                            onTap: () => _showBookDetails(
                              context,
                              book,
                              available,
                              isPetugas: isPetugas,
                            ),
                            child: Padding(
                              padding: const EdgeInsets.fromLTRB(11, 10, 8, 10),
                              child: Row(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  CircleAvatar(
                                    radius: 19,
                                    backgroundColor: Theme.of(
                                      context,
                                    ).colorScheme.primaryContainer,
                                    child: Icon(
                                      Icons.menu_book_rounded,
                                      size: 21,
                                      color: Theme.of(
                                        context,
                                      ).colorScheme.primary,
                                    ),
                                  ),
                                  const SizedBox(width: 10),
                                  Expanded(
                                    child: Padding(
                                      padding: const EdgeInsets.only(top: 1),
                                      child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          Text(
                                            book.title,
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
                                            book.author,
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
                                            book.category,
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                            style: TextStyle(
                                              fontSize: 12,
                                              height: 1.25,
                                              color: Theme.of(
                                                context,
                                              ).colorScheme.primary,
                                              fontWeight: FontWeight.w500,
                                            ),
                                          ),
                                          const SizedBox(height: 3),
                                          Text(
                                            'Tersedia $available dari ${book.copies}',
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                            style: const TextStyle(
                                              fontSize: 12,
                                              height: 1.25,
                                              color: Color(0xFF667085),
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                  ),
                                  if (isPetugas)
                                    PopupMenuButton<String>(
                                      padding: EdgeInsets.zero,
                                      tooltip: 'Tindakan buku',
                                      onSelected: (action) {
                                        if (action == 'edit') {
                                          widget.onEdit?.call(book);
                                        }
                                        if (action == 'delete') {
                                          widget.onDelete?.call(book);
                                        }
                                      },
                                      itemBuilder: (context) => const [
                                        PopupMenuItem(
                                          value: 'edit',
                                          child: Text('Edit'),
                                        ),
                                        PopupMenuItem(
                                          value: 'delete',
                                          child: Text('Hapus'),
                                        ),
                                      ],
                                    ),
                                ],
                              ),
                            ),
                          ),
                        );
                      },
                    ),
            ),
          ],
        ),
      ),
      floatingActionButton: isPetugas && widget.onAdd != null
          ? FloatingActionButton.extended(
              onPressed: widget.onAdd,
              icon: const Icon(Icons.add),
              label: const Text('Tambah Buku'),
            )
          : null,
    );
  }

  void _showBookDetails(
    BuildContext context,
    Book book,
    int available, {
    required bool isPetugas,
  }) {
    showDialog<void>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(book.title),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Pengarang: ${book.author}'),
            const SizedBox(height: 6),
            Text('Kategori: ${book.category}'),
            const SizedBox(height: 6),
            Text('Stok tersedia: $available dari ${book.copies} eksemplar'),
            if (!isPetugas) ...[
              const SizedBox(height: 10),
              Text(
                available > 0
                    ? 'Buku tersedia. Silakan hubungi Petugas perpustakaan untuk mencatat peminjaman.'
                    : 'Stok buku sedang dipinjam semua.',
                style: const TextStyle(fontSize: 12.5, color: Color(0xFF667085)),
              ),
            ],
          ],
        ),
        actions: [
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: const Text('Tutup'),
          ),
        ],
      ),
    );
  }
}
