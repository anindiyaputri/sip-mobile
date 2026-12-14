import 'package:flutter/material.dart';

import '../models/user_profile.dart';
import '../services/library_local_store.dart';
import '../services/user_account_store.dart';
import '../services/user_profile_local_store.dart';
import '../utils/error_helper.dart';
import 'dashboard_page.dart';

class LoginPage extends StatefulWidget {
  const LoginPage({
    super.key,
    this.accountStore,
    this.provisionDemoAccounts = false,
    this.libraryStore,
  });

  final UserAccountStore? accountStore;
  final bool provisionDemoAccounts;
  final LibraryLocalStore? libraryStore;

  @override
  State<LoginPage> createState() => _LoginPageState();
}

class _LoginPageState extends State<LoginPage> {
  final _formKey = GlobalKey<FormState>();
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();
  final _emailFocusNode = FocusNode();
  final _passwordFocusNode = FocusNode();
  late final UserAccountStore _accountStore =
      widget.accountStore ?? UserAccountStore();
  final _profileStore = UserProfileLocalStore();
  late final Future<void> _accountInitFuture;
  bool _obscurePassword = true;
  bool _isSigningIn = false;
  bool? _hasAccounts;

  @override
  void initState() {
    super.initState();
    _accountInitFuture = _refreshAccountStatus();
  }

  Future<void> _refreshAccountStatus() async {
    try {
      if (widget.provisionDemoAccounts) {
        await _accountStore.ensureDemoAccounts();
      }
      final hasAccounts = await _accountStore.hasAccounts();
      if (mounted) setState(() => _hasAccounts = hasAccounts);
    } catch (error) {
      if (mounted) {
        setState(() => _hasAccounts = true);
        _showLoginError(
          'Data akun lokal gagal dibaca: ${friendlyErrorMessage(error)}',
        );
      }
    }
  }

  @override
  void dispose() {
    _emailController.dispose();
    _passwordController.dispose();
    _emailFocusNode.dispose();
    _passwordFocusNode.dispose();
    super.dispose();
  }

  Future<void> _signIn() async {
    if (_isSigningIn || _formKey.currentState?.validate() != true) return;

    final login = _emailController.text.trim();
    FocusScope.of(context).unfocus();
    setState(() => _isSigningIn = true);
    try {
      await _accountInitFuture;
      final session = await _accountStore.authenticate(
        login,
        _passwordController.text,
      );
      final storedProfile = await _profileStore.loadForLogin(session.login);
      final userProfile = UserProfile(
        id: session.userId,
        email: session.login,
        name: storedProfile.name,
        phone: storedProfile.phone,
        photoPath: storedProfile.photoPath,
        role: session.role.label,
      );
      if (!mounted) return;

      Navigator.of(context).pushReplacement(
        MaterialPageRoute<void>(
          builder: (_) => DashboardPage(
            session: session,
            userProfile: userProfile,
            accountStore: _accountStore,
            libraryStore: widget.libraryStore,
          ),
        ),
      );
    } on FormatException catch (error) {
      if (!mounted) return;
      _showLoginError(error.message);
    } catch (error) {
      if (!mounted) return;
      _showLoginError(
        'Login gagal: ${friendlyErrorMessage(error)}',
      );
    } finally {
      if (mounted) setState(() => _isSigningIn = false);
    }
  }

  Future<void> _createInitialPetugas() async {
    final details = await showDialog<_InitialPetugasDetails>(
      context: context,
      builder: (_) => const _InitialPetugasDialog(),
    );
    if (!mounted || details == null) return;

    try {
      final account = await _accountStore.createInitialPetugas(
        login: details.login,
        password: details.password,
      );
      final saved = await _profileStore.save(
        UserProfile(
          id: account.id,
          email: account.login,
          name: details.name,
          role: account.role.label,
        ),
      );
      if (!saved) throw StateError('Profil Petugas gagal disimpan.');
      if (!mounted) return;
      setState(() => _hasAccounts = true);
      _showLoginError('Akun Petugas berhasil dibuat. Silakan masuk.');
    } catch (error) {
      if (mounted) {
        _showLoginError(
          'Akun Petugas gagal dibuat: ${friendlyErrorMessage(error)}',
        );
      }
    }
  }

  void _showLoginError(String message) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }

  @override
  Widget build(BuildContext context) {
    final isKeyboardVisible = MediaQuery.viewInsetsOf(context).bottom > 0;

    return Scaffold(
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
            padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 28),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 440),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (!isKeyboardVisible) ...[
                    Row(
                      children: [
                        Container(
                          width: 54,
                          height: 54,
                          alignment: Alignment.center,
                          decoration: BoxDecoration(
                            color: const Color(0xFF3157D5),
                            borderRadius: BorderRadius.circular(17),
                          ),
                          child: const Icon(
                            Icons.menu_book_rounded,
                            color: Colors.white,
                            size: 29,
                          ),
                        ),
                        const SizedBox(width: 14),
                        const Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'SIP Mobile',
                                style: TextStyle(
                                  color: Color(0xFF17233D),
                                  fontSize: 20,
                                  fontWeight: FontWeight.w700,
                                  letterSpacing: -0.3,
                                ),
                              ),
                              SizedBox(height: 3),
                              Text(
                                'Sistem Informasi Perpustakaan',
                                style: TextStyle(
                                  color: Color(0xFF77839A),
                                  fontSize: 12,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 38),
                  ] else
                    const SizedBox(height: 8),
                  Text(
                    'Selamat Datang Kembali',
                    style: TextStyle(
                      color: const Color(0xFF17233D),
                      fontSize: isKeyboardVisible ? 24 : 27,
                      height: 1.2,
                      fontWeight: FontWeight.w700,
                      letterSpacing: -0.6,
                    ),
                  ),
                  const SizedBox(height: 8),
                  const Text(
                    'Masuk untuk mengelola perpustakaan Anda',
                    style: TextStyle(
                      color: Color(0xFF77839A),
                      fontSize: 14,
                      height: 1.5,
                    ),
                  ),
                  SizedBox(height: isKeyboardVisible ? 14 : 25),
                  Container(
                    padding: EdgeInsets.all(isKeyboardVisible ? 16 : 20),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(24),
                      border: Border.all(color: const Color(0xFFE8EDF5)),
                      boxShadow: const [
                        BoxShadow(
                          color: Color(0x0A17233D),
                          blurRadius: 24,
                          offset: Offset(0, 10),
                        ),
                      ],
                    ),
                    child: Form(
                      key: _formKey,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          TextFormField(
                            key: const Key('login_email_field'),
                            controller: _emailController,
                            focusNode: _emailFocusNode,
                            enabled: !_isSigningIn,
                            keyboardType: TextInputType.emailAddress,
                            textCapitalization: TextCapitalization.none,
                            autocorrect: false,
                            enableSuggestions: false,
                            textInputAction: TextInputAction.next,
                            onFieldSubmitted: (_) =>
                                _passwordFocusNode.requestFocus(),
                            decoration: _loginInputDecoration(
                              label: 'Email / username',
                              hint: 'nama@email.com',
                              icon: Icons.email_outlined,
                            ),
                            validator: (value) {
                              if (value == null || value.trim().isEmpty) {
                                return 'Email atau username wajib diisi';
                              }
                              return null;
                            },
                          ),
                          SizedBox(height: isKeyboardVisible ? 12 : 18),
                          TextFormField(
                            key: const Key('login_password_field'),
                            controller: _passwordController,
                            focusNode: _passwordFocusNode,
                            enabled: !_isSigningIn,
                            autocorrect: false,
                            enableSuggestions: false,
                            obscureText: _obscurePassword,
                            textInputAction: TextInputAction.done,
                            onFieldSubmitted: (_) => _signIn(),
                            decoration: _loginInputDecoration(
                              label: 'Kata Sandi',
                              icon: Icons.lock_outline_rounded,
                              suffixIcon: IconButton(
                                tooltip: _obscurePassword
                                    ? 'Tampilkan kata sandi'
                                    : 'Sembunyikan kata sandi',
                                onPressed: () => setState(() {
                                  _obscurePassword = !_obscurePassword;
                                }),
                                icon: Icon(
                                  _obscurePassword
                                      ? Icons.visibility_outlined
                                      : Icons.visibility_off_outlined,
                                ),
                              ),
                            ),
                            validator: (value) {
                              if (value == null || value.isEmpty) {
                                return 'Kata sandi wajib diisi';
                              }
                              return null;
                            },
                          ),
                          SizedBox(height: isKeyboardVisible ? 16 : 24),
                          FilledButton(
                            key: const Key('login_submit_button'),
                            onPressed: _isSigningIn ? null : _signIn,
                            style: FilledButton.styleFrom(
                              backgroundColor: const Color(0xFF3157D5),
                              foregroundColor: Colors.white,
                              minimumSize: Size.fromHeight(
                                isKeyboardVisible ? 50 : 54,
                              ),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(15),
                              ),
                              textStyle: const TextStyle(
                                fontSize: 15,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                            child: _isSigningIn
                                ? const SizedBox(
                                    width: 20,
                                    height: 20,
                                    child: CircularProgressIndicator(
                                      strokeWidth: 2,
                                      color: Colors.white,
                                    ),
                                  )
                                : const Text('Masuk'),
                          ),
                        ],
                      ),
                    ),
                  ),
                  if (!isKeyboardVisible) ...[
                    const SizedBox(height: 20),
                    if (_hasAccounts == false)
                      TextButton.icon(
                        onPressed: _isSigningIn ? null : _createInitialPetugas,
                        icon: const Icon(Icons.admin_panel_settings_outlined),
                        label: const Text('Buat akun Petugas pertama'),
                      ),
                    const Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(
                          Icons.local_library_outlined,
                          color: Color(0xFF8A96AA),
                          size: 16,
                        ),
                        SizedBox(width: 7),
                        Flexible(
                          child: Text(
                            'Kelola perpustakaan dengan lebih mudah',
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              color: Color(0xFF8A96AA),
                              fontSize: 12,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  InputDecoration _loginInputDecoration({
    required String label,
    required IconData icon,
    String? hint,
    Widget? suffixIcon,
  }) {
    const borderColor = Color(0xFFE1E7F0);
    return InputDecoration(
      labelText: label,
      hintText: hint,
      prefixIcon: Icon(icon, color: const Color(0xFF64748B), size: 21),
      suffixIcon: suffixIcon,
      filled: true,
      fillColor: const Color(0xFFFAFBFE),
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 17),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: const BorderSide(color: borderColor),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: const BorderSide(color: borderColor),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: const BorderSide(color: Color(0xFF3157D5), width: 1.5),
      ),
      errorBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: const BorderSide(color: Color(0xFFBA1A1A)),
      ),
      focusedErrorBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: const BorderSide(color: Color(0xFFBA1A1A), width: 1.5),
      ),
    );
  }
}

class _InitialPetugasDetails {
  const _InitialPetugasDetails({
    required this.name,
    required this.login,
    required this.password,
  });

  final String name;
  final String login;
  final String password;
}

class _InitialPetugasDialog extends StatefulWidget {
  const _InitialPetugasDialog();

  @override
  State<_InitialPetugasDialog> createState() => _InitialPetugasDialogState();
}

class _InitialPetugasDialogState extends State<_InitialPetugasDialog> {
  final _formKey = GlobalKey<FormState>();
  final _nameController = TextEditingController();
  final _loginController = TextEditingController();
  final _passwordController = TextEditingController();

  @override
  void dispose() {
    _nameController.dispose();
    _loginController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Buat Akun Petugas'),
      content: Form(
        key: _formKey,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextFormField(
                controller: _nameController,
                decoration: const InputDecoration(labelText: 'Nama Petugas'),
                validator: (value) => value == null || value.trim().isEmpty
                    ? 'Nama wajib diisi'
                    : null,
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: _loginController,
                decoration: const InputDecoration(
                  labelText: 'Email atau username',
                ),
                validator: (value) => value == null || value.trim().isEmpty
                    ? 'Email atau username wajib diisi'
                    : null,
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: _passwordController,
                obscureText: true,
                decoration: const InputDecoration(
                  labelText: 'Kata sandi (minimal 8 karakter)',
                ),
                validator: (value) => value == null || value.length < 8
                    ? 'Kata sandi minimal 8 karakter'
                    : null,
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
            if (!_formKey.currentState!.validate()) return;
            Navigator.pop(
              context,
              _InitialPetugasDetails(
                name: _nameController.text.trim(),
                login: _loginController.text.trim(),
                password: _passwordController.text,
              ),
            );
          },
          child: const Text('Simpan'),
        ),
      ],
    );
  }
}
