import type { Database } from "../db/pool";
import type { AuthIdentity } from "../types/auth";
import { HttpError } from "../utils/httpError";
import { type Cache, tryCache } from "./cache";
import { errorResult } from "./dispatch";
import { registerConnection, removeConnection } from "./realtime";
import type { ResolveIdentity } from "./types";

// Lo que se usa del evento de API Gateway WebSocket. En $connect,
// `authorizer.sub` lo pone el Autorizador WebSocket tras validar el token.
export interface WebSocketEvent {
  requestContext: {
    routeKey: string;
    connectionId: string;
    authorizer?: { sub?: unknown } | null;
  };
}

export interface WebSocketDeps {
  cache?: Cache;
  resolve: ResolveIdentity;
}

export interface WebSocketResult {
  statusCode: number;
}

// $connect: el Autorizador WebSocket ya validó el token de Cognito. Aquí se
// busca al usuario en la base con su `sub` y se registra la conexión. Si no
// llega el `sub`, se rechaza (falla cerrado).
async function connect(
  db: Database,
  event: WebSocketEvent,
  deps: WebSocketDeps,
): Promise<WebSocketResult> {
  const ctx = { method: "WS", resource: "$connect" };
  let identity: AuthIdentity | undefined;
  try {
    const sub = event.requestContext.authorizer?.sub;
    if (typeof sub !== "string" || sub === "") {
      throw new HttpError(401, "UNAUTHENTICATED", "Autenticación requerida");
    }
    identity = await deps.resolve(db, sub);
  } catch (err) {
    if (err instanceof HttpError) {
      return { statusCode: errorResult(err, { ...ctx, identity }).status };
    }
    throw err;
  }

  // Sin ElastiCache no hay dónde registrar la conexión: se rechaza y la
  // pantalla usa el polling cada 15 s (RNF03).
  if (!deps.cache) return { statusCode: 503 };
  await registerConnection(deps.cache, event.requestContext.connectionId, identity);
  return { statusCode: 200 };
}

export async function handleWebSocketEvent(
  db: Database,
  event: WebSocketEvent,
  deps: WebSocketDeps,
): Promise<WebSocketResult> {
  const { routeKey, connectionId } = event.requestContext;

  if (routeKey === "$connect") return connect(db, event, deps);

  if (routeKey === "$disconnect") {
    const cache = deps.cache;
    if (cache) await tryCache(() => removeConnection(cache, connectionId), undefined);
    return { statusCode: 200 };
  }

  // Los clientes no envían mensajes por el WebSocket: las acciones van por
  // REST. Cualquier otro mensaje se ignora.
  return { statusCode: 200 };
}
