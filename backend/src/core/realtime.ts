import {
  ApiGatewayManagementApiClient,
  GoneException,
  PostToConnectionCommand,
} from "@aws-sdk/client-apigatewaymanagementapi";
import type { AuthIdentity } from "../types/auth";
import type { Cache } from "./cache";

// Una conexión de API Gateway WebSocket dura como máximo 2 horas.
const CONNECTION_TTL = 2 * 60 * 60;

const connKey = (id: string) => `ws:conn:${id}`;
const restaurantKey = (id: string) => `ws:restaurant:${id}`;
const userKey = (id: string) => `ws:user:${id}`;

// Registro de conexiones en ElastiCache: por conexión (para saber de quién
// es al desconectarse), por restaurante y por usuario.
export async function registerConnection(
  cache: Cache,
  connectionId: string,
  identity: AuthIdentity,
): Promise<void> {
  await cache.set(connKey(connectionId), JSON.stringify(identity), CONNECTION_TTL);
  await cache.addToSet(restaurantKey(identity.restaurantId), connectionId, CONNECTION_TTL);
  await cache.addToSet(userKey(identity.userId), connectionId, CONNECTION_TTL);
}

export async function removeConnection(cache: Cache, connectionId: string): Promise<void> {
  const raw = await cache.get(connKey(connectionId));
  if (raw) {
    const identity = JSON.parse(raw) as AuthIdentity;
    await cache.removeFromSet(restaurantKey(identity.restaurantId), connectionId);
    await cache.removeFromSet(userKey(identity.userId), connectionId);
  }
  await cache.del(connKey(connectionId));
}

// Envía un mensaje a una conexión. "gone" si el cliente ya se desconectó.
export interface Notifier {
  send(connectionId: string, payload: unknown): Promise<"ok" | "gone">;
}

// `endpoint` es la URL de la etapa del WebSocket:
// https://{api-id}.execute-api.{region}.amazonaws.com/{stage}
export function createWebSocketNotifier(endpoint: string): Notifier {
  const client = new ApiGatewayManagementApiClient({ endpoint });
  return {
    async send(connectionId, payload) {
      try {
        await client.send(
          new PostToConnectionCommand({
            ConnectionId: connectionId,
            Data: Buffer.from(JSON.stringify(payload)),
          }),
        );
        return "ok";
      } catch (err) {
        if (err instanceof GoneException) return "gone";
        throw err;
      }
    },
  };
}
