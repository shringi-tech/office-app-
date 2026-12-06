**CONFIDENTIAL**

# Office Lafada Cloud Functions

Second-generation Cloud Functions on Node.js 22, written in TypeScript. The binding interface is `docs/DATA_CONTRACT.md`. Source is split by feature under `src/`, and `src/index.ts` only re-exports.

## Secrets and parameters

Set each secret once per project. Values live in Secret Manager and never in source or Firestore.

```
firebase functions:secrets:set GEMINI_API_KEY
firebase functions:secrets:set SMTP_HOST          # for example smtp.gmail.com (port 465, TLS)
firebase functions:secrets:set SMTP_USER
firebase functions:secrets:set SMTP_PASS
firebase functions:secrets:set AGORA_APP_ID
firebase functions:secrets:set AGORA_APP_CERTIFICATE
firebase functions:secrets:set POSTER_KEY_SECRET  # long random string; never rotate casually
```

`POSTER_KEY_SECRET` derives confession poster keys and comment pseudonyms. Changing it changes every poster key, so existing blocks and pseudonyms stop matching.

The Gemini model is a plain parameter, `GEMINI_MODEL`, defaulting to `gemini-2.5-flash`. Override it in `functions/.env.office-lafada-app-39827` (for example `GEMINI_MODEL=gemini-2.5-pro`) and redeploy; no code change is needed.

App Check must be enabled for the Android, iOS and web apps, since every callable sets `enforceAppCheck: true`. Platform administrators are identified by the custom claim `admin == true`.

## Build, lint and deploy

```
cd functions
npm install
npm run build
npm run lint
firebase deploy --only functions,firestore:rules,firestore:indexes,storage
```

The `predeploy` hook in `firebase.json` runs lint and build automatically. The default project is `office-lafada-app-39827` (see `.firebaserc`).

## Emulator

```
cd functions
npm run serve        # builds, then starts the auth, functions, firestore and storage emulators
```

Secrets for local runs can be placed in `functions/.secret.local` (one `NAME=value` per line, not committed).

## Rules tests

Rules tests live in the separate `rules-tests/` package and use `@firebase/rules-unit-testing` against the Firestore emulator. The emulator needs Java 21 or later.

```
cd rules-tests
npm install
npm test             # starts the Firestore emulator and runs test/rules.test.ts
```

If an emulator is already running on port 8080, use `npm run test:only`.

**CONFIDENTIAL**
