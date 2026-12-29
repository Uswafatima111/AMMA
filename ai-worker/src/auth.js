import {jwtVerify} from 'jose';

/** Checks a Firebase ID token as Google documents for third-party servers. */
export async function verifyFirebaseToken(token, keys, projectId) {
  const {payload} = await jwtVerify(token, keys, {
    algorithms: ['RS256'],
    audience: projectId,
    issuer: `https://securetoken.google.com/${projectId}`,
    requiredClaims: ['exp', 'iat', 'sub', 'auth_time'],
  });
  const now = Math.floor(Date.now() / 1000);
  if (!payload.sub || payload.iat > now + 60 || payload.auth_time > now + 60) {
    throw new Error('invalid token');
  }
  return payload.sub;
}
