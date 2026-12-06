import { DeleteCommand, PutCommand, QueryCommand } from "@aws-sdk/lib-dynamodb";
import { describe, expect, it } from "vitest";
import {
  CONNECTION_TTL_SECONDS,
  createDynamoConnectionStore,
  RESTAURANT_ROLE_INDEX,
  USER_INDEX,
} from "../src/core/connections";
import { asRole } from "./helpers/auth";
import { RESTAURANT, USER } from "./helpers/scriptedDb";

const NOW_MS = 1_800_000_000_000;
const NOW = NOW_MS / 1000;

// Cliente de DynamoDB simulado: guarda cada comando y responde lo que diga
// `reply` (por ejemplo, páginas de una consulta).
function fakeDoc(reply: (cmd: unknown, n: number) => unknown = () => ({})) {
  const sent: unknown[] = [];
  const client = {
    async send(cmd: unknown) {
      sent.push(cmd);
      return reply(cmd, sent.length);
    },
  };
  return { client: client as never, sent };
}

const row = (id: string, expiresAt = NOW + 100) => ({
  connectionId: id,
  restaurantId: RESTAURANT,
  userId: USER,
  role: "kitchen",
  expiresAt,
});

describe("tabla Conexiones en DynamoDB", () => {
  it("guarda la conexión con restaurante, usuario, rol y vencimiento a 2 horas", async () => {
    const d = fakeDoc();
    const store = createDynamoConnectionStore("Conexiones-dev", d.client, () => NOW_MS);

    await store.save("c1", asRole("kitchen"));

    const cmd = d.sent[0] as PutCommand;
    expect(cmd).toBeInstanceOf(PutCommand);
    expect(cmd.input).toEqual({
      TableName: "Conexiones-dev",
      Item: { ...row("c1", NOW + CONNECTION_TTL_SECONDS) },
    });
  });

  it("borra por connectionId", async () => {
    const d = fakeDoc();
    await createDynamoConnectionStore("Conexiones-dev", d.client).remove("c1");

    const cmd = d.sent[0] as DeleteCommand;
    expect(cmd).toBeInstanceOf(DeleteCommand);
    expect(cmd.input).toEqual({ TableName: "Conexiones-dev", Key: { connectionId: "c1" } });
  });

  it("busca por usuario en su índice, recorre todas las páginas y descarta las vencidas", async () => {
    const d = fakeDoc((_cmd, n) =>
      n === 1
        ? { Items: [row("c1"), row("vieja", NOW - 1)], LastEvaluatedKey: { connectionId: "vieja" } }
        : { Items: [row("c2")] },
    );
    const store = createDynamoConnectionStore("Conexiones-dev", d.client, () => NOW_MS);

    const found = await store.byUser(USER);

    expect(found.map((c) => c.connectionId)).toEqual(["c1", "c2"]);
    const first = (d.sent[0] as QueryCommand).input;
    expect(first).toMatchObject({ TableName: "Conexiones-dev", IndexName: USER_INDEX });
    expect((d.sent[1] as QueryCommand).input.ExclusiveStartKey).toEqual({ connectionId: "vieja" });
  });

  it("busca por restaurante con una consulta por rol, sin leer los demás roles", async () => {
    const d = fakeDoc(() => ({ Items: [] }));
    const store = createDynamoConnectionStore("Conexiones-dev", d.client, () => NOW_MS);

    await store.byRestaurantRoles(RESTAURANT, ["waiter", "cashier", "waiter"]);

    const inputs = d.sent.map((c) => (c as QueryCommand).input);
    expect(inputs).toHaveLength(2);
    for (const input of inputs) {
      expect(input.IndexName).toBe(RESTAURANT_ROLE_INDEX);
      expect(input.KeyConditionExpression).toBe("restaurantId = :r AND #role = :role");
    }
    expect(inputs.map((i) => i.ExpressionAttributeValues?.[":role"])).toEqual(["waiter", "cashier"]);
    expect(inputs[0]!.ExpressionAttributeValues?.[":r"]).toBe(RESTAURANT);
  });
});
