import { type FormEvent, useEffect, useRef, useState } from "react";
import type { Api } from "../api/client";
import type { Order, Product, ServiceMode } from "../api/types";
import { errorMessage } from "./errors";

interface Props {
  api: Api;
  serviceMode: ServiceMode;
  onCreated: (order: Order) => void;
}

// Registrar pedido (mesero y admin). Solo ofrece los tipos que el restaurante
// atiende (RNF08). El precio nunca lo manda el cliente: solo producto y
// cantidad (contrato, sección 1).
export function NewOrderForm({ api, serviceMode, onCreated }: Props) {
  const [products, setProducts] = useState<Product[]>([]);
  const [serviceType, setServiceType] = useState<"dine_in" | "delivery">(
    serviceMode === "delivery" ? "delivery" : "dine_in",
  );
  const [tableLabel, setTableLabel] = useState("");
  const [address, setAddress] = useState("");
  const [notes, setNotes] = useState("");
  const [qty, setQty] = useState<Record<string, number>>({});
  const [busy, setBusy] = useState(false);
  const [message, setMessage] = useState<{ kind: "error" | "info"; text: string } | null>(null);
  // Se genera una vez por pedido y se reutiliza en los reintentos (RNF01).
  const key = useRef<string>(crypto.randomUUID());

  useEffect(() => {
    api
      .get<{ data: Product[] }>("/api/v1/products")
      .then((r) => setProducts(r.data))
      .catch((err) => setMessage({ kind: "error", text: errorMessage(err) }));
  }, [api]);

  // Si el admin cambia la modalidad mientras tanto, se ajusta el tipo.
  useEffect(() => {
    if (serviceMode === "delivery") setServiceType("delivery");
    if (serviceMode === "dine_in") setServiceType("dine_in");
  }, [serviceMode]);

  const items = Object.entries(qty)
    .filter(([, q]) => q > 0)
    .map(([productId, quantity]) => ({ productId, quantity }));

  const cartRows = items
    .map(({ productId, quantity }) => {
      const product = products.find((p) => p.id === productId);
      return product ? { product, quantity } : null;
    })
    .filter((r): r is { product: Product; quantity: number } => r !== null);

  const total = cartRows.reduce((acc, r) => acc + Number(r.product.price) * r.quantity, 0);

  function setProductQty(id: string, value: number) {
    setQty({ ...qty, [id]: Math.max(0, Math.min(99, value)) });
  }

  function addOne(id: string) {
    setProductQty(id, (qty[id] ?? 0) + 1);
  }

  async function submit(e: FormEvent) {
    e.preventDefault();
    if (items.length === 0) {
      setMessage({ kind: "error", text: "Agrega al menos un producto." });
      return;
    }
    setBusy(true);
    setMessage(null);
    try {
      const body = {
        serviceType,
        ...(serviceType === "dine_in" ? { tableLabel } : { deliveryAddress: address }),
        ...(notes.trim() ? { notes } : {}),
        items,
      };
      const order = await api.write<Order>("/api/v1/orders", body, key.current);
      key.current = crypto.randomUUID();
      setQty({});
      setNotes("");
      onCreated(order);
    } catch (err) {
      setMessage({ kind: "error", text: errorMessage(err) });
    } finally {
      setBusy(false);
    }
  }

  return (
    <div className="new-order">
      <div>
        <div className="card" style={{ marginBottom: "0.8rem" }}>
          <h2 style={{ margin: 0 }}>Productos disponibles</h2>
        </div>
        <div className="product-picker">
          {products.map((p) => (
            <button type="button" key={p.id} className="product-tile" onClick={() => addOne(p.id)}>
              <span>{p.name}</span>
              <div className="price-row">
                <span>S/ {p.price}</span>
                <span className="plus">+</span>
              </div>
            </button>
          ))}
        </div>
      </div>

      <form className="cart-box" onSubmit={submit}>
        <h3 style={{ marginTop: 0 }}>Nuevo pedido</h3>

        {serviceMode === "both" && (
          <fieldset className="inline" style={{ marginBottom: "0.8rem" }}>
            <label>
              <input type="radio" checked={serviceType === "dine_in"} onChange={() => setServiceType("dine_in")} /> En
              local
            </label>
            <label>
              <input type="radio" checked={serviceType === "delivery"} onChange={() => setServiceType("delivery")} />{" "}
              Delivery
            </label>
          </fieldset>
        )}

        {serviceType === "dine_in" ? (
          <label>
            Mesa
            <input value={tableLabel} onChange={(e) => setTableLabel(e.target.value)} maxLength={30} required />
          </label>
        ) : (
          <label>
            Dirección de entrega
            <input value={address} onChange={(e) => setAddress(e.target.value)} maxLength={300} required />
          </label>
        )}

        <div className="cart-list">
          {cartRows.length === 0 ? (
            <p className="muted" style={{ textAlign: "center", padding: "1.5rem 0" }}>
              Toca un producto para agregarlo al pedido.
            </p>
          ) : (
            cartRows.map(({ product, quantity }) => (
              <div key={product.id} className="cart-row">
                <div className="line">
                  <span>{product.name}</span>
                  <div className="qty-stepper">
                    <button type="button" onClick={() => setProductQty(product.id, quantity - 1)}>
                      -
                    </button>
                    <span>{quantity}</span>
                    <button type="button" onClick={() => setProductQty(product.id, quantity + 1)}>
                      +
                    </button>
                  </div>
                </div>
              </div>
            ))
          )}
        </div>

        <label>
          Nota (opcional)
          <input value={notes} onChange={(e) => setNotes(e.target.value)} maxLength={500} />
        </label>

        <div className="total-row">
          <span className="muted">Total</span>
          <strong>S/ {total.toFixed(2)}</strong>
        </div>

        {message && (
          <p className={message.kind} role="alert">
            {message.text}
          </p>
        )}
        <button type="submit" disabled={busy || items.length === 0}>
          {busy ? "Enviando..." : "Registrar pedido"}
        </button>
      </form>
    </div>
  );
}
