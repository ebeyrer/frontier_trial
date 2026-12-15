import 'dart:io';

import 'package:flutter/painting.dart' show decodeImageFromList;
import 'package:flutter/services.dart';
import 'package:frontier_trial/detection/cow_detector.dart';
import 'package:frontier_trial/detection/detection.dart';
import 'package:google_mlkit_object_detection/google_mlkit_object_detection.dart';
import 'package:image_picker/image_picker.dart';
import 'package:path/path.dart';
import 'package:path_provider/path_provider.dart';

/// Runs the custom model with ML Kit object detection on iOS and Android.
/// ML Kit finds the objects and the custom model labels each one.
class PlatformCowDetector implements CowDetector {
  static const _modelAsset = 'assets/moodel_metadata.tflite';

  Future<ObjectDetector>? _detector;

  @override
  Future<void> warmUp() async {
    await (_detector ??= _load());
  }

  Future<ObjectDetector> _load() async {
    final options = LocalObjectDetectorOptions(
      mode: DetectionMode.single,
      modelPath: await _modelPath(_modelAsset),
      classifyObjects: true,
      multipleObjects: true,
    );
    return ObjectDetector(options: options);
  }

  /// ML Kit needs the model as a file, so copy it out of the asset bundle.
  Future<String> _modelPath(String asset) async {
    final path = '${(await getApplicationSupportDirectory()).path}/$asset';
    await Directory(dirname(path)).create(recursive: true);
    final file = File(path);
    if (!await file.exists()) {
      final byteData = await rootBundle.load(asset);
      await file.writeAsBytes(byteData.buffer
          .asUint8List(byteData.offsetInBytes, byteData.lengthInBytes));
    }
    return file.path;
  }

  @override
  Future<DetectionResult> detect(XFile photo, Uint8List bytes) async {
    final detector = await (_detector ??= _load());
    final stopwatch = Stopwatch()..start();
    final objects = await detector
        .processImage(InputImage.fromFilePath(await _filePath(photo, bytes)));
    stopwatch.stop();

    final image = await decodeImageFromList(bytes);
    final size = Size(image.width.toDouble(), image.height.toDouble());
    image.dispose();

    final detections = <Detection>[];
    for (final object in objects) {
      if (object.labels.isEmpty) continue;
      final best =
          object.labels.reduce((a, b) => a.confidence >= b.confidence ? a : b);
      detections.add(Detection(
        label: cleanLabel(best.text),
        confidence: best.confidence,
        box: object.boundingBox,
      ));
    }
    return DetectionResult(
      detections: detections,
      imageSize: size,
      elapsed: stopwatch.elapsed,
      runtime: 'ML Kit on device',
    );
  }

  /// ML Kit reads the photo from disk. Photos from the camera and gallery
  /// are already files; the bundled samples are only bytes in memory, so
  /// write those to a temporary file first.
  Future<String> _filePath(XFile photo, Uint8List bytes) async {
    if (photo.path.isNotEmpty && await File(photo.path).exists()) {
      return photo.path;
    }
    final name = photo.name.isEmpty ? 'photo.jpg' : basename(photo.name);
    final file = File('${(await getTemporaryDirectory()).path}/$name');
    await file.writeAsBytes(bytes, flush: true);
    return file.path;
  }

  @override
  void dispose() {
    _detector?.then((detector) => detector.close());
  }
}
