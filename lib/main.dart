import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import 'screens/scanner_screen.dart';
import 'theme/leafcheck_theme.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await SystemChrome.setPreferredOrientations([
    DeviceOrientation.portraitUp,
  ]);
  runApp(const LeafCheckApp());
}

/// Root widget for the offline-first LeafCheck herbal leaf scanner.
class LeafCheckApp extends StatelessWidget {
  const LeafCheckApp({
    super.key,
    this.enableCamera = true,
  });

  /// Exposed so widget tests can render the app without hardware camera access.
  final bool enableCamera;

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'LeafCheck',
      debugShowCheckedModeBanner: false,
      theme: LeafCheckTheme.lightTheme(),
      home: ScannerScreen(enableCamera: enableCamera),
    );
  }
}
