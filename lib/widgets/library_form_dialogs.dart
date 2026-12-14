import 'package:flutter/material.dart';

import '../models/library_models.dart';
import '../utils/date_formatter.dart';

Future<Book?> showBookForm(BuildContext context, {Book? existing}) async {
  return showDialog<Book>(
    context: context,
    builder: (_) => _BookFormDialog(existing: existing),
  );
}

Future<Member?> showMemberForm(
  BuildContext context, {
  Member? existing,
}) async {
  return showDialog<Member>(
    context: context,
    builder: (_) => _MemberFormDialog(existing: existing),
  );
}

Future<bool> showDeleteConfirmation(
  BuildContext context, {
  required String title,
  required String message,
}) async {
  final confirmed = await showDialog<bool>(
    context: context,
    builder: (dialogContext) => AlertDialog(
      title: Text(title),
      content: Text(message),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(dialogContext, false),
          child: const Text('Batal'),
        ),
        FilledButton(
          onPressed: () => Navigator.pop(dialogContext, true),
          style: FilledButton.styleFrom(
            backgroundColor: const Color(0xFFB3261E),
          ),
          child: const Text('Hapus'),
        ),
      ],
    ),
  );
  return confirmed == true;
}

Future<Loan?> showLoanForm(
  BuildContext context,
  List<Book> books,
  List<Member> members,
  int Function(Book) availableCopies,
) async {
  final formKey = GlobalKey<FormState>();
  int? selectedMemberId = members.first.id;
  int? selectedBookId = books.first.id;
  var quantity = 1;
  final now = DateTime.now();
  var borrowedAt = DateTime(now.year, now.month, now.day);
  var dueAt = borrowedAt.add(const Duration(days: 7));

  Future<void> selectDate({
    required DateTime initialDate,
    required ValueChanged<DateTime> onSelected,
  }) async {
    final selected = await showDatePicker(
      context: context,
      initialDate: initialDate,
      firstDate: DateTime(2000),
      lastDate: DateTime(2100),
    );
    if (selected != null) onSelected(selected);
  }

  return showDialog<Loan>(
    context: context,
    builder: (dialogContext) => StatefulBuilder(
      builder: (context, setDialogState) => AlertDialog(
        title: const Text('Peminjaman Buku'),
        content: Form(
          key: formKey,
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                DropdownButtonFormField<int>(
                  initialValue: selectedMemberId,
                  isExpanded: true,
                  decoration: const InputDecoration(labelText: 'Anggota'),
                  items: members
                      .map(
                        (member) => DropdownMenuItem(
                          value: member.id,
                          child: Text(
                            '${member.name} (${member.memberType}${member.kelas.isNotEmpty ? ' • ${member.kelas}' : ''})',
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                      )
                      .toList(),
                  onChanged: (value) =>
                      setDialogState(() => selectedMemberId = value),
                ),
                const SizedBox(height: 12),
                DropdownButtonFormField<int>(
                  initialValue: selectedBookId,
                  isExpanded: true,
                  decoration: const InputDecoration(labelText: 'Buku'),
                  items: books
                      .map(
                        (book) => DropdownMenuItem(
                          value: book.id,
                          child: Text(
                            '${book.title} • Tersedia ${availableCopies(book)}',
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                      )
                      .toList(),
                  onChanged: (value) =>
                      setDialogState(() => selectedBookId = value),
                ),
                const SizedBox(height: 12),
                TextFormField(
                  initialValue: '1',
                  keyboardType: TextInputType.number,
                  decoration: const InputDecoration(
                    labelText: 'Jumlah eksemplar',
                  ),
                  validator: (value) {
                    final parsed = int.tryParse(value ?? '');
                    if (parsed == null || parsed < 1) {
                      return 'Masukkan jumlah minimal 1.';
                    }
                    final book = books.firstWhere(
                      (item) => item.id == selectedBookId,
                    );
                    if (parsed > availableCopies(book)) {
                      return 'Stok buku tidak tersedia atau tidak mencukupi.';
                    }
                    return null;
                  },
                  onChanged: (value) {
                    quantity = int.tryParse(value) ?? 0;
                  },
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton(
                        onPressed: () => selectDate(
                          initialDate: borrowedAt,
                          onSelected: (date) =>
                              setDialogState(() => borrowedAt = date),
                        ),
                        child: Text(
                          'Tanggal pinjam\n${formatShortDate(borrowedAt)}',
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: OutlinedButton(
                        onPressed: () => selectDate(
                          initialDate: dueAt,
                          onSelected: (date) =>
                              setDialogState(() => dueAt = date),
                        ),
                        child: Text('Batas kembali\n${formatShortDate(dueAt)}'),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: const Text('Batal'),
          ),
          FilledButton(
            onPressed: () {
              if (!formKey.currentState!.validate() ||
                  selectedBookId == null ||
                  selectedMemberId == null ||
                  !dueAt.isAfter(borrowedAt)) {
                if (!dueAt.isAfter(borrowedAt)) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(
                      content: Text(
                        'Batas pengembalian harus setelah tanggal pinjam.',
                      ),
                    ),
                  );
                }
                return;
              }
              final book = books.firstWhere(
                (item) => item.id == selectedBookId,
              );
              final member = members.firstWhere(
                (item) => item.id == selectedMemberId,
              );
              Navigator.pop(
                dialogContext,
                Loan(
                  id: 0,
                  bookId: book.id,
                  memberId: member.id,
                  bookTitle: book.title,
                  memberName: member.name,
                  borrowedAt: borrowedAt,
                  dueAt: dueAt,
                  quantity: quantity,
                ),
              );
            },
            child: const Text('Simpan'),
          ),
        ],
      ),
    ),
  );
}

class _BookFormDialog extends StatefulWidget {
  const _BookFormDialog({this.existing});

  final Book? existing;

  @override
  State<_BookFormDialog> createState() => _BookFormDialogState();
}

class _BookFormDialogState extends State<_BookFormDialog> {
  final formKey = GlobalKey<FormState>();
  late final TextEditingController titleController;
  late final TextEditingController authorController;
  late final TextEditingController categoryController;
  late final TextEditingController copiesController;

  @override
  void initState() {
    super.initState();
    titleController = TextEditingController(text: widget.existing?.title ?? '');
    authorController = TextEditingController(
      text: widget.existing?.author ?? '',
    );
    categoryController = TextEditingController(
      text: widget.existing?.category ?? '',
    );
    copiesController = TextEditingController(
      text: widget.existing?.copies.toString() ?? '1',
    );
  }

  @override
  void dispose() {
    titleController.dispose();
    authorController.dispose();
    categoryController.dispose();
    copiesController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text(widget.existing == null ? 'Tambah Buku' : 'Edit Buku'),
      content: Form(
        key: formKey,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              _formField(titleController, 'Judul buku'),
              _formField(authorController, 'Pengarang'),
              _formField(categoryController, 'Kategori'),
              _formField(
                copiesController,
                'Jumlah eksemplar',
                keyboardType: TextInputType.number,
                validator: (value) {
                  final count = int.tryParse(value ?? '');
                  if (count == null || count < 1) {
                    return 'Masukkan jumlah minimal 1';
                  }
                  return null;
                },
              ),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Batal'),
        ),
        FilledButton(
          onPressed: () {
            if (!formKey.currentState!.validate()) return;
            Navigator.pop(
              context,
              Book(
                id: widget.existing?.id ?? 0,
                title: titleController.text.trim(),
                author: authorController.text.trim(),
                category: categoryController.text.trim(),
                copies: int.parse(copiesController.text.trim()),
              ),
            );
          },
          child: const Text('Simpan'),
        ),
      ],
    );
  }
}

class _MemberFormDialog extends StatefulWidget {
  const _MemberFormDialog({this.existing});

  final Member? existing;

  @override
  State<_MemberFormDialog> createState() => _MemberFormDialogState();
}

class _MemberFormDialogState extends State<_MemberFormDialog> {
  final formKey = GlobalKey<FormState>();
  late final TextEditingController nameController;
  late final TextEditingController phoneController;
  late final TextEditingController emailController;
  late final TextEditingController kelasController;
  late String _memberType;

  @override
  void initState() {
    super.initState();
    nameController = TextEditingController(text: widget.existing?.name ?? '');
    phoneController = TextEditingController(text: widget.existing?.phone ?? '');
    emailController = TextEditingController(text: widget.existing?.email ?? '');
    kelasController = TextEditingController(text: widget.existing?.kelas ?? '');
    _memberType = widget.existing?.memberType ?? 'Siswa';
    if (_memberType != 'Siswa' && _memberType != 'Guru') {
      _memberType = 'Siswa';
    }
  }

  @override
  void dispose() {
    nameController.dispose();
    phoneController.dispose();
    emailController.dispose();
    kelasController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text(widget.existing == null ? 'Tambah Anggota' : 'Edit Anggota'),
      content: Form(
        key: formKey,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              _formField(nameController, 'Nama anggota'),
              Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: DropdownButtonFormField<String>(
                  initialValue: _memberType,
                  decoration: const InputDecoration(
                    labelText: 'Tipe anggota',
                    border: OutlineInputBorder(),
                  ),
                  items: const [
                    DropdownMenuItem(value: 'Siswa', child: Text('Siswa')),
                    DropdownMenuItem(value: 'Guru', child: Text('Guru')),
                  ],
                  onChanged: (value) {
                    if (value != null) setState(() => _memberType = value);
                  },
                ),
              ),
              _formField(
                kelasController,
                _memberType == 'Guru' ? 'Jabatan / Mapel (opsional)' : 'Kelas',
                validator: (value) {
                  if (_memberType == 'Siswa' &&
                      (value == null || value.trim().isEmpty)) {
                    return 'Kelas wajib diisi untuk Siswa';
                  }
                  return null;
                },
              ),
              _formField(phoneController, 'Nomor telepon'),
              _formField(
                emailController,
                'Email',
                keyboardType: TextInputType.emailAddress,
                validator: (value) {
                  if (!(value ?? '').contains('@')) {
                    return 'Masukkan email yang valid';
                  }
                  return null;
                },
              ),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Batal'),
        ),
        FilledButton(
          onPressed: () {
            if (!formKey.currentState!.validate()) return;
            Navigator.pop(
              context,
              Member(
                id: widget.existing?.id ?? 0,
                name: nameController.text.trim(),
                phone: phoneController.text.trim(),
                email: emailController.text.trim(),
                memberType: _memberType,
                kelas: kelasController.text.trim(),
              ),
            );
          },
          child: const Text('Simpan'),
        ),
      ],
    );
  }
}

Widget _formField(
  TextEditingController controller,
  String label, {
  TextInputType? keyboardType,
  String? Function(String?)? validator,
}) {
  return Padding(
    padding: const EdgeInsets.only(bottom: 12),
    child: TextFormField(
      controller: controller,
      keyboardType: keyboardType,
      decoration: InputDecoration(
        labelText: label,
        border: const OutlineInputBorder(),
      ),
      validator:
          validator ??
          (value) =>
              value == null || value.trim().isEmpty ? 'Wajib diisi' : null,
    ),
  );
}
