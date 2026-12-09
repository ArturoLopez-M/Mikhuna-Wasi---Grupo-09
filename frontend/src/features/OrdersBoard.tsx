import { useRef, useState } from "react";
import type { Api } from "../api/client";
import type { Me, Order, OrderStatus } from "../api/types";
import { errorMessage } from "./errors";
import { ACTION_LABELS, availableActions, defaultStatuses, type OrderAction, visibleFor } from "./permissions";

const STATUS_LABELS: Record<Order["status"], string> = {
  pending: "Pendiente",
  preparing: "En preparación",
  ready: "Listo",
  closed: "Cerrado",
  cancelled: "Cancelado",
};

// Orden y color de columna para cada estado posible (solo se muestran las
// columnas que devuelve defaultStatuses para el rol activo).
const COLUMN_ORDER: OrderStatus[] = ["pending", "preparing", "ready", "closed", "cancelled"];
const COLUMN_DOT: Record<OrderStatus, string> = {
  pending: "#d97706",
  preparing: "#ea580c",
  ready: "#4b6b50",
  closed: "#a8a29e",
  cancelled: "#b3261e",
};

const DELIVERY_LABELS = {
  pending_dispatch: "Por despachar",
  on_the_way: "En camino",
  delivered: "Entregado",
  failed: "No entregado",
} as const;

const PAYMENT_METHOD_LABELS: Record<string, string> = {
  cash: "Efectivo",
  card: "Tarjeta",
  digital_wallet: "Billetera digital",
};

interface Props {
  me: Me;
  orders: Order[];
  api: Api;
  onUpdated: (order: Order) => void;
}

export function OrdersBoard({ me, orders, api, onUpdated }: Props) {
  const statuses = defaultStatuses(me.role);
  // Más reciente primero: así se revisa rápido qué se cerró último, sobre
  // todo en "Cerrado", donde ahora se junta el historial de varios roles.
  const visible = orders
    .filter((o) => statuses.includes(o.status) && visibleFor(o, me))
    .sort((a, b) => b.createdAt.localeCompare(a.createdAt));

  const columns = COLUMN_ORDER.filter((s) => statuses.includes(s));

  return (
    <div className="board">
      {columns.map((status) => {
        const inColumn = visible.filter((o) => o.status === status);
        return (
          <div className="board-column" key={status}>
            <header>
              <div>
                <span className="dot" style={{ background: COLUMN_DOT[status] }} />
                <h3>{STATUS_LABELS[status]}</h3>
              </div>
              <span className="count">{inColumn.length}</span>
            </header>
            <div className="grid">
              {inColumn.length === 0 ? (
                <div className="board-empty">Sin pedidos</div>
              ) : (
                inColumn.map((o) => <OrderCard key={o.id} order={o} me={me} api={api} onUpdated={onUpdated} />)
              )}
            </div>
          </div>
        );
      })}
    </div>
  );
}

function OrderCard({ order, me, api, onUpdated }: { order: Order; me: Me; api: Api; onUpdated: (o: Order) => void }) {
  const [busy, setBusy] = useState(false);
  const [error, setError] = useState<string | null>(null);
  const [method, setMethod] = useState("cash");
  // Una clave por acción: si el usuario reintenta, se reutiliza (RNF01).
  const keys = useRef(new Map<OrderAction, string>());

  async function run(action: OrderAction) {
    if (action === "cancel" && !window.confirm("¿Cancelar este pedido?")) return;
    setBusy(true);
    setError(null);
    const key = keys.current.get(action) ?? crypto.randomUUID();
    keys.current.set(action, key);
    try {
      const body = action === "payment" ? { method, amount: order.total } : undefined;
      const updated = await api.write<Order>(`/api/v1/orders/${order.id}/${action}`, body, key);
      keys.current.delete(action);
      onUpdated(updated);
    } catch (err) {
      setError(errorMessage(err));
    } finally {
      setBusy(false);
    }
  }

  const actions = availableActions(order, me);
  const shortId = order.id.slice(-4).toUpperCase();

  return (
    <article className="card order" data-status={order.status}>
      <header>
        <div>
          <span className="order-number">#{shortId}</span>{" "}
          <span className="order-tag">{order.serviceType === "delivery" ? "Delivery" : order.tableLabel}</span>
          <p className="muted" style={{ margin: "0.2rem 0 0" }}>
            {order.serviceType === "delivery" ? order.delivery?.address : `Mesero: ${order.createdBy.fullName}`}
          </p>
        </div>
        <span className={`badge badge-${order.status}`}>{STATUS_LABELS[order.status]}</span>
      </header>
      {order.delivery && (me.role === "delivery" || me.role === "admin") && (
        <div className="delivery-box">
          <p>
            <span
              className={
                order.delivery.status === "delivered"
                  ? "delivery-outcome ok"
                  : order.delivery.status === "failed"
                    ? "delivery-outcome danger"
                    : "delivery-outcome"
              }
            >
              {DELIVERY_LABELS[order.delivery.status]}
            </span>
          </p>
          <p className="assigned">
            Repartidor: {order.delivery.assignedTo ? order.delivery.assignedTo.fullName : "Sin asignar"}
          </p>
        </div>
      )}
      <ul className="items">
        {order.items.map((i) => (
          <li key={i.id}>
            <span className="qty">{i.quantity}×</span>
            {i.productName}
            {i.notes && <span className="muted"> ({i.notes})</span>}
          </li>
        ))}
      </ul>
      {order.notes && <p className="muted">Nota: {order.notes}</p>}
      <footer>
        {me.role !== "cocina" && (
          <div className="total-row">
            <span className="muted">Total</span>
            <strong>S/ {order.total}</strong>
          </div>
        )}
        {order.payment && (
          <div className="total-row">
            <span className="muted">Pagado con</span>
            <span>{PAYMENT_METHOD_LABELS[order.payment.method] ?? order.payment.method}</span>
          </div>
        )}
        <span className="muted">{new Date(order.createdAt).toLocaleTimeString("es-PE")}</span>
      </footer>
      {actions.includes("payment") && (
        <label className="inline">
          Método
          <select value={method} onChange={(e) => setMethod(e.target.value)}>
            <option value="cash">Efectivo</option>
            <option value="card">Tarjeta</option>
            <option value="digital_wallet">Billetera digital</option>
          </select>
        </label>
      )}
      {actions.length > 0 && (
        <div className="actions">
          {actions.map((a) => (
            <button
              key={a}
              disabled={busy}
              className={a === "cancel" || a === "delivery-failed" ? "ghost" : ""}
              onClick={() => void run(a)}
            >
              {ACTION_LABELS[a]}
            </button>
          ))}
        </div>
      )}
      {error && (
        <p className="error" role="alert">
          {error}
        </p>
      )}
    </article>
  );
}
