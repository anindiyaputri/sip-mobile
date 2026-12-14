import 'dart:async';

import 'package:flutter/material.dart';

import '../services/library_local_store.dart';
import '../services/user_account_store.dart';
import 'login_page.dart';

class SplashScreen extends StatefulWidget {
  const SplashScreen({
    super.key,
    required this.accountStore,
    required this.provisionDemoAccounts,
    this.libraryStore,
  });

  final UserAccountStore accountStore;
  final bool provisionDemoAccounts;
  final LibraryLocalStore? libraryStore;

  @override
  State<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends State<SplashScreen> {
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    _timer = Timer(const Duration(milliseconds: 600), () {
      if (!mounted) return;
      Navigator.of(context).pushReplacement(
        MaterialPageRoute<void>(
          builder: (_) => LoginPage(
            accountStore: widget.accountStore,
            provisionDemoAccounts: widget.provisionDemoAccounts,
            libraryStore: widget.libraryStore,
          ),
        ),
      );
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return const Scaffold(
      body: SafeArea(
        child: Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(Icons.menu_book_rounded, size: 64, color: Color(0xFF3157D5)),
              SizedBox(height: 16),
              Text(
                'SIP Mobile',
                style: TextStyle(
                  color: Color(0xFF17233D),
                  fontSize: 24,
                  fontWeight: FontWeight.w700,
                ),
              ),
              SizedBox(height: 4),
              Text(
                'Sistem Informasi Perpustakaan',
                style: TextStyle(color: Color(0xFF77839A), fontSize: 13),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
