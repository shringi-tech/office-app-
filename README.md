# office-app-
this is for test purpose

Office Lafada is a cross-platform Flutter app (Android, iOS, web, Windows) for employees and students: a social feed, organisation groups with announcements and polls, an anonymous Confession Zone, Smart Mail (five ready-to-send emails from a rough thought), one-to-one chat with friend requests, voice and video calls, notifications, and a profile area with settings and an activity log.

This version rebuilds the earlier prototype to the Product Requirements Document (`Office_Lafada_PRD.docx`) and the redesigned screens in the design canvas "Office Lafada: Redesigned App Screens". Every feature now stores its data in Firestore and Firebase Storage, and a demo build runs the whole app offline on seeded data.

## Contents

1. [Quick start](#1-quick-start)
2. [Architecture](#2-architecture)
3. [Design system](#3-design-system)
4. [Features and screens](#4-features-and-screens)
5. [Backend](#5-backend)
6. [Configuration and secrets](#6-configuration-and-secrets)
7. [Platform setup](#7-platform-setup)
8. [Testing and quality](#8-testing-and-quality)
9. [PRD coverage](#9-prd-coverage)
10. [Open items before release](#10-open-items-before-release)
11. [Repository layout](#11-repository-layout)

---

## 1. Quick start

Requirements: Flutter 3.44 or later (Dart 3.11+), Node.js 22 and the Firebase CLI for backend work.

```bash
flutter pub get

# Demo mode: no Firebase needed, seeded data, everything works offline
flutter run --dart-define=DEMO=true

# Connected mode (needs the deployed backend, see section 5)
flutter run --dart-define=AGORA_APP_ID=<id> --dart-define=GOOGLE_SERVER_CLIENT_ID=<web client id> --dart-define=APP_CHECK_WEB_KEY=<recaptcha v3 key>
```

Demo accounts (password `demo1234` for all): alex@college.edu, sarah@office.com, john@work.com, priya@office.com. In demo builds only, the email verification code `123456` is accepted for newly registered accounts. Demo data is held in memory; the signed-in seeded user is remembered between launches, new registrations are not.

The app also falls back to demo mode automatically when Firebase cannot start on the platform (for example in widget tests).

## 2. Architecture

The client follows the layered structure required by PRD section 8.

| Layer | Location | Contents |
|---|---|---|
| Entry | `lib/main.dart` | Initialises Firebase and App Check exactly once, chooses Firebase or demo repositories, runs the app |
| App | `lib/app/` | `app.dart` (MaterialApp, themes, localisation delegates, incoming-call and push-tap listeners), `router.dart` (routes and typed `AppNav` helpers), `repos.dart` (repository container), `session/session_cubit.dart` (auth, profile, verified-email gate, presence heartbeat, push registration, saved theme and language), `session/badges_cubit.dart` (one shared set of streams for unread counts and lists), `shell/dashboard_shell.dart` (five tabs and the first-run walkthrough), `notification_nav.dart` (deep links) |
| Core | `lib/core/` | `theme/` design tokens and themes, `widgets/` shared components and media player, `l10n/` translation layer, `utils/formatters.dart` (dates, presence, validation), `config/app_config.dart` (limits and build flags) |
| Domain | `lib/data/models/`, `lib/data/repositories/repositories.dart` | Immutable models and repository interfaces |
| Data | `lib/data/firebase/`, `lib/data/demo/` | Firebase implementation of every repository, and an in-memory demo implementation with seed data. `lib/data/mail_templates.dart` holds the local Smart Mail templates |
| Features | `lib/features/<feature>/` | `pages/`, `cubit/` and `widgets/` per feature: auth, home, groups, mail, confessions, chats, notifications, profile |

Rules that hold across the code: screens talk only to cubits; cubits talk only to repositories; streams are created once (in a cubit or `initState`), never inside `build`; every user-facing string goes through `tr()`; colours come only from the theme tokens so the dark theme works everywhere.

The shared data contract between client and backend is `docs/DATA_CONTRACT.md`. The guide used to build screens is `docs/UI_GUIDE.md`.

## 3. Design system

The interface applies the Perfact Design Language as specified in PRD Appendix D and drawn in the design canvas.

| Element | Rule |
|---|---|
| Colour | Deep green `#0B7743` for actions and headings, gold `#FFCA37` only as a fill (badges, caution panels), pale green tint `#ECF8F1` for quiet panels, ink `#112A1E` for text, blue `#1070C0` for information panels and focus. Dark theme on an ink ground with light green `#6FC383` accents |
| Type | IBM Plex Serif for screen titles, IBM Plex Sans for text, IBM Plex Mono for numbers; bundled in `assets/fonts/`. Text never below 16 px |
| Shape | 2 px corners on controls, 4 px on cards, hairline borders, no shadows, no gradients |
| Touch | Every target at least 44 px; buttons 48 px high |
| Icons and status | One line-icon set, no emoji anywhere; status always shown with a word as well as a colour; confession reactions are text labelled |
| Navigation | Bottom tabs Home, Groups, Mail, Confess, Chats (unread badge on Chats); top bar with title, notification bell with badge, and avatar; floating actions carry a text label |

Tokens live in `lib/core/theme/tokens.dart` (`context.ol`), Material themes in `lib/core/theme/app_theme.dart`, and components in `lib/core/widgets/ol_widgets.dart` (top bar, buttons, cards, labelled fields, chips, tags, segmented control, notes, caution panels, avatars, badges, poll bars, switch rows, list rows, empty, error and loading states).

## 4. Features and screens

| Area | Screens | Highlights |
|---|---|---|
| Start and sign in | Splash, Onboarding (3 slides), Sign in, Register, Verify email, Forgot password, Terms and privacy | Routes only after auth and profile have loaded; age 13 to 100; live username availability; organisation saved as entered; avatar uploaded to Storage; six-box verification code from the server with resend timer; neutral reset confirmation; terms accepted at registration; Google Sign-In on web, Android and iOS |
| Home | Feed, Create post, Post detail, Comments sheet | Paged feed from Firestore; photo or video upload with progress and cancel (10 MB and 100 MB limits); real video playback; optimistic likes; comments that keep the list visible while posting; share link; delete own post; report once with a reason |
| Groups | Groups (My groups, Explore), Group detail (Announcements, Polls, Members), Create poll, Create announcement | Owner, admin and member roles; open groups join directly, closed groups take join requests; invitations must be accepted; announcements with media; polls with five categories, one vote per user, results as percentage bars, anonymous HR polls; leave, transfer ownership, settings, delete |
| Smart Mail | Write, Results, Saved drafts | Generate or correct mode; Short, Medium, Long; formal or first-name greeting; five tones per detected category in one server call; signed with the user's own name; clearly labelled simplified templates if the server is unavailable; copy, save, edit and delete drafts |
| Confession Zone | Confessions, New confession, Anonymous replies | No user identifier on public documents; five text-labelled reactions; stable pseudonyms in replies; delete own post (server-verified); report; block a poster without revealing identity; whole-word moderation; support information shown when a post raises self-harm concerns |
| Chats and calls | Chats, Friend requests, Chat room, Call, Incoming call | Unread counters; seen status; text and image messages with sending, sent, seen and retry states; voice and video calls through Agora with server-issued tokens, runtime permission requests, ringing and incoming-call screen, mute, camera, switch camera, speaker and end |
| Notifications | Notifications | Unread highlighted with the word "New"; mark all read; delete; tapping opens the related post, group, chat, call or profile; push messages through Firebase Cloud Messaging with per-category switches |
| Profile and people | My profile (Edit info, My activity, Settings), User profile, Search people | Bio field; canonical unique usernames; email change applied after confirmation; activity lists for posts, saved confessions, likes and comments; push, dark mode, private profile and language settings saved and applied; delete account with re-authentication; presence shown as Online, Away or Last seen; server-side prefix search with debounce |

## 5. Backend

The backend lives in `functions/` (Node.js 22, TypeScript, second-generation Cloud Functions, ESLint), with `firestore.rules`, `storage.rules` and `firestore.indexes.json` at the project root. See `functions/README.md` for full details.

| Group | Functions |
|---|---|
| Callables (App Check enforced, auth required) | `requestEmailVerification`, `verifyEmailCode`, `generateEmails`, `createConfession`, `deleteConfession`, `addConfessionComment`, `blockConfessionPoster`, `getMyPosterKey`, `createGroup`, `requestJoin`, `respondJoin`, `inviteToGroup`, `respondInvite`, `leaveGroup`, `setMemberRole`, `removeMember`, `deleteGroup`, `updateGroupSettings`, `transferOwnership`, `sendFriendRequest`, `respondFriendRequest`, `removeFriend`, `blockUser`, `issueCallToken`, `deleteAccountData` |
| Firestore triggers | Notification delivery (FCM), chat message summary and unread counters, call ringing, poll vote counters, announcement and poll notifications, like, comment and post counters, report thresholds, confession reaction counters, confession moderation |
| Scheduled | `markMissedCalls` every minute; `dailyCleanup` at 03:00 IST |

Security rules are deny-by-default and scoped to the signed-in user; unverified accounts can only create their own profile documents. Confession authorship is kept in a server-only collection. Rate limits apply to email codes, Smart Mail (30 a day), confessions and friend requests (50 a day).

Deploy:

```bash
firebase use office-lafada-app-39827
cd functions && npm install && cd ..
firebase deploy --only functions,firestore:rules,firestore:indexes,storage
```

## 6. Configuration and secrets

Server secrets (Secret Manager): `GEMINI_API_KEY`, `SMTP_HOST`, `SMTP_USER`, `SMTP_PASS`, `AGORA_APP_ID`, `AGORA_APP_CERTIFICATE`, `POSTER_KEY_SECRET`. Parameter `GEMINI_MODEL` (default `gemini-2.5-flash`) can be changed without a code release. Platform administrators carry the custom claim `admin == true`.

Client build-time values (`--dart-define`): `AGORA_APP_ID`, `GOOGLE_SERVER_CLIENT_ID` (Android Google Sign-In), `APP_CHECK_WEB_KEY` (reCAPTCHA v3 for web App Check), `DEMO=true` for demo builds. None of these are stored in source.

Release signing: create `android/key.properties` (keyAlias, keyPassword, storeFile, storePassword) next to a release keystore. Both are ignored by git. Without it, local release builds fall back to debug signing.

## 7. Platform setup

| Platform | State |
|---|---|
| Android | Minimum Android 8.0 (API 26). Permissions for internet, camera, microphone, Bluetooth audio, notifications and media are declared. App label "Office Lafada". Release keystore support added |
| iOS | Minimum iOS 13. Camera, photo library and microphone usage text; background modes for audio, VoIP and remote notifications. `ios/Podfile` enables the microphone, camera, photos and notifications permissions for `permission_handler` |
| Web | Title, description, manifest name and theme colour set to Office Lafada |
| Windows | Window title and product name set. Push is not supported on Windows and is skipped |

## 8. Testing and quality

| Check | Result |
|---|---|
| `flutter analyze` (whole app) | No issues found |
| `flutter test` | 8 tests pass: validation rules, Smart Mail category detection and templates, chat identifiers, and an app start in demo mode |
| `functions`: `npm run build` and `npx eslint .` | Pass with no errors or warnings |
| Rules tests (`rules-tests/`) | Written for unsigned access, private documents, chats, notifications, double voting, confession writes, confession owners, unverified writes, forged senders, unread counters, friend requests and the reports queue. Not yet run: the Firestore emulator needs Java 21 and this machine has Java 17 |

Run them with:

```bash
flutter analyze
flutter test
cd functions && npm run build && npm run lint
cd rules-tests && npm install && npm test   # needs Java 21+
```

## 9. PRD coverage

| PRD area | Status in this build |
|---|---|
| 6.1 Authentication (AU-01 to AU-12) | Built. Phone login removed |
| 6.2 Onboarding and shell (DB-01 to DB-04) | Built |
| 6.3 Feed (FD-01 to FD-09) | Built |
| 6.4 Groups (GR-01 to GR-10) | Built, including ownership transfer |
| 6.5 Smart Mail (SM-01 to SM-11) | Built |
| 6.6 Confessions (CF-01 to CF-09) | Built |
| 6.7 Messaging (MS-01 to MS-11) | Built |
| 6.8 Calls (CL-01 to CL-06) | Built; needs a real Agora project to run outside demo mode |
| 6.9 Notifications (NT-01 to NT-06) | Built |
| 6.10 Profile and search (PF-01 to PF-08) | Built. Email search is not offered because email is private |
| 6.11 Media, presence, localisation (MD, PR, LC) | Built. Only fully translated languages are offered; the new screens add English strings that still need translating, so English is currently the only language shown |
| 6.12 Moderation and administration (AD-01 to AD-04) | Reports queue, thresholds, urgent routing and secrets are built. The internal administrator tool (AD-02, AD-03 user interface) is not built |
| 7 Non-functional | Rules, App Check, rate limits, accessibility basics, analyser clean. Crashlytics, Analytics, offline queueing and coverage targets are not yet in place |

## 10. Open items before release

1. Deploy the backend and set every secret listed in section 6.
2. Run the rules tests on a machine with Java 21 or later.
3. Register Android SHA-1 and SHA-256 fingerprints in Firebase and supply the web client ID for Google Sign-In; enable Google Sign-In for iOS in Firebase (the current `GoogleService-Info.plist` has no client ID) and add its reversed client ID as a URL scheme in `ios/Runner/Info.plist`.
4. Register App Check providers (Play Integrity, App Attest, reCAPTCHA v3).
5. Rename the Android application ID from `com.smarttransport.smart_transport` (PRD AR-07). This needs a new Android app registered in Firebase and a new `google-services.json`, so it was not changed here.
6. Create an Agora project and pass its App ID at build time.
7. Translate the new strings in `lib/core/l10n/translations.dart`; each language appears in Settings once it is complete.
8. Build the internal moderation tool (AD-02, AD-03), add Crashlytics and Analytics, and extend tests to the 70 per cent coverage target.
9. `deleteAccountData` does not remove a user's confession reactions and poll votes, which are keyed by user ID and cannot be queried across collections; counts stay correct.
10. The old prototype code is kept in `legacy/` for reference and is excluded from analysis; delete it once no longer needed.

## 11. Repository layout

```
lib/
  main.dart
  app/            app shell, router, session, badges, notification links
  core/           theme tokens, shared widgets, l10n, formatters, config
  data/           models, repository interfaces, firebase/, demo/, mail templates
  features/       auth, home, groups, mail, confessions, chats, notifications, profile
assets/fonts/     IBM Plex Sans, Serif and Mono
functions/        Cloud Functions (TypeScript)
rules-tests/      Firestore rules tests
docs/             DATA_CONTRACT.md, UI_GUIDE.md
test/             Flutter tests
legacy/           previous prototype, excluded from analysis
firestore.rules, storage.rules, firestore.indexes.json, firebase.json, .firebaserc
```

Codebase size: 108 Dart files (about 21,800 lines) in `lib/`, and 13 TypeScript modules in `functions/src/`.

**CONFIDENTIAL**
=======
# office-app-
this is for test perpose 
>>>>>>> aaec707538c70f7cf2b4f118e314a95b1412da28
