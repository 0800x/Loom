import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:loom_crypto_bridge/loom_crypto_bridge.dart';
import 'package:loom_storage/loom_storage.dart';

import '../../accounts/application/account_workspace.dart';
import 'sqlcipher_loader.dart';

/// Every account must load SQLCipher before opening the messaging store.
/// Legacy plaintext is exported and verified before the original is replaced.
abstract final class LoomDbEncryption {
  static const _enabledKey = 'loom.local_database_encryption.enabled.v1';
  static const _databaseKey = 'loom.local_database_encryption.key.v1';
  static const _databaseFile = 'loom-messages-v1.sqlite3';
  static final LoomSecretStorage _secrets = LoomSecretStorage();

  static Future<void> _prepareKey() async {
    var key = await _secrets.read(key: _databaseKey);
    if (key == null) {
      final random = Random.secure();
      final bytes = List<int>.generate(32, (_) => random.nextInt(256));
      try {
        key = base64UrlEncode(bytes);
        await _secrets.write(key: _databaseKey, value: key);
        if (await _secrets.read(key: _databaseKey) != key) {
          throw StateError('Database key could not be persisted');
        }
      } finally {
        bytes.fillRange(0, bytes.length, 0);
      }
    }
    _validateKey(key);
    await _secrets.write(key: _enabledKey, value: 'true');
  }

  /// Loads the active account key and migrates its messaging database before
  /// any messaging/call controller opens a database connection.
  static Future<void> prepareAtStartup() async {
    // Never let a previous account's process-global SQLCipher key leak into
    // the next account when preferences or secure storage reads fail.
    LoomSqliteEncryption.requireKey();
    final workspace = await LoomAccountWorkspace.active();
    final path = workspace.path + Platform.pathSeparator + _databaseFile;
    final policy = await _secrets.read(key: _enabledKey);
    if (policy != null && policy != 'true' && policy != 'false') {
      throw const FormatException('Unknown database protection policy');
    }
    await LoomSqlCipherLoader.prepare();
    if (policy != 'true') {
      // A missing secure-storage entry must never silently replace the key
      // for an encrypted file or an interrupted migration.
      if (await _secrets.read(key: _databaseKey) == null) {
        final file = File(path);
        if (await file.exists()) {
          final header = await file.open();
          try {
            if (latin1.decode(await header.read(16)) != 'SQLite format 3\x00') {
              throw StateError(
                'Database key missing. Keep the existing database for recovery.',
              );
            }
          } finally {
            await header.close();
          }
        } else {
          for (final suffix in [
            '-wal',
            '-shm',
            '-journal',
            '.plaintext-migration-backup',
            '.sqlcipher-migration.tmp',
          ]) {
            if (await File('$path$suffix').exists()) {
              throw StateError(
                'Incomplete database migration. Keep all existing files.',
              );
            }
          }
        }
      }
      await _prepareKey();
    }
    final encodedKey = await _secrets.read(key: _databaseKey);
    if (encodedKey == null) {
      throw StateError(
        'SQLCipher is enabled but the account database key is unavailable',
      );
    }
    _validateKey(encodedKey);
    LoomSqliteEncryption.configureKey(encodedKey, requireCipher: true);

    try {
      await LoomDatabaseMigration.prepare(path);
    } catch (_) {
      LoomSqliteEncryption.requireKey();
      rethrow;
    }
  }

  static void _validateKey(String encodedKey) {
    final decoded = base64Url.decode(base64Url.normalize(encodedKey));
    try {
      if (decoded.length != 32) {
        throw const FormatException('Invalid SQLCipher key material');
      }
    } finally {
      decoded.fillRange(0, decoded.length, 0);
    }
  }
}
