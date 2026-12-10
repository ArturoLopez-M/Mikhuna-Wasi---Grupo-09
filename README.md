# Mikhuna Wasi 

SaaS multi-restaurante (modelo *Pool*) para manejar pedidos, cocina, pagos y delivery en tiempo real, hecho para el curso de Infraestructura como Código. Los detalles de la infraestructura se encuentran en la carpeta **Docs/**

## Estructura

- **backend/**: Lambdas en Node.js + TypeScript (una por módulo del diagrama)
- **backend/db/**: schema.sql y seed.sql de PostgreSQL
- **backend/src/lambdas/**: lectura-config (REST y WebSocket), pedidos, cocina, pagos y delivery (consumidores SQS), autorizador-ws y notificaciones
- **backend/src/core/**: despacho de rutas, identidad, conexiones, eventos, caché
- **backend/src/modules/**: lógica de negocio por módulo (orders, products, restaurant, delivery)
- **backend/scripts/**: build.mjs (empaqueta cada Lambda en dist/\<nombre\>/index.js) y cargar-datos.mjs (carga de datos y usuarios de prueba en AWS)
- **backend/tests/**: pruebas con Vitest (sin base real ni AWS)
- **frontend/**: web en React + Vite + TypeScript (sitio estático para S3 + CloudFront)
- **frontend/src/**: login con Cognito, cliente de la API, WebSocket y pantallas por rol
- **frontend/tests/**: pruebas con Vitest
- **terraform/**: infraestructura completa en 3 ambientes (dev, qa, prod)
- **terraform/modules/**: 23 módulos (red, aurora, elasticache, rds_proxy, lambdas_negocio, colas, conexiones, eventos, cognito, api_rest, api_websocket, waf, cloudfront, respaldos, alertas, alarmas, etc.)
- **terraform/environments/**: dev.tfvars, qa.tfvars, prod.tfvars
- **.github/**: workflows de GitHub Actions (plan automático por PR, apply y destroy manuales por ambiente)
- **Docs/**: documentación funcional y contrato de API

## Requisitos no funcionales

Los 12 RNF del informe ya están cubiertos por la arquitectura:

- **RNF01/RNF07** (sin perder transacciones, módulos independientes): colas SQS + DLQ por módulo, cada una con su propia Lambda.
- **RNF02** (no duplicar): ElastiCache bloquea una transacción repetida en menos de 2 s.
- **RNF03** (tiempo real): avisos por WebSocket vía EventBridge + DynamoDB, en menos de 2 s.
- **RNF04/RNF06** (disponibilidad, escalar solo): Aurora en dos zonas con RDS Proxy; Lambda y API Gateway escalan automático.
- **RNF05** (seguridad): Cognito + WAF.
- **RNF08** (multi-restaurante): configuración separada por restaurante.
- **RNF09** (por rol): el frontend se adapta según el rol que inició sesión.
- **RNF10** (observabilidad): alarmas de CloudWatch + SNS.
- **RNF11** (recuperación): AWS Backup con respaldo diario, semanal y PITR.
- **RNF12** (historial auditable): triggers de solo-agregar en PostgreSQL, no se puede borrar ni modificar el historial directamente.

## Levantar el backend en local

Requisitos: Node.js 22 o superior, npm y Docker Desktop (para PostgreSQL).

El backend son Lambdas, no un servidor: en local se ejecutan las pruebas, que invocan los handlers con eventos de API Gateway y mensajes de SQS simulados.

```powershell
cd backend
npm ci
```

Las variables de entorno de las Lambdas están documentadas en [`backend/.env.example`](backend/.env.example).

Base de datos local (detalle en [`backend/db/README.md`](backend/db/README.md)):

```powershell
docker run --name mikhuna-db -e POSTGRES_PASSWORD=dev_password -e POSTGRES_DB=mikhuna -p 5432:5432 -d postgres:16
docker cp db/schema.sql mikhuna-db:/tmp/schema.sql
docker cp db/seed.sql mikhuna-db:/tmp/seed.sql
docker exec mikhuna-db psql -U postgres -d mikhuna -v ON_ERROR_STOP=1 -f /tmp/schema.sql
docker exec mikhuna-db psql -U postgres -d mikhuna -v ON_ERROR_STOP=1 -f /tmp/seed.sql
```

Base de datos en AWS (Aurora está en subredes privadas sin NAT, así que se usa la RDS Data API desde tu máquina, con tu perfil de AWS y después del `apply` del ambiente):

```powershell
cd backend
node scripts/cargar-datos.mjs todo --ambiente dev --dry-run --salida carga.sql   # solo genera el SQL
node scripts/cargar-datos.mjs todo --ambiente dev                                # esquema, rds_iam, datos y usuarios de Cognito
```

Esto crea el esquema, le da `rds_iam` al usuario administrador y mete restaurantes, usuarios, productos y pedidos de ejemplo. Se puede correr varias veces sin miedo, no duplica nada. En Cognito también crea un usuario por rol, con contraseña fija que se lee de `backend/scripts/.contrasenas-fijas.json` (se crea copiando `contrasenas-fijas.ejemplo.json`; Git lo ignora). Las credenciales de prueba quedan en `backend/scripts/.credenciales-prueba.<ambiente>.json`, que tampoco se sube. En `prod` el script no deja correr sin el flag `--permitir-prod`, por seguridad.

Pruebas y empaquetado:

```powershell
npm test         # pruebas (no necesitan la base)
npm run build    # verifica tipos y genera dist/<lambda>/index.js
```

> **Autenticación:** el token de Cognito lo valida la Lambda Autorizador WebSocket (para el WebSocket) y API Gateway con Cognito como autorizador (para el REST); cada Lambda busca al usuario por el `sub` del token en la tabla `users`, de donde sale su rol real. Las pruebas simulan usuarios con `tests/helpers/auth.ts`.

## Levantar el frontend en local

```powershell
cd frontend
npm ci
Copy-Item .env.example .env
npm run dev      # http://localhost:5173
npm test         # pruebas
npm run build    # genera dist/, que se sube al bucket S3
```

En `.env` van las URLs de API Gateway (REST y WebSocket) y el App Client de Cognito (ver [`frontend/.env.example`](frontend/.env.example)).

- **Login:** formulario propio contra la API de Cognito (`USER_PASSWORD_AUTH`), sin librerías.
- **Sesión:** el access token se renueva solo antes de vencer; la sesión se cierra tras 10 minutos sin actividad.
- **Tiempo real (RNF02/RNF03):** la app escucha el WebSocket; si se corta más de 5 s, muestra la hora de la última actualización y consulta cada 15 s hasta reconectar.
- **Por rol (RNF09):** cada rol (admin, mesero, cocina, caja, delivery) ve solo sus pantallas y acciones; si el navegador no es compatible, se muestra un aviso.

## Infraestructura (Terraform)

`terraform/` levanta toda la arquitectura del informe en 3 ambientes aparte (`dev`, `qa`, `prod`), cada uno con su propia VPC, su estado remoto (`terraform/backends/<ambiente>.hcl`) y sus variables (`terraform/environments/<ambiente>.tfvars`). dev y qa están pensados para probar sin gastar de más; prod va con los recursos de verdad:

| | dev / qa | prod |
|---|---|---|
| Aurora (ACU) | 0.5–2, solo escritura | 2–16, con instancia de lectura |
| ElastiCache | `cache.t4g.micro`, sin réplica | `cache.t4g.small`, con réplica |
| Límite API Gateway | 50–100 req/s | 500 req/s |
| CloudFront | `PriceClass_100` | `PriceClass_All` |
| AWS Backup | solo diario, 7 días | diario (30 días) + semanal + PITR |

Workflows (`.github/workflows/`):

- `plan-dev.yml`, `plan-qa.yml`, `plan-prod.yml`: corren `terraform plan` solos en cada push o PR a `development`, `qa` o `main`, para ver qué va a cambiar antes de aplicar nada.
- `infracost.yml`: deja un comentario en el PR con el costo estimado del cambio.
- `terraform-apply.yml` / `terraform-destroy.yml`: se corren a mano desde Actions (`workflow_dispatch`) eligiendo el ambiente. Usan un rol de AWS por OIDC, no hay credenciales guardadas en GitHub.
- `terraform-reusable.yml`: la lógica que comparten los dos de arriba. Si el `apply` falla en `dev` o `qa`, se destruye solo lo que se alcanzó a crear (para no dejar cosas pagando sin querer); en `prod` no se toca nada automáticamente, para poder revisar el estado a mano.