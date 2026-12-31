import 'dart:io';

import 'package:sqlite3/sqlite3.dart';

import 'secure_sqlite.dart';

/// Run once before opening any account stores, with the account key loaded.
abstract final class LoomDatabaseMigration {
  static void _checkIntegrity(Database database) {
    final rows = database.select('PRAGMA integrity_check');
    if (rows.length != 1 || rows.single.values.first != 'ok') {
      throw StateError('Database integrity check failed. Keep all copies.');
    }
  }

  static const _tables = ['conversations', 'messages', 'pending_operations'];

  static void _verifyInterruptedSwap(Database encrypted, File backup) {
    _checkIntegrity(encrypted);
    final old = sqlite3.open(backup.path, mode: OpenMode.readOnly);
    try {
      _checkIntegrity(old);
      for (final query in [
        'PRAGMA user_version',
        for (final table in _tables) 'SELECT count(*) FROM $table',
      ]) {
        if (old.select(query).single.values.first !=
            encrypted.select(query).single.values.first) {
          throw StateError(
            'Migration copies differ. Keep both files for recovery.',
          );
        }
      }
    } finally {
      old.dispose();
    }
  }

  static Future<void> prepare(String path) async {
    if (!LoomSqliteEncryption.configured ||
        !LoomSqliteEncryption.requireCipher) {
      throw StateError('SQLCipher key required before database migration');
    }
    final source = File(path);
    final backup = File('$path.plaintext-migration-backup');

    // Recover an interrupted rename before attempting another migration.
    if (await backup.exists() && !await source.exists()) {
      await backup.rename(path);
    }
    if (!await source.exists()) {
      for (final suffix in [
        '-wal',
        '-shm',
        '-journal',
        '.sqlcipher-migration.tmp',
      ]) {
        if (await File('$path$suffix').exists()) {
          throw StateError(
            'Incomplete database migration. Keep the existing files for recovery.',
          );
        }
      }
      return;
    }
    if (await source.length() == 0) {
      throw StateError(
        'Empty database file. Keep the existing files for recovery.',
      );
    }

    // First try the configured key. A successful schema read means this is
    // already a SQLCipher database for the active account. If a backup remains
    // from a process interruption after the final rename, it is now safe to
    // remove because the canonical encrypted database was verified.
    var opened = false;
    try {
      final encrypted = sqlite3.open(path);
      try {
        LoomSqliteEncryption.attachKey(encrypted);
        LoomSqliteEncryption.verify(encrypted);
        opened = true;
        if (await backup.exists()) {
          _verifyInterruptedSwap(encrypted, backup);
          await backup.delete();
        }
        return;
      } finally {
        encrypted.dispose();
      }
    } catch (_) {
      if (opened) rethrow;
      // Distinguish a legacy plaintext database from a database encrypted with
      // a different key. Only the former is eligible for automatic migration.
    }

    final temporaryPath = '$path.sqlcipher-migration.tmp';
    final temporary = File(temporaryPath);

    // Whether the schema read below succeeded decides what a later failure
    // means: after a successful read the file is plaintext and only the
    // export failed; before it, the file is a SQLCipher database that the
    // stored key could not open (lost key or foreign encrypted database).
    var plaintextConfirmed = false;
    final plain = sqlite3.open(path);
    try {
      // This read is the discriminator. An encrypted database with a wrong
      // key cannot be treated as plaintext and is never overwritten.
      plain.select('SELECT count(*) FROM sqlite_master');
      plaintextConfirmed = true;
      final schema =
          plain.select('PRAGMA user_version').single.values.first as int;
      final counts = <String, int>{};
      for (final table in _tables) {
        counts[table] =
            plain.select('SELECT count(*) FROM $table').single.values.first
                as int;
      }
      final keyHex = LoomSqliteEncryption.keyHex;
      if (keyHex == null) {
        throw StateError('SQLCipher key was not configured');
      }
      // Preserve any earlier export until the source has been positively
      // identified and validated. Never attach a partially populated file.
      _checkIntegrity(plain);
      final checkpoint = plain.select('PRAGMA wal_checkpoint(TRUNCATE)').single;
      if (checkpoint.values.first != 0) {
        throw StateError('Close other database connections before migration');
      }
      if (await backup.exists()) {
        throw StateError('Existing migration backup needs recovery');
      }
      // A crash between the two renames leaves both the legacy backup
      // and the staged export. Retry from the checked source without
      // overwriting that export or combining its journals with a new one.
      Directory? recovery;
      for (final suffix in ['', '-wal', '-shm', '-journal']) {
        final existing = File('$temporaryPath$suffix');
        if (await existing.exists()) {
          recovery ??= await source.parent.createTemp(
            '.loom-sqlcipher-recovery-',
          );
          await existing.rename(
            '${recovery.path}${Platform.pathSeparator}staged.sqlite3$suffix',
          );
        }
      }
      final escapedPath = LoomSqliteEncryption.quoteLiteral(temporaryPath);
      final escapedKey = ("x'$keyHex'").replaceAll("'", "''");
      plain.execute(
        'ATTACH DATABASE $escapedPath AS loom_encrypted KEY \'$escapedKey\'',
      );
      try {
        plain.select("SELECT sqlcipher_export('loom_encrypted')");
        plain.execute('PRAGMA loom_encrypted.user_version = $schema');
        for (final entry in counts.entries) {
          if (plain
                  .select('SELECT count(*) FROM loom_encrypted.${entry.key}')
                  .single
                  .values
                  .first !=
              entry.value) {
            throw StateError('Incomplete encrypted database export');
          }
        }
      } finally {
        plain.execute('DETACH DATABASE loom_encrypted');
      }
    } catch (_) {
      // Preserve an incomplete export on failure. Only the next verified
      // plaintext migration may move it into a recovery directory.
      if (!plaintextConfirmed) {
        throw StateError(
          'The local database is already encrypted, but its stored key did '
          'not open it. Your chats are still on disk; reinstalling or '
          'clearing app data would permanently lose them.',
        );
      }
      rethrow;
    } finally {
      plain.dispose();
    }

    // Verify the exported database before replacing the original file.
    final verification = sqlite3.open(temporaryPath);
    try {
      LoomSqliteEncryption.attachKey(verification);
      LoomSqliteEncryption.verify(verification);
      _checkIntegrity(verification);
    } finally {
      verification.dispose();
    }

    final backupPath = backup.path;
    if (await backup.exists()) {
      throw StateError(
        'A previous SQLCipher migration backup exists and needs recovery',
      );
    }

    // Never let a plaintext journal land beside the replacement. If a
    // writer is still active, keep both files untouched for recovery.
    for (final suffix in ['-wal', '-journal']) {
      final sidecar = File('$path$suffix');
      if (await sidecar.exists() && await sidecar.length() != 0) {
        throw StateError('Database still has an active journal');
      }
    }
    await source.rename(backupPath);
    try {
      await temporary.rename(path);
      // sqlcipher_export already captured every committed WAL page, so the
      // stale plaintext WAL/SHM files must not survive beside the new
      // encrypted database; a foreign -wal would corrupt the first open.
      for (final suffix in ['-wal', '-shm']) {
        final leftover = File('$path$suffix');
        if (await leftover.exists()) await leftover.delete();
      }
      final installed = sqlite3.open(path, mode: OpenMode.readOnly);
      try {
        LoomSqliteEncryption.attachKey(installed);
        LoomSqliteEncryption.verify(installed);
      } finally {
        installed.dispose();
      }
      await backup.delete();
    } catch (_) {
      final installed = File(path);
      if (await installed.exists() && !await temporary.exists()) {
        await installed.rename(temporaryPath);
      }
      if (!await installed.exists() && await backup.exists()) {
        await backup.rename(path);
      }
      rethrow;
    }
  }
}
