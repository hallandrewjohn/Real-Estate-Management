-- Real Estate Management — PostgreSQL schema (Kimball dimensional model, snake_case)
-- Run once against the Railway Postgres database:
--   psql "$DATABASE_URL" -f db/schema.sql
-- Idempotent: safe to re-run (uses IF NOT EXISTS / ON CONFLICT).

-- =====================================================================
--  OPERATIONAL PLUMBING (non-dimensional)
-- =====================================================================

CREATE TABLE IF NOT EXISTS users (
  id           BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
  email        TEXT UNIQUE NOT NULL,
  name         TEXT,
  role         TEXT NOT NULL DEFAULT 'user',          -- 'admin' | 'user'
  avatar_url   TEXT,
  last_login   TIMESTAMPTZ,
  created_at   TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

CREATE TABLE IF NOT EXISTS cron_run_log (
  id         BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
  job_name   TEXT NOT NULL,
  run_at     TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  status     TEXT,                                    -- 'success' | 'error'
  detail     JSONB
);

-- =====================================================================
--  DIMENSIONS
-- =====================================================================

-- Standard date dimension (populated below for 2020-2035).
CREATE TABLE IF NOT EXISTS dim_date (
  date_key      INT  PRIMARY KEY,                     -- YYYYMMDD
  full_date     DATE NOT NULL UNIQUE,
  day_of_month  SMALLINT NOT NULL,
  month_number  SMALLINT NOT NULL,
  month_name    TEXT NOT NULL,
  quarter       SMALLINT NOT NULL,
  year_number   SMALLINT NOT NULL,
  day_of_week   SMALLINT NOT NULL,                    -- 0=Sun
  day_name      TEXT NOT NULL,
  is_weekend    BOOLEAN NOT NULL
);

CREATE TABLE IF NOT EXISTS dim_property (
  property_key   BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
  property_code  TEXT UNIQUE NOT NULL,                -- short slug, natural key
  property_kind  TEXT NOT NULL CHECK (property_kind IN ('rental','residence','hoa')),
  display_name   TEXT NOT NULL,
  street_address TEXT,
  city           TEXT,
  state_code     TEXT,
  postal_code    TEXT,
  purchase_date  DATE,
  notes          TEXT,
  is_active      BOOLEAN NOT NULL DEFAULT TRUE,
  created_at     TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  updated_at     TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

CREATE TABLE IF NOT EXISTS dim_tenant (
  tenant_key  BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
  full_name   TEXT NOT NULL,
  email       TEXT,
  phone       TEXT,
  notes       TEXT,
  is_active   BOOLEAN NOT NULL DEFAULT TRUE,
  created_at  TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  updated_at  TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

CREATE TABLE IF NOT EXISTS dim_lease (
  lease_key               BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
  lease_code              TEXT UNIQUE,
  property_key            BIGINT NOT NULL REFERENCES dim_property(property_key),
  tenant_key              BIGINT REFERENCES dim_tenant(tenant_key),
  start_date              DATE,
  end_date                DATE,
  monthly_rent_amount     NUMERIC(12,2) NOT NULL DEFAULT 0,
  rent_due_day            SMALLINT NOT NULL DEFAULT 1,   -- day of month rent is due
  grace_period_days       SMALLINT NOT NULL DEFAULT 5,
  security_deposit_amount NUMERIC(12,2),
  lease_status            TEXT NOT NULL DEFAULT 'active'
                            CHECK (lease_status IN ('active','pending','expired','terminated')),
  notes                   TEXT,
  created_at              TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  updated_at              TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

-- Bank/financial accounts as surfaced by Monarch.
CREATE TABLE IF NOT EXISTS dim_account (
  account_key        BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
  monarch_account_id TEXT UNIQUE,
  account_name       TEXT NOT NULL,
  is_active          BOOLEAN NOT NULL DEFAULT TRUE,
  created_at         TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

CREATE TABLE IF NOT EXISTS dim_vendor (
  vendor_key   BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
  vendor_name  TEXT UNIQUE NOT NULL,
  vendor_type  TEXT,                                  -- 'contractor','utility','insurance',...
  contact_info TEXT,
  notes        TEXT,
  created_at   TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

CREATE TABLE IF NOT EXISTS dim_expense_category (
  expense_category_key BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
  category_name        TEXT UNIQUE NOT NULL,
  schedule_e_line      TEXT,                           -- maps to IRS Schedule E line
  is_deductible        BOOLEAN NOT NULL DEFAULT TRUE,
  created_at           TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

CREATE TABLE IF NOT EXISTS dim_document (
  document_key      BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
  drive_file_id     TEXT,
  drive_url         TEXT,
  document_category TEXT NOT NULL,                     -- 'lease','move_in_photo','move_out_photo',
                                                       -- 'receipt','hoa_doc','insurance','other'
  file_name         TEXT,
  mime_type         TEXT,
  property_key      BIGINT REFERENCES dim_property(property_key),
  lease_key         BIGINT REFERENCES dim_lease(lease_key),
  uploaded_by       TEXT,
  uploaded_at       TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

-- Recurring maintenance task definition (the shared reminder engine).
CREATE TABLE IF NOT EXISTS dim_maintenance_task (
  maintenance_task_key BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
  property_key         BIGINT NOT NULL REFERENCES dim_property(property_key),
  task_name            TEXT NOT NULL,
  description          TEXT,
  cadence_label        TEXT,                           -- 'monthly','quarterly','semiannual','annual','once'
  cadence_months       SMALLINT,                       -- interval used to compute next_due_date
  next_due_date        DATE,
  last_completed_date  DATE,
  estimated_cost       NUMERIC(12,2),
  is_active            BOOLEAN NOT NULL DEFAULT TRUE,
  created_at           TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  updated_at           TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

-- =====================================================================
--  FACTS
-- =====================================================================

-- Transaction grain: mirror of Monarch transactions (rent-feed source).
-- Column set intentionally matches the existing vending monarch_transactions
-- table so the proven sync code ports with minimal change.
CREATE TABLE IF NOT EXISTS fact_bank_transaction (
  monarch_transaction_id TEXT PRIMARY KEY,
  transaction_date_key   INT REFERENCES dim_date(date_key),
  full_date              DATE NOT NULL,
  account_key            BIGINT REFERENCES dim_account(account_key),
  amount                 NUMERIC(12,2) NOT NULL,       -- absolute value
  merchant_name          TEXT,
  merchant_id            TEXT,
  category_name          TEXT,
  category_id            TEXT,
  account_name           TEXT,
  account_id             TEXT,
  notes                  TEXT,
  is_pending             BOOLEAN NOT NULL DEFAULT FALSE,
  is_reconciled          BOOLEAN NOT NULL DEFAULT FALSE, -- matched to a rent charge / expense?
  created_at             TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  updated_at             TIMESTAMPTZ NOT NULL DEFAULT NOW()
);
CREATE INDEX IF NOT EXISTS ix_fact_bank_txn_date    ON fact_bank_transaction(full_date);
CREATE INDEX IF NOT EXISTS ix_fact_bank_txn_recon   ON fact_bank_transaction(is_reconciled);

-- Accumulating snapshot: one row per lease per billing period.
CREATE TABLE IF NOT EXISTS fact_rent_charge (
  rent_charge_key        BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
  lease_key              BIGINT NOT NULL REFERENCES dim_lease(lease_key),
  property_key           BIGINT NOT NULL REFERENCES dim_property(property_key),
  tenant_key             BIGINT REFERENCES dim_tenant(tenant_key),
  billing_period         CHAR(7) NOT NULL,             -- 'YYYY-MM'
  due_date_key           INT REFERENCES dim_date(date_key),
  due_date               DATE NOT NULL,
  expected_amount        NUMERIC(12,2) NOT NULL,
  received_amount        NUMERIC(12,2) NOT NULL DEFAULT 0,
  received_date_key      INT REFERENCES dim_date(date_key),
  received_date          DATE,
  payment_status         TEXT NOT NULL DEFAULT 'pending'
                           CHECK (payment_status IN ('pending','received','partial','late','waived')),
  payment_source         TEXT CHECK (payment_source IN ('monarch','manual','email')),
  matched_transaction_id TEXT REFERENCES fact_bank_transaction(monarch_transaction_id),
  notes                  TEXT,
  created_at             TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  updated_at             TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  UNIQUE (lease_key, billing_period)
);
CREATE INDEX IF NOT EXISTS ix_fact_rent_status ON fact_rent_charge(payment_status);
CREATE INDEX IF NOT EXISTS ix_fact_rent_due    ON fact_rent_charge(due_date);

-- Transaction grain: expenses (with receipt + Schedule E category).
CREATE TABLE IF NOT EXISTS fact_expense (
  expense_key            BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
  transaction_date_key   INT REFERENCES dim_date(date_key),
  full_date              DATE NOT NULL,
  property_key           BIGINT NOT NULL REFERENCES dim_property(property_key),
  vendor_key             BIGINT REFERENCES dim_vendor(vendor_key),
  expense_category_key   BIGINT REFERENCES dim_expense_category(expense_category_key),
  amount                 NUMERIC(12,2) NOT NULL,
  description            TEXT,
  document_key           BIGINT REFERENCES dim_document(document_key),   -- receipt
  matched_transaction_id TEXT REFERENCES fact_bank_transaction(monarch_transaction_id),
  payment_source         TEXT,
  created_at             TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  updated_at             TIMESTAMPTZ NOT NULL DEFAULT NOW()
);
CREATE INDEX IF NOT EXISTS ix_fact_expense_property ON fact_expense(property_key);
CREATE INDEX IF NOT EXISTS ix_fact_expense_date     ON fact_expense(full_date);

-- One row per completed maintenance occurrence.
CREATE TABLE IF NOT EXISTS fact_maintenance_event (
  maintenance_event_key BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
  maintenance_task_key  BIGINT REFERENCES dim_maintenance_task(maintenance_task_key),
  property_key          BIGINT NOT NULL REFERENCES dim_property(property_key),
  completed_date_key    INT REFERENCES dim_date(date_key),
  completed_date        DATE NOT NULL,
  actual_cost           NUMERIC(12,2),
  vendor_key            BIGINT REFERENCES dim_vendor(vendor_key),
  document_key          BIGINT REFERENCES dim_document(document_key),
  notes                 TEXT,
  created_at            TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

-- Tenant communications log.
CREATE TABLE IF NOT EXISTS fact_communication (
  communication_key      BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
  lease_key              BIGINT REFERENCES dim_lease(lease_key),
  property_key           BIGINT NOT NULL REFERENCES dim_property(property_key),
  tenant_key             BIGINT REFERENCES dim_tenant(tenant_key),
  communication_date_key INT REFERENCES dim_date(date_key),
  communication_date     TIMESTAMPTZ NOT NULL,
  channel                TEXT,                          -- 'email','phone','text','in_person'
  subject                TEXT,
  body                   TEXT,
  document_key           BIGINT REFERENCES dim_document(document_key),
  created_at             TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

-- =====================================================================
--  POPULATE dim_date (2020-01-01 .. 2035-12-31)
-- =====================================================================
INSERT INTO dim_date (date_key, full_date, day_of_month, month_number, month_name,
                      quarter, year_number, day_of_week, day_name, is_weekend)
SELECT
  TO_CHAR(d, 'YYYYMMDD')::INT,
  d::DATE,
  EXTRACT(DAY     FROM d)::SMALLINT,
  EXTRACT(MONTH   FROM d)::SMALLINT,
  TRIM(TO_CHAR(d, 'Month')),
  EXTRACT(QUARTER FROM d)::SMALLINT,
  EXTRACT(YEAR    FROM d)::SMALLINT,
  EXTRACT(DOW     FROM d)::SMALLINT,
  TRIM(TO_CHAR(d, 'Day')),
  EXTRACT(DOW FROM d) IN (0, 6)
FROM generate_series('2020-01-01'::DATE, '2035-12-31'::DATE, INTERVAL '1 day') AS d
ON CONFLICT (date_key) DO NOTHING;
