import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:emig_chrono/services/local_auth_service.dart';

void main() {
  test('persists account without storing its password in clear text', () async {
    final directory = await Directory.systemTemp.createTemp('emig-auth-test-');
    addTearDown(() => directory.delete(recursive: true));
    final file = File(
      '${directory.path}${Platform.pathSeparator}emig_accounts.json',
    );
    final service = LocalAuthService(fileProvider: () async => file);

    await service.registerStudent(
      name: 'Amina Test',
      email: 'AMINA@EMIG.NE',
      password: 'secret123',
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

    await service.registerStudent(
      name: 'Amina Test',
      email: 'amina@emig.ne',
      password: 'secret123',
      classId: 'm1-oigl',
      className: 'M1 OIGL',
    );
    await expectLater(
      service.registerStudent(
        name: 'Another Student',
        email: 'AMINA@emig.ne',
        password: 'another123',
        classId: 'l3-oigl',
        className: 'L3 OIGL',
      ),
      throwsA(isA<LocalAuthException>()),
    );
  });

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
