import {createRemoteJWKSet} from 'jose';
import {verifyFirebaseToken} from './auth.js';
import {handleRequest} from './handler.js';

const googleKeys = createRemoteJWKSet(new URL(
    'https://www.googleapis.com/service_accounts/v1/jwk/securetoken@system.gserviceaccount.com'));

export default {
  fetch: (request, env) => handleRequest(request, env,
      (token) => verifyFirebaseToken(token, googleKeys, env.FIREBASE_PROJECT_ID)),
};
