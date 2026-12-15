import 'dart:typed_data';

import 'package:frontier_trial/detection/detection.dart';
import 'package:image_picker/image_picker.dart';

import 'cow_detector_mlkit.dart'
    if (dart.library.js_interop) 'cow_detector_web.dart' as platform;

/// Runs the custom cow model on one photo.
abstract class CowDetector {
  /// ML Kit on iOS and Android, LiteRT.js in the browser.
  factory CowDetector() = platform.PlatformCowDetector;

  /// Gets the model ready. Safe to call more than once.
  Future<void> warmUp();

  Future<DetectionResult> detect(XFile photo, Uint8List bytes);

  void dispose();
}
