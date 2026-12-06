import type { Connection, ConnectionStore } from "../../src/core/connections";

// Tabla Conexiones en memoria. Con `down = true` falla como si DynamoDB no
// respondiera.
export function fakeConnections(initial: Array<Omit<Connection, "expiresAt">> = []) {
  const rows = new Map<string, Connection>();
  const state = { down: false };
  const guard = () => {
    if (state.down) throw new Error("DynamoDB no responde");
  };
  const far = Math.floor(Date.now() / 1000) + 3600;
  for (const c of initial) rows.set(c.connectionId, { ...c, expiresAt: far });

  const connections: ConnectionStore = {
    async save(connectionId, identity) {
      guard();
      rows.set(connectionId, { connectionId, ...identity, expiresAt: far });
    },
    async remove(connectionId) {
      guard();
      rows.delete(connectionId);
    },
    async byUser(userId) {
      guard();
      return [...rows.values()].filter((c) => c.userId === userId);
    },
    async byRestaurantRoles(restaurantId, roles) {
      guard();
      return [...rows.values()].filter((c) => c.restaurantId === restaurantId && roles.includes(c.role));
    },
  };
  return { connections, rows, state };
}
