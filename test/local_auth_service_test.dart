import 'dart:io';

import 'package:emig_chrono/models/app_user.dart';
import 'package:emig_chrono/services/local_auth_service.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('persists account without storing its password in clear text', () async {
    final directory = await Directory.systemTemp.createTemp('emig-auth-test-');
    addTearDown(() => directory.delete(recursive: true));
    final file = File(
      '${directory.path}${Platform.pathSeparator}emig_accounts.json',
    );
    final service = LocalAuthService(fileProvider: () async => file);

    await service.register(
      name: 'Amina Test',
      email: 'AMINA@EMIG.NE',
      password: 'secret123',
      role: AppRole.student,
      classId: 'm1-oigl',
      className: 'M1 OIGL',
    );

    final contents = await file.readAsString();
    expect(contents, contains('"email": "amina@emig.ne"'));
    expect(contents, contains('"passwordHash"'));
    expect(contents, contains('"passwordSalt"'));
    expect(contents, isNot(contains('secret123')));

    final reopenedService = LocalAuthService(fileProvider: () async => file);
    final user = await reopenedService.signIn(
      email: 'amina@emig.ne',
      password: 'secret123',
    );
    expect(user.email, 'amina@emig.ne');
    expect(user.name, 'Amina Test');
    expect(user.classId, 'm1-oigl');

    await expectLater(
      reopenedService.signIn(email: 'amina@emig.ne', password: 'wrongpass'),
      throwsA(isA<LocalAuthException>()),
    );
  });

  test('rejects duplicate email addresses', () async {
    final directory = await Directory.systemTemp.createTemp('emig-auth-test-');
    addTearDown(() => directory.delete(recursive: true));
    final file = File(
      '${directory.path}${Platform.pathSeparator}emig_accounts.json',
    );
    final service = LocalAuthService(fileProvider: () async => file);

    await service.register(
      name: 'Amina Test',
      email: 'amina@emig.ne',
      password: 'secret123',
      role: AppRole.student,
      classId: 'm1-oigl',
      className: 'M1 OIGL',
    );
    await expectLater(
      service.register(
        name: 'Another Student',
        email: 'AMINA@emig.ne',
        password: 'another123',
        role: AppRole.student,
        classId: 'l3-oigl',
        className: 'L3 OIGL',
      ),
      throwsA(isA<LocalAuthException>()),
    );
  });

  test('persists delegate and teacher profiles with their role', () async {
    final directory = await Directory.systemTemp.createTemp('emig-auth-test-');
    addTearDown(() => directory.delete(recursive: true));
    final file = File(
      '${directory.path}${Platform.pathSeparator}emig_accounts.json',
    );
    final service = LocalAuthService(fileProvider: () async => file);

    final delegate = await service.register(
      name: 'Amina Delegate',
      email: 'delegate@emig.ne',
      password: 'secret123',
      role: AppRole.delegate,
      classId: 'm1-oigl',
      className: 'M1 OIGL',
    );
    expect(delegate.role, AppRole.delegate);

    await service.register(
      name: 'Oumarou Saley',
      email: 'teacher@emig.ne',
      password: 'secret123',
      role: AppRole.teacher,
      teacherId: 'teacher-saley',
      teacherName: 'M. Oumarou Saley',
    );
    final teacher = await service.signIn(
      email: 'teacher@emig.ne',
      password: 'secret123',
    );
    expect(teacher.role, AppRole.teacher);
    expect(teacher.teacherId, 'teacher-saley');
    expect(teacher.teacherName, 'M. Oumarou Saley');
  });

  test('only one Scolarité account can be initialized locally', () async {
    final directory = await Directory.systemTemp.createTemp('emig-auth-test-');
    addTearDown(() => directory.delete(recursive: true));
    final file = File(
      '${directory.path}${Platform.pathSeparator}emig_accounts.json',
    );
    final service = LocalAuthService(fileProvider: () async => file);

    await service.register(
      name: 'Student Test',
      email: 'student@emig.ne',
      password: 'secret123',
      role: AppRole.student,
      classId: 'm2-oigl',
      className: 'M2 OIGL',
    );
    final admin = await service.register(
      name: 'Admin Test',
      email: 'admin@emig.ne',
      password: 'secret123',
      role: AppRole.admin,
    );
    expect(admin.role, AppRole.admin);
    await expectLater(
      service.register(
        name: 'Second Admin',
        email: 'second@emig.ne',
        password: 'secret123',
        role: AppRole.admin,
      ),
      throwsA(isA<LocalAuthException>()),
    );
  });

  test(
    'Scolarité can assign local roles and cannot remove its own access',
    () async {
      final directory = await Directory.systemTemp.createTemp(
        'emig-auth-test-',
      );
      addTearDown(() => directory.delete(recursive: true));
      final file = File(
        '${directory.path}${Platform.pathSeparator}emig_accounts.json',
      );
      final service = LocalAuthService(fileProvider: () async => file);
      final admin = await service.register(
        name: 'Admin Test',
        email: 'admin@emig.ne',
        password: 'secret123',
        role: AppRole.admin,
      );
      final student = await service.register(
        name: 'Student Test',
        email: 'student@emig.ne',
        password: 'secret123',
        role: AppRole.student,
        classId: 'm1-oigl',
        className: 'M1 OIGL',
      );

      await expectLater(
        service.updateAccountRole(
          actorId: student.id,
          accountId: admin.id,
          role: AppRole.admin,
        ),
        throwsA(isA<LocalAuthException>()),
      );
      await service.updateAccountRole(
        actorId: admin.id,
        accountId: student.id,
        role: AppRole.teacher,
        teacherId: 'teacher-saley',
        teacherName: 'M. Oumarou Saley',
      );
      final updated = await service.signIn(
        email: student.email,
        password: 'secret123',
      );
      expect(updated.role, AppRole.teacher);
      expect(updated.teacherId, 'teacher-saley');
      expect(updated.classId, isEmpty);

      await expectLater(
        service.updateAccountRole(
          actorId: admin.id,
          accountId: admin.id,
          role: AppRole.student,
          classId: 'm2-oigl',
          className: 'M2 OIGL',
        ),
        throwsA(isA<LocalAuthException>()),
      );
    },
  );

  test('rejects sign-in when the account file has no matching email', () async {
    final directory = await Directory.systemTemp.createTemp('emig-auth-test-');
    addTearDown(() => directory.delete(recursive: true));
    final file = File(
      '${directory.path}${Platform.pathSeparator}emig_accounts.json',
    );
    final service = LocalAuthService(fileProvider: () async => file);

    await expectLater(
      service.signIn(email: 'absent@emig.ne', password: 'secret123'),
      throwsA(isA<LocalAuthException>()),
    );
  });
}
