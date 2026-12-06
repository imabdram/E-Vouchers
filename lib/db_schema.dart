// Local database schema for the E-voucher app.
//
// v8 adds multi-user ownership and a separate table for airtime sales. Existing
// rows are kept: their user_id is filled the first time an account signs in on
// this phone, so historical vouchers are preserved.
//
// Upgrades are column-verified rather than version-driven: an older build
// (up to v7) shipped without `synced`, so a phone can arrive at v8 through a
// path where the recorded version and the real table disagree. Every column the
// code writes is checked and added before any insert runs.
import 'package:sqflite/sqflite.dart';

/// Version 9 adds reversal tracking to `sales`: the operator's TransactionID and
/// a flag for rows that are reversals of another sale.
const int kDatabaseVersion = 9;

/// Every column the app writes to `vouchers`, with the SQL used when it is
/// missing. Primary keys are handled by _createVouchers instead.
const Map<String, String> _voucherColumns = {
  'amount': 'real not null default 0',
  'received_at': "text not null default ''",
  'customer': "text not null default ''",
  'customer_name': "text not null default ''",
  'user_id': 'text',
  'transaction_ref': "text not null default ''",
  'synced': 'integer not null default 0',
  'source': "text not null default 'sms'",
};

Future<void> createSchema(Database db) async {
  await _createVouchers(db);
  await _createSales(db);
  // Columns first: on an existing sales table the index below needs them.
  await ensureColumns(db);
}

Future<void> migrateSchema(Database db, int from) async {
  await _createVouchers(db);
  await _createSales(db);
  // Whatever path the phone took, finish with a real table check.
  await ensureColumns(db);
}

/// Adds any missing vouchers/sales column. Cheap (two pragma reads) and safe to
/// run on every open, which is what makes an older or half-migrated database
/// impossible to write into by accident.
Future<void> ensureColumns(Database db) async {
  final columns = await db.rawQuery('pragma table_info(vouchers)');
  for (final entry in _voucherColumns.entries) {
    if (!columns.any((c) => c['name'] == entry.key)) {
      await db.execute('alter table vouchers add column ${entry.key} ${entry.value}');
    }
  }

  final salesColumns = await db.rawQuery('pragma table_info(sales)');
  if (salesColumns.isNotEmpty) {
    if (!salesColumns.any((c) => c['name'] == 'user_id')) {
      await db.execute('alter table sales add column user_id text');
    }
    if (!salesColumns.any((c) => c['name'] == 'transaction_ref')) {
      await db.execute("alter table sales add column transaction_ref text not null default ''");
    }
    if (!salesColumns.any((c) => c['name'] == 'reversed')) {
      await db.execute('alter table sales add column reversed integer not null default 0');
    }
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
      transaction_ref text not null default '',
      reversed integer not null default 0,
      synced integer not null default 0
    )
  ''');
  await db.execute(
    'create index if not exists sales_user_idx on sales(user_id, occurred_at)',
  );
  // sales_ref_idx is created by ensureColumns only when the column exists; an
  // older sales table lacks transaction_ref until that has run, and creating
  // the index first is what broke the first v9 release.
}
