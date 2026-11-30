// Tiny in-process cache for read-heavy admin endpoints. The server is a single
// Node process; this removes repeated round-trips to a remote Neon region while
// keeping writes authoritative. Every write path calls invalidate().
const store = new Map();

export async function cached(key, ttlMs, load) {
  const hit = store.get(key);
  if (hit && hit.expiresAt > Date.now()) return hit.value;
  store.delete(key);
  const value = await load();
  store.set(key, { value, expiresAt: Date.now() + ttlMs });
  return value;
}

export function invalidate(keyPrefix = '') {
  if (!keyPrefix) {
    store.clear();
    return;
  }
  for (const key of store.keys()) {
    if (key.startsWith(keyPrefix)) store.delete(key);
  }
}
