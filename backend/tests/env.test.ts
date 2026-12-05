import { describe, expect, it } from "vitest";
import { loadAuthorizerEnv, loadEnv } from "../src/config/env";

const validUrl =
  "postgresql://postgres:clave_de_prueba@localhost:5432/mikhuna";

function messageOf(fn: () => unknown): string {
  try {
    fn();
  } catch (err) {
    return err instanceof Error ? err.message : String(err);
  }
  return "";
}

describe("loadEnv", () => {
  it("aplica los valores por defecto", () => {
    const env = loadEnv({ DATABASE_URL: validUrl });

    expect(env.NODE_ENV).toBe("development");
    expect(env.DATABASE_URL).toBe(validUrl);
  });

  it("falla si falta DATABASE_URL", () => {
    expect(() => loadEnv({})).toThrow(/DATABASE_URL/);
  });

  it("falla si NODE_ENV tiene un valor desconocido", () => {
    expect(() =>
      loadEnv({ DATABASE_URL: validUrl, NODE_ENV: "staging" }),
    ).toThrow(/NODE_ENV/);
  });

  it("no revela el valor de DATABASE_URL en el mensaje de error", () => {
    const message = messageOf(() =>
      loadEnv({ DATABASE_URL: "mysql://usuario:clave_de_prueba@host/db" }),
    );

    expect(message).toContain("DATABASE_URL");
    expect(message).not.toContain("clave_de_prueba");
  });
});

describe("loadAuthorizerEnv: Cognito del Autorizador WebSocket", () => {
  const pool = "us-east-2_AbCdEf123";

  it("acepta las dos variables juntas", () => {
    const env = loadAuthorizerEnv({ COGNITO_USER_POOL_ID: pool, COGNITO_CLIENT_ID: "abc123" });

    expect(env.COGNITO_USER_POOL_ID).toBe(pool);
    expect(env.COGNITO_CLIENT_ID).toBe("abc123");
  });

  it("no necesita DATABASE_URL: el autorizador no accede a la base", () => {
    expect(() =>
      loadAuthorizerEnv({ COGNITO_USER_POOL_ID: pool, COGNITO_CLIENT_ID: "abc123" }),
    ).not.toThrow();
  });

  it("falla si falta alguna de las dos (falla cerrado)", () => {
    expect(() => loadAuthorizerEnv({ COGNITO_USER_POOL_ID: pool })).toThrow(/COGNITO_CLIENT_ID/);
    expect(() => loadAuthorizerEnv({ COGNITO_CLIENT_ID: "abc123" })).toThrow(/COGNITO_USER_POOL_ID/);
  });

  it("falla si el User Pool ID no tiene el formato esperado", () => {
    expect(() =>
      loadAuthorizerEnv({ COGNITO_USER_POOL_ID: "no-es-un-pool", COGNITO_CLIENT_ID: "abc123" }),
    ).toThrow(/COGNITO_USER_POOL_ID/);
  });
});
