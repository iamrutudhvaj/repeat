import 'package:flutter/material.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:repeat/screens/splash_page.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  initializeDateFormatting().then((_) => runApp(MyApp()));
}

class MyApp extends StatelessWidget {
  const MyApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Repeat',
      home: SplashPage(),
      theme: ThemeData(useMaterial3: true),
    );
  }
}
