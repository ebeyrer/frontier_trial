# Cow Spotter

A Flutter app that finds cows in photos. It runs a custom image model on the phone, so no photo goes to a server for the detection.

I built it in about 5 days in April 2024, as a take-home challenge for a job interview at a ranch company. I learned the basics of machine learning for the project, collected the photos and trained the model. An earlier attempt with a stock detection model is in [tippedcow](https://github.com/ebeyrer/tippedcow).

![Cow Spotter finding a cow in the browser](docs/screenshots/result.png)

## Browser demo

`flutter build web` makes a demo that runs the **same `.tflite` model in the browser** with [LiteRT.js](https://ai.google.dev/edge/litert/web), Google's web runtime for TFLite models. No sign-in, no server, and the photo never leaves the page.

- Upload a photo, or try one of three bundled samples. The samples are SVG illustrations made for the demo, not photos. The results on them are not scripted: the model runs on them live.
- Open a sample directly with `?sample=pasture`, `?sample=mixed-flock` or `?sample=empty-field`.
- One photo takes about 200 ms on a laptop CPU (WebAssembly with XNNPACK).

| Empty state | No cow | Phone width |
| --- | --- | --- |
| ![Empty state](docs/screenshots/home.png) | ![No cow found](docs/screenshots/no-cow.png) | ![Result at phone width](docs/screenshots/result-mobile.png) |

## Case study

**The brief (2024).** Five days to build a phone app that tells a rancher whether a photo shows a cow, for a job interview. I had not done machine learning before.

**What I built then.** I collected photos of six farm and garden animals, trained a small image classifier (exported as TFLite), and ran it with Google ML Kit object detection: ML Kit finds the objects, my model labels each one. Firebase handled accounts and the shared photo feed, with a local fallback when the phone is offline.

**What I changed in 2026.**

1. *Current Flutter.* Firebase, ML Kit and the lints are on current major versions, and the discontinued `connectivity` package is replaced by `connectivity_plus`. `flutter analyze` and `flutter test` run in CI.
2. *A detector interface.* `CowDetector` hides where the model runs. On the phone it is ML Kit; in the browser it is LiteRT.js. The screen only sees `Detection`s (label, confidence, box), so it is testable with a fake detector.
3. *The browser runtime.* The model is a classifier, not a detector, so it cannot draw boxes by itself. `web/cow_spotter_runtime.js` scores the whole photo, then slides a square window over it at four sizes (59 crops for a 4:3 photo), keeps the crops the model is sure show a cow, and merges overlapping ones. The model has no "background" class, so a crop of sky still gets a confident "sheep". That is why only cow crops become boxes. The whole-photo scores for all six classes are shown next to the photo.
4. *A new scanner screen.* Empty state with how-it-works steps, a scan animation while the model runs, animated boxes with confidence labels, a verdict card with timing and runtime, and per-class score bars. It is responsive from phone to desktop.

**What I would do next.** Retrain as a real detector (for example an SSD or YOLO-style head) so the boxes come from the model itself, add a background class, and replace the illustrated samples with licensed photos.

## What it does

1. Sign in, or make an account with an email address and a password.
2. Take a photo with the camera, or select one from the gallery.
3. The app looks for animals in the photo and draws a box around each one.
4. If the app finds a cow with more than 50% confidence, you can save the photo.
5. The profile page shows the saved photos.

## How it works

- **Model:** a custom TensorFlow Lite image model with 6 classes (squirrel, cat, horse, cow, sheep and dog). The file is in `assets/`.
- **Detection:** Google ML Kit object detection runs the custom model on the device.
- **Boxes:** `DetectionOverlay` maps each box from image pixels onto the fitted photo and labels it with the class and confidence.
- **Browser:** LiteRT.js runs the same model in WebAssembly (see the case study).
- **Accounts:** Firebase Authentication with email and password.
- **Photos:** Firebase Storage for the shared photos, and the app documents folder for photos on the device.

## Tech

Flutter, Dart, Google ML Kit, TensorFlow Lite, LiteRT.js, Firebase Authentication, Firebase Storage, image_picker.

## Run it

Browser demo (no Firebase needed):

```sh
flutter pub get
flutter run -d chrome          # or: flutter build web && serve build/web
```

The web page loads LiteRT.js 2.6.0 from the jsDelivr CDN, so it needs a network connection the first time.

Phone app:

1. Install Flutter.
2. Run `flutter pub get`.
3. Connect your own Firebase project with `flutterfire configure`. This replaces `lib/firebase_options.dart`.
4. Run `flutter run` on an iOS or Android device.

Checks: `flutter analyze --no-fatal-infos` and `flutter test`.

## Known limits

This started as a 5-day prototype. The 2026 update (above) modernised the UI and dependencies and added the browser demo. The sign-in, profile and photo-feed screens are still as they were at the end of the challenge.

- The "upload all" button for the photos on the device is not built.
- The browser demo boxes come from scoring crops, not from a trained detector, so they are rough and the model misses small cows.
- The phone builds were not re-tested on a device after the dependency update.
