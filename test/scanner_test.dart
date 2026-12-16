import 'dart:async';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:frontier_trial/detection/cow_detector.dart';
import 'package:frontier_trial/detection/detection.dart';
import 'package:frontier_trial/scanner/detection_overlay.dart';
import 'package:frontier_trial/scanner/scanner_page.dart';
import 'package:frontier_trial/theme.dart';
import 'package:image_picker/image_picker.dart';

/// A detector that returns a fixed result, so the screen can be tested
/// without ML Kit or a browser.
class FakeDetector implements CowDetector {
  FakeDetector(this.result);
  final DetectionResult result;

  @override
  Future<void> warmUp() async {}

  @override
  Future<DetectionResult> detect(XFile photo, Uint8List bytes) async => result;

  @override
  void dispose() {}
}

/// A detector that never answers, like a stuck native call.
class HangingDetector implements CowDetector {
  @override
  Future<void> warmUp() async {}

  @override
  Future<DetectionResult> detect(XFile photo, Uint8List bytes) =>
      Completer<DetectionResult>().future;

  @override
  void dispose() {}
}

// A 1x1 PNG, enough for the screen to decode a size.
final _png = Uint8List.fromList(const [
  0x89,
  0x50,
  0x4E,
  0x47,
  0x0D,
  0x0A,
  0x1A,
  0x0A,
  0x00,
  0x00,
  0x00,
  0x0D,
  0x49,
  0x48,
  0x44,
  0x52,
  0x00,
  0x00,
  0x00,
  0x01,
  0x00,
  0x00,
  0x00,
  0x01,
  0x08,
  0x06,
  0x00,
  0x00,
  0x00,
  0x1F,
  0x15,
  0xC4,
  0x89,
  0x00,
  0x00,
  0x00,
  0x0D,
  0x49,
  0x44,
  0x41,
  0x54,
  0x78,
  0x9C,
  0x63,
  0xF8,
  0xCF,
  0xC0,
  0xF0,
  0x1F,
  0x00,
  0x05,
  0x00,
  0x01,
  0xFF,
  0x89,
  0x99,
  0x3D,
  0x1D,
  0x00,
  0x00,
  0x00,
  0x00,
  0x49,
  0x45,
  0x4E,
  0x44,
  0xAE,
  0x42,
  0x60,
  0x82,
]);

DetectionResult resultWith(List<Detection> detections) => DetectionResult(
      detections: detections,
      imageSize: const Size(1, 1),
      elapsed: const Duration(milliseconds: 42),
      runtime: 'Fake runtime',
    );

void main() {
  group('cleanLabel', () {
    test('drops the class index the model puts in front', () {
      expect(cleanLabel('3 Cow'), 'Cow');
      expect(cleanLabel('Sheep'), 'Sheep');
    });

    test('maps a bare index to its class name', () {
      expect(cleanLabel('3'), 'Cow');
    });
  });

  group('DetectionResult', () {
    test('finds the most confident cow over the threshold', () {
      final result = resultWith(const [
        Detection(label: 'Cow', confidence: .7, box: Rect.zero),
        Detection(label: 'Cow', confidence: .9, box: Rect.zero),
        Detection(label: 'Sheep', confidence: .95, box: Rect.zero),
      ]);
      expect(result.bestCow?.confidence, .9);
      expect(result.ranked.first.label, 'Sheep');
    });

    test('ignores cows at or under 50%', () {
      final result = resultWith(const [
        Detection(label: 'Cow', confidence: .5, box: Rect.zero),
      ]);
      expect(result.hasCow, isFalse);
    });

    test('reads the browser runtime JSON', () {
      final d = Detection.fromJson({
        'label': 'Cow',
        'confidence': .86,
        'x': 0,
        'y': 270,
        'w': 630,
        'h': 630
      });
      expect(d.isCow, isTrue);
      expect(d.box, const Rect.fromLTWH(0, 270, 630, 630));
    });
  });

  test('maps image-pixel boxes onto the fitted photo', () {
    // A 1000x500 photo fitted into 400x400 is 400x200, centred vertically.
    const fitted = Rect.fromLTWH(0, 100, 400, 200);
    final box = DetectionOverlay.mapBox(
        const Rect.fromLTWH(500, 0, 250, 250), const Size(1000, 500), fitted);
    expect(box, const Rect.fromLTWH(200, 100, 100, 100));
  });

  group('ScannerPage', () {
    Future<ScannerPageState> pump(WidgetTester tester, CowDetector detector,
        {bool browserDemo = false, bool? showSamples, String? badge}) async {
      tester.view.physicalSize = const Size(1440, 900);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(MaterialApp(
        theme: cowSpotterTheme(),
        home: ScannerPage(
          detector: detector,
          browserDemo: browserDemo,
          showSamples: showSamples,
          badge: badge,
        ),
      ));
      return tester.state<ScannerPageState>(find.byType(ScannerPage));
    }

    testWidgets('starts on the empty state', (tester) async {
      await pump(tester, FakeDetector(resultWith(const [])));
      expect(find.text('Is this a cow?'), findsOneWidget);
      expect(find.text('How it works'), findsOneWidget);
    });

    testWidgets('shows the samples only in the browser demo', (tester) async {
      await pump(tester, FakeDetector(resultWith(const [])), browserDemo: true);
      expect(find.text('Try a sample'), findsOneWidget);
      expect(find.text('Web demo'), findsOneWidget);
    });

    testWidgets('hides the samples on the signed-in phone screen',
        (tester) async {
      await pump(tester, FakeDetector(resultWith(const [])));
      expect(find.text('Try a sample'), findsNothing);
      expect(find.text('Web demo'), findsNothing);
    });

    testWidgets('can show the samples and a badge outside the browser',
        (tester) async {
      await pump(tester, FakeDetector(resultWith(const [])),
          showSamples: true, badge: 'Guest');
      expect(find.text('Try a sample'), findsOneWidget);
      expect(find.text('Guest'), findsOneWidget);
      expect(find.text('Web demo'), findsNothing);
    });

    testWidgets('shows a cow verdict with a labelled box', (tester) async {
      final state = await pump(
        tester,
        FakeDetector(resultWith(const [
          Detection(
              label: 'Cow', confidence: .86, box: Rect.fromLTWH(0, 0, 1, 1)),
        ])),
      );
      await tester.runAsync(() => state.analyze(XFile.fromData(_png), _png));
      await tester.pumpAndSettle();
      expect(find.text('Cow found'), findsOneWidget);
      expect(find.text('86% sure'), findsOneWidget);
      expect(find.text('Cow · 86%'), findsOneWidget);
    });

    testWidgets('says so when there is no cow', (tester) async {
      final state = await pump(
        tester,
        FakeDetector(resultWith(const [
          Detection(
              label: 'Sheep', confidence: .9, box: Rect.fromLTWH(0, 0, 1, 1)),
        ])),
      );
      await tester.runAsync(() => state.analyze(XFile.fromData(_png), _png));
      await tester.pumpAndSettle();
      expect(find.text('No cow here'), findsOneWidget);
      expect(find.text('New photo'), findsOneWidget);
    });

    testWidgets('shows an error when the model does not answer',
        (tester) async {
      tester.view.physicalSize = const Size(1440, 900);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(MaterialApp(
        theme: cowSpotterTheme(),
        home: ScannerPage(
          detector: HangingDetector(),
          timeout: const Duration(seconds: 5),
        ),
      ));
      final state = tester.state<ScannerPageState>(find.byType(ScannerPage));
      // Decoding the image needs real async work; the timeout runs on the
      // test clock.
      final analyzing = state.analyze(XFile.fromData(_png), _png);
      await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 200)));
      await tester.pump();
      expect(find.text('Looking for cows…'), findsWidgets);

      await tester.pump(const Duration(seconds: 6));
      await analyzing;
      await tester.pump(const Duration(seconds: 1));
      expect(find.textContaining('did not answer within 5 seconds'),
          findsOneWidget);
    });
  });
}
