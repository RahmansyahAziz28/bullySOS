// GENERATED FILE — Replace values below with your own from Firebase Console
// Project Settings → General → Your Apps → google-services.json

import 'package:firebase_core/firebase_core.dart' show FirebaseOptions;
import 'package:flutter/foundation.dart' show defaultTargetPlatform, TargetPlatform;

class DefaultFirebaseOptions {
  static FirebaseOptions get currentPlatform {
    switch (defaultTargetPlatform) {
      case TargetPlatform.android:
        return android;
      default:
        throw UnsupportedError(
          'DefaultFirebaseOptions are only configured for Android.',
        );
    }
  }

  static const FirebaseOptions android = FirebaseOptions(
    apiKey: 'AIzaSyA1on71wHqUWcbHb7Jglt9JzzVv6d0SheY',
    appId: '1:576344594874:android:731581fd755745bd43e583',
    messagingSenderId: '576344594874',
    projectId: 'bullyfy-241c9',
    storageBucket: 'bullyfy-241c9.firebasestorage.app',
  );

}