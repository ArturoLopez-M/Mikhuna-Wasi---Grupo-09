import { z } from "zod";
import { ALWAYS_NOTIFIED, ROLES_BY_EVENT } from "../config/notificationRoles";
import type { Role } from "../types/auth";
import type { Connection, ConnectionStore } from "./connections";
import { type DomainEvent, ORDER_EVENTS } from "./events";
import type { Notifier } from "./realtime";

// Lo que se usa del evento que la regla de EventBridge entrega a la Lambda.
export interface NotificationEvent {
  detail: unknown;
}

export interface NotificationDeps {
  connections: ConnectionStore;
  notifier: Notifier;
}

const base = { restaurantId: z.string().min(1), userId: z.string().min(1) };
const domainEventSchema = z.discriminatedUnion("type", [
  z.object({
    type: z.literal("write.result"),
    ...base,
    requestId: z.string().min(1),
    status: z.number().int(),
    body: z.unknown(),
  }),
  z.object({ type: z.enum(ORDER_EVENTS), ...base, order: z.unknown() }),
  z.object({ type: z.literal("config.updated"), ...base, config: z.unknown() }),
]);

// Roles que reciben un evento de negocio: los del mapa más el administrador.
export function rolesFor(type: Exclude<DomainEvent["type"], "write.result">): Role[] {
  return [...new Set([...ROLES_BY_EVENT[type], ...ALWAYS_NOTIFIED])];
}

// Mensaje que llega a la pantalla (contrato, tiempo real). Los cambios de
// pedido llegan como "order.updated" con el pedido completo y el evento que
// lo cambió.
export function messageFor(event: DomainEvent): Record<string, unknown> {
  switch (event.type) {
    case "write.result":
      return {
        type: "write.result",
        requestId: event.requestId,
        status: event.status,
        body: event.body,
      };
    case "config.updated":
      return { type: "config.updated", config: event.config };
    default:
      return { type: "order.updated", event: event.type, order: event.order };
  }
}

async function recipients(
  event: DomainEvent,
  connections: ConnectionStore,
): Promise<Connection[]> {
  if (event.type === "write.result") {
    // Solo las pantallas de quien hizo la operación, y solo en su restaurante.
    const own = await connections.byUser(event.userId);
    return own.filter((c) => c.restaurantId === event.restaurantId);
  }
  return connections.byRestaurantRoles(event.restaurantId, rolesFor(event.type));
}

// Lambda de Notificaciones: recibe un evento de EventBridge, busca en la tabla
// Conexiones las pantallas que corresponden y les envía el aviso por
// API Gateway WebSocket.
//   - Una conexión cerrada (Gone) se borra de la tabla.
//   - Si algún envío o la consulta fallan, se lanza el error para que
//     EventBridge reintente y, si no lo logra, deje el evento en la DLQ. Al
//     reintentar puede repetirse un aviso ya entregado; las pantallas lo
//     toleran porque cada aviso trae el estado completo.
export async function handleNotification(
  event: NotificationEvent,
  deps: NotificationDeps,
): Promise<void> {
  const parsed = domainEventSchema.safeParse(event.detail);
  if (!parsed.success) {
    // Reintentar no arregla un evento mal formado: se registra y se descarta.
    console.error(
      JSON.stringify({ event: "NOTIFICATION_INVALID", issues: parsed.error.issues.length }),
    );
    return;
  }
  const domainEvent = parsed.data as DomainEvent;
  const targets = await recipients(domainEvent, deps.connections);
  const message = messageFor(domainEvent);

  const results = await Promise.allSettled(
    targets.map(async ({ connectionId }) => {
      if ((await deps.notifier.send(connectionId, message)) === "gone") {
        try {
          await deps.connections.remove(connectionId);
        } catch (err) {
          // El TTL de la tabla la borra al vencer.
          console.error(`No se pudo borrar la conexión cerrada ${connectionId}:`, err);
        }
      }
    }),
  );

  const failed = results.filter((r) => r.status === "rejected");
  if (failed.length > 0) {
    for (const f of failed) console.error("No se pudo enviar el aviso:", f.reason);
    throw new Error(
      `No se pudo avisar a ${failed.length} de ${targets.length} conexión(es) (${domainEvent.type})`,
    );
  }
}
