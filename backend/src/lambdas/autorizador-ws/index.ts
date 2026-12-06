import { createCognitoVerifier, type VerifyToken } from "../../auth/cognito";
import { loadAuthorizerEnv } from "../../config/env";
import { authorizeConnection, type WebSocketAuthorizerEvent } from "../../core/wsAuthorizer";

// Lambda Autorizador WebSocket (fuera de la VPC): API Gateway WebSocket la
// invoca al abrir una conexión, antes de Lectura y Configuración. El
// verificador se crea una vez por contenedor y guarda las claves de Cognito.
let verifier: VerifyToken | undefined;

function getVerifier(): VerifyToken {
  if (!verifier) {
    const env = loadAuthorizerEnv();
    verifier = createCognitoVerifier({
      userPoolId: env.COGNITO_USER_POOL_ID,
      clientId: env.COGNITO_CLIENT_ID,
    });
  }
  return verifier;
}

export const handler = (event: WebSocketAuthorizerEvent) =>
  authorizeConnection(event, getVerifier());
