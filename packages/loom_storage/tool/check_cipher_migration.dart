// Run with the path to a real SQLCipher shared library as the sole argument.
import 'dart:convert';
import 'dart:ffi';
import 'dart:io';

import 'package:sqlite3/open.dart';
import 'package:sqlite3/sqlite3.dart';

import '../lib/src/database_migration.dart';
import '../lib/src/secure_sqlite.dart';

void check(bool condition, String reason) {
  if (!condition) throw StateError(reason);
}

void configure(int value) => LoomSqliteEncryption.configureKey(
  base64UrlEncode(List.filled(32, value)),
  requireCipher: true,
);

Future<void> mustRefuse(String path) async {
  try {
    await LoomDatabaseMigration.prepare(path);
  } on StateError {
    return;
  }
  throw StateError('Expected refusal');
}

Future<void> main(List<String> args) async {
  open.overrideForAll(() => DynamicLibrary.open(args.single));
  final dir = await Directory.systemTemp.createTemp('loom-storage-check-');
  try {
    final path = "${dir.path}/account's database.sqlite3";
    final file = File(path);
    final tmp = File('$path.sqlcipher-migration.tmp');
    final backup = File('$path.plaintext-migration-backup');
    const marker = 'migration-test-message-481516';
    final fixture = File('${dir.path}/legacy.sqlite3');
    final db = sqlite3.open(fixture.path);
    try {
      final version = db.select('PRAGMA cipher_version').single.values.first;
      stdout.writeln('SQLCipher $version');
      db.execute('PRAGMA journal_mode=WAL');
      db.execute('PRAGMA user_version=73');
      for (final table in ['conversations', 'messages', 'pending_operations']) {
        db.execute('CREATE TABLE $table(value TEXT)');
        db.execute('INSERT INTO $table VALUES (?)', [marker]);
      }
      // Copy a quiescent WAL database before its last connection closes.
      await fixture.copy(path);
      await File('${fixture.path}-wal').copy('$path-wal');
      check(await File('$path-wal').length() > 0, 'Expected committed WAL');
    } finally {
      db.dispose();
    }
    configure(7);
    await file.rename(backup.path);
    await tmp.writeAsString('incomplete export');
    await LoomDatabaseMigration.prepare(path);
    check(!await backup.exists(), 'Old plaintext was retained');
    final recovered = dir
        .listSync(recursive: true)
        .whereType<File>()
        .singleWhere((f) => f.path.endsWith('staged.sqlite3'));
    check(
      await recovered.readAsString() == 'incomplete export',
      'Interrupted export overwritten',
    );
    check(
      !latin1.decode(await file.readAsBytes()).contains(marker),
      'Visible plaintext',
    );
    await LoomDatabaseMigration.prepare(path);
    final encrypted = sqlite3.open(path);
    try {
      LoomSqliteEncryption.attachKey(encrypted);
      LoomSqliteEncryption.verify(encrypted);
      check(
        encrypted.select('PRAGMA user_version').single.values.first == 73,
        'Schema version lost',
      );
      for (final table in ['conversations', 'messages', 'pending_operations']) {
        check(
          encrypted.select('SELECT value FROM $table').single.values.first ==
              marker,
          'Lost $table',
        );
      }
    } finally {
      encrypted.dispose();
    }
    await fixture.copy(backup.path);
    final old = sqlite3.open(backup.path);
    try {
      old.execute("INSERT INTO messages VALUES ('extra')");
    } finally {
      old.dispose();
    }
    await mustRefuse(path);
    check(await backup.exists(), 'Different recovery backup removed');
    await backup.rename('${dir.path}/retained.sqlite3');
    await fixture.copy(backup.path);
    await LoomDatabaseMigration.prepare(path);
    check(!await backup.exists(), 'Verified swap was left unfinished');
    final original = base64Encode(await file.readAsBytes());
    await tmp.writeAsString('recovery');
    configure(8);
    await mustRefuse(path);
    LoomSqliteEncryption.requireKey();
    await mustRefuse(path);
    check(
      original == base64Encode(await file.readAsBytes()),
      'Wrong key changed database',
    );
    check(await tmp.readAsString() == 'recovery', 'Existing export removed');
    configure(7);
    await LoomDatabaseMigration.prepare(path);
    stdout.writeln(
      'PASS migration, reopen, missing and wrong keys, recovery files',
    );
  } finally {
    LoomSqliteEncryption.disable();
    await dir.delete(recursive: true);
  }
}
