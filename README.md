# Cow Spotter

A Flutter app that finds cows in photos. It runs a custom image model on the phone, so no photo goes to a server for the detection.

I built it in about 5 days in April 2024, as a take-home challenge for a job interview at a ranch company. I learned the basics of machine learning for the project, collected the photos and trained the model. An earlier attempt with a stock detection model is in [tippedcow](https://github.com/ebeyrer/tippedcow).

## What it does

1. Sign in, or make an account with an email address and a password.
2. Take a photo with the camera, or select one from the gallery.
3. The app looks for animals in the photo and draws a box around each one.
4. If the app finds a cow with more than 50% confidence, you can save the photo.
5. The profile page shows the saved photos.

## How it works

- **Model:** a custom TensorFlow Lite image model with 6 classes (squirrel, cat, horse, cow, sheep and dog). The file is in `assets/`.
- **Detection:** Google ML Kit object detection runs the custom model on the device.
- **Boxes:** a `CustomPainter` draws a box around each detected object.
- **Accounts:** Firebase Authentication with email and password.
- **Photos:** Firebase Storage for the shared photos, and the app documents folder for photos on the device.

## Tech

Flutter, Dart, Google ML Kit, TensorFlow Lite, Firebase Authentication, Firebase Storage, image_picker.

## Run it

1. Install Flutter.
2. Run `flutter pub get`.
3. Connect your own Firebase project with `flutterfire configure`. This replaces `lib/firebase_options.dart`.
4. Run `flutter run` on an iOS or Android device.

## Known limits

This is a 5-day prototype, and it stays as it was at the end of the challenge.

- A debug line in `saveImageToFirebase` forces the offline path. Thus, photos save on the device only.
- The "upload all" button for the photos on the device is not built.
