import 'package:flutter/material.dart';

import 'pages/splash_page.dart';
import 'services/library_local_store.dart';
import 'services/user_account_store.dart';
import 'theme/app_theme.dart';

class SipMobileApp extends StatelessWidget {
  const SipMobileApp({
    super.key,
    this.accountStore,
    this.provisionDemoAccounts = false,
    this.libraryStore,
  });

  final UserAccountStore? accountStore;
  final bool provisionDemoAccounts;
  final LibraryLocalStore? libraryStore;

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      title: 'SIP Mobile',
      theme: AppTheme.light(),
      home: SplashScreen(
        accountStore: accountStore ?? UserAccountStore(),
        provisionDemoAccounts: provisionDemoAccounts,
        libraryStore: libraryStore,
      ),
    );
  }
}
