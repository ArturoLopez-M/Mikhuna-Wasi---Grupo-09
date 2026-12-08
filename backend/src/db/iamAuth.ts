import { Signer } from "@aws-sdk/rds-signer";
import type { PoolConfig } from "pg";

// Configuración del pool de pg según la URL de conexión.
//   - Sin contraseña en la URL (despliegue en AWS): se autentica con IAM contra
//     RDS Proxy. Cada conexión nueva pide un token firmado con el rol de la
//     Lambda (rds-db:connect); el token dura 15 minutos y no se guarda.
//   - Con contraseña: solo para desarrollo local y pruebas. En producción se
//     rechaza, para que nunca quede una contraseña en una variable de entorno.
export function buildPoolConfig(
  connectionString: string,
  nodeEnv: string | undefined = process.env.NODE_ENV,
  region: string | undefined = process.env.AWS_REGION,
): PoolConfig {
  const url = new URL(connectionString);

  if (url.password) {
    if (nodeEnv === "production") {
      throw new Error("En producción la base se usa con autenticación IAM: la URL no debe llevar contraseña");
    }
    return { connectionString };
  }

  if (!region) {
    throw new Error("Falta AWS_REGION para firmar el token IAM de la base");
  }

  const hostname = url.hostname;
  const port = Number(url.port || 5432);
  const username = decodeURIComponent(url.username);
  const signer = new Signer({ hostname, port, username, region });

  return {
    host: hostname,
    port,
    user: username,
    database: url.pathname.replace(/^\//, ""),
    password: () => signer.getAuthToken(),
    // RDS Proxy con IAM exige TLS.
    ssl: { rejectUnauthorized: true },
  };
}
