// GENERATED FILE — Configured for Android and Web from Firebase project bullyfy-241c9

import 'package:firebase_core/firebase_core.dart' show FirebaseOptions;
import 'package:flutter/foundation.dart'
    show defaultTargetPlatform, kIsWeb, TargetPlatform;

class DefaultFirebaseOptions {
  static FirebaseOptions get currentPlatform {
    if (kIsWeb) {
      return web;
    }
    switch (defaultTargetPlatform) {
      case TargetPlatform.android:
        return android;
      default:
        throw UnsupportedError(
          'DefaultFirebaseOptions are only configured for Android and Web.',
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

  static const FirebaseOptions web = FirebaseOptions(
    apiKey: 'AIzaSyBTOUpUF1okXSeq7M7Znqr2oeP2TfqEiNQ',
    appId: '1:576344594874:web:730d44afc5bcd15c43e583',
    messagingSenderId: '576344594874',
    projectId: 'bullyfy-241c9',
    authDomain: 'bullyfy-241c9.firebaseapp.com',
    storageBucket: 'bullyfy-241c9.firebasestorage.app',
  );
}
