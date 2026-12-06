import { EventBridgeClient, PutEventsCommand } from "@aws-sdk/client-eventbridge";

// Eventos de negocio que publican los módulos en EventBridge. Una regla los
// lleva a la Lambda de Notificaciones. Los módulos no saben quién los usa:
// si Notificaciones falla, pedidos, cocina, pagos y delivery siguen
// funcionando (RNF07).
export const EVENT_SOURCE = "mikhuna-wasi";

// Cambios de un pedido, según la operación que lo cambió.
export const ORDER_EVENTS = [
  "order.created",
  "order.preparing",
  "order.ready",
  "order.paid",
  "order.cancelled",
  "delivery.updated",
] as const;
export type OrderEventType = (typeof ORDER_EVENTS)[number];

interface EventBase {
  restaurantId: string;
  // Quien hizo la operación.
  userId: string;
}

// Resultado de una escritura de la cola, sea éxito o error de negocio. Solo
// lo recibe quien la hizo: es su confirmación o el motivo del rechazo.
export interface WriteResultEvent extends EventBase {
  type: "write.result";
  requestId: string;
  status: number;
  body: unknown;
}

export interface OrderEvent extends EventBase {
  type: OrderEventType;
  order: unknown;
}

export interface ConfigEvent extends EventBase {
  type: "config.updated";
  config: unknown;
}

export type DomainEvent = WriteResultEvent | OrderEvent | ConfigEvent;
export type DomainEventType = DomainEvent["type"];

export interface EventPublisher {
  publish(events: DomainEvent[]): Promise<void>;
}

// La Lambda está dentro de la VPC: llega a EventBridge por su endpoint
// privado, sin salida a internet.
export function createEventBridgePublisher(
  busName: string,
  client: Pick<EventBridgeClient, "send"> = new EventBridgeClient({}),
): EventPublisher {
  return {
    async publish(events) {
      if (events.length === 0) return;
      const res = await client.send(
        new PutEventsCommand({
          Entries: events.map((e) => ({
            EventBusName: busName,
            Source: EVENT_SOURCE,
            DetailType: e.type,
            Detail: JSON.stringify(e),
          })),
        }),
      );
      // PutEvents puede aceptar unos eventos y rechazar otros sin lanzar.
      if (res.FailedEntryCount) {
        const codes = (res.Entries ?? []).map((e) => e.ErrorCode).filter(Boolean);
        throw new Error(
          `EventBridge rechazó ${res.FailedEntryCount} evento(s): ${codes.join(", ")}`,
        );
      }
    },
  };
}
