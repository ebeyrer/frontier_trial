// ignore_for_file: use_build_context_synchronously

import 'dart:io';

import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:firebase_storage/firebase_storage.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:frontier_trial/profile_screen.dart';
import 'package:frontier_trial/scanner/scanner_page.dart';
import 'package:image_picker/image_picker.dart';
import 'package:path_provider/path_provider.dart';

/// The signed-in home screen on the phone: the scanner, plus saving cow
/// photos to Firebase Storage, or to the device when offline.
class HomePage extends StatelessWidget {
  const HomePage({super.key});

  Future<void> saveCowPhoto(BuildContext context, XFile photo) async {
    final connectivityResults = await Connectivity().checkConnectivity();
    if (connectivityResults.contains(ConnectivityResult.none)) {
      await saveImageToLocal(context, photo);
      return;
    }
    await saveImageToFirebase(context, photo);
  }

  Future<void> saveImageToFirebase(BuildContext context, XFile photo) async {
    //make the unique file name with the date and time
    final now = DateTime.now();
    final uniqueFileName =
        '${now.month}-${now.day}-${now.year} ${now.millisecondsSinceEpoch}';
    final referenceImageToUpload =
        FirebaseStorage.instance.ref().child('images').child(uniqueFileName);

    try {
      await referenceImageToUpload.putFile(File(photo.path));
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Saved to Firebase')),
      );
    } catch (e) {
      if (kDebugMode) print(e);
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Could not upload the photo')),
      );
    }
  }

  Future<void> saveImageToLocal(BuildContext context, XFile photo) async {
    try {
      final appDocDir = await getApplicationDocumentsDirectory();
      final localImagePath =
          '${appDocDir.path}/${DateTime.now().millisecondsSinceEpoch}.jpg';
      await File(photo.path).copy(localImagePath);
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Offline: saved to the device')),
      );
    } catch (e) {
      if (kDebugMode) print('Error saving image locally: $e');
    }
  }

  @override
  Widget build(BuildContext context) {
    return ScannerPage(
      onSaveCow: saveCowPhoto,
      actions: [
        IconButton.filledTonal(
          tooltip: 'Profile',
          onPressed: () {
            Navigator.push(
              context,
              MaterialPageRoute(builder: (context) => const ProfileScreen()),
            );
          },
          icon: const Icon(Icons.person_rounded),
        ),
      ],
    );
  }
}
