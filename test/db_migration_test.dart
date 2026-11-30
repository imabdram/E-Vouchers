// Migration safety: an older build can leave a database whose columns do not
// match its recorded version. The real SQLite API is exercised here (through
// FFI) so appending the new columns on an old phone is proven, not assumed.
import 'package:flutter_test/flutter_test.dart';
import 'package:icc_record_scanner/db_schema.dart';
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
}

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
