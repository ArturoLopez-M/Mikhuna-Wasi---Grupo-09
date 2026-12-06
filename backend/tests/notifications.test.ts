import { afterEach, describe, expect, it, vi } from "vitest";
import { ALWAYS_NOTIFIED, ROLES_BY_EVENT } from "../src/config/notificationRoles";
import { ORDER_EVENTS } from "../src/core/events";
import { handleNotification, rolesFor } from "../src/core/notifications";
import type { Role } from "../src/types/auth";
import { fakeConnections } from "./helpers/fakeConnections";
import { fakeNotifier } from "./helpers/fakeNotifier";
import { ORDER, OTHER_USER, RESTAURANT, USER } from "./helpers/scriptedDb";

afterEach(() => vi.restoreAllMocks());
const quiet = () => vi.spyOn(console, "error").mockImplementation(() => {});

const OTHER_RESTAURANT = "55555555-5555-4555-8555-555555555555";

// Una pantalla por rol en el restaurante, más una de cocina en otro
// restaurante. USER es el mesero que hace las operaciones.
const screens = () =>
  fakeConnections([
    { connectionId: "admin", restaurantId: RESTAURANT, userId: "u-admin", role: "admin" },
    { connectionId: "mesero", restaurantId: RESTAURANT, userId: USER, role: "waiter" },
    { connectionId: "cocina", restaurantId: RESTAURANT, userId: "u-cocina", role: "kitchen" },
    { connectionId: "caja", restaurantId: RESTAURANT, userId: "u-caja", role: "cashier" },
    { connectionId: "reparto", restaurantId: RESTAURANT, userId: "u-reparto", role: "delivery" },
    { connectionId: "cocina-otro", restaurantId: OTHER_RESTAURANT, userId: OTHER_USER, role: "kitchen" },
  ]);

const orderEvent = (type: string) => ({
  detail: { type, restaurantId: RESTAURANT, userId: USER, order: { id: ORDER } },
});

async function deliver(event: { detail: unknown }, c = screens(), n = fakeNotifier()) {
  await handleNotification(event, { connections: c.connections, notifier: n.notifier });
  return { c, n, to: n.sent.map((s) => s.connectionId).sort() };
}

describe("mapa de eventos a roles", () => {
  it("cubre todos los eventos de negocio", () => {
    expect(Object.keys(ROLES_BY_EVENT).sort()).toEqual([...ORDER_EVENTS, "config.updated"].sort());
  });

  it("el administrador recibe siempre", () => {
    expect(ALWAYS_NOTIFIED).toEqual(["admin"]);
    for (const type of Object.keys(ROLES_BY_EVENT) as Array<keyof typeof ROLES_BY_EVENT>) {
      expect(rolesFor(type)).toContain("admin");
    }
  });
});

describe("Lambda de Notificaciones", () => {
  it.each<[string, Role[]]>([
    ["order.created", ["kitchen"]],
    ["order.preparing", ["waiter"]],
    ["order.ready", ["waiter"]],
    ["order.paid", ["waiter", "cashier"]],
    ["order.cancelled", ["kitchen", "waiter", "cashier"]],
    ["delivery.updated", ["delivery"]],
  ])("%s avisa a %j y al administrador de su restaurante", async (type, roles) => {
    const names: Record<Role, string> = {
      admin: "admin",
      waiter: "mesero",
      kitchen: "cocina",
      cashier: "caja",
      delivery: "reparto",
    };
    const { to } = await deliver(orderEvent(type));

    expect(to).toEqual([...roles.map((r) => names[r]), "admin"].sort());
  });

  it("el aviso de pedido lleva el pedido completo y el evento que lo cambió", async () => {
    const { n } = await deliver(orderEvent("order.ready"));

    expect(n.sent[0]!.payload).toEqual({ type: "order.updated", event: "order.ready", order: { id: ORDER } });
  });

  it("nunca avisa a pantallas de otro restaurante", async () => {
    const { to } = await deliver(orderEvent("order.created"));
    expect(to).not.toContain("cocina-otro");
  });

  it("config.updated llega a todas las pantallas del restaurante", async () => {
    const { n, to } = await deliver({
      detail: { type: "config.updated", restaurantId: RESTAURANT, userId: "u-admin", config: { serviceMode: "both" } },
    });

    expect(to).toEqual(["admin", "caja", "cocina", "mesero", "reparto"]);
    expect(n.sent[0]!.payload).toEqual({ type: "config.updated", config: { serviceMode: "both" } });
  });

  it("write.result llega solo a las pantallas de quien hizo la operación", async () => {
    const c = screens();
    await c.connections.save("mesero-tablet", { userId: USER, restaurantId: RESTAURANT, role: "waiter" });
    const body = { error: { code: "INVALID_ORDER_STATUS", message: "x" } };

    const { n, to } = await deliver(
      { detail: { type: "write.result", restaurantId: RESTAURANT, userId: USER, requestId: "req-1", status: 409, body } },
      c,
    );

    expect(to).toEqual(["mesero", "mesero-tablet"]);
    expect(n.sent[0]!.payload).toEqual({ type: "write.result", requestId: "req-1", status: 409, body });
  });

  it("una conexión cerrada (Gone) se borra de la tabla", async () => {
    const { c } = await deliver(orderEvent("order.created"), screens(), fakeNotifier(["cocina"]));
    expect(c.rows.has("cocina")).toBe(false);
  });

  it("si un envío falla, lanza el error para que EventBridge reintente, tras avisar a los demás", async () => {
    quiet();
    const n = fakeNotifier([], ["mesero"]);

    await expect(deliver(orderEvent("order.paid"), screens(), n)).rejects.toThrow(/1 de 3/);
    expect(n.sent.map((s) => s.connectionId).sort()).toEqual(["admin", "caja"]);
  });

  it("si DynamoDB falla, lanza el error para que EventBridge reintente", async () => {
    const c = screens();
    c.state.down = true;
    await expect(deliver(orderEvent("order.created"), c)).rejects.toThrow(/DynamoDB/);
  });

  it("un evento mal formado se descarta sin reintentar", async () => {
    quiet();
    const { n } = await deliver({ detail: { type: "order.unknown", restaurantId: RESTAURANT } });
    expect(n.sent).toEqual([]);
  });
});
