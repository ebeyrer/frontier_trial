import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:frontier_trial/scanner/scanner_page.dart';
import 'package:frontier_trial/theme.dart';
import 'package:frontier_trial/widget_tree.dart';
import 'firebase_options.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  // The browser build is a demo: no sign-in, no uploads, the model runs
  // locally with LiteRT.js. The phone apps keep the full Firebase flow.
  if (kIsWeb) {
    runApp(const MyApp(home: ScannerPage(browserDemo: true)));
    return;
  }
  try {
    await Firebase.initializeApp(
      options: DefaultFirebaseOptions.currentPlatform,
    );
  } catch (e) {
    // Without Firebase there is no sign-in or upload, but the model still
    // runs on the device, so open the scanner instead of crashing.
    debugPrint('Firebase did not start, opening the offline scanner: $e');
    runApp(const MyApp(
      home: ScannerPage(showSamples: true, badge: 'Offline'),
    ));
    return;
  }
  runApp(const MyApp(home: WidgetTree()));
}

class MyApp extends StatelessWidget {
  const MyApp({super.key, required this.home});

  final Widget home;

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Cow Spotter',
      debugShowCheckedModeBanner: false,
      theme: cowSpotterTheme(),
      home: home,
    );
  }
}
