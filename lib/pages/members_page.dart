import 'package:flutter/material.dart';

import '../models/library_models.dart';
import '../services/user_account_store.dart';
import '../widgets/dashboard_widgets.dart';
import 'access_denied_page.dart';

class MembersPage extends StatefulWidget {
  const MembersPage({
    super.key,
    required this.session,
    required this.members,
    required this.onAdd,
    required this.onEdit,
    required this.onDelete,
  });

  final AuthenticatedSession session;
  final List<Member> members;
  final VoidCallback onAdd;
  final ValueChanged<Member> onEdit;
  final ValueChanged<Member> onDelete;

  @override
  State<MembersPage> createState() => _MembersPageState();
}

class _MembersPageState extends State<MembersPage> {
  String _query = '';

  @override
  Widget build(BuildContext context) {
    if (widget.session.role != UserRole.petugas) {
      return const AccessDeniedPage();
    }
    final normalizedQuery = _query.trim().toLowerCase();
    final members = widget.members.where((member) {
      return normalizedQuery.isEmpty ||
          member.name.toLowerCase().contains(normalizedQuery) ||
          member.email.toLowerCase().contains(normalizedQuery) ||
          member.phone.toLowerCase().contains(normalizedQuery) ||
          member.memberType.toLowerCase().contains(normalizedQuery) ||
          member.kelas.toLowerCase().contains(normalizedQuery) ||
          member.id.toString().contains(normalizedQuery);
    }).toList();

    return Scaffold(
      appBar: AppBar(title: const Text('Data Anggota')),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
            child: TextField(
              onChanged: (value) => setState(() => _query = value),
              decoration: const InputDecoration(
                hintText: 'Cari nama, kelas, tipe, email, atau telepon',
                prefixIcon: Icon(Icons.search_rounded),
              ),
            ),
          ),
          Expanded(
            child: members.isEmpty
                ? Center(
                    child: DashboardEmptyState(
                      icon: Icons.people_outline_rounded,
                      message: normalizedQuery.isEmpty
                          ? 'Belum ada anggota.'
                          : 'Anggota tidak ditemukan.',
                    ),
                  )
                : ListView.builder(
                    padding: const EdgeInsets.fromLTRB(16, 0, 16, 96),
                    itemCount: members.length,
                    itemBuilder: (context, index) {
                      final member = members[index];
                      final typeLabel = member.kelas.isNotEmpty
                          ? '${member.memberType} • ${member.kelas}'
                          : member.memberType;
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
                                backgroundColor: Theme.of(
                                  context,
                                ).colorScheme.primaryContainer,
                                child: Icon(
                                  Icons.person_rounded,
                                  size: 21,
                                  color: Theme.of(context).colorScheme.primary,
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
                                        member.name,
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
                                        'ID ${member.id} • $typeLabel',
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
                                        member.phone,
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: const TextStyle(
                                          fontSize: 12.5,
                                          height: 1.25,
                                          color: Color(0xFF647087),
                                        ),
                                      ),
                                      const SizedBox(height: 3),
                                      Text(
                                        member.email,
                                        maxLines: 2,
                                        overflow: TextOverflow.ellipsis,
                                        style: const TextStyle(
                                          fontSize: 12.5,
                                          height: 1.25,
                                          color: Color(0xFF647087),
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                              PopupMenuButton<String>(
                                padding: EdgeInsets.zero,
                                tooltip: 'Tindakan anggota',
                                onSelected: (action) {
                                  if (action == 'edit') widget.onEdit(member);
                                  if (action == 'delete') {
                                    widget.onDelete(member);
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
                      );
                    },
                  ),
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: widget.onAdd,
        icon: const Icon(Icons.person_add),
        label: const Text('Tambah Anggota'),
      ),
    );
  }
}
