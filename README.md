# AMMA

Maternal healthcare management and emergency risk platform, built with Flutter and Firebase.
For patients and ASHA workers.

**Live app:** https://amma-maternal-health.vercel.app

## Features in the code

- Email login with patient and ASHA roles
- Mother registration and health checks
- Rule-based risk assessment (`lib/screens/ai/risk_engine.dart`)
- AMMA assistant that answers from a built-in knowledge base (`lib/ai/`)
- Optional AI answers grounded in that knowledge base, through a free
  Cloudflare Worker (`ai-worker/`, see its README)
- Appointments, medicine reminders, help requests and referrals
- Listen (text-to-speech) buttons
- Government benefit information

## Run

```
flutter pub get
flutter run
```

Firebase settings are in `lib/firebase_options.dart`.

## Test

```
flutter analyze
flutter test
```

Firestore security rule tests are in `rules-tests/` (see its README).

## Team

- Backend: Uswa Fatima
- Frontend: Aysha Tahoor, Munazza

## Limitations

- Not a medical device. Risk thresholds need review by a qualified clinician.
- The emergency request is only recorded in the app. It does not notify anyone
  or contact an ambulance. In an emergency, call 108.
