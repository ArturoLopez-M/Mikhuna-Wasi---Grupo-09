import { z } from "zod";

// Una variable opcional vacía (REDIS_URL=) cuenta como "no definida".
const optional = <T extends z.ZodType>(schema: T) =>
  z.preprocess((v) => (v === "" ? undefined : v), schema.optional());

const postgresUrl = z
  .string()
  .regex(/^postgres(ql)?:\/\/.+/, "debe empezar con postgresql:// o postgres://");

// Lambdas dentro de la VPC: Pedidos, Cocina, Registro de Pagos, Delivery y
// Lectura y Configuración.
const envSchema = z.object({
  NODE_ENV: z
    .enum(["development", "test", "production"])
    .default("development"),
  DATABASE_URL: postgresUrl,
  // Instancia de lectura de Aurora (endpoint de solo lectura de RDS Proxy).
  // La usa Lectura y Configuración; si falta, lee de DATABASE_URL.
  DATABASE_READ_URL: optional(postgresUrl),
  // ElastiCache (Redis). rediss:// cuando el cifrado en tránsito está activo.
  REDIS_URL: optional(
    z.string().regex(/^rediss?:\/\/.+/, "debe empezar con redis:// o rediss://"),
  ),
  // Bus de EventBridge donde se publican los eventos de negocio. Sin él la
  // escritura funciona igual, pero no hay avisos en tiempo real.
  EVENT_BUS_NAME: optional(z.string().min(1)),
  // Tabla Conexiones de DynamoDB. La usa Lectura y Configuración para
  // registrar las conexiones del WebSocket.
  CONNECTIONS_TABLE: optional(z.string().min(1)),
});

// Autorizador WebSocket (fuera de la VPC): solo necesita Cognito para validar
// el token. Sin estas variables la función no arranca y ninguna conexión se
// acepta (falla cerrado).
const authorizerEnvSchema = z.object({
  COGNITO_USER_POOL_ID: z
    .string()
    .regex(/^[\w-]+_[0-9A-Za-z]+$/, "formato esperado: us-east-2_AbCdEf123"),
  COGNITO_CLIENT_ID: z.string().min(1),
});

// Lambda de Notificaciones (fuera de la VPC): no usa la base, solo la tabla
// Conexiones y la API del WebSocket.
const notificationsEnvSchema = z.object({
  CONNECTIONS_TABLE: z.string().min(1),
  // URL de la etapa de API Gateway WebSocket:
  // https://{api-id}.execute-api.{region}.amazonaws.com/{stage}
  WEBSOCKET_ENDPOINT: z.url(),
});

export type Env = z.infer<typeof envSchema>;
export type AuthorizerEnv = z.infer<typeof authorizerEnvSchema>;
export type NotificationsEnv = z.infer<typeof notificationsEnvSchema>;

// Valida las variables de entorno. Recibe el origen como parámetro para poder
// probarlo sin tocar process.env. El error lista solo los nombres de las
// variables inválidas, nunca sus valores (DATABASE_URL lleva la contraseña).
function parseEnv<T extends z.ZodType>(schema: T, source: NodeJS.ProcessEnv): z.infer<T> {
  const result = schema.safeParse(source);

  if (!result.success) {
    const problems = result.error.issues
      .map((issue) => `- ${issue.path.join(".")}: ${issue.message}`)
      .join("\n");
    throw new Error(`Configuración inválida:\n${problems}`);
  }

  return result.data;
}

export function loadEnv(source: NodeJS.ProcessEnv = process.env): Env {
  return parseEnv(envSchema, source);
}

export function loadAuthorizerEnv(source: NodeJS.ProcessEnv = process.env): AuthorizerEnv {
  return parseEnv(authorizerEnvSchema, source);
}

export function loadNotificationsEnv(
  source: NodeJS.ProcessEnv = process.env,
): NotificationsEnv {
  return parseEnv(notificationsEnvSchema, source);
}
