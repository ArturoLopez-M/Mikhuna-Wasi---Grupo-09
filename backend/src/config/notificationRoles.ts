import type { OrderEventType } from "../core/events";
import type { Role } from "../types/auth";

// Qué roles reciben cada evento de negocio por WebSocket. La Lambda de
// Notificaciones avisa solo a las pantallas de esos roles en el restaurante
// del evento. Para cambiar a quién se avisa, se ajusta este archivo.
//
// Aparte de este mapa:
//   - el administrador recibe todos los eventos de su restaurante
//     (ALWAYS_NOTIFIED);
//   - quien hizo la operación recibe además su confirmación o el motivo del
//     rechazo ("write.result"), sea cual sea su rol.
export const ROLES_BY_EVENT: Record<OrderEventType | "config.updated", readonly Role[]> = {
  "order.created": ["kitchen"],
  "order.preparing": ["waiter"],
  "order.ready": ["waiter"],
  "order.paid": ["waiter", "cashier"],
  "order.cancelled": ["kitchen", "waiter", "cashier"],
  "delivery.updated": ["delivery"],
  // La modalidad del restaurante cambia lo que muestran todas las pantallas.
  "config.updated": ["waiter", "kitchen", "cashier", "delivery"],
};

export const ALWAYS_NOTIFIED: readonly Role[] = ["admin"];
