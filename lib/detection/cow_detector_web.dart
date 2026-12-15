import 'dart:convert';
import 'dart:js_interop';
import 'dart:typed_data';
import 'dart:ui';

import 'package:frontier_trial/detection/cow_detector.dart';
import 'package:frontier_trial/detection/detection.dart';
import 'package:image_picker/image_picker.dart';

/// `window.cowSpotter`, defined in `web/cow_spotter_runtime.js`.
@JS('cowSpotter')
external _CowSpotterRuntime? get _runtime;

extension type _CowSpotterRuntime._(JSObject _) implements JSObject {
  external JSPromise<JSAny?> warmUp();
  external JSPromise<JSString> detect(JSUint8Array bytes);
}

/// Runs the same .tflite model in the browser with LiteRT.js.
///
/// The model only labels a whole picture, so the runtime slides a window
/// over the photo, labels each crop and keeps the confident ones as boxes.
class PlatformCowDetector implements CowDetector {
  Future<void>? _ready;

  _CowSpotterRuntime get _js {
    final runtime = _runtime;
    if (runtime == null) {
      throw StateError('The browser model runtime did not load.');
    }
    return runtime;
  }

  @override
  Future<void> warmUp() => _ready ??= _js.warmUp().toDart;

  @override
  Future<DetectionResult> detect(XFile photo, Uint8List bytes) async {
    await warmUp();
    final raw = (await _js.detect(bytes.toJS).toDart).toDart;
    final json = jsonDecode(raw) as Map<String, dynamic>;
    return DetectionResult(
      detections: [
        for (final d in json['detections'] as List)
          Detection.fromJson(d as Map<String, dynamic>),
      ],
      imageSize: Size(
        (json['width'] as num).toDouble(),
        (json['height'] as num).toDouble(),
      ),
      elapsed:
          Duration(microseconds: ((json['elapsedMs'] as num) * 1000).round()),
      runtime: json['runtime'] as String,
      classScores: {
        for (final entry in (json['scores'] as Map<String, dynamic>).entries)
          entry.key: (entry.value as num).toDouble(),
      },
      cropsScored: json['crops'] as int?,
    );
  }

  @override
  void dispose() {}
}
