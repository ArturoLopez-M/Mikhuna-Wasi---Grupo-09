import { useState } from "react";
import type { Api } from "../api/client";
import type { ServiceMode } from "../api/types";
import { errorMessage } from "./errors";

const OPTIONS: { value: ServiceMode; label: string; desc: string }[] = [
  { value: "dine_in", label: "Solo consumo en local", desc: "Atención exclusiva en mesas dentro del restaurante." },
  { value: "delivery", label: "Solo delivery", desc: "Atención exclusiva mediante pedidos con envío a domicilio." },
  { value: "both", label: "Local y delivery", desc: "Permite registrar pedidos tanto para mesa como para delivery." },
];

// RNF08: el admin elige la modalidad. Si el guardado falla, se mantiene la
// última configuración válida y se avisa.
export function ConfigPage({
  api,
  serviceMode,
  onSaved,
}: {
  api: Api;
  serviceMode: ServiceMode;
  onSaved: (mode: ServiceMode) => void;
}) {
  const [value, setValue] = useState<ServiceMode>(serviceMode);
  const [busy, setBusy] = useState(false);
  const [message, setMessage] = useState<{ kind: "error" | "info"; text: string } | null>(null);

  async function save() {
    setBusy(true);
    setMessage(null);
    try {
      const res = await api.patch<{ serviceMode: ServiceMode }>("/api/v1/restaurant/config", { serviceMode: value });
      onSaved(res.serviceMode);
      setMessage({ kind: "info", text: "Configuración guardada." });
    } catch (err) {
      setValue(serviceMode);
      setMessage({ kind: "error", text: `No se guardó, se mantiene la configuración anterior. ${errorMessage(err)}` });
    } finally {
      setBusy(false);
    }
  }

  return (
    <section className="card" style={{ maxWidth: "34rem", margin: "0 auto", display: "grid", gap: "1.2rem" }}>
      <div>
        <h2 style={{ margin: 0 }}>Modalidad de atención</h2>
        <p className="muted" style={{ marginTop: "0.3rem" }}>
          Selecciona la modalidad de atención del restaurante.
        </p>
      </div>

      <div style={{ display: "grid", gap: "0.7rem" }}>
        {OPTIONS.map((o) => {
          const selected = value === o.value;
          return (
            <button
              type="button"
              key={o.value}
              onClick={() => setValue(o.value)}
              className={`config-option ${selected ? "selected" : ""}`}
            >
              <div className="opt-head">
                <strong>{o.label}</strong>
                <span className="dot-outer">{selected && <span className="dot-inner" />}</span>
              </div>
              <p>{o.desc}</p>
            </button>
          );
        })}
      </div>

      {message && (
        <p className={message.kind} role="alert">
          {message.text}
        </p>
      )}
      <button onClick={() => void save()} disabled={busy || value === serviceMode}>
        {busy ? "Guardando..." : "Guardar"}
      </button>
    </section>
  );
}
