import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';

import '../firebase_options.dart';
import '../models/attendance_record.dart';
import '../models/scheduled_session.dart';
import 'schedule_rules.dart';

class ScheduleRepository {
  ScheduleRepository({
    FirebaseFirestore? firestore,
    FirebaseMessaging? messaging,
  }) : _firestore = firestore ?? FirebaseFirestore.instance,
       _messaging = messaging ?? FirebaseMessaging.instance;

  final FirebaseFirestore _firestore;
  final FirebaseMessaging _messaging;

  Stream<List<ScheduledSession>> watchClass(String classId) {
    return _firestore
        .collection('seances')
        .where('classId', isEqualTo: classId)
        .orderBy('startAt')
        .snapshots()
        .map(
          (snapshot) => snapshot.docs
              .map(
                (document) =>
                    ScheduledSession.fromMap(document.id, document.data()),
              )
              .toList(),
        );
  }

  Stream<List<ScheduledSession>> watchTeacher(String teacherId) {
    return _firestore
        .collection('seances')
        .where('teacherId', isEqualTo: teacherId)
        .orderBy('startAt')
        .snapshots()
        .map(
          (snapshot) => snapshot.docs
              .map(
                (document) =>
                    ScheduledSession.fromMap(document.id, document.data()),
              )
              .toList(),
        );
  }

  Future<void> saveSession(ScheduledSession session) async {
    final sameDay = await _firestore
        .collection('seances')
        .where('dateKey', isEqualTo: session.dateKey)
        .get();
    final existing = sameDay.docs
        .where((document) => document.id != session.id)
        .map(
          (document) => ScheduledSession.fromMap(document.id, document.data()),
        );
    ScheduleRules.validate(session, existing);
    await _firestore
        .collection('seances')
        .doc(session.id)
        .set(session.toMap(), SetOptions(merge: true));
  }

  Future<void> recordAttendance(
    ScheduledSession session,
    AttendanceRecord record,
  ) async {
    await _firestore.collection('pointages').doc(session.id).set({
      'sessionId': session.id,
      'subjectId': record.subjectId,
      'classId': record.classId,
      'delegateId': record.delegateId,
      'teacherPresent': record.teacherPresent,
      'actualStart': record.actualStart == null
          ? null
          : Timestamp.fromDate(record.actualStart!),
      'actualEnd': record.actualEnd == null
          ? null
          : Timestamp.fromDate(record.actualEnd!),
      'updatedAt': FieldValue.serverTimestamp(),
    });
  }

  Stream<QuerySnapshot<Map<String, dynamic>>> watchAttendance(String classId) {
    return _firestore
        .collection('pointages')
        .where('classId', isEqualTo: classId)
        .snapshots();
  }

  Future<void> registerForClassAlerts({
    required String userId,
    required String classId,
  }) async {
    if (userId.isEmpty || classId.isEmpty) return;
    await _messaging.requestPermission();
    final registered = _messaging.onRegistered.first;
    await _messaging.register(
      vapidKey: kIsWeb && firebaseVapidKey.isNotEmpty ? firebaseVapidKey : null,
    );
    final token = await registered.timeout(const Duration(seconds: 20));
    await saveRegistrationToken(userId: userId, token: token);
  }

  Future<void> saveRegistrationToken({
    required String userId,
    required String token,
  }) async {
    if (token.isEmpty) {
      throw StateError(
        'Le jeton de notification de cet appareil est indisponible.',
      );
    }
    await _firestore.collection('users').doc(userId).update({
      'fcmTokens': FieldValue.arrayUnion([token]),
      'fcmTokensUpdatedAt': FieldValue.serverTimestamp(),
    });
  }
}
