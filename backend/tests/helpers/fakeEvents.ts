import type { DomainEvent, EventPublisher } from "../../src/core/events";

// EventBridge simulado: guarda los eventos publicados. Con `down = true`
// falla como si el bus no respondiera.
export function fakeEvents() {
  const published: DomainEvent[] = [];
  const state = { down: false };
  const events: EventPublisher = {
    async publish(list) {
      if (state.down) throw new Error("EventBridge no responde");
      published.push(...(JSON.parse(JSON.stringify(list)) as DomainEvent[]));
    },
  };
  return { events, published, state };
}
