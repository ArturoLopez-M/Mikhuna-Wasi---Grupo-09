import { DynamoDBClient } from "@aws-sdk/client-dynamodb";
import {
  DeleteCommand,
  DynamoDBDocumentClient,
  PutCommand,
  QueryCommand,
  type QueryCommandInput,
} from "@aws-sdk/lib-dynamodb";
import type { AuthIdentity, Role } from "../types/auth";

// Tabla Conexiones (DynamoDB): una fila por pantalla conectada al WebSocket,
// con su restaurante, usuario y rol. La registra Lectura y Configuración al
// abrir la conexión y la consulta la Lambda de Notificaciones.
//
// Estructura que debe crear Terraform:
//   - clave de partición: connectionId (S);
//   - índice "restaurante-rol": partición restaurantId (S), orden role (S);
//   - índice "usuario": partición userId (S);
//   - los dos índices con proyección ALL (se leen todos los campos);
//   - TTL sobre expiresAt: DynamoDB borra sola las conexiones vencidas.
export const RESTAURANT_ROLE_INDEX = "restaurante-rol";
export const USER_INDEX = "usuario";

// Una conexión de API Gateway WebSocket dura como máximo 2 horas.
export const CONNECTION_TTL_SECONDS = 2 * 60 * 60;

export interface Connection {
  connectionId: string;
  restaurantId: string;
  userId: string;
  role: Role;
  // Segundos desde 1970 (formato del TTL de DynamoDB).
  expiresAt: number;
}

export interface ConnectionStore {
  save(connectionId: string, identity: AuthIdentity): Promise<void>;
  remove(connectionId: string): Promise<void>;
  byUser(userId: string): Promise<Connection[]>;
  byRestaurantRoles(restaurantId: string, roles: readonly Role[]): Promise<Connection[]>;
}

type DocClient = Pick<DynamoDBDocumentClient, "send">;

export function createDynamoConnectionStore(
  tableName: string,
  client: DocClient = DynamoDBDocumentClient.from(new DynamoDBClient({})),
  now: () => number = Date.now,
): ConnectionStore {
  const nowSeconds = () => Math.floor(now() / 1000);

  // El TTL de DynamoDB puede tardar en borrar una fila vencida: se descartan
  // aquí también. Una consulta grande llega en páginas.
  async function query(input: Omit<QueryCommandInput, "TableName">): Promise<Connection[]> {
    const out: Connection[] = [];
    let start: QueryCommandInput["ExclusiveStartKey"];
    do {
      const res = await client.send(
        new QueryCommand({ ...input, TableName: tableName, ExclusiveStartKey: start }),
      );
      out.push(...((res.Items ?? []) as Connection[]));
      start = res.LastEvaluatedKey;
    } while (start);
    const current = nowSeconds();
    return out.filter((c) => c.expiresAt > current);
  }

  return {
    async save(connectionId, identity) {
      const item: Connection = {
        connectionId,
        restaurantId: identity.restaurantId,
        userId: identity.userId,
        role: identity.role,
        expiresAt: nowSeconds() + CONNECTION_TTL_SECONDS,
      };
      await client.send(new PutCommand({ TableName: tableName, Item: item }));
    },

    async remove(connectionId) {
      await client.send(new DeleteCommand({ TableName: tableName, Key: { connectionId } }));
    },

    byUser(userId) {
      return query({
        IndexName: USER_INDEX,
        KeyConditionExpression: "userId = :u",
        ExpressionAttributeValues: { ":u": userId },
      });
    },

    // Una consulta por rol, usando la clave del índice: no se leen las
    // conexiones de los demás roles.
    async byRestaurantRoles(restaurantId, roles) {
      const lists = await Promise.all(
        [...new Set(roles)].map((role) =>
          query({
            IndexName: RESTAURANT_ROLE_INDEX,
            KeyConditionExpression: "restaurantId = :r AND #role = :role",
            ExpressionAttributeNames: { "#role": "role" },
            ExpressionAttributeValues: { ":r": restaurantId, ":role": role },
          }),
        ),
      );
      return lists.flat();
    },
  };
}
