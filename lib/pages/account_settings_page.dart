import 'package:flutter/material.dart';

import 'package:flutter_application_1/models/user_profile.dart';
import 'package:flutter_application_1/pages/access_denied_page.dart';
import 'package:flutter_application_1/services/user_account_store.dart';
import 'package:flutter_application_1/services/user_profile_local_store.dart';
import 'package:flutter_application_1/utils/error_helper.dart';

class AccountSettingsPage extends StatefulWidget {
  const AccountSettingsPage({
    super.key,
    required this.session,
    required this.userProfile,
    required this.onProfileUpdated,
    this.accountStore,
  });

  final AuthenticatedSession session;
  final UserProfile userProfile;
  final Future<bool> Function(UserProfile profile) onProfileUpdated;
  final UserAccountStore? accountStore;

  @override
  State<AccountSettingsPage> createState() => _AccountSettingsPageState();
}

class _AccountSettingsPageState extends State<AccountSettingsPage> {
  final _formKey = GlobalKey<FormState>();
  final _profileStore = UserProfileLocalStore();
  late UserProfile _userProfile;
  late final TextEditingController _nameController;
  late final TextEditingController _phoneController;
  bool _isLoadingProfile = true;
  bool _isSaving = false;

  @override
  void initState() {
    super.initState();
    _userProfile = widget.userProfile;
    _nameController = TextEditingController(text: _userProfile.name ?? '');
    _phoneController = TextEditingController(text: _userProfile.phone ?? '');
    _loadStoredProfile();
  }

  Future<void> _loadStoredProfile() async {
    try {
      final storedProfile = await _profileStore.load(widget.userProfile.email);
      if (!mounted) return;

      final loadedProfile = UserProfile(
        id: widget.userProfile.id,
        email: widget.userProfile.email,
        name: storedProfile.name ?? widget.userProfile.name,
        phone: storedProfile.phone ?? widget.userProfile.phone,
        photoPath: storedProfile.photoPath ?? widget.userProfile.photoPath,
        role: widget.userProfile.role,
      );
      setState(() {
        _userProfile = loadedProfile;
        _nameController.text = loadedProfile.name ?? '';
        _phoneController.text = loadedProfile.phone ?? '';
        _isLoadingProfile = false;
      });
    } on Exception catch (error) {
      if (!mounted) return;
      setState(() => _isLoadingProfile = false);
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(
            content: Text(
              'Data profil lokal gagal dimuat: ${friendlyErrorMessage(error)}',
            ),
          ),
        );
    }
  }

  @override
  void dispose() {
    _nameController.dispose();
    _phoneController.dispose();
    super.dispose();
  }

  void _cancelChanges() {
    _nameController.text = _userProfile.name ?? '';
    _phoneController.text = _userProfile.phone ?? '';
    FocusScope.of(context).unfocus();
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        const SnackBar(
          content: Text('Perubahan yang belum disimpan dibatalkan.'),
        ),
      );
  }

  Future<void> _saveChanges() async {
    if (!_formKey.currentState!.validate()) return;

    final updatedProfile = _userProfile.withEditableDetails(
      name: _nameController.text,
      phone: _phoneController.text,
    );

    setState(() => _isSaving = true);
    var saved = false;
    try {
      saved = await widget.onProfileUpdated(updatedProfile);
    } on Exception {
      saved = false;
    }
    if (!mounted) return;

    setState(() {
      _isSaving = false;
      if (saved) _userProfile = updatedProfile;
    });

    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(
            saved
                ? 'Pengaturan akun disimpan di perangkat ini.'
                : 'Pengaturan akun gagal disimpan. Silakan coba lagi.',
          ),
        ),
      );
  }

  @override
  Widget build(BuildContext context) {
    if (widget.userProfile.id != widget.session.userId) {
      return const AccessDeniedPage(
        message: 'Pengaturan hanya tersedia untuk pemilik akun.',
      );
    }
    return Scaffold(
      appBar: AppBar(
        title: const Text('Pengaturan Akun'),
        leading: IconButton(
          tooltip: 'Kembali ke Profil',
          icon: const Icon(Icons.arrow_back),
          onPressed: () => Navigator.of(context).pop(),
        ),
      ),
      body: SafeArea(
        child: Form(
          key: _formKey,
          child: ListView(
            keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 28),
            children: [
              const Text(
                'Informasi Akun',
                style: TextStyle(fontSize: 19, fontWeight: FontWeight.w700),
              ),
              const SizedBox(height: 14),
              _ReadOnlyAccountField(
                icon: Icons.email_outlined,
                label: 'Email/Username Login',
                value: _userProfile.email,
                helperText: 'Identitas login tidak dapat diubah melalui pengaturan ini.',
              ),
              if (_userProfile.role != null &&
                  _userProfile.role!.trim().isNotEmpty) ...[
                const SizedBox(height: 14),
                _ReadOnlyAccountField(
                  icon: Icons.admin_panel_settings_outlined,
                  label: 'Peran pengguna',
                  value: _userProfile.role!.trim(),
                ),
              ],
              const SizedBox(height: 24),
              const Text(
                'Data Profil',
                style: TextStyle(fontSize: 19, fontWeight: FontWeight.w700),
              ),
              const SizedBox(height: 8),
              const Text(
                'Perubahan disimpan secara lokal di perangkat dan tidak '
                'disinkronkan ke server.',
                style: TextStyle(color: Color(0xFF687386), fontSize: 13),
              ),
              const SizedBox(height: 16),
              TextFormField(
                key: const Key('account_settings_name_field'),
                controller: _nameController,
                enabled: !_isLoadingProfile && !_isSaving,
                textCapitalization: TextCapitalization.words,
                textInputAction: TextInputAction.next,
                decoration: const InputDecoration(
                  labelText: 'Nama lengkap',
                  prefixIcon: Icon(Icons.badge_outlined),
                  border: OutlineInputBorder(),
                ),
                validator: (value) {
                  if (value == null || value.trim().isEmpty) {
                    return 'Nama lengkap wajib diisi';
                  }
                  return null;
                },
              ),
              const SizedBox(height: 14),
              TextFormField(
                key: const Key('account_settings_phone_field'),
                controller: _phoneController,
                enabled: !_isLoadingProfile && !_isSaving,
                keyboardType: TextInputType.phone,
                textInputAction: TextInputAction.done,
                scrollPadding: const EdgeInsets.only(bottom: 120),
                decoration: const InputDecoration(
                  labelText: 'Nomor telepon (opsional)',
                  prefixIcon: Icon(Icons.phone_outlined),
                  border: OutlineInputBorder(),
                ),
                validator: (value) {
                  final phone = value?.trim() ?? '';
                  if (phone.isNotEmpty &&
                      !RegExp(r'^\+?[0-9 -]{7,20}$').hasMatch(phone)) {
                    return 'Masukkan nomor telepon yang valid';
                  }
                  return null;
                },
              ),
              const SizedBox(height: 24),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton(
                      onPressed: _isLoadingProfile || _isSaving
                          ? null
                          : _cancelChanges,
                      style: OutlinedButton.styleFrom(
                        minimumSize: const Size.fromHeight(50),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(14),
                        ),
                      ),
                      child: const Text('Batal'),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: FilledButton(
                      onPressed: _isLoadingProfile || _isSaving
                          ? null
                          : _saveChanges,
                      style: FilledButton.styleFrom(
                        minimumSize: const Size.fromHeight(50),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(14),
                        ),
                      ),
                      child: _isLoadingProfile || _isSaving
                          ? const SizedBox(
                              width: 20,
                              height: 20,
                              child: CircularProgressIndicator(strokeWidth: 2),
                            )
                          : const Text('Simpan'),
                    ),
                  ),
                ],
              ),
              if (widget.accountStore != null) ...[
                const SizedBox(height: 28),
                const Text(
                  'Keamanan Akun',
                  style: TextStyle(fontSize: 19, fontWeight: FontWeight.w700),
                ),
                const SizedBox(height: 10),
                OutlinedButton.icon(
                  key: const Key('account_settings_change_password'),
                  onPressed: _isSaving ? null : _showChangePasswordDialog,
                  icon: const Icon(Icons.lock_reset_outlined),
                  label: const Text('Ubah Kata Sandi'),
                  style: OutlinedButton.styleFrom(
                    minimumSize: const Size.fromHeight(50),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14),
                    ),
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _showChangePasswordDialog() async {
    final accountStore = widget.accountStore;
    if (accountStore == null) return;

    final dialogFormKey = GlobalKey<FormState>();
    final currentController = TextEditingController();
    final newController = TextEditingController();
    final confirmController = TextEditingController();

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Ubah Kata Sandi'),
        content: Form(
          key: dialogFormKey,
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextFormField(
                  controller: currentController,
                  obscureText: true,
                  decoration: const InputDecoration(
                    labelText: 'Kata sandi saat ini',
                  ),
                  validator: (value) => (value == null || value.isEmpty)
                      ? 'Kata sandi saat ini wajib diisi'
                      : null,
                ),
                const SizedBox(height: 12),
                TextFormField(
                  controller: newController,
                  obscureText: true,
                  decoration: const InputDecoration(
                    labelText: 'Kata sandi baru (min. 8 karakter)',
                  ),
                  validator: (value) {
                    if (value == null || value.length < 8) {
                      return 'Kata sandi baru minimal 8 karakter';
                    }
                    return null;
                  },
                ),
                const SizedBox(height: 12),
                TextFormField(
                  controller: confirmController,
                  obscureText: true,
                  decoration: const InputDecoration(
                    labelText: 'Konfirmasi kata sandi baru',
                  ),
                  validator: (value) {
                    if (value != newController.text) {
                      return 'Konfirmasi kata sandi tidak cocok';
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
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('Batal'),
          ),
          FilledButton(
            onPressed: () {
              if (dialogFormKey.currentState?.validate() == true) {
                Navigator.of(dialogContext).pop(true);
              }
            },
            child: const Text('Simpan'),
          ),
        ],
      ),
    );

    if (confirmed != true || !mounted) {
      currentController.dispose();
      newController.dispose();
      confirmController.dispose();
      return;
    }

    try {
      await accountStore.changePassword(
        session: widget.session,
        currentPassword: currentController.text,
        newPassword: newController.text,
      );
      if (!mounted) return;
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          const SnackBar(content: Text('Kata sandi berhasil diperbarui.')),
        );
    } on Exception catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(content: Text(friendlyErrorMessage(error))),
        );
    } finally {
      currentController.dispose();
      newController.dispose();
      confirmController.dispose();
    }
  }
}

class _ReadOnlyAccountField extends StatelessWidget {
  const _ReadOnlyAccountField({
    required this.icon,
    required this.label,
    required this.value,
    this.helperText,
  });

  final IconData icon;
  final String label;
  final String value;
  final String? helperText;

  @override
  Widget build(BuildContext context) {
    return InputDecorator(
      decoration: InputDecoration(
        labelText: label,
        helperText: helperText,
        prefixIcon: Icon(icon),
        border: const OutlineInputBorder(),
      ),
      child: Text(value),
    );
  }
}
