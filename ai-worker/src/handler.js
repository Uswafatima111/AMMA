import {MAX_QUESTION_LENGTH, buildMessages, readReply} from './grounding.js';

const headers = {
  'Content-Type': 'application/json; charset=utf-8',
  'Cache-Control': 'no-store',
  // Safe with "*": access needs a Firebase ID token, and no cookies are used.
  'Access-Control-Allow-Origin': '*',
  'Access-Control-Allow-Headers': 'Authorization, Content-Type',
  'Access-Control-Allow-Methods': 'POST, OPTIONS',
};
const json = (status, body) => new Response(JSON.stringify(body), {status, headers});

/** `verifyToken(token)` resolves to the Firebase uid or throws. */
export async function handleRequest(request, env, verifyToken) {
  if (request.method === 'OPTIONS') return new Response(null, {status: 204, headers});
  if (new URL(request.url).pathname !== '/ask') return json(404, {error: 'not_found'});
  if (request.method !== 'POST') return json(405, {error: 'method_not_allowed'});

  const token = /^Bearer (\S+)$/.exec(request.headers.get('Authorization') ?? '')?.[1];
  if (!token) return json(401, {error: 'sign_in_required'});
  let uid;
  try {
    uid = await verifyToken(token);
  } catch {
    return json(401, {error: 'sign_in_required'});
  }

  let question;
  let history;
  try {
    ({question, history} = await request.json());
  } catch {
    return json(400, {error: 'invalid_question'});
  }
  question = typeof question === 'string' ? question.trim() : '';
  if (!question || question.length > MAX_QUESTION_LENGTH) {
    return json(400, {error: 'invalid_question'});
  }

  if (env.RATE_LIMITER) {
    const {success} = await env.RATE_LIMITER.limit({key: uid});
    if (!success) return json(429, {error: 'too_many_questions'});
  }

  try {
    const result = await env.AI.run(env.MODEL, {
      messages: buildMessages(question, history),
      temperature: 0.4,
      max_tokens: 600,
    });
    const reply = readReply(result?.response);
    return reply ? json(200, reply) : json(503, {error: 'ai_unavailable'});
  } catch (error) {
    // Never log the question: it may contain health details.
    console.error('model_failed', error?.name);
    return json(503, {error: 'ai_unavailable'});
  }
}
