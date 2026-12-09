import type { Me, Order, OrderStatus, Role } from "../api/types";

// Qué ve y qué puede hacer cada rol (RNF09). Es solo para mostrar la
// interfaz: el backend vuelve a autorizar cada acción (contrato, sección 4).

export type OrderAction =
  | "start-preparing"
  | "mark-ready"
  | "cancel"
  | "payment"
  | "dispatch"
  | "deliver"
  | "delivery-failed";

export const ACTION_LABELS: Record<OrderAction, string> = {
  "start-preparing": "Empezar a preparar",
  "mark-ready": "Marcar listo",
  cancel: "Cancelar",
  payment: "Cobrar",
  dispatch: "Despachar",
  deliver: "Entregado",
  "delivery-failed": "No se pudo entregar",
};

export function availableActions(order: Order, me: Me): OrderAction[] {
  const { role, id: userId } = me;
  const isAdmin = role === "admin";
  const actions: OrderAction[] = [];

  if (role === "cocina" || isAdmin) {
    if (order.status === "pending") actions.push("start-preparing");
    if (order.status === "preparing") actions.push("mark-ready");
  }

  if (isAdmin && ["pending", "preparing", "ready"].includes(order.status)) {
    actions.push("cancel");
  } else if (role === "mesero" && order.status === "pending" && order.createdBy.id === userId) {
    actions.push("cancel");
  }

  if ((role === "caja" || isAdmin) && order.status === "ready" && !order.payment) {
    actions.push("payment");
  }

  const d = order.delivery;
  if (d && (role === "delivery" || isAdmin)) {
    const foodReady = order.status === "ready" || order.status === "closed";
    const mine = d.assignedTo?.id === userId;
    if (d.status === "pending_dispatch" && foodReady) {
      // El repartidor toma la entrega si está libre o es suya; el admin solo
      // despacha si ya hay alguien asignado.
      if (role === "delivery" ? !d.assignedTo || mine : Boolean(d.assignedTo)) {
        actions.push("dispatch");
      }
    }
    if (d.status === "on_the_way" && (mine || isAdmin)) {
      actions.push("deliver", "delivery-failed");
    }
  }

  return actions;
}

// Estados que cada rol ve por defecto en su tablero.
export function defaultStatuses(role: Role): OrderStatus[] {
  switch (role) {
    case "cocina":
      return ["pending", "preparing"];
    case "caja":
      // También ve lo ya cobrado (closed) y lo cancelado (ve todos los
      // pedidos, no solo los de delivery), para resolver reclamos o dudas.
      return ["ready", "closed", "cancelled"];
    case "delivery":
      // Un delivery ya pagado (closed) puede seguir esperando al repartidor.
      // También ve lo cancelado: igual que con los demás estados, visibleFor()
      // solo filtra por "es un pedido de delivery", no por repartidor asignado
      // (ver su comentario), así que ve lo cancelado de cualquier repartidor.
      return ["ready", "closed", "cancelled"];
    case "admin":
      // El gerente supervisa todo el flujo, incluido lo ya cerrado y lo cancelado.
      return ["pending", "preparing", "ready", "closed", "cancelled"];
    default:
      // El mesero no necesita ver lo ya cerrado.
      return ["pending", "preparing", "ready"];
  }
}

// El repartidor ve todos los pedidos de delivery, en cualquier estado de la
// entrega; solo las acciones (despachar/entregar) quedan restringidas al
// repartidor asignado, no la visibilidad.
export function visibleFor(order: Order, me: Me): boolean {
  if (me.role !== "delivery") return true;
  return Boolean(order.delivery);
}

export type Tab = "orders" | "new-order" | "products" | "config";

export function tabsFor(role: Role): Tab[] {
  if (role === "admin") return ["orders", "new-order", "products", "config"];
  if (role === "mesero") return ["orders", "new-order"];
  return ["orders"];
}
