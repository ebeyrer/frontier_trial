import 'dart:ui';

/// The six classes the custom model was trained on, in model output order.
/// Matches `assets/labels.txt`.
const modelLabels = ['Squirrel', 'Cat', 'Horse', 'Cow', 'Sheep', 'Dog'];

/// A photo counts as a cow photo when the model is at least this sure.
const cowThreshold = 0.5;

/// Turns a model label such as `3 Cow` into `Cow`.
String cleanLabel(String raw) {
  final trimmed = raw.trim();
  final match = RegExp(r'^\d+\s+(.*)$').firstMatch(trimmed);
  final text = match?.group(1) ?? trimmed;
  final index = int.tryParse(text);
  if (index != null && index >= 0 && index < modelLabels.length) {
    return modelLabels[index];
  }
  return text;
}

/// One object the model found, with its box in image pixels.
class Detection {
  const Detection({
    required this.label,
    required this.confidence,
    required this.box,
  });

  final String label;
  final double confidence;
  final Rect box;

  bool get isCow => label.toLowerCase() == 'cow';

  factory Detection.fromJson(Map<String, dynamic> json) {
    return Detection(
      label: cleanLabel(json['label'] as String),
      confidence: (json['confidence'] as num).toDouble(),
      box: Rect.fromLTWH(
        (json['x'] as num).toDouble(),
        (json['y'] as num).toDouble(),
        (json['w'] as num).toDouble(),
        (json['h'] as num).toDouble(),
      ),
    );
  }
}

/// Everything one run of the model produced for one photo.
class DetectionResult {
  const DetectionResult({
    required this.detections,
    required this.imageSize,
    required this.elapsed,
    required this.runtime,
    this.classScores,
    this.cropsScored,
  });

  final List<Detection> detections;
  final Size imageSize;
  final Duration elapsed;

  /// Where the model ran, for example `ML Kit on device`.
  final String runtime;

  /// Scores for each class on the whole photo, when the runtime reports them.
  final Map<String, double>? classScores;

  /// How many crops of the photo the model scored, when it scored crops.
  final int? cropsScored;

  /// The detections, most confident first.
  List<Detection> get ranked =>
      [...detections]..sort((a, b) => b.confidence.compareTo(a.confidence));

  /// The most confident cow, if the model is sure enough about one.
  Detection? get bestCow {
    for (final detection in ranked) {
      if (detection.isCow && detection.confidence > cowThreshold) {
        return detection;
      }
    }
    return null;
  }

  bool get hasCow => bestCow != null;
}
