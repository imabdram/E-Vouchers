import { Router } from 'express';
import { z } from 'zod';
import { query } from '../db.js';
import { requireAuth } from '../auth.js';
import { asyncHandler, HttpError } from '../lib/errors.js';
import { invalidate } from '../lib/cache.js';

export const syncRouter = Router();
syncRouter.use(requireAuth);

const transactionSchema = z.object({
  kind: z.enum(['evoucher', 'sale']),
  externalId: z.string().trim().min(1).max(200),
  transactionRef: z.string().trim().max(120).optional().nullable(),
  amount: z.number().finite().min(0).max(100_000_000),
  occurredAt: z.string().datetime({ offset: true }),
  customer: z.string().max(120).optional().nullable(),
  customerName: z.string().max(120).optional().nullable(),
  rawMessage: z.string().max(4000).optional().nullable(),
  source: z.enum(['sms', 'statement', 'manual']).optional(),
});

const syncSchema = z.object({
  transactions: z.array(transactionSchema).min(1).max(500),
});

syncRouter.post('/transactions', asyncHandler(async (req, res) => {
  const parsed = syncSchema.safeParse(req.body);
  if (!parsed.success) {
    throw new HttpError(400, parsed.error.issues[0]?.message || 'Invalid transactions.');
  }

  // De-duplicate inside the batch first: the same SMS can be retried.
  const seen = new Set();
  const rows = [];
  for (const item of parsed.data.transactions) {
    const key = `${item.kind}:${item.externalId}`;
    if (seen.has(key)) continue;
    seen.add(key);
    rows.push(item);
  }

  const values = [];
  const placeholders = [];
  let i = 1;
  for (const item of rows) {
    placeholders.push(
      `($${i++}, $${i++}, $${i++}, $${i++}, $${i++}, $${i++}, $${i++}, $${i++}, $${i++}, $${i++})`,
    );
    values.push(
      req.user.id,
      item.kind,
      item.externalId,
      item.transactionRef || null,
      item.amount.toFixed(2),
      item.occurredAt,
      item.customer || null,
      item.customerName || null,
      item.rawMessage || null,
      item.source || 'sms',
    );
  }

  const result = await query(
    `insert into transactions
       (user_id, kind, external_id, transaction_ref, amount, occurred_at,
        customer, customer_name, raw_message, source)
     values ${placeholders.join(', ')}
     on conflict do nothing
     returning external_id`,
    values,
  );

  const inserted = new Set(result.rows.map((r) => r.external_id));
  if (inserted.size > 0) invalidate();
  res.json({
    received: rows.length,
    inserted: inserted.size,
    duplicates: rows.length - inserted.size,
    insertedExternalIds: [...inserted],
  });
}));
