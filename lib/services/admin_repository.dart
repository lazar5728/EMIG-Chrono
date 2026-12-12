import 'package:cloud_firestore/cloud_firestore.dart';

class AdminRepository {
  AdminRepository({FirebaseFirestore? firestore})
    : _firestore = firestore ?? FirebaseFirestore.instance;

  final FirebaseFirestore _firestore;

  Future<void> createRecord({
    required String collection,
    required String id,
    required Map<String, Object?> data,
  }) async {
    _validateCollection(collection);
    await _firestore.collection(collection).doc(id).set({
      ...data,
      'createdAt': FieldValue.serverTimestamp(),
    });
  }

  Future<void> updateRecord({
    required String collection,
    required String id,
    required Map<String, Object?> data,
  }) async {
    _validateCollection(collection);
    await _firestore.collection(collection).doc(id).update({
      ...data,
      'updatedAt': FieldValue.serverTimestamp(),
    });
  }

  Future<void> deleteRecord({
    required String collection,
    required String id,
  }) async {
    _validateCollection(collection);
    await _firestore.collection(collection).doc(id).delete();
  }

  void _validateCollection(String collection) {
    const allowed = {'classes', 'matieres', 'salles', 'enseignants'};
    if (!allowed.contains(collection)) {
      throw ArgumentError.value(
        collection,
        'collection',
        'Collection invalide',
      );
    }
  }
}
