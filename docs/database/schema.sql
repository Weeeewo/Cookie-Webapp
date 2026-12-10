-- GENERATED FILE. Do not edit by hand.
-- Part 1 = dbml2sql output of schema.dbml; Part 2 = schema-behavior.sql.
-- Rebuild: (npx @dbml/cli dbml2sql schema.dbml --postgres; cat schema-behavior.sql) > schema.sql

CREATE TYPE "product_status" AS ENUM (
  'draft',
  'active',
  'archived'
);

CREATE TYPE "batch_status" AS ENUM (
  'draft',
  'scheduled',
  'open',
  'closed',
  'in_production',
  'fulfilling',
  'archived',
  'cancelled'
);

CREATE TYPE "order_status" AS ENUM (
  'pending_payment',
  'paid',
  'confirmed',
  'in_production',
  'ready',
  'out_for_delivery',
  'completed',
  'cancelled',
  'refunded'
);

CREATE TYPE "quota_state" AS ENUM (
  'none',
  'reserved',
  'sold',
  'released'
);

CREATE TYPE "fulfillment_method" AS ENUM (
  'pickup',
  'delivery'
);

CREATE TYPE "order_source" AS ENUM (
  'web',
  'admin'
);

CREATE TYPE "payment_provider" AS ENUM (
  'xendit',
  'midtrans',
  'manual'
);

CREATE TYPE "payment_method" AS ENUM (
  'qris',
  'virtual_account',
  'ewallet',
  'card',
  'bank_transfer',
  'cash',
  'other'
);

CREATE TYPE "payment_kind" AS ENUM (
  'full',
  'deposit',
  'balance'
);

CREATE TYPE "payment_status" AS ENUM (
  'pending',
  'awaiting_verification',
  'succeeded',
  'failed',
  'expired',
  'cancelled'
);

CREATE TYPE "proof_status" AS ENUM (
  'pending_review',
  'approved',
  'rejected'
);

CREATE TYPE "refund_method" AS ENUM (
  'bank_transfer',
  'gateway',
  'cash',
  'other'
);

CREATE TYPE "refund_status" AS ENUM (
  'pending',
  'completed',
  'failed'
);

CREATE TYPE "discount_type" AS ENUM (
  'percent',
  'fixed_amount'
);

CREATE TYPE "review_status" AS ENUM (
  'pending',
  'approved',
  'hidden'
);

CREATE TYPE "notification_channel" AS ENUM (
  'email',
  'whatsapp'
);

CREATE TYPE "notification_status" AS ENUM (
  'queued',
  'sent',
  'delivered',
  'failed',
  'skipped'
);

CREATE TYPE "admin_role" AS ENUM (
  'owner',
  'staff',
  'courier'
);

CREATE TYPE "actor_type" AS ENUM (
  'customer',
  'admin',
  'system',
  'gateway'
);

CREATE TYPE "waitlist_status" AS ENUM (
  'waiting',
  'notified',
  'converted',
  'cancelled'
);

CREATE TYPE "cart_status" AS ENUM (
  'active',
  'converted',
  'abandoned'
);

CREATE TYPE "locale_code" AS ENUM (
  'id',
  'en'
);

CREATE TABLE "categories" (
  "id" uuid PRIMARY KEY DEFAULT (gen_random_uuid()),
  "name" varchar(80) NOT NULL,
  "name_en" varchar(80),
  "slug" varchar(100) UNIQUE NOT NULL,
  "description" text,
  "description_en" text,
  "sort_order" int NOT NULL DEFAULT 0,
  "is_active" boolean NOT NULL DEFAULT true,
  "created_at" timestamptz NOT NULL DEFAULT (now()),
  "updated_at" timestamptz NOT NULL DEFAULT (now()),
  "deleted_at" timestamptz
);

CREATE TABLE "products" (
  "id" uuid PRIMARY KEY DEFAULT (gen_random_uuid()),
  "category_id" uuid,
  "name" varchar(120) NOT NULL,
  "name_en" varchar(120),
  "slug" varchar(140) UNIQUE NOT NULL,
  "description" text,
  "description_en" text,
  "ingredients" text,
  "allergens" text[] NOT NULL DEFAULT ('{}'),
  "is_seasonal" boolean NOT NULL DEFAULT false,
  "status" product_status NOT NULL DEFAULT 'draft',
  "sort_order" int NOT NULL DEFAULT 0,
  "created_at" timestamptz NOT NULL DEFAULT (now()),
  "updated_at" timestamptz NOT NULL DEFAULT (now()),
  "deleted_at" timestamptz
);

CREATE TABLE "product_variants" (
  "id" uuid PRIMARY KEY DEFAULT (gen_random_uuid()),
  "product_id" uuid NOT NULL,
  "name" varchar(80) NOT NULL DEFAULT 'Standard',
  "name_en" varchar(80),
  "sku" varchar(40) UNIQUE,
  "price" bigint NOT NULL CHECK (price >= 0),
  "units_per_item" int NOT NULL CHECK (units_per_item > 0) DEFAULT 1,
  "is_default" boolean NOT NULL DEFAULT true,
  "is_active" boolean NOT NULL DEFAULT true,
  "sort_order" int NOT NULL DEFAULT 0,
  "created_at" timestamptz NOT NULL DEFAULT (now()),
  "updated_at" timestamptz NOT NULL DEFAULT (now()),
  "deleted_at" timestamptz
);

CREATE TABLE "product_images" (
  "id" uuid PRIMARY KEY DEFAULT (gen_random_uuid()),
  "product_id" uuid NOT NULL,
  "storage_key" text NOT NULL,
  "url" text NOT NULL,
  "alt_text" varchar(200),
  "alt_text_en" varchar(200),
  "width" int,
  "height" int,
  "is_primary" boolean NOT NULL DEFAULT false,
  "sort_order" int NOT NULL DEFAULT 0,
  "created_at" timestamptz NOT NULL DEFAULT (now()),
  "updated_at" timestamptz NOT NULL DEFAULT (now())
);

CREATE TABLE "preorder_batches" (
  "id" uuid PRIMARY KEY DEFAULT (gen_random_uuid()),
  "name" varchar(120) NOT NULL,
  "name_en" varchar(120),
  "slug" varchar(140) UNIQUE NOT NULL,
  "description" text,
  "description_en" text,
  "status" batch_status NOT NULL DEFAULT 'draft',
  "opens_at" timestamptz NOT NULL,
  "closes_at" timestamptz NOT NULL,
  "payment_window_minutes" int CHECK (payment_window_minutes > 0),
  "min_order_amount" bigint CHECK (min_order_amount >= 0),
  "created_by" uuid,
  "created_at" timestamptz NOT NULL DEFAULT (now()),
  "updated_at" timestamptz NOT NULL DEFAULT (now()),
  "deleted_at" timestamptz,
  CONSTRAINT "chk_batch_window" CHECK (closes_at > opens_at)
);

CREATE TABLE "fulfillment_dates" (
  "id" uuid PRIMARY KEY DEFAULT (gen_random_uuid()),
  "batch_id" uuid NOT NULL,
  "fulfill_date" date NOT NULL,
  "capacity_units" int NOT NULL CHECK (capacity_units > 0),
  "reserved_units" int NOT NULL DEFAULT 0,
  "sold_units" int NOT NULL DEFAULT 0,
  "order_cutoff_at" timestamptz,
  "pickup_note" text,
  "is_active" boolean NOT NULL DEFAULT true,
  "created_at" timestamptz NOT NULL DEFAULT (now()),
  "updated_at" timestamptz NOT NULL DEFAULT (now()),
  CONSTRAINT "chk_fd_nonneg" CHECK (reserved_units >= 0 AND sold_units >= 0),
  CONSTRAINT "chk_fd_no_oversell" CHECK (reserved_units + sold_units <= capacity_units)
);

CREATE TABLE "fulfillment_slots" (
  "id" uuid PRIMARY KEY DEFAULT (gen_random_uuid()),
  "fulfillment_date_id" uuid NOT NULL,
  "method" fulfillment_method NOT NULL DEFAULT 'pickup',
  "starts_at" time NOT NULL,
  "ends_at" time NOT NULL,
  "max_orders" int CHECK (max_orders > 0),
  "is_active" boolean NOT NULL DEFAULT true,
  "sort_order" int NOT NULL DEFAULT 0,
  "created_at" timestamptz NOT NULL DEFAULT (now()),
  "updated_at" timestamptz NOT NULL DEFAULT (now()),
  CONSTRAINT "chk_slot_times" CHECK (ends_at > starts_at)
);

CREATE TABLE "batch_products" (
  "id" uuid PRIMARY KEY DEFAULT (gen_random_uuid()),
  "batch_id" uuid NOT NULL,
  "product_variant_id" uuid NOT NULL,
  "price_override" bigint CHECK (price_override >= 0),
  "quota_qty" int CHECK (quota_qty > 0),
  "reserved_qty" int NOT NULL DEFAULT 0,
  "sold_qty" int NOT NULL DEFAULT 0,
  "is_available" boolean NOT NULL DEFAULT true,
  "sort_order" int NOT NULL DEFAULT 0,
  "created_at" timestamptz NOT NULL DEFAULT (now()),
  "updated_at" timestamptz NOT NULL DEFAULT (now()),
  CONSTRAINT "chk_bp_nonneg" CHECK (reserved_qty >= 0 AND sold_qty >= 0),
  CONSTRAINT "chk_bp_no_oversell" CHECK (quota_qty IS NULL OR reserved_qty + sold_qty <= quota_qty)
);

CREATE TABLE "waitlist_entries" (
  "id" uuid PRIMARY KEY DEFAULT (gen_random_uuid()),
  "batch_id" uuid NOT NULL,
  "fulfillment_date_id" uuid,
  "product_variant_id" uuid,
  "customer_id" uuid,
  "name" varchar(120) NOT NULL,
  "phone" varchar(20),
  "email" varchar(254),
  "quantity_wanted" int NOT NULL CHECK (quantity_wanted > 0) DEFAULT 1,
  "status" waitlist_status NOT NULL DEFAULT 'waiting',
  "notified_at" timestamptz,
  "created_at" timestamptz NOT NULL DEFAULT (now()),
  "updated_at" timestamptz NOT NULL DEFAULT (now()),
  CONSTRAINT "chk_wl_contact" CHECK (phone IS NOT NULL OR email IS NOT NULL)
);

CREATE TABLE "customers" (
  "id" uuid PRIMARY KEY DEFAULT (gen_random_uuid()),
  "full_name" varchar(120) NOT NULL,
  "email" varchar(254) UNIQUE,
  "phone" varchar(20) UNIQUE,
  "preferred_locale" locale_code NOT NULL DEFAULT 'id',
  "whatsapp_opt_in" boolean NOT NULL DEFAULT false,
  "marketing_opt_in" boolean NOT NULL DEFAULT false,
  "email_verified_at" timestamptz,
  "admin_note" text,
  "created_at" timestamptz NOT NULL DEFAULT (now()),
  "updated_at" timestamptz NOT NULL DEFAULT (now()),
  "deleted_at" timestamptz,
  CONSTRAINT "chk_customer_contact" CHECK (email IS NOT NULL OR phone IS NOT NULL),
  CONSTRAINT "chk_customer_email_lower" CHECK (email IS NULL OR email = lower(email))
);

CREATE TABLE "addresses" (
  "id" uuid PRIMARY KEY DEFAULT (gen_random_uuid()),
  "customer_id" uuid NOT NULL,
  "label" varchar(40),
  "recipient_name" varchar(120) NOT NULL,
  "recipient_phone" varchar(20) NOT NULL,
  "street_line" text NOT NULL,
  "district" varchar(80),
  "city" varchar(80) NOT NULL,
  "province" varchar(80),
  "postal_code" varchar(10),
  "latitude" numeric(9,6),
  "longitude" numeric(9,6),
  "delivery_zone_id" uuid,
  "notes" text,
  "is_default" boolean NOT NULL DEFAULT false,
  "created_at" timestamptz NOT NULL DEFAULT (now()),
  "updated_at" timestamptz NOT NULL DEFAULT (now()),
  "deleted_at" timestamptz
);

CREATE TABLE "delivery_zones" (
  "id" uuid PRIMARY KEY DEFAULT (gen_random_uuid()),
  "name" varchar(80) NOT NULL,
  "description" text,
  "postal_codes" text[] NOT NULL DEFAULT ('{}'),
  "fee" bigint NOT NULL CHECK (fee >= 0),
  "min_order_amount" bigint NOT NULL CHECK (min_order_amount >= 0) DEFAULT 0,
  "is_active" boolean NOT NULL DEFAULT true,
  "sort_order" int NOT NULL DEFAULT 0,
  "created_at" timestamptz NOT NULL DEFAULT (now()),
  "updated_at" timestamptz NOT NULL DEFAULT (now()),
  "deleted_at" timestamptz
);

CREATE TABLE "carts" (
  "id" uuid PRIMARY KEY DEFAULT (gen_random_uuid()),
  "session_token" varchar(64) UNIQUE NOT NULL,
  "customer_id" uuid,
  "batch_id" uuid,
  "status" cart_status NOT NULL DEFAULT 'active',
  "converted_order_id" uuid,
  "expires_at" timestamptz NOT NULL,
  "created_at" timestamptz NOT NULL DEFAULT (now()),
  "updated_at" timestamptz NOT NULL DEFAULT (now())
);

CREATE TABLE "cart_items" (
  "id" uuid PRIMARY KEY DEFAULT (gen_random_uuid()),
  "cart_id" uuid NOT NULL,
  "batch_product_id" uuid NOT NULL,
  "quantity" int NOT NULL CHECK (quantity > 0),
  "created_at" timestamptz NOT NULL DEFAULT (now()),
  "updated_at" timestamptz NOT NULL DEFAULT (now())
);

CREATE TABLE "orders" (
  "id" uuid PRIMARY KEY DEFAULT (gen_random_uuid()),
  "order_number" varchar(20) UNIQUE NOT NULL,
  "public_token" varchar(64) UNIQUE NOT NULL,
  "customer_id" uuid NOT NULL,
  "batch_id" uuid NOT NULL,
  "fulfillment_date_id" uuid NOT NULL,
  "fulfillment_slot_id" uuid,
  "fulfillment_method" fulfillment_method NOT NULL DEFAULT 'pickup',
  "status" order_status NOT NULL DEFAULT 'pending_payment',
  "quota_state" quota_state NOT NULL DEFAULT 'none',
  "source" order_source NOT NULL DEFAULT 'web',
  "locale" locale_code NOT NULL DEFAULT 'id',
  "customer_name" varchar(120) NOT NULL,
  "customer_phone" varchar(20),
  "customer_email" varchar(254),
  "address_id" uuid,
  "delivery_zone_id" uuid,
  "delivery_address" jsonb,
  "currency" char(3) NOT NULL DEFAULT 'IDR',
  "subtotal_amount" bigint NOT NULL,
  "discount_amount" bigint NOT NULL DEFAULT 0,
  "delivery_fee" bigint NOT NULL DEFAULT 0,
  "total_amount" bigint NOT NULL,
  "amount_paid" bigint NOT NULL DEFAULT 0,
  "amount_refunded" bigint NOT NULL DEFAULT 0,
  "customer_note" text,
  "gift_message" text,
  "admin_note" text,
  "payment_due_at" timestamptz,
  "paid_at" timestamptz,
  "confirmed_at" timestamptz,
  "ready_at" timestamptz,
  "completed_at" timestamptz,
  "cancelled_at" timestamptz,
  "cancel_reason" text,
  "created_at" timestamptz NOT NULL DEFAULT (now()),
  "updated_at" timestamptz NOT NULL DEFAULT (now()),
  CONSTRAINT "chk_order_amounts_nonneg" CHECK (subtotal_amount >= 0 AND discount_amount >= 0 AND delivery_fee >= 0),
  CONSTRAINT "chk_order_total" CHECK (total_amount = subtotal_amount - discount_amount + delivery_fee),
  CONSTRAINT "chk_order_total_nonneg" CHECK (total_amount >= 0),
  CONSTRAINT "chk_order_paid" CHECK (amount_paid >= 0 AND amount_refunded >= 0 AND amount_refunded <= amount_paid),
  CONSTRAINT "chk_order_contact" CHECK (customer_phone IS NOT NULL OR customer_email IS NOT NULL),
  CONSTRAINT "chk_order_delivery_address" CHECK (fulfillment_method = 'pickup' OR delivery_address IS NOT NULL)
);

CREATE TABLE "order_items" (
  "id" uuid PRIMARY KEY DEFAULT (gen_random_uuid()),
  "order_id" uuid NOT NULL,
  "batch_product_id" uuid NOT NULL,
  "product_id" uuid NOT NULL,
  "product_variant_id" uuid NOT NULL,
  "product_name" varchar(120) NOT NULL,
  "variant_name" varchar(80) NOT NULL,
  "unit_price" bigint NOT NULL CHECK (unit_price >= 0),
  "quantity" int NOT NULL CHECK (quantity > 0),
  "units_per_item" int NOT NULL CHECK (units_per_item > 0),
  "line_total" bigint NOT NULL,
  "created_at" timestamptz NOT NULL DEFAULT (now()),
  "updated_at" timestamptz NOT NULL DEFAULT (now()),
  CONSTRAINT "chk_item_total" CHECK (line_total = unit_price * quantity)
);

CREATE TABLE "order_status_history" (
  "id" uuid PRIMARY KEY DEFAULT (gen_random_uuid()),
  "order_id" uuid NOT NULL,
  "from_status" order_status,
  "to_status" order_status NOT NULL,
  "actor_type" actor_type NOT NULL,
  "actor_admin_id" uuid,
  "note" text,
  "created_at" timestamptz NOT NULL DEFAULT (now()),
  "updated_at" timestamptz NOT NULL DEFAULT (now())
);

CREATE TABLE "payments" (
  "id" uuid PRIMARY KEY DEFAULT (gen_random_uuid()),
  "order_id" uuid NOT NULL,
  "provider" payment_provider NOT NULL,
  "method" payment_method,
  "kind" payment_kind NOT NULL DEFAULT 'full',
  "amount" bigint NOT NULL CHECK (amount > 0),
  "currency" char(3) NOT NULL DEFAULT 'IDR',
  "status" payment_status NOT NULL DEFAULT 'pending',
  "provider_payment_id" varchar(100),
  "checkout_url" text,
  "expires_at" timestamptz,
  "paid_at" timestamptz,
  "failure_reason" text,
  "verified_by" uuid,
  "verified_at" timestamptz,
  "raw_response" jsonb,
  "created_at" timestamptz NOT NULL DEFAULT (now()),
  "updated_at" timestamptz NOT NULL DEFAULT (now())
);

CREATE TABLE "payment_events" (
  "id" uuid PRIMARY KEY DEFAULT (gen_random_uuid()),
  "provider" payment_provider NOT NULL,
  "provider_event_id" varchar(120) NOT NULL,
  "event_type" varchar(80) NOT NULL,
  "payment_id" uuid,
  "signature_valid" boolean NOT NULL,
  "payload" jsonb NOT NULL,
  "processed_at" timestamptz,
  "processing_error" text,
  "created_at" timestamptz NOT NULL DEFAULT (now()),
  "updated_at" timestamptz NOT NULL DEFAULT (now())
);

CREATE TABLE "payment_proofs" (
  "id" uuid PRIMARY KEY DEFAULT (gen_random_uuid()),
  "payment_id" uuid NOT NULL,
  "storage_key" text NOT NULL,
  "mime_type" varchar(50) NOT NULL,
  "file_size_bytes" int NOT NULL CHECK (file_size_bytes > 0 AND file_size_bytes <= 5242880),
  "sender_bank" varchar(60),
  "sender_account_name" varchar(120),
  "transfer_amount" bigint CHECK (transfer_amount > 0),
  "transferred_at" timestamptz,
  "status" proof_status NOT NULL DEFAULT 'pending_review',
  "reviewed_by" uuid,
  "reviewed_at" timestamptz,
  "rejection_reason" text,
  "created_at" timestamptz NOT NULL DEFAULT (now()),
  "updated_at" timestamptz NOT NULL DEFAULT (now())
);

CREATE TABLE "refunds" (
  "id" uuid PRIMARY KEY DEFAULT (gen_random_uuid()),
  "order_id" uuid NOT NULL,
  "payment_id" uuid,
  "amount" bigint NOT NULL CHECK (amount > 0),
  "method" refund_method NOT NULL,
  "status" refund_status NOT NULL DEFAULT 'pending',
  "reason" text NOT NULL,
  "destination_details" text,
  "provider_refund_id" varchar(100),
  "processed_by" uuid,
  "processed_at" timestamptz,
  "created_at" timestamptz NOT NULL DEFAULT (now()),
  "updated_at" timestamptz NOT NULL DEFAULT (now())
);

CREATE TABLE "promo_codes" (
  "id" uuid PRIMARY KEY DEFAULT (gen_random_uuid()),
  "code" varchar(32) UNIQUE NOT NULL,
  "description" text,
  "discount_type" discount_type NOT NULL,
  "discount_value" int NOT NULL,
  "max_discount_amount" bigint,
  "min_subtotal_amount" bigint NOT NULL DEFAULT 0,
  "starts_at" timestamptz,
  "ends_at" timestamptz,
  "usage_limit_total" int CHECK (usage_limit_total > 0),
  "usage_limit_per_customer" int CHECK (usage_limit_per_customer > 0),
  "times_used" int NOT NULL CHECK (times_used >= 0) DEFAULT 0,
  "batch_id" uuid,
  "is_active" boolean NOT NULL DEFAULT true,
  "created_at" timestamptz NOT NULL DEFAULT (now()),
  "updated_at" timestamptz NOT NULL DEFAULT (now()),
  "deleted_at" timestamptz,
  CONSTRAINT "chk_promo_upper" CHECK (code = upper(code)),
  CONSTRAINT "chk_promo_value" CHECK (discount_value > 0 AND (discount_type <> 'percent' OR discount_value <= 100)),
  CONSTRAINT "chk_promo_window" CHECK (ends_at IS NULL OR starts_at IS NULL OR ends_at > starts_at),
  CONSTRAINT "chk_promo_limit" CHECK (usage_limit_total IS NULL OR times_used <= usage_limit_total)
);

CREATE TABLE "promo_redemptions" (
  "id" uuid PRIMARY KEY DEFAULT (gen_random_uuid()),
  "promo_code_id" uuid NOT NULL,
  "order_id" uuid UNIQUE NOT NULL,
  "customer_id" uuid NOT NULL,
  "discount_amount" bigint NOT NULL CHECK (discount_amount > 0),
  "voided_at" timestamptz,
  "created_at" timestamptz NOT NULL DEFAULT (now()),
  "updated_at" timestamptz NOT NULL DEFAULT (now())
);

CREATE TABLE "reviews" (
  "id" uuid PRIMARY KEY DEFAULT (gen_random_uuid()),
  "order_id" uuid NOT NULL,
  "product_id" uuid NOT NULL,
  "customer_id" uuid NOT NULL,
  "rating" smallint NOT NULL CHECK (rating BETWEEN 1 AND 5),
  "comment" text,
  "status" review_status NOT NULL DEFAULT 'pending',
  "admin_reply" text,
  "published_at" timestamptz,
  "created_at" timestamptz NOT NULL DEFAULT (now()),
  "updated_at" timestamptz NOT NULL DEFAULT (now())
);

CREATE TABLE "notifications" (
  "id" uuid PRIMARY KEY DEFAULT (gen_random_uuid()),
  "order_id" uuid,
  "customer_id" uuid,
  "channel" notification_channel NOT NULL,
  "template_key" varchar(60) NOT NULL,
  "locale" locale_code NOT NULL DEFAULT 'id',
  "recipient" varchar(254) NOT NULL,
  "dedupe_key" varchar(120) UNIQUE,
  "status" notification_status NOT NULL DEFAULT 'queued',
  "provider" varchar(40),
  "provider_message_id" varchar(120),
  "payload" jsonb NOT NULL DEFAULT ('{}'),
  "attempts" int NOT NULL DEFAULT 0,
  "send_after" timestamptz NOT NULL DEFAULT (now()),
  "sent_at" timestamptz,
  "error_message" text,
  "created_at" timestamptz NOT NULL DEFAULT (now()),
  "updated_at" timestamptz NOT NULL DEFAULT (now())
);

CREATE TABLE "admin_users" (
  "id" uuid PRIMARY KEY DEFAULT (gen_random_uuid()),
  "email" varchar(254) UNIQUE NOT NULL,
  "full_name" varchar(120) NOT NULL,
  "role" admin_role NOT NULL DEFAULT 'staff',
  "password_hash" text,
  "is_active" boolean NOT NULL DEFAULT true,
  "failed_login_count" int NOT NULL DEFAULT 0,
  "locked_until" timestamptz,
  "last_login_at" timestamptz,
  "created_at" timestamptz NOT NULL DEFAULT (now()),
  "updated_at" timestamptz NOT NULL DEFAULT (now()),
  "deleted_at" timestamptz,
  CONSTRAINT "chk_admin_email_lower" CHECK (email = lower(email))
);

CREATE TABLE "audit_logs" (
  "id" uuid PRIMARY KEY DEFAULT (gen_random_uuid()),
  "admin_user_id" uuid,
  "actor_type" actor_type NOT NULL,
  "action" varchar(80) NOT NULL,
  "entity_type" varchar(60) NOT NULL,
  "entity_id" uuid,
  "before" jsonb,
  "after" jsonb,
  "ip_address" inet,
  "user_agent" text,
  "created_at" timestamptz NOT NULL DEFAULT (now()),
  "updated_at" timestamptz NOT NULL DEFAULT (now())
);

CREATE TABLE "settings" (
  "key" varchar(80) PRIMARY KEY,
  "value" jsonb NOT NULL,
  "description" text,
  "updated_by" uuid,
  "created_at" timestamptz NOT NULL DEFAULT (now()),
  "updated_at" timestamptz NOT NULL DEFAULT (now())
);

CREATE INDEX "ix_products_status_seasonal" ON "products" ("status", "is_seasonal");

CREATE INDEX "ix_products_category" ON "products" ("category_id");

CREATE INDEX "ix_product_variants_product" ON "product_variants" ("product_id");

CREATE INDEX "ix_product_images_product" ON "product_images" ("product_id", "sort_order");

CREATE INDEX "ix_batches_open" ON "preorder_batches" ("status", "opens_at", "closes_at");

CREATE UNIQUE INDEX "uq_fd_batch_date" ON "fulfillment_dates" ("batch_id", "fulfill_date");

CREATE INDEX "ix_fd_date" ON "fulfillment_dates" ("fulfill_date");

CREATE UNIQUE INDEX "uq_slot" ON "fulfillment_slots" ("fulfillment_date_id", "method", "starts_at");

CREATE UNIQUE INDEX "uq_bp_batch_variant" ON "batch_products" ("batch_id", "product_variant_id");

CREATE INDEX "ix_bp_variant" ON "batch_products" ("product_variant_id");

CREATE INDEX "ix_wl_batch_status" ON "waitlist_entries" ("batch_id", "status", "created_at");

CREATE INDEX "ix_addresses_customer" ON "addresses" ("customer_id");

CREATE INDEX "ix_carts_cleanup" ON "carts" ("status", "expires_at");

CREATE UNIQUE INDEX "uq_cart_item" ON "cart_items" ("cart_id", "batch_product_id");

CREATE INDEX "ix_orders_status_created" ON "orders" ("status", "created_at");

CREATE INDEX "ix_orders_batch_status" ON "orders" ("batch_id", "status");

CREATE INDEX "ix_orders_date_status" ON "orders" ("fulfillment_date_id", "status");

CREATE INDEX "ix_orders_customer_history" ON "orders" ("customer_id", "created_at");

CREATE INDEX "ix_orders_expiry" ON "orders" ("status", "payment_due_at");

CREATE UNIQUE INDEX "uq_order_item" ON "order_items" ("order_id", "batch_product_id");

CREATE INDEX "ix_order_items_variant" ON "order_items" ("product_variant_id");

CREATE INDEX "ix_osh_order" ON "order_status_history" ("order_id", "created_at");

CREATE UNIQUE INDEX "uq_payment_provider_ref" ON "payments" ("provider", "provider_payment_id");

CREATE INDEX "ix_payments_order" ON "payments" ("order_id", "status");

CREATE INDEX "ix_payments_status_expiry" ON "payments" ("status", "expires_at");

CREATE UNIQUE INDEX "uq_payment_event" ON "payment_events" ("provider", "provider_event_id");

CREATE INDEX "ix_payment_events_payment" ON "payment_events" ("payment_id");

CREATE INDEX "ix_proofs_review_queue" ON "payment_proofs" ("status", "created_at");

CREATE INDEX "ix_proofs_payment" ON "payment_proofs" ("payment_id");

CREATE INDEX "ix_refunds_order" ON "refunds" ("order_id");

CREATE INDEX "ix_redemptions_code_customer" ON "promo_redemptions" ("promo_code_id", "customer_id");

CREATE UNIQUE INDEX "uq_review_order_product" ON "reviews" ("order_id", "product_id");

CREATE INDEX "ix_reviews_product" ON "reviews" ("product_id", "status");

CREATE INDEX "ix_notifications_queue" ON "notifications" ("status", "send_after");

CREATE INDEX "ix_notifications_order" ON "notifications" ("order_id");

CREATE INDEX "ix_audit_entity" ON "audit_logs" ("entity_type", "entity_id");

CREATE INDEX "ix_audit_created" ON "audit_logs" ("created_at");

COMMENT ON TABLE "categories" IS 'P1. Optional grouping on the menu (e.g. Cookies, Kue Kering, Hampers).';

COMMENT ON COLUMN "categories"."name" IS 'Indonesian (default locale)';

COMMENT ON COLUMN "categories"."name_en" IS 'English; falls back to name';

COMMENT ON TABLE "products" IS 'MVP. A flavour / menu item. Price lives on product_variants (every product has >= 1 variant).';

COMMENT ON COLUMN "products"."allergens" IS 'e.g. {gluten,dairy,egg,tree_nuts}';

COMMENT ON COLUMN "products"."is_seasonal" IS 'Shown on the Seasonal page instead of Menu';

COMMENT ON TABLE "product_variants" IS 'MVP (one default variant per product; admin UI hides variants). P1: several variants (sizes/boxes).';

COMMENT ON COLUMN "product_variants"."name" IS 'e.g. "Box of 6", "Box of 12", "Jar 500g"';

COMMENT ON COLUMN "product_variants"."price" IS 'IDR, whole rupiah';

COMMENT ON COLUMN "product_variants"."units_per_item" IS 'Production units (pieces) one item uses; box of 12 = 12. Drives the per-date cap.';

COMMENT ON TABLE "product_images" IS 'MVP. The pitch asks for a photo per item.';

COMMENT ON COLUMN "product_images"."storage_key" IS 'Object key in file storage';

COMMENT ON COLUMN "product_images"."url" IS 'Public CDN URL';

COMMENT ON TABLE "preorder_batches" IS 'MVP. A pre-order period with its own menu (batch_products) and pickup dates (fulfillment_dates).';

COMMENT ON COLUMN "preorder_batches"."name" IS 'e.g. "Week 51", "Lebaran 2027"';

COMMENT ON COLUMN "preorder_batches"."opens_at" IS 'Ordering opens';

COMMENT ON COLUMN "preorder_batches"."closes_at" IS 'Ordering closes (default cutoff for all its dates)';

COMMENT ON COLUMN "preorder_batches"."payment_window_minutes" IS 'Overrides settings.payment_window_minutes';

COMMENT ON TABLE "fulfillment_dates" IS 'MVP. The pitch cap per pickup date. remaining = capacity_units - reserved_units - sold_units. Hidden from customers when remaining < smallest item.';

COMMENT ON COLUMN "fulfillment_dates"."fulfill_date" IS 'Pickup (or delivery) day';

COMMENT ON COLUMN "fulfillment_dates"."capacity_units" IS 'Max production units for this day ("12 dozen max for Saturday" = 144)';

COMMENT ON COLUMN "fulfillment_dates"."reserved_units" IS 'Held by unpaid orders (pending_payment)';

COMMENT ON COLUMN "fulfillment_dates"."sold_units" IS 'Taken by paid orders';

COMMENT ON COLUMN "fulfillment_dates"."order_cutoff_at" IS 'Last moment to order for this day; null = batch closes_at';

COMMENT ON COLUMN "fulfillment_dates"."pickup_note" IS 'Overrides settings.pickup_location for this day';

COMMENT ON TABLE "fulfillment_slots" IS 'P1. Time windows for pickup (and P2 delivery) on a fulfillment date. (Called delivery_slots in the brief.)';

COMMENT ON COLUMN "fulfillment_slots"."max_orders" IS 'null = no per-slot limit';

COMMENT ON TABLE "batch_products" IS 'MVP. The per-batch menu: which variants are offered, at what price, with optional quota.';

COMMENT ON COLUMN "batch_products"."price_override" IS 'null = product_variants.price';

COMMENT ON COLUMN "batch_products"."quota_qty" IS 'P1. Max items of this variant in this batch; null = only the per-date cap applies';

COMMENT ON COLUMN "batch_products"."is_available" IS 'Owner can pull an item without deleting it';

COMMENT ON TABLE "waitlist_entries" IS 'P2. "Notify me" when a sold-out date/item frees up or the next batch opens.';

COMMENT ON TABLE "customers" IS 'MVP. Created/matched at checkout by phone, then email (guest checkout). Accounts are P2.';

COMMENT ON COLUMN "customers"."email" IS 'Stored lower-case';

COMMENT ON COLUMN "customers"."phone" IS 'E.164, e.g. +6281234567890 (WhatsApp number)';

COMMENT ON COLUMN "customers"."whatsapp_opt_in" IS 'Consent for transactional WhatsApp messages';

COMMENT ON COLUMN "customers"."email_verified_at" IS 'P2: set when the customer logs in by magic link';

COMMENT ON COLUMN "customers"."admin_note" IS 'Owner-only notes (e.g. "regular, likes extra choc")';

COMMENT ON COLUMN "customers"."deleted_at" IS 'Soft delete; personal data is also anonymised on deletion requests';

COMMENT ON TABLE "addresses" IS 'P2 (delivery is a pitch no-go for v1).';

COMMENT ON COLUMN "addresses"."label" IS 'e.g. Rumah, Kantor';

COMMENT ON COLUMN "addresses"."district" IS 'Kecamatan';

COMMENT ON COLUMN "addresses"."delivery_zone_id" IS 'Resolved zone; null = outside all zones';

COMMENT ON COLUMN "addresses"."notes" IS 'Landmarks, gate code';

COMMENT ON TABLE "delivery_zones" IS 'P2. Flat fee per zone; matched by postal code.';

COMMENT ON COLUMN "delivery_zones"."postal_codes" IS 'Postal codes covered by this zone';

COMMENT ON COLUMN "delivery_zones"."fee" IS 'Flat delivery fee in IDR';

COMMENT ON TABLE "carts" IS 'MVP. A cart holds NO stock; quota is reserved only when the order is placed.';

COMMENT ON COLUMN "carts"."session_token" IS 'Random value in an HttpOnly cookie';

COMMENT ON COLUMN "carts"."batch_id" IS 'A cart belongs to one batch';

COMMENT ON TABLE "orders" IS 'MVP. Never hard-deleted; cancelled instead. amount owed = total_amount - amount_paid.';

COMMENT ON COLUMN "orders"."order_number" IS 'Human-friendly, e.g. PO-000123 (set by trigger)';

COMMENT ON COLUMN "orders"."public_token" IS 'Secret for the order-tracking link; never sequential';

COMMENT ON COLUMN "orders"."quota_state" IS 'Makes reserve/confirm/release idempotent';

COMMENT ON COLUMN "orders"."locale" IS 'Language for notifications';

COMMENT ON COLUMN "orders"."customer_name" IS 'Snapshot at checkout';

COMMENT ON COLUMN "orders"."customer_phone" IS 'Snapshot at checkout (E.164)';

COMMENT ON COLUMN "orders"."customer_email" IS 'Snapshot at checkout';

COMMENT ON COLUMN "orders"."address_id" IS 'P2';

COMMENT ON COLUMN "orders"."delivery_zone_id" IS 'P2';

COMMENT ON COLUMN "orders"."delivery_address" IS 'P2. Snapshot of the address used';

COMMENT ON COLUMN "orders"."amount_paid" IS 'Sum of succeeded payments';

COMMENT ON COLUMN "orders"."amount_refunded" IS 'Sum of completed refunds';

COMMENT ON COLUMN "orders"."gift_message" IS 'P1';

COMMENT ON COLUMN "orders"."payment_due_at" IS 'Reservation expiry; unpaid orders past this are auto-cancelled';

COMMENT ON TABLE "order_items" IS 'MVP. Name and price are copied so later menu edits never change old orders.';

COMMENT ON COLUMN "order_items"."product_name" IS 'Snapshot';

COMMENT ON COLUMN "order_items"."variant_name" IS 'Snapshot';

COMMENT ON COLUMN "order_items"."unit_price" IS 'Snapshot of the effective price';

COMMENT ON COLUMN "order_items"."units_per_item" IS 'Snapshot; quantity * units_per_item = units held on the date';

COMMENT ON TABLE "order_status_history" IS 'MVP. Append-only. One row per status change.';

COMMENT ON COLUMN "order_status_history"."from_status" IS 'null for the first row';

COMMENT ON TABLE "payments" IS 'MVP (gateway). P1: manual bank transfer. An order can have several attempts; at most one succeeds per kind.';

COMMENT ON COLUMN "payments"."method" IS 'Known once the customer pays';

COMMENT ON COLUMN "payments"."provider_payment_id" IS 'Gateway invoice / transaction id';

COMMENT ON COLUMN "payments"."checkout_url" IS 'Hosted payment page URL';

COMMENT ON COLUMN "payments"."verified_by" IS 'Manual transfers: who approved';

COMMENT ON COLUMN "payments"."raw_response" IS 'Last gateway response (no card data is ever stored)';

COMMENT ON TABLE "payment_events" IS 'MVP. Suggested addition: raw webhook log; the unique key makes retried webhooks harmless.';

COMMENT ON COLUMN "payment_events"."provider_event_id" IS 'Webhook id from the gateway';

COMMENT ON TABLE "payment_proofs" IS 'P1. Transfer receipt uploaded by the customer for manual bank transfer.';

COMMENT ON COLUMN "payment_proofs"."storage_key" IS 'Private bucket; served via short-lived signed URL';

COMMENT ON TABLE "refunds" IS 'MVP as a manual record (pitch: "refunds handled manually by the owner"). P2: gateway refund API.';

COMMENT ON COLUMN "refunds"."destination_details" IS 'Where the money went (bank + account), owner-only';

COMMENT ON TABLE "promo_codes" IS 'P2. Suggested addition.';

COMMENT ON COLUMN "promo_codes"."code" IS 'Stored upper-case';

COMMENT ON COLUMN "promo_codes"."discount_value" IS 'percent: 1-100; fixed_amount: IDR';

COMMENT ON COLUMN "promo_codes"."max_discount_amount" IS 'Cap for percent discounts';

COMMENT ON COLUMN "promo_codes"."batch_id" IS 'null = any batch';

COMMENT ON TABLE "promo_redemptions" IS 'P2.';

COMMENT ON COLUMN "promo_redemptions"."order_id" IS 'One code per order';

COMMENT ON COLUMN "promo_redemptions"."voided_at" IS 'Set when the order is cancelled; frees the usage';

COMMENT ON TABLE "reviews" IS 'P2. Only for completed orders; owner approves before publishing.';

COMMENT ON TABLE "notifications" IS 'MVP (email). P1: WhatsApp API. Outbox: rows are written in the same transaction as the event, then sent by a worker.';

COMMENT ON COLUMN "notifications"."template_key" IS 'e.g. order_placed, payment_received, order_ready';

COMMENT ON COLUMN "notifications"."recipient" IS 'Email address or E.164 phone';

COMMENT ON COLUMN "notifications"."dedupe_key" IS 'e.g. <order_id>:order_ready:email; stops double sends';

COMMENT ON TABLE "admin_users" IS 'MVP (the owner). P1: staff. P2: courier.';

COMMENT ON COLUMN "admin_users"."email" IS 'Stored lower-case';

COMMENT ON COLUMN "admin_users"."password_hash" IS 'argon2id; null if an external auth provider is used';

COMMENT ON TABLE "audit_logs" IS 'MVP. Append-only record of admin and system actions.';

COMMENT ON COLUMN "audit_logs"."action" IS 'e.g. order.status_changed, payment.verified, product.price_changed';

COMMENT ON TABLE "settings" IS 'MVP. Shop-wide key/value config: store name, pickup location, WhatsApp number, bank accounts, payment window, FAQ/about text.';

ALTER TABLE "products" ADD FOREIGN KEY ("category_id") REFERENCES "categories" ("id") DEFERRABLE INITIALLY IMMEDIATE;

ALTER TABLE "preorder_batches" ADD FOREIGN KEY ("created_by") REFERENCES "admin_users" ("id") DEFERRABLE INITIALLY IMMEDIATE;

ALTER TABLE "batch_products" ADD FOREIGN KEY ("product_variant_id") REFERENCES "product_variants" ("id") DEFERRABLE INITIALLY IMMEDIATE;

ALTER TABLE "waitlist_entries" ADD FOREIGN KEY ("batch_id") REFERENCES "preorder_batches" ("id") DEFERRABLE INITIALLY IMMEDIATE;

ALTER TABLE "waitlist_entries" ADD FOREIGN KEY ("fulfillment_date_id") REFERENCES "fulfillment_dates" ("id") DEFERRABLE INITIALLY IMMEDIATE;

ALTER TABLE "waitlist_entries" ADD FOREIGN KEY ("product_variant_id") REFERENCES "product_variants" ("id") DEFERRABLE INITIALLY IMMEDIATE;

ALTER TABLE "waitlist_entries" ADD FOREIGN KEY ("customer_id") REFERENCES "customers" ("id") DEFERRABLE INITIALLY IMMEDIATE;

ALTER TABLE "addresses" ADD FOREIGN KEY ("customer_id") REFERENCES "customers" ("id") DEFERRABLE INITIALLY IMMEDIATE;

ALTER TABLE "addresses" ADD FOREIGN KEY ("delivery_zone_id") REFERENCES "delivery_zones" ("id") DEFERRABLE INITIALLY IMMEDIATE;

ALTER TABLE "carts" ADD FOREIGN KEY ("customer_id") REFERENCES "customers" ("id") DEFERRABLE INITIALLY IMMEDIATE;

ALTER TABLE "carts" ADD FOREIGN KEY ("batch_id") REFERENCES "preorder_batches" ("id") DEFERRABLE INITIALLY IMMEDIATE;

ALTER TABLE "carts" ADD FOREIGN KEY ("converted_order_id") REFERENCES "orders" ("id") DEFERRABLE INITIALLY IMMEDIATE;

ALTER TABLE "cart_items" ADD FOREIGN KEY ("batch_product_id") REFERENCES "batch_products" ("id") DEFERRABLE INITIALLY IMMEDIATE;

ALTER TABLE "orders" ADD FOREIGN KEY ("customer_id") REFERENCES "customers" ("id") DEFERRABLE INITIALLY IMMEDIATE;

ALTER TABLE "orders" ADD FOREIGN KEY ("batch_id") REFERENCES "preorder_batches" ("id") DEFERRABLE INITIALLY IMMEDIATE;

ALTER TABLE "orders" ADD FOREIGN KEY ("fulfillment_date_id") REFERENCES "fulfillment_dates" ("id") DEFERRABLE INITIALLY IMMEDIATE;

ALTER TABLE "orders" ADD FOREIGN KEY ("fulfillment_slot_id") REFERENCES "fulfillment_slots" ("id") DEFERRABLE INITIALLY IMMEDIATE;

ALTER TABLE "orders" ADD FOREIGN KEY ("address_id") REFERENCES "addresses" ("id") DEFERRABLE INITIALLY IMMEDIATE;

ALTER TABLE "orders" ADD FOREIGN KEY ("delivery_zone_id") REFERENCES "delivery_zones" ("id") DEFERRABLE INITIALLY IMMEDIATE;

ALTER TABLE "order_items" ADD FOREIGN KEY ("batch_product_id") REFERENCES "batch_products" ("id") DEFERRABLE INITIALLY IMMEDIATE;

ALTER TABLE "order_items" ADD FOREIGN KEY ("product_id") REFERENCES "products" ("id") DEFERRABLE INITIALLY IMMEDIATE;

ALTER TABLE "order_items" ADD FOREIGN KEY ("product_variant_id") REFERENCES "product_variants" ("id") DEFERRABLE INITIALLY IMMEDIATE;

ALTER TABLE "order_status_history" ADD FOREIGN KEY ("actor_admin_id") REFERENCES "admin_users" ("id") DEFERRABLE INITIALLY IMMEDIATE;

ALTER TABLE "payments" ADD FOREIGN KEY ("order_id") REFERENCES "orders" ("id") DEFERRABLE INITIALLY IMMEDIATE;

ALTER TABLE "payments" ADD FOREIGN KEY ("verified_by") REFERENCES "admin_users" ("id") DEFERRABLE INITIALLY IMMEDIATE;

ALTER TABLE "payment_events" ADD FOREIGN KEY ("payment_id") REFERENCES "payments" ("id") DEFERRABLE INITIALLY IMMEDIATE;

ALTER TABLE "payment_proofs" ADD FOREIGN KEY ("payment_id") REFERENCES "payments" ("id") DEFERRABLE INITIALLY IMMEDIATE;

ALTER TABLE "payment_proofs" ADD FOREIGN KEY ("reviewed_by") REFERENCES "admin_users" ("id") DEFERRABLE INITIALLY IMMEDIATE;

ALTER TABLE "refunds" ADD FOREIGN KEY ("order_id") REFERENCES "orders" ("id") DEFERRABLE INITIALLY IMMEDIATE;

ALTER TABLE "refunds" ADD FOREIGN KEY ("payment_id") REFERENCES "payments" ("id") DEFERRABLE INITIALLY IMMEDIATE;

ALTER TABLE "refunds" ADD FOREIGN KEY ("processed_by") REFERENCES "admin_users" ("id") DEFERRABLE INITIALLY IMMEDIATE;

ALTER TABLE "promo_codes" ADD FOREIGN KEY ("batch_id") REFERENCES "preorder_batches" ("id") DEFERRABLE INITIALLY IMMEDIATE;

ALTER TABLE "promo_redemptions" ADD FOREIGN KEY ("promo_code_id") REFERENCES "promo_codes" ("id") DEFERRABLE INITIALLY IMMEDIATE;

ALTER TABLE "promo_redemptions" ADD FOREIGN KEY ("order_id") REFERENCES "orders" ("id") DEFERRABLE INITIALLY IMMEDIATE;

ALTER TABLE "promo_redemptions" ADD FOREIGN KEY ("customer_id") REFERENCES "customers" ("id") DEFERRABLE INITIALLY IMMEDIATE;

ALTER TABLE "reviews" ADD FOREIGN KEY ("order_id") REFERENCES "orders" ("id") DEFERRABLE INITIALLY IMMEDIATE;

ALTER TABLE "reviews" ADD FOREIGN KEY ("product_id") REFERENCES "products" ("id") DEFERRABLE INITIALLY IMMEDIATE;

ALTER TABLE "reviews" ADD FOREIGN KEY ("customer_id") REFERENCES "customers" ("id") DEFERRABLE INITIALLY IMMEDIATE;

ALTER TABLE "notifications" ADD FOREIGN KEY ("order_id") REFERENCES "orders" ("id") DEFERRABLE INITIALLY IMMEDIATE;

ALTER TABLE "notifications" ADD FOREIGN KEY ("customer_id") REFERENCES "customers" ("id") DEFERRABLE INITIALLY IMMEDIATE;

ALTER TABLE "audit_logs" ADD FOREIGN KEY ("admin_user_id") REFERENCES "admin_users" ("id") DEFERRABLE INITIALLY IMMEDIATE;

ALTER TABLE "settings" ADD FOREIGN KEY ("updated_by") REFERENCES "admin_users" ("id") DEFERRABLE INITIALLY IMMEDIATE;

ALTER TABLE "product_variants" ADD FOREIGN KEY ("product_id") REFERENCES "products" ("id") ON DELETE RESTRICT DEFERRABLE INITIALLY IMMEDIATE;

ALTER TABLE "product_images" ADD FOREIGN KEY ("product_id") REFERENCES "products" ("id") ON DELETE CASCADE DEFERRABLE INITIALLY IMMEDIATE;

ALTER TABLE "fulfillment_dates" ADD FOREIGN KEY ("batch_id") REFERENCES "preorder_batches" ("id") ON DELETE CASCADE DEFERRABLE INITIALLY IMMEDIATE;

ALTER TABLE "fulfillment_slots" ADD FOREIGN KEY ("fulfillment_date_id") REFERENCES "fulfillment_dates" ("id") ON DELETE CASCADE DEFERRABLE INITIALLY IMMEDIATE;

ALTER TABLE "batch_products" ADD FOREIGN KEY ("batch_id") REFERENCES "preorder_batches" ("id") ON DELETE CASCADE DEFERRABLE INITIALLY IMMEDIATE;

ALTER TABLE "cart_items" ADD FOREIGN KEY ("cart_id") REFERENCES "carts" ("id") ON DELETE CASCADE DEFERRABLE INITIALLY IMMEDIATE;

ALTER TABLE "order_items" ADD FOREIGN KEY ("order_id") REFERENCES "orders" ("id") ON DELETE RESTRICT DEFERRABLE INITIALLY IMMEDIATE;

ALTER TABLE "order_status_history" ADD FOREIGN KEY ("order_id") REFERENCES "orders" ("id") ON DELETE RESTRICT DEFERRABLE INITIALLY IMMEDIATE;


-- ════════════════════════════════════════════════════════════════════
-- PART 2: behaviour that DBML cannot express.
-- Appended after the DDL generated from schema.dbml to build schema.sql:
--   (npx @dbml/cli dbml2sql schema.dbml --postgres; cat schema-behavior.sql) > schema.sql
-- No tables or columns are defined here; schema.dbml stays the single source for structure.
-- ════════════════════════════════════════════════════════════════════

-- 1. updated_at maintenance on every base table that has the column ------------
CREATE OR REPLACE FUNCTION set_updated_at() RETURNS trigger
LANGUAGE plpgsql AS $$
BEGIN
  NEW.updated_at := now();
  RETURN NEW;
END $$;

DO $$
DECLARE t text;
BEGIN
  FOR t IN
    SELECT c.table_name
      FROM information_schema.columns c
      JOIN information_schema.tables tb
        ON tb.table_schema = c.table_schema AND tb.table_name = c.table_name
     WHERE c.table_schema = current_schema()
       AND c.column_name = 'updated_at'
       AND tb.table_type = 'BASE TABLE'
  LOOP
    EXECUTE format(
      'CREATE TRIGGER %I BEFORE UPDATE ON %I FOR EACH ROW EXECUTE FUNCTION set_updated_at()',
      'trg_' || t || '_updated_at', t);
  END LOOP;
END $$;

-- 2. Order number + tracking token ---------------------------------------------
CREATE SEQUENCE IF NOT EXISTS order_number_seq START 1001;

CREATE OR REPLACE FUNCTION set_order_identifiers() RETURNS trigger
LANGUAGE plpgsql AS $$
BEGIN
  IF NEW.order_number IS NULL OR NEW.order_number = '' THEN
    NEW.order_number := 'PO-' || lpad(nextval('order_number_seq')::text, 6, '0');
  END IF;
  IF NEW.public_token IS NULL OR NEW.public_token = '' THEN
    -- 2 x gen_random_uuid() = 244 bits from the server's strong RNG; unguessable tracking link
    NEW.public_token := replace(gen_random_uuid()::text, '-', '') || replace(gen_random_uuid()::text, '-', '');
  END IF;
  RETURN NEW;
END $$;

CREATE TRIGGER trg_orders_identifiers
  BEFORE INSERT ON orders
  FOR EACH ROW EXECUTE FUNCTION set_order_identifiers();

-- 3. Quota: reserve -> sold -> released -----------------------------------------
-- remaining units on a date = capacity_units - reserved_units - sold_units
-- remaining items of a batch product = quota_qty - reserved_qty - sold_qty (when quota_qty is set)
-- Every change goes through these functions. The CHECK constraints on fulfillment_dates and
-- batch_products are the last guard: even buggy code cannot push reserved + sold past the cap.
-- Lock order is always: orders row -> fulfillment_dates row -> batch_products rows (by id),
-- so concurrent checkouts for the same date queue up instead of deadlocking.

CREATE OR REPLACE FUNCTION reserve_order_quota(p_order_id uuid) RETURNS void
LANGUAGE plpgsql AS $$
DECLARE
  v_order orders%ROWTYPE;
  v_units int;
  v_item  record;
BEGIN
  SELECT * INTO v_order FROM orders WHERE id = p_order_id FOR UPDATE;
  IF NOT FOUND THEN
    RAISE EXCEPTION 'ORDER_NOT_FOUND';
  END IF;
  IF v_order.quota_state IN ('reserved', 'sold') THEN
    RETURN;  -- idempotent: already holding stock
  END IF;

  SELECT COALESCE(sum(quantity * units_per_item), 0) INTO v_units
    FROM order_items WHERE order_id = p_order_id;
  IF v_units = 0 THEN
    RAISE EXCEPTION 'ORDER_HAS_NO_ITEMS';
  END IF;

  UPDATE fulfillment_dates fd
     SET reserved_units = fd.reserved_units + v_units
   WHERE fd.id = v_order.fulfillment_date_id
     AND fd.is_active
     AND fd.capacity_units - fd.reserved_units - fd.sold_units >= v_units;
  IF NOT FOUND THEN
    RAISE EXCEPTION 'DATE_SOLD_OUT';
  END IF;

  FOR v_item IN
    SELECT batch_product_id, quantity FROM order_items
     WHERE order_id = p_order_id ORDER BY batch_product_id
  LOOP
    UPDATE batch_products bp
       SET reserved_qty = bp.reserved_qty + v_item.quantity
     WHERE bp.id = v_item.batch_product_id
       AND bp.is_available
       AND (bp.quota_qty IS NULL
            OR bp.quota_qty - bp.reserved_qty - bp.sold_qty >= v_item.quantity);
    IF NOT FOUND THEN
      RAISE EXCEPTION 'ITEM_SOLD_OUT:%', v_item.batch_product_id;
    END IF;
  END LOOP;

  UPDATE orders SET quota_state = 'reserved' WHERE id = p_order_id;
END $$;

-- Called when payment succeeds. Moves the hold from reserved_* to sold_*.
CREATE OR REPLACE FUNCTION mark_order_quota_sold(p_order_id uuid) RETURNS void
LANGUAGE plpgsql AS $$
DECLARE
  v_order orders%ROWTYPE;
  v_units int;
BEGIN
  SELECT * INTO v_order FROM orders WHERE id = p_order_id FOR UPDATE;
  IF NOT FOUND THEN
    RAISE EXCEPTION 'ORDER_NOT_FOUND';
  END IF;
  IF v_order.quota_state = 'sold' THEN
    RETURN;  -- idempotent: webhook retried
  END IF;
  IF v_order.quota_state <> 'reserved' THEN
    -- Late payment after expiry: caller first tries reserve_order_quota again,
    -- and if that raises *_SOLD_OUT the owner refunds (see flowcharts/04-payment-flow.mmd).
    RAISE EXCEPTION 'QUOTA_NOT_RESERVED:%', v_order.quota_state;
  END IF;

  SELECT sum(quantity * units_per_item) INTO v_units
    FROM order_items WHERE order_id = p_order_id;

  UPDATE fulfillment_dates
     SET reserved_units = reserved_units - v_units,
         sold_units     = sold_units + v_units
   WHERE id = v_order.fulfillment_date_id;

  UPDATE batch_products bp
     SET reserved_qty = bp.reserved_qty - oi.quantity,
         sold_qty     = bp.sold_qty + oi.quantity
    FROM order_items oi
   WHERE oi.order_id = p_order_id AND bp.id = oi.batch_product_id;

  UPDATE orders SET quota_state = 'sold' WHERE id = p_order_id;
END $$;

-- Called on cancel / expiry. Gives back whatever the order holds.
CREATE OR REPLACE FUNCTION release_order_quota(p_order_id uuid) RETURNS void
LANGUAGE plpgsql AS $$
DECLARE
  v_order orders%ROWTYPE;
  v_units int;
BEGIN
  SELECT * INTO v_order FROM orders WHERE id = p_order_id FOR UPDATE;
  IF NOT FOUND THEN
    RAISE EXCEPTION 'ORDER_NOT_FOUND';
  END IF;
  IF v_order.quota_state NOT IN ('reserved', 'sold') THEN
    RETURN;  -- idempotent: nothing held
  END IF;

  SELECT sum(quantity * units_per_item) INTO v_units
    FROM order_items WHERE order_id = p_order_id;

  IF v_order.quota_state = 'reserved' THEN
    UPDATE fulfillment_dates SET reserved_units = reserved_units - v_units
     WHERE id = v_order.fulfillment_date_id;
    UPDATE batch_products bp SET reserved_qty = bp.reserved_qty - oi.quantity
      FROM order_items oi
     WHERE oi.order_id = p_order_id AND bp.id = oi.batch_product_id;
  ELSE
    UPDATE fulfillment_dates SET sold_units = sold_units - v_units
     WHERE id = v_order.fulfillment_date_id;
    UPDATE batch_products bp SET sold_qty = bp.sold_qty - oi.quantity
      FROM order_items oi
     WHERE oi.order_id = p_order_id AND bp.id = oi.batch_product_id;
  END IF;

  UPDATE orders SET quota_state = 'released' WHERE id = p_order_id;
END $$;

-- Run every minute (pg_cron or the app scheduler). Cancels unpaid orders past payment_due_at.
-- Orders with an uploaded transfer proof (awaiting_verification) are left for the owner.
CREATE OR REPLACE FUNCTION expire_unpaid_orders(p_now timestamptz DEFAULT now()) RETURNS int
LANGUAGE plpgsql AS $$
DECLARE
  v_id    uuid;
  v_count int := 0;
BEGIN
  FOR v_id IN
    SELECT o.id FROM orders o
     WHERE o.status = 'pending_payment'
       AND o.payment_due_at < p_now
       AND NOT EXISTS (SELECT 1 FROM payments p
                        WHERE p.order_id = o.id
                          AND p.status IN ('awaiting_verification', 'succeeded'))
     ORDER BY o.payment_due_at
     FOR UPDATE SKIP LOCKED
  LOOP
    PERFORM release_order_quota(v_id);
    UPDATE orders
       SET status = 'cancelled', cancelled_at = p_now, cancel_reason = 'payment_timeout'
     WHERE id = v_id;
    INSERT INTO order_status_history (order_id, from_status, to_status, actor_type, note)
    VALUES (v_id, 'pending_payment', 'cancelled', 'system', 'Payment window expired');
    UPDATE payments SET status = 'expired' WHERE order_id = v_id AND status = 'pending';
    UPDATE promo_codes pc SET times_used = pc.times_used - 1
      FROM promo_redemptions r
     WHERE r.order_id = v_id AND r.voided_at IS NULL AND pc.id = r.promo_code_id;
    UPDATE promo_redemptions SET voided_at = p_now WHERE order_id = v_id AND voided_at IS NULL;
    v_count := v_count + 1;
  END LOOP;
  RETURN v_count;
END $$;

-- 4. Read models for hot screens --------------------------------------------------

-- What the customer can pick: dates of open batches with room left.
CREATE VIEW v_fulfillment_date_availability AS
SELECT fd.id AS fulfillment_date_id,
       fd.batch_id,
       fd.fulfill_date,
       fd.capacity_units,
       fd.reserved_units,
       fd.sold_units,
       fd.capacity_units - fd.reserved_units - fd.sold_units AS remaining_units,
       COALESCE(fd.order_cutoff_at, b.closes_at) AS cutoff_at,
       (b.status = 'open'
        AND fd.is_active
        AND now() >= b.opens_at
        AND now() <  COALESCE(fd.order_cutoff_at, b.closes_at)
        AND fd.capacity_units - fd.reserved_units - fd.sold_units > 0) AS is_orderable
  FROM fulfillment_dates fd
  JOIN preorder_batches b ON b.id = fd.batch_id
 WHERE b.deleted_at IS NULL;

-- Owner's "what to bake by when": quantities per date and item.
CREATE VIEW v_production_list AS
SELECT o.batch_id,
       fd.fulfill_date,
       oi.product_variant_id,
       oi.product_name,
       oi.variant_name,
       sum(oi.quantity) FILTER (WHERE o.status IN ('paid', 'confirmed', 'in_production', 'ready'))
         AS qty_to_bake,
       sum(oi.quantity * oi.units_per_item) FILTER (WHERE o.status IN ('paid', 'confirmed', 'in_production', 'ready'))
         AS units_to_bake,
       sum(oi.quantity) FILTER (WHERE o.status = 'pending_payment') AS qty_awaiting_payment
  FROM orders o
  JOIN order_items oi ON oi.order_id = o.id
  JOIN fulfillment_dates fd ON fd.id = o.fulfillment_date_id
 WHERE o.status IN ('pending_payment', 'paid', 'confirmed', 'in_production', 'ready')
 GROUP BY o.batch_id, fd.fulfill_date, oi.product_variant_id, oi.product_name, oi.variant_name;

-- One line per order to pack / hand over.
CREATE VIEW v_packing_list AS
SELECT o.id AS order_id,
       o.order_number,
       o.batch_id,
       fd.fulfill_date,
       fs.starts_at AS slot_starts_at,
       o.fulfillment_method,
       o.status,
       o.customer_name,
       o.customer_phone,
       o.gift_message,
       o.customer_note,
       string_agg(oi.quantity || ' x ' || oi.product_name ||
                  CASE WHEN oi.variant_name <> 'Standard' THEN ' (' || oi.variant_name || ')' ELSE '' END,
                  ', ' ORDER BY oi.product_name) AS items,
       o.total_amount - o.amount_paid AS amount_owed
  FROM orders o
  JOIN order_items oi ON oi.order_id = o.id
  JOIN fulfillment_dates fd ON fd.id = o.fulfillment_date_id
  LEFT JOIN fulfillment_slots fs ON fs.id = o.fulfillment_slot_id
 WHERE o.status IN ('paid', 'confirmed', 'in_production', 'ready', 'out_for_delivery')
 GROUP BY o.id, fd.fulfill_date, fs.starts_at;

-- Health check: counters must equal what the orders say. Any row here = drift to investigate.
CREATE VIEW v_quota_drift AS
SELECT fd.id AS fulfillment_date_id,
       fd.reserved_units, COALESCE(x.reserved, 0) AS expected_reserved,
       fd.sold_units,     COALESCE(x.sold, 0)     AS expected_sold
  FROM fulfillment_dates fd
  LEFT JOIN (
    SELECT o.fulfillment_date_id,
           sum(oi.quantity * oi.units_per_item) FILTER (WHERE o.quota_state = 'reserved') AS reserved,
           sum(oi.quantity * oi.units_per_item) FILTER (WHERE o.quota_state = 'sold')     AS sold
      FROM orders o JOIN order_items oi ON oi.order_id = o.id
     GROUP BY o.fulfillment_date_id
  ) x ON x.fulfillment_date_id = fd.id
 WHERE fd.reserved_units <> COALESCE(x.reserved, 0)
    OR fd.sold_units     <> COALESCE(x.sold, 0);
