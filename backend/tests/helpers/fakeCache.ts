import type { Cache } from "../../src/core/cache";

// ElastiCache en memoria. `down = true` simula que no responde.
export function fakeCache() {
  const values = new Map<string, string>();
  const state = { down: false };

  const guard = () => {
    if (state.down) throw new Error("ElastiCache no responde");
  };

  const cache: Cache = {
    async get(key) {
      guard();
      return values.get(key) ?? null;
    },
    async set(key, value, _ttl, onlyIfAbsent = false) {
      guard();
      if (onlyIfAbsent && values.has(key)) return false;
      values.set(key, value);
      return true;
    },
    async del(key) {
      guard();
      values.delete(key);
    },
  };

  return { cache, values, state };
}
