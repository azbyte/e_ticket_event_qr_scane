-- Dua mekanisme pembatasan paket langganan:
--   1. DURATION    : masa aktif dihitung dari duration_value + duration_unit.
--   2. EVENT_QUOTA : jumlah event yang boleh dibuat (events_quota), tanpa batas waktu.
--
-- Keputusan migrasi data (berdasarkan konfigurasi aktual sebelum perubahan):
--   * Semua paket lama memakai mekanisme DURATION karena `ends_at` langganan
--     selama ini dihitung dari `duration_value`/`duration_unit`, sedangkan
--     `max_active_events` tidak pernah dipakai untuk validasi apa pun. Karena
--     itu default kolom adalah 'DURATION' dan `events_quota` dibiarkan NULL
--     sehingga perilaku paket lama tidak berubah.
--   * Paket gratis dipindahkan ke EVENT_QUOTA = 100 sesuai aturan produk yang
--     berlaku (batas pembuatan 100 event). Nilai ini bukan nilai baru: batas
--     100 sudah menjadi batas paket gratis pada konfigurasi aplikasi.

ALTER TABLE "plans"
  ADD COLUMN "billing_mode" VARCHAR(16) NOT NULL DEFAULT 'DURATION',
  ADD COLUMN "events_quota" INTEGER;

ALTER TABLE "subscriptions"
  ADD COLUMN "events_used" INTEGER NOT NULL DEFAULT 0;

UPDATE "plans"
SET "billing_mode" = 'EVENT_QUOTA',
    "events_quota" = 100
WHERE "is_free" = true;

-- Paket berbasis kuota tidak memiliki masa aktif: `ends_at` diisi horizon jauh
-- agar tetap memenuhi kolom NOT NULL tanpa membuat paket "kedaluwarsa".
UPDATE "subscriptions" s
SET "ends_at" = s."starts_at" + INTERVAL '100 years'
FROM "plans" pl
WHERE pl."id" = s."plan_id"
  AND pl."billing_mode" = 'EVENT_QUOTA';

-- Pemakaian kuota dihitung ulang dari event yang sudah dibuat Organizer sejak
-- langganan dimulai, agar paket yang dikonversi ke EVENT_QUOTA tidak
-- memberikan kuota baru secara cuma-cuma.
UPDATE "subscriptions" s
SET "events_used" = usage.total
FROM (
  SELECT s2."id" AS subscription_id, COUNT(e."id")::integer AS total
  FROM "subscriptions" s2
  JOIN "events" e
    ON e."created_by" = s2."organizer_id"
   AND e."created_at" >= s2."starts_at"
  WHERE s2."status" = 'ACTIVE'
  GROUP BY s2."id"
) usage
WHERE usage.subscription_id = s."id";

ALTER TABLE "plans"
  ADD CONSTRAINT "plans_billing_mode_check"
    CHECK ("billing_mode" IN ('DURATION', 'EVENT_QUOTA')),
  ADD CONSTRAINT "plans_events_quota_check"
    CHECK (
      ("billing_mode" = 'EVENT_QUOTA' AND "events_quota" IS NOT NULL AND "events_quota" > 0)
      OR ("billing_mode" = 'DURATION' AND "events_quota" IS NULL)
    ),
  ADD CONSTRAINT "plans_free_event_quota_check"
    CHECK (NOT "is_free" OR "billing_mode" <> 'EVENT_QUOTA' OR "events_quota" <= 100);

ALTER TABLE "subscriptions"
  ADD CONSTRAINT "subscriptions_events_used_check"
    CHECK ("events_used" >= 0);
