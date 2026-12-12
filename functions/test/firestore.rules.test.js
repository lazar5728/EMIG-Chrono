const fs = require('node:fs');
const path = require('node:path');
const {
  assertFails,
  assertSucceeds,
  initializeTestEnvironment,
} = require('@firebase/rules-unit-testing');
const { doc, getDoc, setDoc, updateDoc } = require('firebase/firestore');

let testEnv;

before(async () => {
  testEnv = await initializeTestEnvironment({
    projectId: 'emig-chrono-rules-test',
    firestore: {
      rules: fs.readFileSync(path.join(__dirname, '..', '..', 'firestore.rules'), 'utf8'),
    },
  });
  await testEnv.withSecurityRulesDisabled(async (context) => {
    const db = context.firestore();
    await setDoc(doc(db, 'classes/m2-oigl'), { name: 'M2 OIGL' });
    await setDoc(doc(db, 'users/student-1'), {
      role: 'student',
      classId: 'm2-oigl',
    });
    await setDoc(doc(db, 'users/student-2'), {
      role: 'student',
      classId: 'm1-info',
    });
    await setDoc(doc(db, 'users/delegate-1'), {
      role: 'delegate',
      classId: 'm2-oigl',
    });
    await setDoc(doc(db, 'users/admin-1'), { role: 'admin' });
    await setDoc(doc(db, 'seances/session-1'), {
      classId: 'm2-oigl',
      teacherId: 'teacher-1',
    });
  });
});

after(async () => {
  await testEnv.cleanup();
});

test('student reads only their own profile and class schedule', async () => {
  const student = testEnv.authenticatedContext('student-1').firestore();
  const otherClassStudent = testEnv
    .authenticatedContext('student-2')
    .firestore();
  await assertSucceeds(getDoc(doc(student, 'users/student-1')));
  await assertFails(getDoc(doc(student, 'users/student-2')));
  await assertSucceeds(getDoc(doc(student, 'seances/session-1')));
  await assertFails(getDoc(doc(otherClassStudent, 'seances/session-1')));
});

test('student cannot create or change a session', async () => {
  const student = testEnv.authenticatedContext('student-1').firestore();
  await assertFails(
    setDoc(doc(student, 'seances/session-2'), {
      classId: 'm2-oigl',
      teacherId: 'teacher-1',
    }),
  );
});

test('student cannot self-assign a class or create a user profile', async () => {
  const student = testEnv.authenticatedContext('student-1').firestore();
  await assertFails(
    setDoc(doc(student, 'users/student-3'), {
      role: 'student',
      classId: 'm2-oigl',
    }),
  );
  await assertFails(
    updateDoc(doc(student, 'users/student-1'), { role: 'admin' }),
  );
});

test('delegate can only create a pointage for their class', async () => {
  const delegate = testEnv.authenticatedContext('delegate-1').firestore();
  await assertSucceeds(
    setDoc(doc(delegate, 'pointages/session-1'), {
      sessionId: 'session-1',
      classId: 'm2-oigl',
      delegateId: 'delegate-1',
      teacherPresent: true,
    }),
  );
  await assertFails(
    setDoc(doc(delegate, 'pointages/other-class'), {
      sessionId: 'other-class',
      classId: 'm1-info',
      delegateId: 'delegate-1',
      teacherPresent: true,
    }),
  );
});

test('only administration can manage classes', async () => {
  const student = testEnv.authenticatedContext('student-1').firestore();
  const admin = testEnv.authenticatedContext('admin-1').firestore();
  await assertFails(setDoc(doc(student, 'classes/m1-info'), { name: 'M1 Info' }));
  await assertSucceeds(setDoc(doc(admin, 'classes/m1-info'), { name: 'M1 Info' }));
});
