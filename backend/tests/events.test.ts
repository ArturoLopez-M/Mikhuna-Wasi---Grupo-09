import type { PutEventsCommand } from "@aws-sdk/client-eventbridge";
import { describe, expect, it } from "vitest";
import { createEventBridgePublisher, EVENT_SOURCE } from "../src/core/events";
import { writeEvents } from "../src/core/queue";
import { asRole } from "./helpers/auth";
import { ORDER, RESTAURANT, USER } from "./helpers/scriptedDb";

// Cliente de EventBridge simulado: guarda la entrada de cada PutEvents.
function fakeClient(response: Record<string, unknown> = { FailedEntryCount: 0, Entries: [] }) {
  const inputs: Array<PutEventsCommand["input"]> = [];
  const client = {
    async send(cmd: PutEventsCommand) {
      inputs.push(cmd.input);
      return response;
    },
  };
  return { client: client as never, inputs };
}

describe("publicador de EventBridge", () => {
  it("publica cada evento en el bus, con el tipo como detail-type", async () => {
    const f = fakeClient();
    const publisher = createEventBridgePublisher("bus-dev", f.client);
    const event = { type: "order.ready" as const, restaurantId: RESTAURANT, userId: USER, order: { id: ORDER } };

    await publisher.publish([event]);

    expect(f.inputs).toEqual([
      {
        Entries: [
          {
            EventBusName: "bus-dev",
            Source: EVENT_SOURCE,
            DetailType: "order.ready",
            Detail: JSON.stringify(event),
          },
        ],
      },
    ]);
  });

  it("sin eventos no llama a EventBridge", async () => {
    const f = fakeClient();
    await createEventBridgePublisher("bus-dev", f.client).publish([]);
    expect(f.inputs).toHaveLength(0);
  });

  it("si EventBridge rechaza algún evento, falla con el código de error", async () => {
    const f = fakeClient({ FailedEntryCount: 1, Entries: [{ ErrorCode: "ThrottlingException" }] });
    const publisher = createEventBridgePublisher("bus-dev", f.client);

    await expect(
      publisher.publish([{ type: "config.updated", restaurantId: RESTAURANT, userId: USER, config: {} }]),
    ).rejects.toThrow(/ThrottlingException/);
  });
});

describe("eventos de una escritura de la cola", () => {
  const identity = asRole("kitchen");
  const done = (status: number, body: unknown, event?: "order.ready") => ({
    kind: "done" as const,
    requestId: "req-1",
    identity,
    event,
    result: { status, body },
  });

  it("éxito: el resultado para quien la hizo y el evento de negocio de la ruta", () => {
    expect(writeEvents(done(200, { id: ORDER }, "order.ready"))).toEqual([
      { type: "write.result", restaurantId: RESTAURANT, userId: USER, requestId: "req-1", status: 200, body: { id: ORDER } },
      { type: "order.ready", restaurantId: RESTAURANT, userId: USER, order: { id: ORDER } },
    ]);
  });

  it("error de negocio: solo el resultado (el pedido no cambió)", () => {
    const body = { error: { code: "INVALID_ORDER_STATUS", message: "x" } };
    expect(writeEvents(done(409, body, "order.ready"))).toEqual([
      { type: "write.result", restaurantId: RESTAURANT, userId: USER, requestId: "req-1", status: 409, body },
    ]);
  });

  it("sin identidad o sin requestId no hay a quién avisar", () => {
    expect(writeEvents({ ...done(200, { id: ORDER }, "order.ready"), identity: undefined })).toEqual([]);
    expect(writeEvents({ ...done(200, { id: ORDER }, "order.ready"), requestId: undefined })).toEqual([]);
  });
});
