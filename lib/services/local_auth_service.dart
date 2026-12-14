import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:crypto/crypto.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:path_provider/path_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../models/app_user.dart';

typedef AccountsFileProvider = Future<File> Function();

const _passwordIterations = 120000;

class LocalAuthException implements Exception {
  const LocalAuthException(this.message);

  final String message;

  @override
  String toString() => message;
}

class LocalAuthService {
  LocalAuthService({this.fileProvider});

  static const _fileName = 'emig_accounts.json';

  final AccountsFileProvider? fileProvider;

  Future<AppUser> signIn({
    required String email,
    required String password,
  }) async {
    final normalizedEmail = email.trim().toLowerCase();
    final accounts = await _readAccounts();
    Map<String, dynamic>? account;
    for (final entry in accounts) {
      if (entry['email'] == normalizedEmail) {
        account = entry;
        break;
      }
    }

    if (account == null) {
      throw const LocalAuthException(
        'Adresse e-mail ou mot de passe incorrect.',
      );
    }
    final salt = _decodeHex(account['passwordSalt'] as String);
    final expectedHash = _decodeHex(account['passwordHash'] as String);
    final actualHash = await _derivePasswordHash(password, salt);
    if (!_constantTimeEquals(actualHash, expectedHash)) {
      throw const LocalAuthException(
        'Adresse e-mail ou mot de passe incorrect.',
      );
    }

    return AppUser.fromProfile(
      id: account['id'] as String,
      email: normalizedEmail,
      profile: account,
    );
  }

  Future<AppUser> registerStudent({
    required String name,
    required String email,
    required String password,
    required String classId,
    required String className,
  }) async {
    final normalizedName = name.trim();
    final normalizedEmail = email.trim().toLowerCase();
    if (normalizedName.length < 2 ||
        !normalizedEmail.contains('@') ||
        password.length < 6 ||
        classId.isEmpty ||
        className.isEmpty) {
      throw const LocalAuthException(
        'Vérifiez les informations saisies puis réessayez.',
      );
    }

    final accounts = await _readAccounts();
    if (accounts.any((account) => account['email'] == normalizedEmail)) {
      throw const LocalAuthException(
        'Cette adresse e-mail est déjà enregistrée.',
      );
    }

    final salt = _secureRandomBytes(16);
    final passwordHash = await _derivePasswordHash(password, salt);
    final account = <String, dynamic>{
      'id': 'local-${DateTime.now().microsecondsSinceEpoch}',
      'name': normalizedName,
      'email': normalizedEmail,
      'role': 'student',
      'classId': classId,
      'className': className,
      'passwordSalt': _encodeHex(salt),
      'passwordHash': _encodeHex(passwordHash),
      'passwordIterations': _passwordIterations,
    };
    accounts.add(account);
    await _writeAccounts(accounts);

    return AppUser.fromProfile(
      id: account['id'] as String,
      email: normalizedEmail,
      profile: account,
    );
  }

  Future<List<Map<String, dynamic>>> _readAccounts() async {
    final String? contents;
    if (kIsWeb) {
      try {
        contents = (await SharedPreferences.getInstance()).getString(_fileName);
      } on PlatformException catch (error) {
        throw LocalAuthException(
          'Impossible de lire les comptes enregistrés dans le navigateur : '
          '${error.message ?? error.code}',
        );
      }
    } else {
      final file = await _accountsFile();
      if (!await file.exists()) return [];
      contents = await file.readAsString();
    }
    if (contents == null) return [];

    final Object? decoded;
    try {
      decoded = jsonDecode(contents);
    } on FormatException {
      throw const LocalAuthException(
        'Le fichier local des comptes est invalide et ne peut pas être lu.',
      );
    }
    if (decoded is! List) {
      throw const LocalAuthException(
        'Le fichier local des comptes a un format invalide.',
      );
    }
    return decoded.map((entry) {
      if (entry is! Map<String, dynamic> ||
          entry['id'] is! String ||
          entry['name'] is! String ||
          entry['email'] is! String ||
          entry['role'] != 'student' ||
          entry['classId'] is! String ||
          entry['className'] is! String ||
          entry['passwordSalt'] is! String ||
          (entry['passwordSalt'] as String).length != 32 ||
          entry['passwordHash'] is! String ||
          (entry['passwordHash'] as String).length != 64 ||
          entry['passwordIterations'] != _passwordIterations) {
        throw const LocalAuthException(
          'Une entrée du fichier local des comptes est invalide.',
        );
      }
      return Map<String, dynamic>.from(entry);
    }).toList();
  }

  Future<void> _writeAccounts(List<Map<String, dynamic>> accounts) async {
    final contents = const JsonEncoder.withIndent('  ').convert(accounts);
    if (kIsWeb) {
      try {
        final saved = await (await SharedPreferences.getInstance()).setString(
          _fileName,
          contents,
        );
        if (!saved) {
          throw const LocalAuthException(
            'Le navigateur n’a pas pu enregistrer les comptes localement.',
          );
        }
      } on PlatformException catch (error) {
        throw LocalAuthException(
          'Impossible d’enregistrer les comptes dans le navigateur : '
          '${error.message ?? error.code}',
        );
      }
      return;
    }

    final file = await _accountsFile();
    await file.parent.create(recursive: true);
    await file.writeAsString(contents, flush: true);
  }

  Future<File> _accountsFile() async {
    final provider = fileProvider;
    if (provider != null) return provider();
    final directory = await getApplicationDocumentsDirectory();
    return File('${directory.path}${Platform.pathSeparator}$_fileName');
  }

  Future<Uint8List> _derivePasswordHash(String password, List<int> salt) async {
    final hash = await compute<Map<String, Object>, List<int>>(
      _derivePasswordHashInBackground,
      {'password': password, 'salt': salt},
    );
    return Uint8List.fromList(hash);
  }

  Uint8List _secureRandomBytes(int length) {
    final random = Random.secure();
    return Uint8List.fromList(
      List<int>.generate(length, (_) => random.nextInt(256)),
    );
  }

  String _encodeHex(List<int> bytes) =>
      bytes.map((byte) => byte.toRadixString(16).padLeft(2, '0')).join();

  List<int> _decodeHex(String value) {
    if (value.length.isOdd || !RegExp(r'^[0-9a-f]+$').hasMatch(value)) {
      throw const LocalAuthException(
        'Une empreinte du fichier local des comptes est invalide.',
      );
    }
    return List<int>.generate(
      value.length ~/ 2,
      (index) =>
          int.parse(value.substring(index * 2, index * 2 + 2), radix: 16),
    );
  }

  bool _constantTimeEquals(List<int> left, List<int> right) {
    if (left.length != right.length) return false;
    var difference = 0;
    for (var index = 0; index < left.length; index++) {
      difference |= left[index] ^ right[index];
    }
    return difference == 0;
  }
}

List<int> _derivePasswordHashInBackground(Map<String, Object> input) {
  final password = utf8.encode(input['password'] as String);
  final salt = (input['salt'] as List<Object?>).cast<int>();
  final hmac = Hmac(sha256, password);
  var block = hmac.convert([...salt, 0, 0, 0, 1]).bytes;
  final result = Uint8List.fromList(block);
  for (var iteration = 1; iteration < _passwordIterations; iteration++) {
    block = hmac.convert(block).bytes;
    for (var index = 0; index < result.length; index++) {
      result[index] ^= block[index];
    }
  }
  return result;
}
