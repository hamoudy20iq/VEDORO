# VEDORO Phase 4 — Push and multi-device rollout

## Implemented in the repository
- \`device_push_tokens\` table, owner-scoped row-level security, and authenticated token upsert/removal RPCs.
- \`send-push\` Supabase Edge Function for Firebase Cloud Messaging HTTP v1 delivery to every registered installation.
- Admin review queues and a server-authorized verification approval RPC are included in the Phase 4 migration.

## Required one-time Firebase setup
1. Create/select a Firebase project and add the Android application using the exact application ID from \`android/app/build.gradle.kts\`.
2. Download \`google-services.json\` and add it to \`android/app/google-services.json\`. Never commit service-account private keys.
3. Configure FlutterFire and add the generated Firebase options and Google Services Gradle plugin. The app currently has no Firebase configuration, so push-token acquisition cannot be enabled or tested yet.
4. Store the Firebase service-account JSON as Supabase Edge Function secret \`FCM_SERVICE_ACCOUNT\`.
5. Set a long random \`VEDORO_PUSH_WEBHOOK_SECRET\` secret and deploy \`supabase/functions/send-push\`.
6. Configure a Supabase Database Webhook on INSERT to \`public.notifications\`, targeting \`send-push\`, with header \`x-vedoro-push-secret\` set to the same secret. Payload must include the inserted row as \`record\`.
7. Apply all SQL migrations in \`supabase/migrations\`.

## Admin bootstrap
Admin membership is never self-assignable from the app. A trusted project owner must add the intended operator UUID to \`public.app_admins\` using the Supabase SQL editor. Admin review actions are checked again on the server.

## Multi-device acceptance checklist
Run on at least two physical Android devices signed into separate test accounts:
- Each installation registers a separate \`user_devices\` row and updates last activity.
- In-app notifications arrive on active sessions; push arrives while each app is backgrounded.
- Tapping a push opens VEDORO and the matching notification.
- Signing out removes or invalidates that installation's push token; signing in registers it again.
- Verification is rejected below 100,000 followers, enters the queue at or above the threshold, and only an admin can approve/reject it.
- A normal account cannot open admin queues or call admin review RPCs.
- Post and account reports appear in their respective queues and can be marked reviewed.
- Blocking, restricting, and reporting work across both devices without exposing private content.

Physical-device and push delivery tests remain pending until Firebase credentials, deployed Supabase migrations/functions, and two test devices are available.
