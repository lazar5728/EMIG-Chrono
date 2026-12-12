const admin = require('firebase-admin');
const { onSchedule } = require('firebase-functions/v2/scheduler');
const { onDocumentUpdated } = require('firebase-functions/v2/firestore');
const { onCall, HttpsError } = require('firebase-functions/v2/https');
const { defineSecret } = require('firebase-functions/params');

admin.initializeApp();

const db = admin.firestore();
const messaging = admin.messaging();
const enrollmentCodes = defineSecret('EMIG_CLASS_ENROLLMENT_CODES');

exports.registerStudent = onCall(
  { secrets: [enrollmentCodes] },
  async (request) => {
    if (!request.auth) {
      throw new HttpsError('unauthenticated', 'Connexion requise.');
    }
    const { name, classId, enrollmentCode } = request.data ?? {};
    if (
      typeof name !== 'string' ||
      name.trim().length < 2 ||
      typeof classId !== 'string' ||
      typeof enrollmentCode !== 'string'
    ) {
      throw new HttpsError('invalid-argument', 'Informations d’inscription invalides.');
    }

    let codes;
    try {
      codes = JSON.parse(enrollmentCodes.value());
    } catch (error) {
      throw new HttpsError(
        'failed-precondition',
        'Les codes de classe doivent être configurés par la scolarité.',
      );
    }
    if (
      typeof codes[classId] !== 'string' ||
      codes[classId] !== enrollmentCode
    ) {
      throw new HttpsError('permission-denied', 'Code de classe incorrect.');
    }

    const classSnapshot = await db.collection('classes').doc(classId).get();
    if (!classSnapshot.exists) {
      throw new HttpsError('not-found', 'Cette classe n’existe pas.');
    }
    const profileRef = db.collection('users').doc(request.auth.uid);
    const profile = await profileRef.get();
    if (profile.exists) {
      if (
        profile.data().role !== 'student' ||
        profile.data().classId !== classId
      ) {
        throw new HttpsError(
          'already-exists',
          'Un autre profil est déjà associé à ce compte.',
        );
      }
      return { registered: true };
    }

    const authUser = await admin.auth().getUser(request.auth.uid);
    await profileRef.create({
      name: name.trim(),
      email: authUser.email ?? '',
      role: 'student',
      classId,
      className: classSnapshot.data().name ?? classId,
      createdAt: admin.firestore.FieldValue.serverTimestamp(),
    });
    return { registered: true };
  },
);

exports.notifyScheduleChanges = onDocumentUpdated(
  'seances/{sessionId}',
  async (event) => {
    const before = event.data.before.data();
    const after = event.data.after.data();
    const classId = after.classId;
    if (!classId) return;

    const cancelled = !before.cancelled && after.cancelled;
    const roomChanged = before.roomId !== after.roomId;
    const timeChanged =
      before.startAt.toMillis() !== after.startAt.toMillis() ||
      before.endAt.toMillis() !== after.endAt.toMillis();
    const teacherChanged = before.teacherId !== after.teacherId;
    if (!cancelled && !roomChanged && !timeChanged && !teacherChanged) return;

    const type = cancelled
      ? 'cancelled'
      : roomChanged
        ? 'room_changed'
        : 'rescheduled';
    const title = cancelled
      ? `${after.subjectName} est annulé`
      : roomChanged
        ? `Salle modifiée · ${after.subjectName}`
        : `Séance modifiée · ${after.subjectName}`;
    const body = cancelled
      ? `La séance prévue le ${after.dateKey} à ${formatTime(after.startAt)} est annulée.`
      : roomChanged
        ? `Salle modifiée : ${before.roomName} → ${after.roomName}.`
        : `Nouvel horaire : ${formatTime(after.startAt)} – ${formatTime(after.endAt)}.`;

    await sendClassNotification(classId, {
      title,
      body,
      type,
      sessionId: event.params.sessionId,
    });
    await db.collection('notifications').add({
      type,
      classId,
      sessionId: event.params.sessionId,
      title,
      body,
      createdAt: admin.firestore.FieldValue.serverTimestamp(),
    });
  },
);

exports.sendClassReminders = onSchedule('every 1 minutes', async () => {
  const now = Date.now();
  const from = admin.firestore.Timestamp.fromMillis(now + 14 * 60 * 1000);
  const until = admin.firestore.Timestamp.fromMillis(now + 16 * 60 * 1000);
  const sessions = await db
    .collection('seances')
    .where('startAt', '>=', from)
    .where('startAt', '<', until)
    .get();

  await Promise.all(
    sessions.docs.map(async (document) => {
      const session = document.data();
      if (session.cancelled) return;
      const claimed = await db.runTransaction(async (transaction) => {
        const current = await transaction.get(document.ref);
        if (!current.exists) return false;
        const latest = current.data();
        const claimTime = latest.reminderClaimedAt?.toMillis();
        if (latest.cancelled || latest.reminderSentAt) return false;
        if (claimTime && now - claimTime < 5 * 60 * 1000) return false;
        transaction.update(document.ref, {
          reminderClaimedAt: admin.firestore.FieldValue.serverTimestamp(),
        });
        return true;
      });
      if (!claimed) return;
      try {
        await sendClassNotification(session.classId, {
          title: `Rappel · ${session.subjectName}`,
          body: `Votre cours commence dans 15 minutes en ${session.roomName}.`,
          type: 'reminder',
          sessionId: document.id,
        });
        await document.ref.update({
          reminderSentAt: admin.firestore.FieldValue.serverTimestamp(),
          reminderClaimedAt: admin.firestore.FieldValue.delete(),
        });
      } catch (error) {
        await document.ref.update({
          reminderClaimedAt: admin.firestore.FieldValue.delete(),
        });
        throw error;
      }
    }),
  );
});

async function sendClassNotification(classId, message) {
  const users = await db
    .collection('users')
    .where('classId', '==', classId)
    .get();
  const tokens = [
    ...new Set(
      users.docs
        .filter((user) => ['student', 'delegate'].includes(user.data().role))
        .flatMap((user) =>
          Array.isArray(user.data().fcmTokens) ? user.data().fcmTokens : [],
        )
        .filter((token) => typeof token === 'string' && token.length > 0),
    ),
  ];

  for (let index = 0; index < tokens.length; index += 500) {
    const batch = tokens.slice(index, index + 500);
    if (batch.length === 0) continue;
    await messaging.sendEachForMulticast({
      tokens: batch,
      notification: {
        title: message.title,
        body: message.body,
      },
      data: {
        type: message.type,
        classId,
        sessionId: message.sessionId,
      },
    });
  }
}

function formatTime(timestamp) {
  return timestamp
    .toDate()
    .toLocaleTimeString('fr-FR', {
      timeZone: 'Africa/Niamey',
      hour: '2-digit',
      minute: '2-digit',
      hour12: false,
    });
}
