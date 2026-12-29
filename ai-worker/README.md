# AMMA AI Worker

Answers chatbot questions with a language model, in its own words. It runs on
Cloudflare's free plan, because Firebase Cloud Functions need the paid Blaze
plan.

1. The app catches clear emergencies first. Those questions never leave the
   phone.
2. The Worker accepts only signed-in AMMA users (Firebase ID token).
3. The model sees the question, the last 6 messages and the knowledge-base
   entries that fit. It prefers those entries and names the ones it used.
4. It answers any topic, in English, Hindi or Kannada. It must not give doses,
   change medicines, diagnose, or discuss the baby's sex, and must report danger
   signs as urgent. These are instructions to a model, not a guarantee.
5. If the Worker is offline or its free daily limit is used up, the app says so
   and answers from the built-in knowledge base.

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
