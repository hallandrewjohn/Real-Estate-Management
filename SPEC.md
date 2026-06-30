# Real Estate Management — Spec

Personal app to manage **Rentals**, the **Primary Residence**, and an **HOA** (board-president view).
Forked from the proven *Vending Machine* dashboard stack.

- **Repo:** `hallandrewjohn/Real-Estate-Management`
- **Hosting:** Railway (project `3dc55fae-9241-4ad1-8764-ef6cc9d50879`), GitHub-connected, Docker deploy
- **Clients:** desktop + mobile (responsive, mobile auto-redirect like the vending app)

## Stack (carried over from Vending Machine)
| Layer | Choice |
|---|---|
| Framework | Next.js 14 (App Router) + React 18 + TypeScript |
| Styling | Tailwind CSS 3 |
| Database | PostgreSQL on Railway |
| Auth | NextAuth v4 + Google OAuth (whitelist + roles) |
| Files | Google Drive (`dim_document` + `drive_file_id`) |
| Rent feed | Monarch Money GraphQL sync (reuses existing token/approach) |
| Reminders | GitHub Actions cron → bearer-token API routes |
| Email | Resend |

## Data model — Kimball dimensional (snake_case)
See `db/schema.sql` for full DDL. Conventions:
- Surrogate keys: `*_key BIGINT GENERATED ALWAYS AS IDENTITY`. Business/natural keys kept alongside.
- Prebuilt `dim_date` (2020–2035), integer `date_key` = `YYYYMMDD`.
- `dim_` = entities (property, tenant, lease, account, vendor, expense_category, document, maintenance_task).
- `fact_` = measurable events:
  - `fact_bank_transaction` — transaction grain, mirrors Monarch (the rent feed source).
  - `fact_rent_charge` — **accumulating snapshot**, one row per lease per billing period; `due_date`/`received_date` fill in over time; drives late/missed alerts.
  - `fact_expense` — transaction grain, links receipt `dim_document` + Schedule E category.
  - `fact_maintenance_event` — one row per completed task; `dim_maintenance_task` holds the recurring definition.
  - `fact_communication` — tenant-comms log.
- Operational (non-dimensional) plumbing: `users`, `cron_run_log`.

### Rent engine logic
1. Monthly cron inserts one `fact_rent_charge` row per active lease (`expected_amount` = `monthly_rent_amount`, `due_date` from `rent_due_day`), status `pending`.
2. Daily Monarch sync upserts deposits into `fact_bank_transaction`, then matches unreconciled credits (amount + account + date window) to open charges → status `received`, sets `received_date`, `matched_transaction_id`.
3. Daily check flags any `pending` charge past `due_date + grace_period_days` as `late` → dashboard alert + Resend email.
4. Manual **"mark received"** override covers Monarch's 1–3 day lag.

## Build phases
- **Phase 0 — Scaffold (this commit):** Next.js app forked from vending stack, auth/db/middleware, schema.sql, static dashboard, Railway deploy. ← *we are here*
- **Phase 1 — Rent tracking:** port Monarch sync → `fact_bank_transaction` (daily), `fact_rent_charge` generation + matching, dashboard late/missed alert banners, manual mark-received.
- **Phase 2 — Expenses + receipts + docs:** Drive uploader + PDF receipt parser → `fact_expense`, Schedule E categorization, year-end tax export per property.
- **Phase 3 — Lease lifecycle + comms:** renewal reminders (90/60/30-day), renew-vs-relist flag, `fact_communication`.
- **Phase 4 — Maintenance engine:** recurring tasks (quarterly/annual), mark-done → reschedule, cost logging. Shared across all verticals.
- **Phase 5 — Home + HOA verticals:** reuse Phase 4 engine + doc vault; HOA adds budget/cash-position + reserve-study.
