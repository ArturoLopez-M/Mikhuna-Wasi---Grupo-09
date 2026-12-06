import {
  ApiGatewayManagementApiClient,
  GoneException,
  PostToConnectionCommand,
} from "@aws-sdk/client-apigatewaymanagementapi";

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
