# Phase 2 setup — cloud sync (Supabase + PowerSync)

Khata works fully offline with no configuration. This guide turns on cloud
backup, multi-device sync, phone-OTP sign-in, and cloud attachments.

```
Flutter app ── PowerSync SDK ── PowerSync service ── Postgres (Supabase)
     │                              │                    ▲
     │                              └── sync rules ──────┘
     └── supabase_flutter ── Auth (phone OTP) ── Send SMS hook ── MSG91
                          └─ Storage bucket `attachments`
```

Everything in this repo is already written; these are the account-side steps.

---

## 0. Prerequisites

- Supabase CLI (`npm i -g supabase` or `brew install supabase/tap/supabase`)
- A Supabase project (free tier is fine to start)
- A PowerSync Cloud instance, or self-hosted PowerSync
- MSG91 account with DLT-approved OTP template (India)

---

## 1. Push the database schema

```bash
supabase link --project-ref <your-project-ref>
supabase db push
```

`supabase/migrations/20260101000000_init.sql` creates:

- `contacts`, `ledger_transactions`, `payments`, `attachments`, `reminder_logs`
  (UUID PKs, `user_id`, timestamps, soft-delete `deleted_at`)
- Row Level Security with owner-only policies on all five tables
- `replica identity full` on each table (required for PowerSync replication)
- publication `powersync` containing the five tables
- private storage bucket `attachments` with per-user path policies

There is intentionally **no `profiles` table** in Postgres: the local profile
(name, phone, currency) is a device-local PowerSync table and is never synced.

Verify logical replication is enabled (Supabase enables `wal_level=logical` by
default; self-hosted Postgres needs `wal_level = logical` in `postgresql.conf`):

```sql
show wal_level;            -- must be 'logical'
select * from pg_publication_tables where pubname = 'powersync';
```

---

## 2. Configure phone auth

Dashboard → **Authentication → Providers → Phone**:

- Enable the Phone provider.
- SMS provider: choose **Send SMS Hook** (not a built-in provider).

### Send SMS hook (MSG91)

```bash
supabase functions deploy send-sms-hook --no-verify-jwt
supabase secrets set \
  SEND_SMS_HOOK_SECRET='v1,whsec_<base64-secret>' \
  MSG91_AUTHKEY='<msg91-auth-key>' \
  MSG91_TEMPLATE_ID='<dlt-approved-otp-template-id>'
```

Then Dashboard → **Authentication → Hooks → Send SMS**:

- Type: **HTTPS**
- URL: `https://<project-ref>.supabase.co/functions/v1/send-sms-hook`
- Secret: the same `v1,whsec_...` value (generate with
  `openssl rand -base64 32`, then prefix `v1,whsec_`)

The function verifies the Standard Webhooks signature, strips the leading `+`
from the phone number, and POSTs to `https://control.msg91.com/api/v5/otp` with
`{template_id, mobile, otp}` and the `authkey` header. It returns `{ok:true}`
only after MSG91 accepts the send.

> India note: MSG91 requires a DLT-registered OTP template and a registered
> sender ID. Without an approved template, OTP delivery fails even though the
> hook succeeds.

---

## 3. Create the PowerSync instance

1. Create an instance in PowerSync Cloud and choose **Supabase** as the source.
2. Supply the Postgres connection string (Dashboard → Project Settings →
   Database → Connection string; use the **direct/session** connection, not the
   transaction pooler, so replication works).
3. Deploy the sync rules:

```bash
# With the PowerSync CLI
powersync deploy -f powersync/sync-rules.yaml --instance <instance-id>
```

`powersync/sync-rules.yaml`:

```yaml
config:
  edition: 3
streams:
  user_data:
    auto_subscribe: true
    queries:
      - SELECT * FROM contacts WHERE user_id = auth.user_id()
      - SELECT * FROM ledger_transactions WHERE user_id = auth.user_id()
      - SELECT * FROM payments WHERE user_id = auth.user_id()
      - SELECT * FROM attachments WHERE user_id = auth.user_id()
      - SELECT * FROM reminder_logs WHERE user_id = auth.user_id()
```

4. Copy the instance URL (`https://<instance>.powersync.journeyapps.com`).

PowerSync validates the JWT from `supabase_flutter` against your project's JWKS
automatically when the instance is created from the Supabase integration.

---

## 4. Build the app with credentials

Pass the three values with `--dart-define`. Without them the app runs in
local-only mode (`AppConfig.cloudEnabled == false`): no sign-in, no sync, no
cloud uploads.

```bash
flutter run \
  --dart-define=SUPABASE_URL=https://<project-ref>.supabase.co \
  --dart-define=SUPABASE_PUBLISHABLE_KEY=<anon-or-publishable-key> \
  --dart-define=POWERSYNC_URL=https://<instance>.powersync.journeyapps.com
```

Release build:

```bash
flutter build apk --release \
  --dart-define=SUPABASE_URL=... \
  --dart-define=SUPABASE_PUBLISHABLE_KEY=... \
  --dart-define=POWERSYNC_URL=...
```

Keep the values in a local, uncommitted script (e.g. `tool/run.sh`) or your CI
secret store. Never commit the service-role key — only the anon/publishable key
is used in the app.

---

## 5. First-run behaviour

| Situation | What happens |
| --- | --- |
| No `--dart-define` | Local-only. Settings shows "Cloud sync unavailable". |
| Signed out | Full local use; new rows have `user_id = NULL`. |
| Sign in (Settings → Sign in to sync) | `claimLocalRows(userId)` assigns existing local rows to the account, then sync starts. |
| Second device, same phone | Signs in, downloads the account's data. |
| Sign out | `disconnectAndClear()` wipes the local replica; unsynced edits are lost (confirmed by a dialog). |

Attachments are saved locally first, then uploaded to
`attachments/<userId>/<attachmentId><ext>`; `remote_path` is stored on the row.
Opening an attachment on another device downloads it on demand.

---

## 6. Verification checklist

1. `flutter analyze` → no issues; `flutter test` → 15 passing.
2. Sign in with a test phone number; confirm the OTP arrives via MSG91.
3. Add a contact and a transaction; watch Settings sync status reach "Synced".
4. Check Supabase Table Editor: rows exist with the correct `user_id`.
5. Install on a second device, sign in with the same number, confirm data appears.
6. Turn on airplane mode, add an entry, turn it off → entry uploads.
7. Attach a photo, open it on the second device → it downloads.

---

## 7. Troubleshooting

- **`wal_level` not logical** → replication never starts; fix Postgres config.
- **PowerSync "unauthorized"** → JWT audience/issuer mismatch; recreate the
  instance from the Supabase integration or set the correct JWKS.
- **OTP hook 401** → the hook secret in the dashboard and the function secret
  differ; regenerate both.
- **OTP 502** → MSG91 rejected the send: check `authkey`, DLT template ID,
  sender ID, and that the number is in E.164 without `+` after stripping.
- **Attachments 403** → storage policy expects the first path segment to equal
  `auth.uid()`; confirm the upload path is `<userId>/...`.
- **Duplicate/blank data after sign-in** → rows created before sign-in must have
  `user_id` claimed; `claimLocalRows` runs before `connect()` on every new
  session.
