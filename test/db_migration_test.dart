// Migration safety: an older build can leave a database whose columns do not
// match its recorded version. The real SQLite API is exercised here (through
// FFI) so appending the new columns on an old phone is proven, not assumed.
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:icc_record_scanner/db_schema.dart';
import 'package:path/path.dart' as p;
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

/// The vouchers table exactly as the first E-Vouchers build created it
/// (schema version 5): no customer, no user_id, no synced, no source.
const _legacyTable = '''
  create table vouchers(
    message_id text primary key,
    amount real not null,
    received_at text not null
  )
''';

void main() {
  sqfliteFfiInit();

  test('an older database gains every column the app writes', () async {
    final db = await databaseFactoryFfi.openDatabase(
      inMemoryDatabasePath,
      options: OpenDatabaseOptions(
        version: 5,
        onCreate: (database, _) async {
          await database.execute(_legacyTable);
          await database.rawInsert(
            "insert into vouchers(message_id, amount, received_at) "
            "values ('1', 6.0, '2026-11-22T18:46:41.000')",
          );
        },
      ),
    );

    await ensureColumns(db);

    final columns = await db.rawQuery('pragma table_info(vouchers)');
    final names = columns.map((c) => c['name']).toSet();
    expect(
      names.containsAll(_expectedColumns),
      isTrue,
      reason: 'missing: ${_expectedColumns.difference(names.cast<String>())}',
    );

    // The insert the app actually runs must succeed afterwards.
    await db.rawInsert(
      '''insert into vouchers
           (message_id, amount, received_at, customer, customer_name,
            user_id, transaction_ref, synced, source)
         values (?, ?, ?, ?, ?, ?, ?, 0, ?)
         on conflict(message_id) do update set amount = excluded.amount''',
      ['2', 10.0, '2026-11-22T19:34:54.000', '', '', 'user-1', '', 'sms'],
    );

    // The old row survives untouched.
    final rows = await db.query('vouchers', orderBy: 'message_id');
    expect(rows.length, 2);
    expect(rows.first['amount'], 6.0);

    await db.close();
  });

  test('ensureColumns is idempotent', () async {
    final db = await databaseFactoryFfi.openDatabase(
      inMemoryDatabasePath,
      options: OpenDatabaseOptions(
        version: kDatabaseVersion,
        onCreate: (database, _) => createSchema(database),
      ),
    );

    await ensureColumns(db);
    await ensureColumns(db);

    final columns = await db.rawQuery('pragma table_info(vouchers)');
    final named = columns.map((c) => c['name']).toList();
    expect(named.length, named.toSet().length, reason: 'duplicate columns added');

    await db.close();
  });

  // Regression: v9 shipped an index on sales(transaction_ref) created before
  // the column existed, so every upgraded phone failed with
  // "no such column: transaction_ref" on open.
  test('an older sales table upgrades without the index breaking', () async {
    final dir = Directory.systemTemp.createTempSync('evouchers_migration');
    addTearDown(() => dir.deleteSync(recursive: true));
    final path = p.join(dir.path, 'sales_v8.db');

    final db = await databaseFactoryFfi.openDatabase(
      path,
      options: OpenDatabaseOptions(
        version: 8,
        onCreate: (database, _) async {
          await database.execute(_legacyVouchers);
          await database.execute(_legacySales);
          await database.rawInsert(
            "insert into sales(message_id, user_id, amount, occurred_at, customer, synced) "
            "values ('s1', 'u1', 5.0, '2026-11-20T10:00:00.000', '717000001', 0)",
          );
        },
        onUpgrade: (database, from, _) => migrateSchema(database, from),
        onOpen: ensureColumns,
      ),
    );

    // The recorded version is still 8, so the next open upgrades to 9 — the
    // path that failed with "no such column: transaction_ref".
    await db.close();
    final reopened = await databaseFactoryFfi.openDatabase(
      path,
      options: OpenDatabaseOptions(
        version: kDatabaseVersion,
        onUpgrade: (database, from, _) => migrateSchema(database, from),
        onOpen: ensureColumns,
      ),
    );

    final salesColumns = await reopened.rawQuery('pragma table_info(sales)');
    final names = salesColumns.map((c) => c['name']).toSet();
    expect(names.containsAll({'transaction_ref', 'reversed', 'synced', 'user_id'}), isTrue);

    // The insert the app runs must succeed, and the old row survives.
    await reopened.rawInsert(
      '''insert into sales
           (message_id, user_id, amount, occurred_at, customer,
            transaction_ref, reversed, synced)
         values (?, ?, ?, ?, ?, ?, ?, 0)''',
      ['s2', 'u1', 2.0, '2026-11-21T10:00:00.000', '717000002', 'T2', 0],
    );
    final rows = await reopened.query('sales', orderBy: 'message_id');
    expect(rows.length, 2);
    expect(rows.first['amount'], 5.0);

    await reopened.close();
  });
}

/// The sales table as v8 created it: no transaction_ref, no reversed.
const _legacySales = '''
  create table sales(
    message_id text primary key,
    user_id text,
    amount real not null,
    occurred_at text not null,
    customer text not null default '',
    synced integer not null default 0
  )
''';

const _legacyVouchers = '''
  create table vouchers(
    message_id text primary key,
    amount real not null,
    received_at text not null,
    customer text not null default '',
    customer_name text not null default '',
    user_id text,
    transaction_ref text not null default '',
    synced integer not null default 0,
    source text not null default 'sms'
  )
''';

const _expectedColumns = {
  'amount',
  'received_at',
  'customer',
  'customer_name',
  'user_id',
  'transaction_ref',
  'synced',
  'source',
};
