import type { APIGatewayProxyEvent, SQSEvent } from "aws-lambda";
import { afterEach, describe, expect, it, vi } from "vitest";
import { orderCacheKey } from "../src/core/cache";
import { createQueueHandler } from "../src/core/queue";
import { handleRestEvent } from "../src/core/rest";
import type { ResolveIdentity } from "../src/core/types";
import { handleWebSocketEvent } from "../src/core/websocket";
import { routes as cocinaRoutes } from "../src/lambdas/cocina/index";
import { routes as lecturaRoutes } from "../src/lambdas/lectura-config/index";
import { HttpError } from "../src/utils/httpError";
import { asRole } from "./helpers/auth";
import { fakeCache } from "./helpers/fakeCache";
import { fakeConnections } from "./helpers/fakeConnections";
import { fakeEvents } from "./helpers/fakeEvents";
import { ORDER, RESTAURANT, USER, orderView, scriptedDb, type Handler } from "./helpers/scriptedDb";

afterEach(() => vi.restoreAllMocks());
const quiet = () => {
  vi.spyOn(console, "log").mockImplementation(() => {});
  vi.spyOn(console, "warn").mockImplementation(() => {});
  vi.spyOn(console, "error").mockImplementation(() => {});
};

const kitchen = asRole("kitchen");
const resolveKitchen: ResolveIdentity = async () => kitchen;

// ---------------------------------------------------------------------------
// WebSocket: $connect y $disconnect (Lambda Lectura y Configuración)
// ---------------------------------------------------------------------------
describe("WebSocket $connect (después del Autorizador WebSocket)", () => {
  const event = (sub?: string) => ({
    requestContext: {
      routeKey: "$connect",
      connectionId: "c1",
      authorizer: sub === undefined ? null : { sub },
    },
  });

  it("con el sub del autorizador registra la conexión con su restaurante, usuario y rol", async () => {
    const c = fakeConnections();
    const res = await handleWebSocketEvent(scriptedDb().db, event("sub-cocina"), {
      connections: c.connections,
      resolve: resolveKitchen,
    });

    expect(res.statusCode).toBe(200);
    expect(c.rows.get("c1")).toMatchObject({
      connectionId: "c1",
      restaurantId: RESTAURANT,
      userId: USER,
      role: "kitchen",
    });
  });

  it.each([
    ["sin contexto del autorizador", undefined],
    ["con sub vacío", ""],
  ])("%s: 401 y no se registra (falla cerrado)", async (_n, sub) => {
    quiet();
    const c = fakeConnections();
    const res = await handleWebSocketEvent(scriptedDb().db, event(sub), {
      connections: c.connections,
      resolve: resolveKitchen,
    });

    expect(res.statusCode).toBe(401);
    expect(c.rows.size).toBe(0);
  });

  it("usuario sin acceso en la base: 403 y no se registra", async () => {
    quiet();
    const c = fakeConnections();
    const res = await handleWebSocketEvent(scriptedDb().db, event("sub-cocina"), {
      connections: c.connections,
      resolve: async () => {
        throw new HttpError(403, "FORBIDDEN", "El usuario no tiene acceso al sistema");
      },
    });

    expect(res.statusCode).toBe(403);
    expect(c.rows.size).toBe(0);
  });

  it("sin la tabla Conexiones configurada se rechaza con 503: la pantalla consulta cada 15 s", async () => {
    const res = await handleWebSocketEvent(scriptedDb().db, event("sub-cocina"), {
      resolve: resolveKitchen,
    });
    expect(res.statusCode).toBe(503);
  });

  it("si DynamoDB no responde, 503", async () => {
    quiet();
    const c = fakeConnections();
    c.state.down = true;
    const res = await handleWebSocketEvent(scriptedDb().db, event("sub-cocina"), {
      connections: c.connections,
      resolve: resolveKitchen,
    });
    expect(res.statusCode).toBe(503);
  });
});

describe("WebSocket $disconnect", () => {
  const disconnect = { requestContext: { routeKey: "$disconnect", connectionId: "c1" } };

  it("borra la conexión de la tabla", async () => {
    const c = fakeConnections([{ connectionId: "c1", restaurantId: RESTAURANT, userId: USER, role: "kitchen" }]);

    const res = await handleWebSocketEvent(scriptedDb().db, disconnect, {
      connections: c.connections,
      resolve: resolveKitchen,
    });

    expect(res.statusCode).toBe(200);
    expect(c.rows.has("c1")).toBe(false);
  });

  it("si DynamoDB falla responde 200 igual: el TTL la borra al vencer", async () => {
    quiet();
    const c = fakeConnections();
    c.state.down = true;
    const res = await handleWebSocketEvent(scriptedDb().db, disconnect, {
      connections: c.connections,
      resolve: resolveKitchen,
    });
    expect(res.statusCode).toBe(200);
  });
});

// ---------------------------------------------------------------------------
// Consumidor SQS: duplicados (RNF02) y eventos en EventBridge (RNF03)
// ---------------------------------------------------------------------------
const message = (requestId = "req-1") =>
  JSON.stringify({
    method: "POST",
    resource: "/api/v1/orders/{id}/start-preparing",
    pathParameters: { id: ORDER },
    body: null,
    sub: "sub-cocina",
    requestId,
  });
const sqs = (...bodies: string[]): SQSEvent =>
  ({ Records: bodies.map((body, i) => ({ messageId: `m${i}`, body })) }) as unknown as SQSEvent;

const preparable: Handler[] = [
  [/FOR UPDATE/, () => [{ id: ORDER, status: "pending", created_by: USER }]],
  ...orderView({ status: "preparing" }),
];

function consumer(handlers: Handler[], c = fakeCache(), e = fakeEvents()) {
  const t = scriptedDb(handlers);
  const handler = createQueueHandler(cocinaRoutes, () => t.db, resolveKitchen, () => ({
    cache: c.cache,
    events: e.events,
  }));
  return { handler, t, c, e };
}

describe("consumidor SQS con ElastiCache", () => {
  it("un mensaje ya procesado se descarta sin tocar la base", async () => {
    quiet();
    const { handler, t, c } = consumer(preparable);
    c.values.set("dedup:done:req-1", "200");

    const res = await handler(sqs(message()));

    expect(res.batchItemFailures).toEqual([]);
    expect(t.calls).toHaveLength(0);
  });

  it("si otra Lambda lo está procesando, vuelve a la cola sin tocar la base", async () => {
    quiet();
    const { handler, t, c } = consumer(preparable);
    c.values.set("dedup:lock:req-1", "1");

    const res = await handler(sqs(message()));

    expect(res.batchItemFailures).toEqual([{ itemIdentifier: "m0" }]);
    expect(t.calls).toHaveLength(0);
  });

  it("al terminar marca el mensaje como hecho, libera el lock e invalida la caché del pedido", async () => {
    quiet();
    const { handler, c } = consumer(preparable);
    const key = orderCacheKey(RESTAURANT, ORDER);
    c.values.set(key, "{}");

    await handler(sqs(message()));

    expect(c.values.get("dedup:done:req-1")).toBe("200");
    expect(c.values.has("dedup:lock:req-1")).toBe(false);
    expect(c.values.has(key)).toBe(false);
  });

  it("el mismo mensaje dos veces solo se procesa una vez", async () => {
    quiet();
    const { handler, t } = consumer(preparable);

    await handler(sqs(message()));
    const after = t.calls.length;
    await handler(sqs(message()));

    expect(t.calls.length).toBe(after);
  });

  it("con error técnico libera el lock y no lo marca como hecho (se reintenta)", async () => {
    quiet();
    const { handler, c } = consumer([[/FOR UPDATE/, () => new Error("conexión perdida")]]);

    const res = await handler(sqs(message()));

    expect(res.batchItemFailures).toEqual([{ itemIdentifier: "m0" }]);
    expect(c.values.has("dedup:lock:req-1")).toBe(false);
    expect(c.values.has("dedup:done:req-1")).toBe(false);
  });

  it("si ElastiCache no responde, el mensaje se procesa igual (RNF07)", async () => {
    quiet();
    const c = fakeCache();
    c.state.down = true;
    const { handler, t } = consumer(preparable, c);

    const res = await handler(sqs(message()));

    expect(res.batchItemFailures).toEqual([]);
    expect(t.ran(/UPDATE orders SET status/)).toBe(true);
  });
});

describe("eventos en EventBridge tras una escritura", () => {
  it("éxito: publica el resultado para el autor y el evento de negocio de la ruta", async () => {
    quiet();
    const e = fakeEvents();
    const { handler } = consumer(preparable, fakeCache(), e);

    await handler(sqs(message()));

    expect(e.published.map((p) => p.type)).toEqual(["write.result", "order.preparing"]);
    expect(e.published[0]).toMatchObject({
      restaurantId: RESTAURANT,
      userId: USER,
      requestId: "req-1",
      status: 200,
      body: { id: ORDER },
    });
    expect(e.published[1]).toMatchObject({ restaurantId: RESTAURANT, order: { id: ORDER, status: "preparing" } });
  });

  it("error de negocio: solo se publica el resultado para el autor", async () => {
    quiet();
    const e = fakeEvents();
    const { handler } = consumer(
      [[/FOR UPDATE/, () => [{ id: ORDER, status: "ready", created_by: USER }]]],
      fakeCache(),
      e,
    );

    await handler(sqs(message()));

    expect(e.published).toEqual([expect.objectContaining({ type: "write.result", status: 409 })]);
  });

  it("error técnico: no se publica nada (el mensaje se reintenta)", async () => {
    quiet();
    const e = fakeEvents();
    const { handler } = consumer([[/FOR UPDATE/, () => new Error("conexión perdida")]], fakeCache(), e);

    await handler(sqs(message()));

    expect(e.published).toEqual([]);
  });

  it("si EventBridge falla, la escritura no se reintenta (ya se guardó)", async () => {
    quiet();
    const e = fakeEvents();
    e.state.down = true;
    const { handler, t } = consumer(preparable, fakeCache(), e);

    const res = await handler(sqs(message()));

    expect(res.batchItemFailures).toEqual([]);
    expect(t.ran(/UPDATE orders SET status/)).toBe(true);
  });
});

// ---------------------------------------------------------------------------
// Caché de lectura del pedido (Lambda Lectura y Configuración)
// ---------------------------------------------------------------------------
describe("GET /orders/{id} con ElastiCache", () => {
  const event = {
    httpMethod: "GET",
    resource: "/api/v1/orders/{id}",
    pathParameters: { id: ORDER },
    queryStringParameters: null,
    headers: {},
    body: null,
    isBase64Encoded: false,
    requestContext: { requestId: "r", authorizer: { claims: { sub: "s" } } },
  } as unknown as APIGatewayProxyEvent;

  it("si está en caché, responde sin ir a la base", async () => {
    const c = fakeCache();
    c.values.set(orderCacheKey(RESTAURANT, ORDER), JSON.stringify({ id: ORDER, cached: true }));
    const t = scriptedDb(orderView());

    const res = await handleRestEvent(t.db, lecturaRoutes, event, resolveKitchen, { cache: c.cache });

    expect(res.body).toEqual({ id: ORDER, cached: true });
    expect(t.calls).toHaveLength(0);
  });

  it("si no está, lee de la base y lo guarda con la clave del restaurante", async () => {
    const c = fakeCache();
    const t = scriptedDb(orderView());

    const res = await handleRestEvent(t.db, lecturaRoutes, event, resolveKitchen, { cache: c.cache });

    expect(res.status).toBe(200);
    expect(t.calls.length).toBeGreaterThan(0);
    expect(JSON.parse(c.values.get(orderCacheKey(RESTAURANT, ORDER))!).id).toBe(ORDER);
  });

  it("un pedido de otro restaurante no se sirve desde la caché", async () => {
    const c = fakeCache();
    c.values.set(orderCacheKey("otro-restaurante", ORDER), JSON.stringify({ id: ORDER }));
    const t = scriptedDb(orderView({ found: false }));

    const res = await handleRestEvent(t.db, lecturaRoutes, event, resolveKitchen, { cache: c.cache });

    expect(res.status).toBe(404);
  });

  it("si ElastiCache no responde, lee de la base", async () => {
    quiet();
    const c = fakeCache();
    c.state.down = true;
    const res = await handleRestEvent(scriptedDb(orderView()).db, lecturaRoutes, event, resolveKitchen, {
      cache: c.cache,
    });

    expect(res.status).toBe(200);
  });
});
