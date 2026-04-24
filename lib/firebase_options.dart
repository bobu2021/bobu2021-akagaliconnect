import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart';

class DefaultFirebaseOptions {
  static FirebaseOptions get currentPlatform {
    if (kIsWeb) {
      return web;
    }
    return android;
  }

  // Android config — from google-services.json
  static const FirebaseOptions android = FirebaseOptions(
    apiKey: 'AIzaSyAuxPaFtbcjNGj4jvuSeGjDztjYZJibKaQ',
    appId: '1:47634340047:android:43652907c1c0fa431dbfba',
    messagingSenderId: '47634340047',
    projectId: 'akagaliconnect',
    storageBucket: 'akagaliconnect.firebasestorage.app',
  );

  // Web config — add a Web app in Firebase console to get these values
  static const FirebaseOptions web = FirebaseOptions(
    apiKey: 'AIzaSyAuxPaFtbcjNGj4jvuSeGjDztjYZJibKaQ',
    appId: '1:47634340047:android:43652907c1c0fa431dbfba',
    messagingSenderId: '47634340047',
    projectId: 'akagaliconnect',
    storageBucket: 'akagaliconnect.firebasestorage.app',
    authDomain: 'akagaliconnect.firebaseapp.com',
  );
}
