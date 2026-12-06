import { describe, expect, it } from "vitest";
import { buildPoolConfig } from "../src/db/iamAuth";

describe("buildPoolConfig", () => {
  it("usa la URL tal cual cuando lleva contraseña, fuera de producción", () => {
    const url = "postgresql://user:clave@localhost:5432/mikhuna";
    expect(buildPoolConfig(url, "development", "us-east-2")).toEqual({ connectionString: url });
  });

  it("rechaza una URL con contraseña en producción", () => {
    expect(() =>
      buildPoolConfig("postgresql://user:clave@proxy:5432/mikhuna", "production", "us-east-2"),
    ).toThrow(/autenticación IAM/);
  });

  it("sin contraseña arma la conexión con TLS y una contraseña que es una función", () => {
    const cfg = buildPoolConfig(
      "postgresql://mikhuna_admin@proxy.example.com:5432/mikhuna?sslmode=require",
      "production",
      "us-east-2",
    );
    expect(cfg.host).toBe("proxy.example.com");
    expect(cfg.port).toBe(5432);
    expect(cfg.user).toBe("mikhuna_admin");
    expect(cfg.database).toBe("mikhuna");
    expect(cfg.ssl).toEqual({ rejectUnauthorized: true });
    expect(typeof cfg.password).toBe("function");
    expect(cfg).not.toHaveProperty("connectionString");
  });

  it("sin contraseña exige AWS_REGION", () => {
    expect(() =>
      buildPoolConfig("postgresql://mikhuna_admin@proxy:5432/mikhuna", "production", undefined),
    ).toThrow(/AWS_REGION/);
  });
});
