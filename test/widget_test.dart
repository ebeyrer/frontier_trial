// The app's screens need Firebase at start-up, so these tests cover the parts
// that run without it: the painter that draws the detection boxes.

import 'dart:ui';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:frontier_trial/object_painter.dart';
import 'package:google_mlkit_object_detection/google_mlkit_object_detection.dart';

void paintOnce(ObjectPainter painter) {
  final recorder = PictureRecorder();
  painter.paint(Canvas(recorder), const Size(400, 400));
  recorder.endRecording().dispose();
}

void main() {
  test('paints nothing when no objects were detected', () {
    paintOnce(ObjectPainter(objectList: [], imageFile: null));
  });

  test('paints a box and its label for each detected object', () {
    final cow = DetectedObject(
      boundingBox: const Rect.fromLTWH(10, 20, 100, 80),
      labels: [Label(confidence: 0.9, index: 0, text: '0 cow')],
      trackingId: null,
    );
    paintOnce(ObjectPainter(objectList: [cow, cow], imageFile: null));
  });

  test('always repaints', () {
    final painter = ObjectPainter(objectList: [], imageFile: null);
    expect(painter.shouldRepaint(painter), isTrue);
  });
}
