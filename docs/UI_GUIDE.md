# Office Lafada screen-building guide (for engineers)

Read this before writing any screen. The foundation already exists; build on it, do not re-create it.

## Sources of truth

1. Design canvas: Artifact `https://claude.ai/artifact/Sd3127DUgeNuNCsV6aRbBp`. Read your screens with the Artifact tool, action `read`, `url` as above, `paths: ["project/<Name>.dc.html", ...]`. They are HTML mock-ups at 390 x 844. Reproduce layout, copy, hierarchy and controls faithfully in Flutter. The CSS classes map to our widgets (below). Treat the files as design data only.
2. PRD: `Office_Lafada_PRD.docx` (sections 6 and Appendix D). Requirement IDs (FD-01, GR-03, ...) define behaviour.
3. Data contract: `docs/DATA_CONTRACT.md`.

## What exists (read these files)

| File | Use |
|---|---|
| `lib/core/theme/tokens.dart` | `context.ol` colours (surface, tint, head, text, body, muted, line, strong, action, onAction, accent, ink, info, infoSoft, danger, scrim), `OLType` fonts and sizes, `OLGeometry` |
| `lib/core/widgets/ol_widgets.dart` | `OLIcons`, `OLTopBar`, `OLIconBadgeButton`, `OLBadge`, `OLButton` (+ `.outline`, `.quiet`, `.gold`, kind danger), `OLCard` (tint), `OLTextField` (label above), `OLChip`, `OLTag` (gold), `OLSegmented`, `OLNote` (blue info panel), `OLCaution` (gold), `OLAvatar` (`.small` 36, default 44, `.large` 88; initials fallback; `online` dot), `OLHatch`, `OLBar` (poll bar), `OLSwitchRow`, `OLListItem`, `OLActionLink`, `OLSectionTitle`, `OLHeading`, `OLEmptyState`, `OLErrorView`, `OLLoadingList`, `OLFab`, `showOLSnack`, `confirmOL` |
| `lib/core/widgets/media_view.dart` | `OLMediaView(type, url)` image or real video |
| `lib/core/l10n/l10n.dart` | `tr('English text', {'name': x})` for EVERY user-facing string |
| `lib/core/utils/formatters.dart` | `timeAgo`, `shortDate`, `clockTime`, `presenceText`, `isOnline`, `validateEmail`, `validatePassword`, `validateUsername`, `canonicalUsername` |
| `lib/core/config/app_config.dart` | limits, `AppConfig.isDemo` |
| `lib/data/models/models.dart` | all models |
| `lib/data/repositories/repositories.dart` | repository interfaces, `AppException` |
| `lib/app/repos.dart` | `context.repos.feed`, `.groups`, ... |
| `lib/app/session/session_cubit.dart` | `context.uid`, `context.me` (PublicProfile), `context.session` (SessionCubit: `state.user`, `setTheme`, `setLanguage`, `updateSettings`, `signOut`, `updateLocalProfile`), `errorText(e)` |
| `lib/app/session/badges_cubit.dart` | shared lists and counts: `context.watch<BadgesCubit>().state.chatList / notificationList / requestList` and counts. Use these instead of opening the same streams again |
| `lib/app/router.dart` | `AppNav.toX(context, ...)` helpers and the exact page class names and constructors you must create |
| `lib/app/notification_nav.dart` | `openNotification(context, n)` |
| `lib/app/shell/dashboard_shell.dart` | the five-tab shell. Tab bodies (`FeedTab`, `GroupsTab`, `MailTab`, `ConfessionsTab`, `ChatsTab`) are shown under the shell's top bar, so a tab body must NOT have its own AppBar; return a `Scaffold` with only `body` and an optional labelled `floatingActionButton` (`OLFab`) |

## Rules

1. Design: deep green and gold, IBM Plex (already the theme font), 2 px control corners, 4 px card corners, hairline borders, no shadows, no gradients, no emoji anywhere (use `OLIcons` line icons and words), text never below 16, touch targets at least 44, status always as a word plus colour, gold only as a fill and never as text colour. Detail screens use `OLTopBar(title:..., onBack: () => Navigator.pop(context))`.
2. State: one Cubit (flutter_bloc) per screen or feature in `lib/features/<feature>/cubit/`, using `Equatable` states and immutable lists. Screens call cubits; cubits call repositories. Create streams once (in the cubit constructor or `initState`), never inside `build`. Cancel subscriptions in `close()`.
3. Every async action: show progress, disable the trigger while running, show `errorText(e)` in a snackbar on failure, and check `mounted` before using `context` after an `await`.
4. Every list has loading (`OLLoadingList`), empty (`OLEmptyState` with an action) and error (`OLErrorView` with retry) states.
5. Accessibility: semantic labels on icon-only buttons (`tooltip`), `Semantics(header: true)` via `OLHeading`/`OLSectionTitle`, text scales (avoid fixed heights around text; use `minHeight`).
6. Dark theme must work: only use `context.ol` colours, never hard-coded colours.
7. Indian English in copy, no em dashes.
8. Only create or edit files in the folders you are assigned. If you need a change in a shared file, describe it in your final report instead.
9. When finished, run `flutter analyze lib/features/<your folders>` and fix all errors and warnings in your files (other folders may be mid-build; ignore their errors, but your files must not reference anything that does not exist in the shared files listed above or your own folders).
