// Local database schema for the E-voucher app.
//
// v8 adds multi-user ownership and a separate table for airtime sales. Existing
// rows are kept: their user_id is filled the first time an account signs in on
// this phone, so historical vouchers are preserved.
import 'package:sqflite/sqflite.dart';

const int kDatabaseVersion = 8;

Future<void> createSchema(Database db) async {
  await _createVouchers(db);
  await _createSales(db);
}

Future<void> migrateSchema(Database db, int from) async {
  if (from < 5) {
    await _createVouchers(db);
  }
  if (from < 6) {
    final cols = await db.rawQuery('pragma table_info(vouchers)');
    if (!cols.any((c) => c['name'] == 'synced')) {
      await db.execute(
        'alter table vouchers add column synced integer not null default 0',
      );
    }
  }
  if (from < 7) {
    final cols = await db.rawQuery('pragma table_info(vouchers)');
    if (!cols.any((c) => c['name'] == 'customer')) {
      await db.execute(
        "alter table vouchers add column customer text not null default ''",
      );
    }
    if (!cols.any((c) => c['name'] == 'customer_name')) {
      await db.execute(
        "alter table vouchers add column customer_name text not null default ''",
      );
    }
  }
  if (from < 8) {
    final cols = await db.rawQuery('pragma table_info(vouchers)');
    Future<void> add(String name, String sql) async {
      if (!cols.any((c) => c['name'] == name)) {
        await db.execute('alter table vouchers add column $name $sql');
      }
    }

    await add('user_id', 'text');
    await add('transaction_ref', "text not null default ''");
    await add('source', "text not null default 'sms'");
    await _createSales(db);
  }
}

Future<void> _createVouchers(Database db) async {
  await db.execute('''
    create table if not exists vouchers(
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
  ''');
  await db.execute(
    'create index if not exists vouchers_received_idx on vouchers(received_at)',
  );
  await db.execute(
    'create index if not exists vouchers_user_idx on vouchers(user_id, received_at)',
  );
}

Future<void> _createSales(Database db) async {
  await db.execute('''
    create table if not exists sales(
      message_id text primary key,
      user_id text,
      amount real not null,
      occurred_at text not null,
      customer text not null default '',
      synced integer not null default 0
    )
  ''');
  await db.execute(
    'create index if not exists sales_user_idx on sales(user_id, occurred_at)',
  );
}
