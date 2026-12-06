import type { Notifier } from "../../src/core/realtime";

// WebSocket simulado: guarda lo enviado a cada conexión. Las conexiones en
// `gone` ya se cerraron; las de `broken` fallan con un error.
export function fakeNotifier(gone: string[] = [], broken: string[] = []) {
  const sent: Array<{ connectionId: string; payload: any }> = [];
  const notifier: Notifier = {
    async send(connectionId, payload) {
      if (broken.includes(connectionId)) throw new Error("fallo de red");
      if (gone.includes(connectionId)) return "gone";
      sent.push({ connectionId, payload: JSON.parse(JSON.stringify(payload)) });
      return "ok";
    },
  };
  return { notifier, sent };
}
