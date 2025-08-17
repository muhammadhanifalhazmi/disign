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
      case TargetPlatform.iOS:
        return ios;
      case TargetPlatform.macOS:
        return macos;
      case TargetPlatform.windows:
        throw UnsupportedError(
          'DefaultFirebaseOptions have not been configured for windows - '
          'you can reconfigure this by running the FlutterFire CLI again.',
        );
      case TargetPlatform.linux:
        throw UnsupportedError(
          'DefaultFirebaseOptions have not been configured for linux - '
          'you can reconfigure this by running the FlutterFire CLI again.',
        );
      default:
        throw UnsupportedError(
          'DefaultFirebaseOptions are not supported for this platform.',
        );
    }
  }

  static const FirebaseOptions web = FirebaseOptions(
    apiKey: 'AIzaSyCgt9iz8ALM3CsAmpBuxLqsxKG_aSXtspc',
    appId: '1:your-app-id:web:your-web-app-id',
    messagingSenderId: 'your-sender-id',
    projectId: 'disign-c605d',
    authDomain: 'disign-c605d.firebaseapp.com',
    databaseURL: 'https://disign-c605d-default-rtdb.asia-southeast1.firebasedatabase.app',
    storageBucket: 'disign-c605d.appspot.com',
  );

  static const FirebaseOptions android = FirebaseOptions(
    apiKey: 'AIzaSyCgt9iz8ALM3CsAmpBuxLqsxKG_aSXtspc',
    appId: '1:your-app-id:android:your-android-app-id',
    messagingSenderId: 'your-sender-id',
    projectId: 'disign-c605d',
    authDomain: 'disign-c605d.firebaseapp.com',
    databaseURL: 'https://disign-c605d-default-rtdb.asia-southeast1.firebasedatabase.app',
    storageBucket: 'disign-c605d.appspot.com',
  );

  static const FirebaseOptions ios = FirebaseOptions(
    apiKey: 'AIzaSyCgt9iz8ALM3CsAmpBuxLqsxKG_aSXtspc',
    appId: '1:your-app-id:ios:your-ios-app-id',
    messagingSenderId: 'your-sender-id',
    projectId: 'disign-c605d',
    authDomain: 'disign-c605d.firebaseapp.com',
    databaseURL: 'https://disign-c605d-default-rtdb.asia-southeast1.firebasedatabase.app',
    storageBucket: 'disign-c605d.appspot.com',
  );

  static const FirebaseOptions macos = FirebaseOptions(
    apiKey: 'AIzaSyCgt9iz8ALM3CsAmpBuxLqsxKG_aSXtspc',
    appId: '1:your-app-id:macos:your-macos-app-id',
    messagingSenderId: 'your-sender-id',
    projectId: 'disign-c605d',
    authDomain: 'disign-c605d.firebaseapp.com',
    databaseURL: 'https://disign-c605d-default-rtdb.asia-southeast1.firebasedatabase.app',
    storageBucket: 'disign-c605d.appspot.com',
  );
}
