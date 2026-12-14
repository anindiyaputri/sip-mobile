import 'package:flutter/material.dart';

import 'app.dart';

export 'app.dart';
export 'models/library_models.dart';
export 'pages/books_page.dart';
export 'pages/dashboard_page.dart';
export 'pages/loans_page.dart';
export 'pages/login_page.dart';
export 'pages/members_page.dart';
export 'pages/splash_page.dart';
export 'widgets/dashboard_widgets.dart';

void main() {
  runApp(SipMobileApp(provisionDemoAccounts: true));
}
