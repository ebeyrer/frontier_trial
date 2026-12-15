import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:frontier_trial/login_register_page.dart';
import 'package:frontier_trial/scanner/scanner_page.dart';
import 'package:frontier_trial/theme.dart';

void main() {
  testWidgets('opens the scanner as a guest without signing in',
      (tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(theme: cowSpotterTheme(), home: const LoginPage()),
    );

    final guest = find.text('Try it without an account');
    await tester.ensureVisible(guest);
    await tester.tap(guest);
    // The scanner loads the model in the background; one frame is enough.
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));

    final scanner = tester.widget<ScannerPage>(find.byType(ScannerPage));
    expect(scanner.showSamples, isTrue);
    expect(scanner.badge, 'Guest');
    expect(scanner.onSaveCow, isNull);
  });
}
