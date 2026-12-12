import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:cloud_functions/cloud_functions.dart';
import 'package:firebase_auth/firebase_auth.dart';

import '../models/app_user.dart';

class AuthService {
  AuthService({
    FirebaseAuth? auth,
    FirebaseFirestore? firestore,
    FirebaseFunctions? functions,
  }) : _auth = auth ?? FirebaseAuth.instance,
       _firestore = firestore ?? FirebaseFirestore.instance,
       _functions = functions ?? FirebaseFunctions.instance;

  final FirebaseAuth _auth;
  final FirebaseFirestore _firestore;
  final FirebaseFunctions _functions;

  Future<AppUser> signIn({
    required String email,
    required String password,
  }) async {
    final credential = await _auth.signInWithEmailAndPassword(
      email: email.trim(),
      password: password,
    );
    final user = credential.user;
    if (user == null) {
      throw FirebaseAuthException(
        code: 'user-not-found',
        message: 'Aucun compte associé à cette adresse.',
      );
    }
    final snapshot = await _firestore.collection('users').doc(user.uid).get();
    final profile = snapshot.data();
    if (!snapshot.exists || profile == null) {
      await _auth.signOut();
      throw FirebaseAuthException(
        code: 'profile-not-found',
        message: 'Le profil EMIG de ce compte est introuvable.',
      );
    }
    return AppUser.fromProfile(
      id: user.uid,
      email: user.email ?? email.trim(),
      profile: profile,
    );
  }

  Future<AppUser> registerStudent({
    required String name,
    required String email,
    required String password,
    required String enrollmentCode,
    required String classId,
  }) async {
    UserCredential credential;
    try {
      credential = await _auth.createUserWithEmailAndPassword(
        email: email.trim(),
        password: password,
      );
    } on FirebaseAuthException catch (error) {
      if (error.code != 'email-already-in-use') rethrow;
      credential = await _auth.signInWithEmailAndPassword(
        email: email.trim(),
        password: password,
      );
    }
    final user = credential.user;
    if (user == null) {
      throw FirebaseAuthException(
        code: 'registration-failed',
        message: 'La création du compte n’a pas abouti.',
      );
    }
    final existing = await _firestore.collection('users').doc(user.uid).get();
    if (!existing.exists) {
      await _functions.httpsCallable('registerStudent').call({
        'name': name.trim(),
        'classId': classId,
        'enrollmentCode': enrollmentCode,
      });
    }
    final profile = await _firestore.collection('users').doc(user.uid).get();
    if (!profile.exists || profile.data() == null) {
      throw FirebaseAuthException(
        code: 'profile-not-found',
        message: 'La scolarité doit valider votre inscription à cette classe.',
      );
    }
    return AppUser.fromProfile(
      id: user.uid,
      email: email.trim(),
      profile: profile.data()!,
    );
  }

  Future<void> signOut() => _auth.signOut();
}
