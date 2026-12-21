// Firebase bağlantı ayarları (google-services.json'dan alındı).
// Bu değerler gizli şifre değildir; uygulamanın hangi Firebase projesine
// bağlanacağını söyler. Veri güvenliğini Firestore güvenlik kuralları sağlar
// (bkz. firestore.rules).
import 'package:firebase_core/firebase_core.dart';

class DefaultFirebaseOptions {
  static const FirebaseOptions android = FirebaseOptions(
    apiKey: 'AIzaSyCObnK4M-jLmySqQP6X9jowhEfNcwt0Mzg',
    appId: '1:610772244192:android:b1d2f7d2b4cb6c321a2285',
    messagingSenderId: '610772244192',
    projectId: 'yesil-iz-ankara',
    storageBucket: 'yesil-iz-ankara.firebasestorage.app',
  );
}
