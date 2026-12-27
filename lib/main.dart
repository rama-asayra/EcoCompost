import 'package:flutter/material.dart';
import 'package:firebase_core/firebase_core.dart';

import 'app/eco_app.dart';
import 'data/firebase/firebase_auth_repository.dart';
import 'firebase_options.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  await Firebase.initializeApp(options: DefaultFirebaseOptions.currentPlatform);

  runApp(EcoApp(authRepository: FirebaseAuthRepository()));
}
