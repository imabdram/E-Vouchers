import { query } from '../db.js';

export async function logAudit(actorId, action, targetUserId = null, detail = null) {
  try {
    await query(
      'insert into audit_logs (actor_id, action, target_user_id, detail) values ($1, $2, $3, $4)',
      [actorId, action, targetUserId, detail ? JSON.stringify(detail) : null],
    );
  } catch (error) {
    // Auditing must never break the request it is describing.
    console.error('[audit] could not write entry', error);
  }
}
