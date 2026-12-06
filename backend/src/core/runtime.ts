import { type Env, loadEnv } from "../config/env";
import { createDatabase, type Database } from "../db/pool";
import { type Cache, createRedisCache } from "./cache";
import { type ConnectionStore, createDynamoConnectionStore } from "./connections";
import { createEventBridgePublisher, type EventPublisher } from "./events";

// Clientes creados una vez por contenedor de Lambda y reutilizados entre
// invocaciones. RDS Proxy reparte y reutiliza las conexiones hacia Aurora.
let env: Env | undefined;
let db: Database | undefined;
let readDb: Database | undefined;
let cache: Cache | undefined;
let events: EventPublisher | undefined;
let connections: ConnectionStore | undefined;

function getEnv(): Env {
  return (env ??= loadEnv());
}

// Instancia de escritura (Pedidos, Cocina, Pagos y configuración).
export function getDb(): Database {
  return (db ??= createDatabase(getEnv().DATABASE_URL));
}

// Instancia de lectura (consultas de Lectura y Configuración).
export function getReadDb(): Database {
  const { DATABASE_READ_URL } = getEnv();
  if (!DATABASE_READ_URL) return getDb();
  return (readDb ??= createDatabase(DATABASE_READ_URL));
}

export function getCache(): Cache | undefined {
  const { REDIS_URL } = getEnv();
  if (!REDIS_URL) return undefined;
  return (cache ??= createRedisCache(REDIS_URL));
}

// Bus de EventBridge donde los módulos publican los eventos de negocio.
export function getEvents(): EventPublisher | undefined {
  const { EVENT_BUS_NAME } = getEnv();
  if (!EVENT_BUS_NAME) return undefined;
  return (events ??= createEventBridgePublisher(EVENT_BUS_NAME));
}

// Tabla Conexiones (DynamoDB), por su endpoint privado dentro de la VPC.
export function getConnections(): ConnectionStore | undefined {
  const { CONNECTIONS_TABLE } = getEnv();
  if (!CONNECTIONS_TABLE) return undefined;
  return (connections ??= createDynamoConnectionStore(CONNECTIONS_TABLE));
}
