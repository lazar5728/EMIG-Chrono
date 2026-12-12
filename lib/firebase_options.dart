import 'package:firebase_core/firebase_core.dart';

FirebaseOptions? firebaseOptionsFromEnvironment() {
  const apiKey = String.fromEnvironment('FIREBASE_API_KEY');
  const appId = String.fromEnvironment('FIREBASE_APP_ID');
  const messagingSenderId = String.fromEnvironment(
    'FIREBASE_MESSAGING_SENDER_ID',
  );
  const projectId = String.fromEnvironment('FIREBASE_PROJECT_ID');
  const authDomain = String.fromEnvironment('FIREBASE_AUTH_DOMAIN');
  const storageBucket = String.fromEnvironment('FIREBASE_STORAGE_BUCKET');

  final requiredValues = [apiKey, appId, messagingSenderId, projectId];
  if (requiredValues.every((value) => value.isEmpty)) return null;
  if (requiredValues.any((value) => value.isEmpty)) {
    throw StateError(
      'Firebase mal configuré : API key, app ID, sender ID et project ID '
      'doivent tous être fournis.',
    );
  }

  return FirebaseOptions(
    apiKey: apiKey,
    appId: appId,
    messagingSenderId: messagingSenderId,
    projectId: projectId,
    authDomain: authDomain.isEmpty ? '$projectId.firebaseapp.com' : authDomain,
    storageBucket: storageBucket.isEmpty ? null : storageBucket,
  );
}

const firebaseVapidKey = String.fromEnvironment('FIREBASE_VAPID_KEY');
