// File generated for Oralytics Firebase App configuration.
// ignore_for_file: type=lint
import 'package:firebase_core/firebase_core.dart' show FirebaseOptions;
import 'package:flutter/foundation.dart'
    show defaultTargetPlatform, kIsWeb, TargetPlatform;

/// Default [FirebaseOptions] for use with Oralytics Firebase app services.
class DefaultFirebaseOptions {
  static FirebaseOptions get currentPlatform {
    if (kIsWeb) {
      return web;
    }
    switch (defaultTargetPlatform) {
      case TargetPlatform.android:
        return android;
      case TargetPlatform.iOS:
        return ios;
      case TargetPlatform.macOS:
        return macos;
      case TargetPlatform.windows:
        throw UnsupportedError(
          'DefaultFirebaseOptions have not been configured for windows.',
        );
      case TargetPlatform.linux:
        throw UnsupportedError(
          'DefaultFirebaseOptions have not been configured for linux.',
        );
      default:
        throw UnsupportedError(
          'DefaultFirebaseOptions are not supported for this platform.',
        );
    }
  }

  static const FirebaseOptions web = FirebaseOptions(
    apiKey: 'AIzaSyDpQ_Rta5wWD7uwRRYypG-xzwoZ2EANV20',
    appId: '1:888989008838:web:e220fd9c72f656999b28c7',
    messagingSenderId: '888989008838',
    projectId: 'oralytics-977ea',
    authDomain: 'oralytics-977ea.firebaseapp.com',
    storageBucket: 'oralytics-977ea.firebasestorage.app',
  );

  static const FirebaseOptions android = FirebaseOptions(
    apiKey: 'AIzaSyDpQ_Rta5wWD7uwRRYypG-xzwoZ2EANV20',
    appId: '1:888989008838:android:92abc95614f2dff29b28c7',
    messagingSenderId: '888989008838',
    projectId: 'oralytics-977ea',
    storageBucket: 'oralytics-977ea.firebasestorage.app',
  );

  static const FirebaseOptions ios = FirebaseOptions(
    apiKey: 'AIzaSyDpQ_Rta5wWD7uwRRYypG-xzwoZ2EANV20',
    appId: '1:888989008838:ios:e220fd9c72f656999b28c7',
    messagingSenderId: '888989008838',
    projectId: 'oralytics-977ea',
    storageBucket: 'oralytics-977ea.firebasestorage.app',
    iosBundleId: 'com.oralytics.oralyticsApp',
  );

  static const FirebaseOptions macos = FirebaseOptions(
    apiKey: 'AIzaSyDpQ_Rta5wWD7uwRRYypG-xzwoZ2EANV20',
    appId: '1:888989008838:ios:e220fd9c72f656999b28c7',
    messagingSenderId: '888989008838',
    projectId: 'oralytics-977ea',
    storageBucket: 'oralytics-977ea.firebasestorage.app',
    iosBundleId: 'com.oralytics.oralyticsApp',
  );
}
