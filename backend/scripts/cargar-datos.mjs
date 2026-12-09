#!/usr/bin/env node
// Crea el esquema de Aurora y carga datos de prueba por la RDS Data API.
//
// Aurora está en subredes privadas sin NAT, así que no se puede abrir una conexión
// directa al puerto 5432. La Data API llega por HTTPS a un endpoint público de AWS,
// por eso este script corre desde la máquina del usuario, con su perfil de AWS, sin
// desplegar nada nuevo. Usa solo el AWS CLI y Node.js; no tiene dependencias.
//
// Uso (desde backend/):
//   node scripts/cargar-datos.mjs <esquema|datos|todo> --ambiente <dev|qa|prod> [opciones]
//
// Opciones:
//   --dry-run          No llama a AWS: arma las sentencias y las muestra o las guarda.
//   --salida <archivo> Con --dry-run, guarda el SQL renderizado en ese archivo.
//   --sin-cognito      No crea usuarios en Cognito; todos los cognito_sub son ficticios.
//   --permitir-prod    Autoriza correr contra prod (por defecto se rechaza).
//   --region <region>  Región de AWS (por defecto us-east-2).
//
// Datos: 20 restaurantes, 15 usuarios cada uno (300), 20 productos por restaurante
// (400) y 2 pedidos por restaurante (40) con sus ítems, pagos e historial. Los
// identificadores son deterministas, así que repetir la carga no duplica nada.
// Los usuarios de Cognito (uno por rol en los 2 primeros restaurantes) quedan con una
// contraseña fija por rol, permanente, que se lee de scripts/.contrasenas-fijas.json
// (copia scripts/contrasenas-fijas.ejemplo.json). Ese archivo y el de credenciales que
// el script escribe son locales e ignorados por Git.

import { execFileSync } from "node:child_process";
import { createHash } from "node:crypto";
import { existsSync, mkdtempSync, readFileSync, rmSync, writeFileSync } from "node:fs";
import { tmpdir } from "node:os";
import { dirname, join } from "node:path";
import { fileURLToPath } from "node:url";

const aqui = dirname(fileURLToPath(import.meta.url));
const RESTAURANTES = 20;
const RESTAURANTES_CON_COGNITO = 2;
const TAMANO_LOTE = 200;
const DOMINIO_CORREO = "mikhuna.test";

// Usuarios de cada restaurante: 15, con los 5 roles del sistema.
const ROLES = [
  { rol: "admin", cantidad: 1, etiqueta: "Administrador" },
  { rol: "mesero", cantidad: 4, etiqueta: "Mesero" },
  { rol: "cocina", cantidad: 3, etiqueta: "Cocinero" },
  { rol: "caja", cantidad: 3, etiqueta: "Cajero" },
  { rol: "delivery", cantidad: 4, etiqueta: "Repartidor" },
];

const CARTA = [
  ["Ceviche clásico", 38.0], ["Lomo saltado", 34.5], ["Ají de gallina", 29.0],
  ["Arroz con pollo", 26.0], ["Tallarín saltado", 28.5], ["Causa limeña", 22.0],
  ["Anticuchos", 27.0], ["Pollo a la brasa", 42.0], ["Seco de cordero", 36.0],
  ["Sopa criolla", 18.0], ["Papa a la huancaína", 20.0], ["Tacu tacu", 32.0],
  ["Chicha morada", 8.0], ["Inca Kola", 6.0], ["Limonada", 9.0],
  ["Suspiro limeño", 14.0], ["Arroz con leche", 12.0], ["Mazamorra morada", 11.0],
  ["Picarones", 15.0], ["Plato del día", 16.0],
];

// ---------- argumentos ----------

function leerArgumentos(argv) {
  const [comando, ...resto] = argv;
  const opciones = { region: "us-east-2" };
  for (let i = 0; i < resto.length; i++) {
    const a = resto[i];
    if (a === "--dry-run") opciones.dryRun = true;
    else if (a === "--sin-cognito") opciones.sinCognito = true;
    else if (a === "--permitir-prod") opciones.permitirProd = true;
    else if (a === "--ambiente") opciones.ambiente = resto[++i];
    else if (a === "--salida") opciones.salida = resto[++i];
    else if (a === "--region") opciones.region = resto[++i];
    else throw new Error(`Opción desconocida: ${a}`);
  }
  if (!["esquema", "datos", "todo"].includes(comando)) {
    throw new Error("Uso: cargar-datos.mjs <esquema|datos|todo> --ambiente <dev|qa|prod> [--dry-run]");
  }
  if (!["dev", "qa", "prod"].includes(opciones.ambiente)) {
    throw new Error("Falta --ambiente dev, qa o prod");
  }
  if (opciones.ambiente === "prod" && !opciones.permitirProd && !opciones.dryRun) {
    throw new Error("Cargar datos de prueba en prod requiere --permitir-prod");
  }
  return { comando, ...opciones };
}

// ---------- AWS CLI ----------

let tmp;
function carpetaTemporal() {
  tmp ??= mkdtempSync(join(tmpdir(), "mikhuna-datos-"));
  return tmp;
}

function aws(region, args, entrada) {
  const argumentos = [...args, "--region", region, "--output", "json"];
  if (entrada) {
    const archivo = join(carpetaTemporal(), `entrada-${Date.now()}-${Math.random().toString(36).slice(2)}.json`);
    writeFileSync(archivo, JSON.stringify(entrada));
    argumentos.push("--cli-input-json", `file://${archivo.replace(/\\/g, "/")}`);
  }
  const salida = execFileSync("aws", argumentos, { encoding: "utf8", stdio: ["ignore", "pipe", "pipe"] });
  return salida.trim() ? JSON.parse(salida) : {};
}

function pausa(segundos) {
  Atomics.wait(new Int32Array(new SharedArrayBuffer(4)), 0, 0, segundos * 1000);
}

// Aurora Serverless v2 puede estar reanudándose en la primera llamada.
function conReintentos(fn) {
  for (let intento = 1; ; intento++) {
    try {
      return fn();
    } catch (e) {
      const texto = String(e.stderr ?? e.message);
      if (intento < 6 && /resuming|Communications link failure|timed out/i.test(texto)) {
        console.log(`  La base no responde todavía, reintento ${intento}/5 en 20 s`);
        pausa(20);
        continue;
      }
      throw new Error(`Falló el AWS CLI: ${texto.split("\n").filter(Boolean).slice(-3).join(" ")}`);
    }
  }
}

// ---------- SQL ----------

// Divide el esquema en sentencias: la Data API ejecuta una por llamada y la función en
// PL/pgSQL lleva punto y coma dentro de $$ ... $$.
export function dividirSentencias(sql) {
  const sentencias = [];
  let actual = [];
  let dentroDeDolares = false;
  for (const linea of sql.replace(/^\uFEFF/, "").split(/\r?\n/)) {
    const sinComentario = linea.replace(/--.*$/, "");
    if (!sinComentario.trim() && !actual.length) continue;
    actual.push(sinComentario);
    if ((sinComentario.match(/\$\$/g) ?? []).length % 2 === 1) dentroDeDolares = !dentroDeDolares;
    if (!dentroDeDolares && sinComentario.trimEnd().endsWith(";")) {
      sentencias.push(actual.join("\n").trim().replace(/;$/, ""));
      actual = [];
    }
  }
  if (actual.join("").trim()) throw new Error("El esquema termina con una sentencia sin punto y coma");
  return sentencias;
}

const literal = (v) => (v === null ? "NULL" : `'${String(v).replace(/'/g, "''")}'`);

// Para --dry-run: reemplaza los parámetros nombrados por literales.
function renderizar(sql, params) {
  return sql.replace(/:([a-z_]+)/g, (_, n) => literal(params[n] ?? null));
}

// ---------- datos deterministas ----------

function uuid(...partes) {
  const h = createHash("sha1").update(partes.join("|")).digest();
  h[6] = (h[6] & 0x0f) | 0x50;
  h[8] = (h[8] & 0x3f) | 0x80;
  const x = h.subarray(0, 16).toString("hex");
  return `${x.slice(0, 8)}-${x.slice(8, 12)}-${x.slice(12, 16)}-${x.slice(16, 20)}-${x.slice(20)}`;
}

const pad = (n) => String(n).padStart(3, "0");

function modoDelRestaurante(i) {
  if (i <= RESTAURANTES_CON_COGNITO) return "both";
  return ["both", "dine_in", "delivery"][i % 3];
}

function usuariosDe(i) {
  const lista = [];
  for (const { rol, cantidad, etiqueta } of ROLES) {
    for (let n = 1; n <= cantidad; n++) {
      lista.push({
        id: uuid("usuario", i, rol, n),
        restaurantId: uuid("restaurante", i),
        rol,
        n,
        email: `${rol}${n}.r${pad(i)}@${DOMINIO_CORREO}`,
        nombre: `${etiqueta} ${n} R${pad(i)}`,
        conCognito: i <= RESTAURANTES_CON_COGNITO && n === 1,
      });
    }
  }
  return lista;
}

const usuario = (lista, rol, n = 1) => lista.find((u) => u.rol === rol && u.n === n);

// Dos pedidos por restaurante, según la modalidad que atiende.
function pedidosDe(i, productos, lista) {
  const modo = modoDelRestaurante(i);
  const restaurantId = uuid("restaurante", i);
  const mesero = usuario(lista, "mesero");
  const cocinero = usuario(lista, "cocina");
  const cajero = usuario(lista, "caja");
  const repartidor = usuario(lista, "delivery");
  const hist = (orderId, field, desde, hasta, quien, minutos) => ({
    id: uuid("historial", orderId, field, hasta),
    restaurantId, orderId, field, desde, hasta, quien: quien.id, minutos,
  });

  const plan = [
    { clave: 1, entrega: modo === "delivery", estado: "closed", entregaEstado: "delivered", base: 300 },
    {
      clave: 2, entrega: modo !== "dine_in",
      estado: modo === "dine_in" ? "preparing" : "ready", entregaEstado: "on_the_way", base: 40,
    },
  ];

  const pedidos = [], items = [], pagos = [], historial = [];
  for (const p of plan) {
    const id = uuid("pedido", i, p.clave);
    const lineas = p.clave === 1 ? [[0, 2], [2, 1]] : [[1, 1], [3, 2]];
    pedidos.push({
      id, restaurantId,
      tipo: p.entrega ? "delivery" : "dine_in",
      mesa: p.entrega ? null : `Mesa ${p.clave}`,
      direccion: p.entrega ? `Av. Los Olivos ${100 + i * 10 + p.clave}, Lima` : null,
      entrega: p.entrega ? p.entregaEstado : null,
      asignado: p.entrega ? repartidor.id : null,
      estado: p.estado, creadoPor: mesero.id, minutos: p.base,
    });
    let total = 0;
    for (const [indice, cantidad] of lineas) {
      const producto = productos[indice];
      total += producto.precio * cantidad;
      items.push({
        id: uuid("item", id, indice), restaurantId, orderId: id,
        productId: producto.id, nombre: producto.nombre, cantidad, precio: producto.precio,
      });
    }
    const pasos = ["pending", "preparing", "ready", "closed"].slice(0, ["pending", "preparing", "ready", "closed"].indexOf(p.estado) + 1);
    pasos.forEach((hasta, k) => {
      const quien = hasta === "pending" ? mesero : hasta === "closed" ? cajero : cocinero;
      historial.push(hist(id, "status", k === 0 ? null : pasos[k - 1], hasta, quien, p.base - k * 30));
    });
    if (p.entrega) {
      const entregas = ["pending_dispatch", "on_the_way", "delivered"].slice(0, ["pending_dispatch", "on_the_way", "delivered"].indexOf(p.entregaEstado) + 1);
      entregas.forEach((hasta, k) => {
        historial.push(hist(id, "delivery_status", k === 0 ? null : entregas[k - 1], hasta, repartidor, p.base - 10 - k * 25));
      });
    }
    if (p.estado === "closed") {
      pagos.push({
        id: uuid("pago", id), restaurantId, orderId: id,
        monto: total.toFixed(2), metodo: ["cash", "card", "digital_wallet"][i % 3], recibidoPor: cajero.id,
      });
    }
  }
  return { pedidos, items, pagos, historial };
}

// Cada entrada: { sql, filas: [params...] } en el orden que exigen las claves foráneas.
export function construirDatos(subsReales = new Map()) {
  const t = {
    restaurantes: [], usuarios: [], productos: [],
    pedidos: [], items: [], pagos: [], historial: [],
  };
  for (let i = 1; i <= RESTAURANTES; i++) {
    const restaurantId = uuid("restaurante", i);
    t.restaurantes.push({ id: restaurantId, nombre: `Restaurante ${pad(i)}`, modo: modoDelRestaurante(i) });
    const lista = usuariosDe(i);
    for (const u of lista) {
      t.usuarios.push({
        id: u.id, restaurantId, sub: subsReales.get(u.email) ?? `prueba-sub-${u.rol}${u.n}-r${pad(i)}`,
        email: u.email, nombre: u.nombre, rol: u.rol,
      });
    }
    const productos = CARTA.map(([nombre, precio], k) => ({
      id: uuid("producto", i, k), restaurantId, nombre, precio,
      descripcion: null, disponible: k !== CARTA.length - 1,
    }));
    t.productos.push(...productos);
    const detalle = pedidosDe(i, productos, lista);
    t.pedidos.push(...detalle.pedidos);
    t.items.push(...detalle.items);
    t.pagos.push(...detalle.pagos);
    t.historial.push(...detalle.historial);
  }

  const tablas = (filas, sql, parametros) => ({ sql, filas: filas.map(parametros) });
  return {
    resumen: Object.fromEntries(Object.entries(t).map(([k, v]) => [k, v.length])),
    lotes: [
      tablas(t.restaurantes,
        "INSERT INTO restaurants (id, name, service_mode) VALUES (CAST(:id AS uuid), :nombre, :modo) ON CONFLICT DO NOTHING",
        (r) => ({ id: r.id, nombre: r.nombre, modo: r.modo })),
      tablas(t.usuarios,
        "INSERT INTO users (id, restaurant_id, cognito_sub, email, full_name, role) VALUES (CAST(:id AS uuid), CAST(:restaurant AS uuid), :sub, :email, :nombre, :rol) ON CONFLICT DO NOTHING",
        (u) => ({ id: u.id, restaurant: u.restaurantId, sub: u.sub, email: u.email, nombre: u.nombre, rol: u.rol })),
      tablas(t.productos,
        "INSERT INTO products (id, restaurant_id, name, description, price, is_available) VALUES (CAST(:id AS uuid), CAST(:restaurant AS uuid), :nombre, :descripcion, CAST(:precio AS numeric), CAST(:disponible AS boolean)) ON CONFLICT DO NOTHING",
        (p) => ({ id: p.id, restaurant: p.restaurantId, nombre: p.nombre, descripcion: p.descripcion, precio: p.precio.toFixed(2), disponible: String(p.disponible) })),
      tablas(t.pedidos,
        "INSERT INTO orders (id, restaurant_id, service_type, table_label, delivery_address, delivery_status, assigned_to, status, created_by, created_at) VALUES (CAST(:id AS uuid), CAST(:restaurant AS uuid), :tipo, :mesa, :direccion, :entrega, CAST(:asignado AS uuid), :estado, CAST(:creado_por AS uuid), now() - (CAST(:minutos AS int) * interval '1 minute')) ON CONFLICT DO NOTHING",
        (o) => ({ id: o.id, restaurant: o.restaurantId, tipo: o.tipo, mesa: o.mesa, direccion: o.direccion, entrega: o.entrega, asignado: o.asignado, estado: o.estado, creado_por: o.creadoPor, minutos: String(o.minutos) })),
      tablas(t.items,
        "INSERT INTO order_items (id, restaurant_id, order_id, product_id, product_name, quantity, unit_price) VALUES (CAST(:id AS uuid), CAST(:restaurant AS uuid), CAST(:pedido AS uuid), CAST(:producto AS uuid), :nombre, CAST(:cantidad AS int), CAST(:precio AS numeric)) ON CONFLICT DO NOTHING",
        (l) => ({ id: l.id, restaurant: l.restaurantId, pedido: l.orderId, producto: l.productId, nombre: l.nombre, cantidad: String(l.cantidad), precio: l.precio.toFixed(2) })),
      tablas(t.pagos,
        "INSERT INTO payments (id, restaurant_id, order_id, amount, method, received_by) VALUES (CAST(:id AS uuid), CAST(:restaurant AS uuid), CAST(:pedido AS uuid), CAST(:monto AS numeric), :metodo, CAST(:recibido_por AS uuid)) ON CONFLICT DO NOTHING",
        (p) => ({ id: p.id, restaurant: p.restaurantId, pedido: p.orderId, monto: p.monto, metodo: p.metodo, recibido_por: p.recibidoPor })),
      tablas(t.historial,
        "INSERT INTO order_status_history (id, restaurant_id, order_id, field, from_status, to_status, changed_by, changed_at) VALUES (CAST(:id AS uuid), CAST(:restaurant AS uuid), CAST(:pedido AS uuid), :campo, :desde, :hasta, CAST(:quien AS uuid), now() - (CAST(:minutos AS int) * interval '1 minute')) ON CONFLICT DO NOTHING",
        (h) => ({ id: h.id, restaurant: h.restaurantId, pedido: h.orderId, campo: h.field, desde: h.desde, hasta: h.hasta, quien: h.quien, minutos: String(h.minutos) })),
    ],
  };
}

// ---------- Cognito ----------

// Las contraseñas de los usuarios de prueba son fijas por rol y viven solo en un archivo
// local que Git ignora: el repositorio es público y no deben quedar en su historial.
const ARCHIVO_CONTRASENAS = join(aqui, ".contrasenas-fijas.json");

// Política por defecto de Cognito: 8 caracteres o más, con mayúscula, minúscula, número y símbolo.
const cumplePolitica = (c) =>
  c.length >= 8 && /[A-Z]/.test(c) && /[a-z]/.test(c) && /[0-9]/.test(c) && /[^A-Za-z0-9]/.test(c);

function leerContrasenasFijas() {
  if (!existsSync(ARCHIVO_CONTRASENAS)) {
    throw new Error(
      `Falta ${ARCHIVO_CONTRASENAS}. Copia scripts/contrasenas-fijas.ejemplo.json con ese nombre y escribe una contraseña por rol; Git lo ignora.`,
    );
  }
  let datos;
  try {
    datos = JSON.parse(readFileSync(ARCHIVO_CONTRASENAS, "utf8").replace(/^﻿/, ""));
  } catch {
    throw new Error(`${ARCHIVO_CONTRASENAS} no es un JSON válido`);
  }
  for (const { rol } of ROLES) {
    if (typeof datos[rol] !== "string" || datos[rol].startsWith("CAMBIAR") || !cumplePolitica(datos[rol])) {
      throw new Error(
        `En ${ARCHIVO_CONTRASENAS} falta la contraseña del rol ${rol}, sigue siendo la del ejemplo o no cumple la política de Cognito (8 o más caracteres, con mayúscula, minúscula, número y símbolo)`,
      );
    }
  }
  return datos;
}

function subDe(atributos) {
  return atributos.find((a) => a.Name === "sub")?.Value;
}

function prepararUsuariosDeCognito(opciones, ambiente) {
  const reales = [];
  for (let i = 1; i <= RESTAURANTES_CON_COGNITO; i++) {
    for (const u of usuariosDe(i)) if (u.conCognito) reales.push({ ...u, restaurante: i });
  }
  if (opciones.dryRun || opciones.sinCognito) {
    return new Map(opciones.dryRun && !opciones.sinCognito
      ? reales.map((u) => [u.email, `dry-run-sub-${u.rol}-r${pad(u.restaurante)}`])
      : []);
  }

  // Se leen antes de llamar a AWS: si falta el archivo, no se hace nada a medias.
  const contrasenas = leerContrasenasFijas();

  const { region } = opciones;
  const nombrePool = `mikhuna-${ambiente}`;
  const pool = aws(region, ["cognito-idp", "list-user-pools", "--max-results", "60"])
    .UserPools?.find((p) => p.Name === nombrePool);
  if (!pool) throw new Error(`No existe el User Pool ${nombrePool}; ¿ya se hizo el apply de ${ambiente}?`);

  const archivo = join(aqui, `.credenciales-prueba.${ambiente}.json`);
  const guardadas = existsSync(archivo) ? JSON.parse(readFileSync(archivo, "utf8")) : {};
  const subs = new Map();

  for (const u of reales) {
    let sub;
    try {
      const creado = aws(region, [
        "cognito-idp", "admin-create-user", "--user-pool-id", pool.Id, "--username", u.email,
        "--user-attributes", `Name=email,Value=${u.email}`, "Name=email_verified,Value=true",
        "--message-action", "SUPPRESS",
      ]);
      sub = subDe(creado.User.Attributes);
      console.log(`  Cognito: creado ${u.email}`);
    } catch (e) {
      if (!/UsernameExistsException/.test(String(e.stderr ?? e.message))) {
        throw new Error(`No se pudo crear ${u.email} en Cognito: ${String(e.stderr ?? e.message).trim().split("\n").pop()}`);
      }
      const existente = aws(region, ["cognito-idp", "admin-get-user", "--user-pool-id", pool.Id, "--username", u.email]);
      sub = subDe(existente.UserAttributes);
      console.log(`  Cognito: ya existía ${u.email}, se reutiliza`);
    }
    // La contraseña es siempre la fija del rol, permanente y también si el usuario ya existía.
    aws(region, ["cognito-idp", "admin-set-user-password"], {
      UserPoolId: pool.Id, Username: u.email, Password: contrasenas[u.rol], Permanent: true,
    });
    guardadas[u.email] = { rol: u.rol, restaurante: `Restaurante ${pad(u.restaurante)}`, contrasena: contrasenas[u.rol] };
    aws(region, [
      "cognito-idp", "admin-add-user-to-group", "--user-pool-id", pool.Id, "--username", u.email, "--group-name", u.rol,
    ]);
    subs.set(u.email, sub);
  }
  writeFileSync(archivo, JSON.stringify(guardadas, null, 2));
  console.log(`  Contraseñas guardadas solo en ${archivo} (ignorado por Git)`);
  return subs;
}

// ---------- ejecución ----------

function crearEjecutor(opciones, ambiente) {
  if (opciones.dryRun) {
    const lineas = [];
    return {
      ejecutar(sql) { lineas.push(`${sql};`); return { records: [[{ booleanValue: false }]] }; },
      lote(sql, filas) { for (const f of filas) lineas.push(`${renderizar(sql, f)};`); },
      cerrar() {
        if (opciones.salida) writeFileSync(opciones.salida, `${lineas.join("\n")}\n`);
        else console.log(lineas.join("\n"));
      },
    };
  }

  const { region } = opciones;
  const secreto = aws(region, ["secretsmanager", "describe-secret", "--secret-id", `mikhuna-${ambiente}-aurora`]).ARN;
  const cluster = aws(region, ["rds", "describe-db-clusters", "--db-cluster-identifier", `mikhuna-${ambiente}-aurora`])
    .DBClusters?.[0];
  if (!cluster) throw new Error(`No existe el clúster mikhuna-${ambiente}-aurora`);
  if (!cluster.HttpEndpointEnabled) throw new Error("El clúster no tiene la Data API habilitada");
  const base = { resourceArn: cluster.DBClusterArn, secretArn: secreto, database: cluster.DatabaseName ?? "mikhuna" };

  return {
    ejecutar: (sql) => conReintentos(() => aws(region, ["rds-data", "execute-statement"], { ...base, sql })),
    lote(sql, filas) {
      for (let desde = 0; desde < filas.length; desde += TAMANO_LOTE) {
        const parameterSets = filas.slice(desde, desde + TAMANO_LOTE).map((fila) =>
          Object.entries(fila).map(([name, valor]) => ({
            name, value: valor === null ? { isNull: true } : { stringValue: String(valor) },
          })));
        conReintentos(() => aws(region, ["rds-data", "batch-execute-statement"], { ...base, sql, parameterSets }));
      }
    },
    cerrar() {},
  };
}

function cargarEsquema(db) {
  const existe = db.ejecutar("SELECT to_regclass('public.restaurants') IS NOT NULL AS existe");
  if (existe.records?.[0]?.[0]?.booleanValue) {
    console.log("  El esquema ya existe, no se vuelve a crear");
  } else {
    const sentencias = dividirSentencias(readFileSync(join(aqui, "..", "db", "schema.sql"), "utf8"));
    sentencias.forEach((s, k) => {
      db.ejecutar(s);
      console.log(`  Esquema: sentencia ${k + 1}/${sentencias.length}`);
    });
  }
  // Las Lambdas se autentican con IAM contra RDS Proxy y el usuario necesita este rol.
  db.ejecutar("GRANT rds_iam TO CURRENT_USER");
  console.log("  Rol rds_iam concedido al usuario administrador");
}

function cargarDatos(db, subsReales) {
  const { lotes, resumen } = construirDatos(subsReales);
  for (const { sql, filas } of lotes) {
    const tabla = sql.match(/INSERT INTO (\w+)/)[1];
    db.lote(sql, filas);
    console.log(`  ${tabla}: ${filas.length} filas`);
  }
  console.log(`  Total: ${JSON.stringify(resumen)}`);
}

function verificar(db, opciones) {
  if (opciones.dryRun) return;
  for (const tabla of ["restaurants", "users", "products", "orders", "order_items", "payments", "order_status_history"]) {
    const r = db.ejecutar(`SELECT count(*) FROM ${tabla}`);
    console.log(`  ${tabla}: ${r.records[0][0].longValue} filas en la base`);
  }
}

function main() {
  const opciones = leerArgumentos(process.argv.slice(2));
  const { comando, ambiente } = opciones;
  console.log(`${opciones.dryRun ? "[dry-run] " : ""}${comando} en ${ambiente} (${opciones.region})`);
  try {
    const subs = comando === "esquema" ? new Map() : prepararUsuariosDeCognito(opciones, ambiente);
    const db = crearEjecutor(opciones, ambiente);
    if (comando !== "datos") cargarEsquema(db);
    if (comando !== "esquema") cargarDatos(db, subs);
    verificar(db, opciones);
    db.cerrar();
  } finally {
    if (tmp) rmSync(tmp, { recursive: true, force: true });
  }
}

if (process.argv[1] === fileURLToPath(import.meta.url)) {
  try {
    main();
  } catch (e) {
    console.error(`Error: ${e.message}`);
    process.exit(1);
  }
}
