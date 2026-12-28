# AMMA AI Worker

Answers unscripted chatbot questions with a language model, using only the
AMMA knowledge base. It runs on Cloudflare's free plan, because Firebase Cloud
Functions need the paid Blaze plan.

1. The app checks for emergencies and personal readings first. Those questions
   never leave the phone.
2. The Worker accepts only signed-in AMMA users (Firebase ID token).
3. The model sees the knowledge base and the question, nothing else.
4. The model only picks sentences from the knowledge base; it never writes the
   answer, so it cannot add facts or advice of its own. If no sentence fits,
   the app refers the user to their ASHA or a doctor.
5. If the Worker is offline or its free daily limit is used up, the app
   answers from the built-in knowledge base.

There is no API key. Questions are not logged.

## Test

```
npm install
npm test
```

## Deploy

```
npx wrangler login
npm run deploy
```

The app already uses the live address,
`https://amma-ai.amma-maternal-health.workers.dev`. To use another one, or none
(built-in knowledge base only):

```
flutter run --dart-define=AMMA_AI_URL=https://other-address.example
flutter run --dart-define=AMMA_AI_URL=
```

## After editing the knowledge base

```
dart run tool/export_knowledge.dart
```

Run it from the repository root, then deploy again. A Flutter test fails if the
two copies differ.
