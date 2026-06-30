# Real Estate Management

Personal app to manage rental properties, a primary residence, and an HOA.
Next.js 14 + PostgreSQL + Google OAuth, deployed on Railway. See [SPEC.md](SPEC.md).

## Local dev
```bash
npm install
cp .env.example .env.local   # fill in values
npm run dev
```

## Database
One-time schema load against Railway Postgres:
```bash
psql "$DATABASE_URL" -f db/schema.sql
```
Schema follows Kimball dimensional modeling (`dim_*` / `fact_*`, snake_case). See [db/schema.sql](db/schema.sql).

## Deploy
GitHub-connected Railway service (Docker). Push to `main` → Railway builds & deploys.
Set the env vars from `.env.example` in Railway.

## Phases
- **0** Scaffold (auth, db, schema, dashboard) ← current
- **1** Rent tracking (Monarch feed → `fact_bank_transaction`, `fact_rent_charge`, late alerts)
- **2** Expenses + receipts + document vault
- **3** Lease lifecycle + tenant comms
- **4** Maintenance/reminder engine
- **5** Residence + HOA verticals
