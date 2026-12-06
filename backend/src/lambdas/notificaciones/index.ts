import { loadNotificationsEnv } from "../../config/env";
import { createDynamoConnectionStore } from "../../core/connections";
import {
  handleNotification,
  type NotificationDeps,
  type NotificationEvent,
} from "../../core/notifications";
import { createWebSocketNotifier } from "../../core/realtime";

// Lambda de Notificaciones (fuera de la VPC): destino de la regla de
// EventBridge. Los clientes se crean una vez por contenedor.
let deps: NotificationDeps | undefined;

function getDeps(): NotificationDeps {
  if (!deps) {
    const env = loadNotificationsEnv();
    deps = {
      connections: createDynamoConnectionStore(env.CONNECTIONS_TABLE),
      notifier: createWebSocketNotifier(env.WEBSOCKET_ENDPOINT),
    };
  }
  return deps;
}

export const handler = (event: NotificationEvent) => handleNotification(event, getDeps());
