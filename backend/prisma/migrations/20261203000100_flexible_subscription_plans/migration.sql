ALTER TABLE "plans"
  ADD COLUMN "price" DECIMAL(14,2),
  ADD COLUMN "duration_value" INTEGER NOT NULL DEFAULT 1,
  ADD COLUMN "duration_unit" VARCHAR(8) NOT NULL DEFAULT 'MONTH';

UPDATE "plans"
SET "price" = CASE
  WHEN "is_free" THEN 0
  ELSE COALESCE("price_monthly", "price_yearly", 0)
END,
"duration_unit" = CASE
  WHEN "price_monthly" IS NULL AND "price_yearly" IS NOT NULL THEN 'YEAR'
  ELSE 'MONTH'
END;

UPDATE "plans"
SET "max_tickets_per_event" = 100
WHERE "max_tickets_per_event" IS NULL
   OR ("is_free" AND "max_tickets_per_event" > 100);

ALTER TABLE "plans"
  ALTER COLUMN "price" SET NOT NULL,
  ALTER COLUMN "price" SET DEFAULT 0,
  ALTER COLUMN "max_tickets_per_event" SET DEFAULT 100,
  ALTER COLUMN "max_tickets_per_event" SET NOT NULL,
  ADD CONSTRAINT "plans_price_nonnegative_check" CHECK ("price" >= 0),
  ADD CONSTRAINT "plans_duration_value_positive_check" CHECK ("duration_value" > 0),
  ADD CONSTRAINT "plans_duration_unit_check"
    CHECK ("duration_unit" IN ('DAY', 'WEEK', 'MONTH', 'YEAR')),
  ADD CONSTRAINT "plans_free_ticket_limit_check"
    CHECK (NOT "is_free" OR COALESCE("max_tickets_per_event", 100) <= 100);
