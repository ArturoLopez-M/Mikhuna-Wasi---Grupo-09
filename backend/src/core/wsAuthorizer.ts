import type {
  APIGatewayAuthorizerResult,
  APIGatewayRequestAuthorizerEvent,
} from "aws-lambda";
import type { VerifyToken } from "../auth/cognito";
import { HttpError } from "../utils/httpError";
import { logAccessDenied } from "./dispatch";

// Lo que se usa del evento del autorizador REQUEST de API Gateway WebSocket.
export type WebSocketAuthorizerEvent = Pick<
  APIGatewayRequestAuthorizerEvent,
  "methodArn" | "queryStringParameters"
>;

// API Gateway convierte este error en un 401 y no abre la conexión.
const unauthorized = () => new Error("Unauthorized");

// Autorizador WebSocket: valida el access token de Cognito al abrir la
// conexión ($connect). El navegador no puede mandar cabeceras al abrir un
// WebSocket, así que el token llega en ?token=. Se valida igual que en REST
// (firma, emisor, vencimiento, tipo access y client_id). No accede a la base:
// pasa el `sub` en el contexto y Lectura y Configuración busca al usuario.
export async function authorizeConnection(
  event: WebSocketAuthorizerEvent,
  verifyToken: VerifyToken,
): Promise<APIGatewayAuthorizerResult> {
  const ctx = { method: "WS", resource: "$connect" };
  const token = event.queryStringParameters?.token;
  if (!token) {
    logAccessDenied(ctx, new HttpError(401, "UNAUTHENTICATED", "Falta el token de acceso"));
    throw unauthorized();
  }

  let sub: string;
  try {
    ({ sub } = await verifyToken(token));
  } catch {
    logAccessDenied(ctx, new HttpError(401, "UNAUTHENTICATED", "Token inválido o vencido"));
    throw unauthorized();
  }

  return {
    principalId: sub,
    policyDocument: {
      Version: "2012-10-17",
      Statement: [{ Action: "execute-api:Invoke", Effect: "Allow", Resource: event.methodArn }],
    },
    context: { sub },
  };
}
