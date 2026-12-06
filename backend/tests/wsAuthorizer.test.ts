import { afterEach, describe, expect, it, vi } from "vitest";
import { authorizeConnection } from "../src/core/wsAuthorizer";

afterEach(() => vi.restoreAllMocks());

const ARN = "arn:aws:execute-api:us-east-2:123456789012:abc123/dev/$connect";
const event = (token?: string) => ({
  methodArn: ARN,
  queryStringParameters: token ? { token } : null,
});
const verifyToken = async (t: string) => {
  if (t !== "token-valido") throw new Error("firma inválida");
  return { sub: "sub-cocina" };
};

describe("Autorizador WebSocket", () => {
  it("con token válido permite la conexión y pasa el sub en el contexto", async () => {
    const res = await authorizeConnection(event("token-valido"), verifyToken);

    expect(res.principalId).toBe("sub-cocina");
    expect(res.context).toEqual({ sub: "sub-cocina" });
    expect(res.policyDocument.Statement).toEqual([
      { Action: "execute-api:Invoke", Effect: "Allow", Resource: ARN },
    ]);
  });

  it.each([
    ["sin token", undefined],
    ["con token inválido o vencido", "token-falso"],
  ])("%s: rechaza (401) y registra el acceso denegado", async (_n, token) => {
    const warn = vi.spyOn(console, "warn").mockImplementation(() => {});

    await expect(authorizeConnection(event(token), verifyToken)).rejects.toThrow("Unauthorized");

    const log = JSON.parse(String(warn.mock.calls[0]![0]));
    expect(log).toMatchObject({ event: "ACCESS_DENIED", status: 401, method: "WS", path: "$connect" });
  });

  it("nunca registra el token", async () => {
    const warn = vi.spyOn(console, "warn").mockImplementation(() => {});

    await expect(authorizeConnection(event("token-falso"), verifyToken)).rejects.toThrow();

    expect(JSON.stringify(warn.mock.calls)).not.toContain("token-falso");
  });
});
