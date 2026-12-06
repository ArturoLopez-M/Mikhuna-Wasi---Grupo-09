import type { APIGatewayProxyEvent, APIGatewayProxyResult } from "aws-lambda";
import { resolveIdentity } from "../../core/identity";
import { handleRestEvent, toProxyResult } from "../../core/rest";
import { getCache, getConnections, getDb, getEvents, getReadDb } from "../../core/runtime";
import { handleWebSocketEvent, type WebSocketEvent } from "../../core/websocket";
import { ordersReadRoutes } from "../../modules/orders/routes";
import { productRoutes } from "../../modules/products/routes";
import { profileRoutes, restaurantRoutes } from "../../modules/restaurant/routes";

// Lambda Lectura y Configuración:
//   - API Gateway REST la invoca directamente (sin cola) para consultas,
//     perfil y configuración, porque el usuario espera la respuesta en
//     pantalla. Lee de ElastiCache o de la instancia de lectura de Aurora y
//     guarda la configuración (modalidad y menú) en la de escritura.
//   - API Gateway WebSocket la invoca al abrir ($connect), después de que el
//     Autorizador WebSocket validó el token, y al cerrar ($disconnect) una
//     conexión, para registrarla en la tabla Conexiones de DynamoDB.
export const routes = [...ordersReadRoutes, ...profileRoutes, ...restaurantRoutes, ...productRoutes];

function isWebSocket(event: unknown): event is WebSocketEvent {
  const ctx = (event as { requestContext?: { connectionId?: unknown } }).requestContext;
  return typeof ctx?.connectionId === "string";
}

export async function handler(
  event: APIGatewayProxyEvent | WebSocketEvent,
): Promise<APIGatewayProxyResult | { statusCode: number }> {
  if (isWebSocket(event)) {
    return handleWebSocketEvent(getReadDb(), event, {
      connections: getConnections(),
      resolve: resolveIdentity,
    });
  }

  return toProxyResult(
    await handleRestEvent(getReadDb(), routes, event, resolveIdentity, {
      cache: getCache(),
      writeDb: getDb(),
      events: getEvents(),
    }),
  );
}
