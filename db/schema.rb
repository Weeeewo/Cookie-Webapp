# This file is auto-generated from the current state of the database. Instead
# of editing this file, please use the migrations feature of Active Record to
# incrementally modify your database, and then regenerate this schema definition.
#
# This file is the source Rails uses to define your schema when running `bin/rails
# db:schema:load`. When creating a new database, `bin/rails db:schema:load` tends to
# be faster and is potentially less error prone than running all of your
# migrations from scratch. Old migrations may fail to apply correctly if those
# migrations use external dependencies or application code.
#
# It's strongly recommended that you check this file into your version control system.

ActiveRecord::Schema[8.1].define(version: 2026_12_10_052220) do
  create_table "active_storage_attachments", force: :cascade do |t|
    t.string "name", null: false
    t.string "record_type", null: false
    t.bigint "record_id", null: false
    t.bigint "blob_id", null: false
    t.datetime "created_at", null: false
    t.index ["blob_id"], name: "index_active_storage_attachments_on_blob_id"
    t.index ["record_type", "record_id", "name", "blob_id"], name: "index_active_storage_attachments_uniqueness", unique: true
  end

  create_table "active_storage_blobs", force: :cascade do |t|
    t.string "key", null: false
    t.string "filename", null: false
    t.string "content_type"
    t.text "metadata"
    t.string "service_name", null: false
    t.bigint "byte_size", null: false
    t.string "checksum"
    t.datetime "created_at", null: false
    t.index ["key"], name: "index_active_storage_blobs_on_key", unique: true
  end

  create_table "active_storage_variant_records", force: :cascade do |t|
    t.bigint "blob_id", null: false
    t.string "variation_digest", null: false
    t.index ["blob_id", "variation_digest"], name: "index_active_storage_variant_records_uniqueness", unique: true
  end

  create_table "addresses", force: :cascade do |t|
    t.bigint "customer_id", null: false
    t.string "label", limit: 40
    t.string "recipient_name", limit: 120, null: false
    t.string "recipient_phone", limit: 20, null: false
    t.text "street_line", null: false
    t.string "district", limit: 80
    t.string "city", limit: 80, null: false
    t.string "province", limit: 80
    t.string "postal_code", limit: 10
    t.decimal "latitude", precision: 9, scale: 6
    t.decimal "longitude", precision: 9, scale: 6
    t.bigint "delivery_zone_id"
    t.text "notes"
    t.boolean "is_default", default: false, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.datetime "deleted_at"
    t.index ["customer_id"], name: "ix_addresses_customer"
  end

  create_table "admin_users", force: :cascade do |t|
    t.string "email", limit: 254, null: false
    t.string "full_name", limit: 120, null: false
    t.string "role", default: "staff", null: false
    t.text "password_digest"
    t.boolean "is_active", default: true, null: false
    t.datetime "last_login_at"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.datetime "deleted_at"
    t.index ["email"], name: "admin_users_email_key", unique: true
    t.check_constraint "email = lower(email)", name: "chk_admin_email_lower"
    t.check_constraint "role IN ('owner', 'staff', 'courier')", name: "chk_admin_users_role"
  end

  create_table "audit_logs", force: :cascade do |t|
    t.bigint "admin_user_id"
    t.string "actor_type", null: false
    t.string "action", limit: 80, null: false
    t.string "entity_type", limit: 60, null: false
    t.bigint "entity_id"
    t.json "before"
    t.json "after"
    t.string "ip_address"
    t.text "user_agent"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["created_at"], name: "ix_audit_created"
    t.index ["entity_type", "entity_id"], name: "ix_audit_entity"
    t.check_constraint "actor_type IN ('customer', 'admin', 'system', 'gateway')", name: "chk_audit_logs_actor_type"
  end

  create_table "batch_products", force: :cascade do |t|
    t.bigint "batch_id", null: false
    t.bigint "product_variant_id", null: false
    t.bigint "price_override"
    t.integer "quota_qty"
    t.integer "reserved_qty", default: 0, null: false
    t.integer "sold_qty", default: 0, null: false
    t.boolean "is_available", default: true, null: false
    t.integer "sort_order", default: 0, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["batch_id", "product_variant_id"], name: "uq_bp_batch_variant", unique: true
    t.index ["product_variant_id"], name: "ix_bp_variant"
    t.check_constraint "price_override >= 0", name: "batch_products_price_override_check"
    t.check_constraint "quota_qty > 0", name: "batch_products_quota_qty_check"
    t.check_constraint "quota_qty IS NULL OR (reserved_qty + sold_qty) <= quota_qty", name: "chk_bp_no_oversell"
    t.check_constraint "reserved_qty >= 0 AND sold_qty >= 0", name: "chk_bp_nonneg"
  end

  create_table "cart_items", force: :cascade do |t|
    t.bigint "cart_id", null: false
    t.bigint "batch_product_id", null: false
    t.integer "quantity", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["cart_id", "batch_product_id"], name: "uq_cart_item", unique: true
    t.check_constraint "quantity > 0", name: "cart_items_quantity_check"
  end

  create_table "carts", force: :cascade do |t|
    t.string "session_token", limit: 64, null: false
    t.bigint "customer_id"
    t.bigint "batch_id"
    t.string "status", default: "active", null: false
    t.bigint "converted_order_id"
    t.datetime "expires_at", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["session_token"], name: "carts_session_token_key", unique: true
    t.index ["status", "expires_at"], name: "ix_carts_cleanup"
    t.check_constraint "status IN ('active', 'converted', 'abandoned')", name: "chk_carts_status"
  end

  create_table "categories", force: :cascade do |t|
    t.string "name", limit: 80, null: false
    t.string "name_en", limit: 80
    t.string "slug", limit: 100, null: false
    t.text "description"
    t.text "description_en"
    t.integer "sort_order", default: 0, null: false
    t.boolean "is_active", default: true, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.datetime "deleted_at"
    t.index ["slug"], name: "categories_slug_key", unique: true
  end

  create_table "customers", force: :cascade do |t|
    t.string "full_name", limit: 120, null: false
    t.string "email", limit: 254
    t.string "phone", limit: 20
    t.string "preferred_locale", default: "id", null: false
    t.boolean "whatsapp_opt_in", default: false, null: false
    t.boolean "marketing_opt_in", default: false, null: false
    t.datetime "email_verified_at"
    t.text "admin_note"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.datetime "deleted_at"
    t.index ["email"], name: "customers_email_key", unique: true
    t.index ["phone"], name: "customers_phone_key", unique: true
    t.check_constraint "email IS NOT NULL OR phone IS NOT NULL", name: "chk_customer_contact"
    t.check_constraint "email IS NULL OR email = lower(email)", name: "chk_customer_email_lower"
    t.check_constraint "preferred_locale IN ('id', 'en')", name: "chk_customers_preferred_locale"
  end

  create_table "delivery_zones", force: :cascade do |t|
    t.string "name", limit: 80, null: false
    t.text "description"
    t.json "postal_codes", default: [], null: false
    t.bigint "fee", null: false
    t.bigint "min_order_amount", default: 0, null: false
    t.boolean "is_active", default: true, null: false
    t.integer "sort_order", default: 0, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.datetime "deleted_at"
    t.check_constraint "fee >= 0", name: "delivery_zones_fee_check"
    t.check_constraint "min_order_amount >= 0", name: "delivery_zones_min_order_amount_check"
  end

  create_table "fulfillment_dates", force: :cascade do |t|
    t.bigint "batch_id", null: false
    t.date "fulfill_date", null: false
    t.integer "capacity_units", null: false
    t.integer "reserved_units", default: 0, null: false
    t.integer "sold_units", default: 0, null: false
    t.datetime "order_cutoff_at"
    t.text "pickup_note"
    t.boolean "is_active", default: true, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["batch_id", "fulfill_date"], name: "uq_fd_batch_date", unique: true
    t.index ["fulfill_date"], name: "ix_fd_date"
    t.check_constraint "(reserved_units + sold_units) <= capacity_units", name: "chk_fd_no_oversell"
    t.check_constraint "capacity_units > 0", name: "fulfillment_dates_capacity_units_check"
    t.check_constraint "reserved_units >= 0 AND sold_units >= 0", name: "chk_fd_nonneg"
  end

  create_table "fulfillment_slots", force: :cascade do |t|
    t.bigint "fulfillment_date_id", null: false
    t.string "method", default: "pickup", null: false
    t.time "starts_at", null: false
    t.time "ends_at", null: false
    t.integer "max_orders"
    t.boolean "is_active", default: true, null: false
    t.integer "sort_order", default: 0, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["fulfillment_date_id", "method", "starts_at"], name: "uq_slot", unique: true
    t.check_constraint "ends_at > starts_at", name: "chk_slot_times"
    t.check_constraint "max_orders > 0", name: "fulfillment_slots_max_orders_check"
    t.check_constraint "method IN ('pickup', 'delivery')", name: "chk_fulfillment_slots_method"
  end

  create_table "notifications", force: :cascade do |t|
    t.bigint "order_id"
    t.bigint "customer_id"
    t.string "channel", null: false
    t.string "template_key", limit: 60, null: false
    t.string "locale", default: "id", null: false
    t.string "recipient", limit: 254, null: false
    t.string "dedupe_key", limit: 120
    t.string "status", default: "queued", null: false
    t.string "provider", limit: 40
    t.string "provider_message_id", limit: 120
    t.json "payload", default: {}, null: false
    t.integer "attempts", default: 0, null: false
    t.datetime "send_after", default: -> { "CURRENT_TIMESTAMP" }, null: false
    t.datetime "sent_at"
    t.text "error_message"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["dedupe_key"], name: "notifications_dedupe_key_key", unique: true
    t.index ["order_id"], name: "ix_notifications_order"
    t.index ["status", "send_after"], name: "ix_notifications_queue"
    t.check_constraint "channel IN ('email', 'whatsapp')", name: "chk_notifications_channel"
    t.check_constraint "locale IN ('id', 'en')", name: "chk_notifications_locale"
    t.check_constraint "status IN ('queued', 'sent', 'delivered', 'failed', 'skipped')", name: "chk_notifications_status"
  end

  create_table "order_items", force: :cascade do |t|
    t.bigint "order_id", null: false
    t.bigint "batch_product_id", null: false
    t.bigint "product_id", null: false
    t.bigint "product_variant_id", null: false
    t.string "product_name", limit: 120, null: false
    t.string "variant_name", limit: 80, null: false
    t.bigint "unit_price", null: false
    t.integer "quantity", null: false
    t.integer "units_per_item", null: false
    t.bigint "line_total", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["order_id", "batch_product_id"], name: "uq_order_item", unique: true
    t.index ["product_variant_id"], name: "ix_order_items_variant"
    t.check_constraint "line_total = (unit_price * quantity)", name: "chk_item_total"
    t.check_constraint "quantity > 0", name: "order_items_quantity_check"
    t.check_constraint "unit_price >= 0", name: "order_items_unit_price_check"
    t.check_constraint "units_per_item > 0", name: "order_items_units_per_item_check"
  end

  create_table "order_status_history", force: :cascade do |t|
    t.bigint "order_id", null: false
    t.string "from_status"
    t.string "to_status", null: false
    t.string "actor_type", null: false
    t.bigint "actor_admin_id"
    t.text "note"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["order_id", "created_at"], name: "ix_osh_order"
    t.check_constraint "actor_type IN ('customer', 'admin', 'system', 'gateway')", name: "chk_order_status_history_actor_type"
    t.check_constraint "from_status IN ('pending_payment', 'paid', 'confirmed', 'in_production', 'ready', 'out_for_delivery', 'completed', 'cancelled', 'refunded')", name: "chk_order_status_history_from_status"
    t.check_constraint "to_status IN ('pending_payment', 'paid', 'confirmed', 'in_production', 'ready', 'out_for_delivery', 'completed', 'cancelled', 'refunded')", name: "chk_order_status_history_to_status"
  end

  create_table "orders", force: :cascade do |t|
    t.string "order_number", limit: 20, null: false
    t.string "public_token", limit: 64, null: false
    t.bigint "customer_id", null: false
    t.bigint "batch_id", null: false
    t.bigint "fulfillment_date_id", null: false
    t.bigint "fulfillment_slot_id"
    t.string "fulfillment_method", default: "pickup", null: false
    t.string "status", default: "pending_payment", null: false
    t.string "quota_state", default: "none", null: false
    t.string "source", default: "web", null: false
    t.string "locale", default: "id", null: false
    t.string "customer_name", limit: 120, null: false
    t.string "customer_phone", limit: 20
    t.string "customer_email", limit: 254
    t.bigint "address_id"
    t.bigint "delivery_zone_id"
    t.json "delivery_address"
    t.string "currency", limit: 3, default: "IDR", null: false
    t.bigint "subtotal_amount", null: false
    t.bigint "discount_amount", default: 0, null: false
    t.bigint "delivery_fee", default: 0, null: false
    t.bigint "total_amount", null: false
    t.bigint "amount_paid", default: 0, null: false
    t.bigint "amount_refunded", default: 0, null: false
    t.text "customer_note"
    t.text "gift_message"
    t.text "admin_note"
    t.datetime "payment_due_at"
    t.datetime "paid_at"
    t.datetime "confirmed_at"
    t.datetime "ready_at"
    t.datetime "completed_at"
    t.datetime "cancelled_at"
    t.text "cancel_reason"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["batch_id", "status"], name: "ix_orders_batch_status"
    t.index ["customer_id", "created_at"], name: "ix_orders_customer_history"
    t.index ["fulfillment_date_id", "status"], name: "ix_orders_date_status"
    t.index ["order_number"], name: "orders_order_number_key", unique: true
    t.index ["public_token"], name: "orders_public_token_key", unique: true
    t.index ["status", "created_at"], name: "ix_orders_status_created"
    t.index ["status", "payment_due_at"], name: "ix_orders_expiry"
    t.check_constraint "amount_paid >= 0 AND amount_refunded >= 0 AND amount_refunded <= amount_paid", name: "chk_order_paid"
    t.check_constraint "customer_phone IS NOT NULL OR customer_email IS NOT NULL", name: "chk_order_contact"
    t.check_constraint "fulfillment_method = 'pickup' OR delivery_address IS NOT NULL", name: "chk_order_delivery_address"
    t.check_constraint "fulfillment_method IN ('pickup', 'delivery')", name: "chk_orders_fulfillment_method"
    t.check_constraint "locale IN ('id', 'en')", name: "chk_orders_locale"
    t.check_constraint "quota_state IN ('none', 'reserved', 'sold', 'released')", name: "chk_orders_quota_state"
    t.check_constraint "source IN ('web', 'admin')", name: "chk_orders_source"
    t.check_constraint "status IN ('pending_payment', 'paid', 'confirmed', 'in_production', 'ready', 'out_for_delivery', 'completed', 'cancelled', 'refunded')", name: "chk_orders_status"
    t.check_constraint "subtotal_amount >= 0 AND discount_amount >= 0 AND delivery_fee >= 0", name: "chk_order_amounts_nonneg"
    t.check_constraint "total_amount = (subtotal_amount - discount_amount + delivery_fee)", name: "chk_order_total"
    t.check_constraint "total_amount >= 0", name: "chk_order_total_nonneg"
  end

  create_table "payment_events", force: :cascade do |t|
    t.string "provider", null: false
    t.string "provider_event_id", limit: 120, null: false
    t.string "event_type", limit: 80, null: false
    t.bigint "payment_id"
    t.boolean "signature_valid", null: false
    t.json "payload", null: false
    t.datetime "processed_at"
    t.text "processing_error"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["payment_id"], name: "ix_payment_events_payment"
    t.index ["provider", "provider_event_id"], name: "uq_payment_event", unique: true
    t.check_constraint "provider IN ('xendit', 'midtrans', 'manual')", name: "chk_payment_events_provider"
  end

  create_table "payment_proofs", force: :cascade do |t|
    t.bigint "payment_id", null: false
    t.string "sender_bank", limit: 60
    t.string "sender_account_name", limit: 120
    t.bigint "transfer_amount"
    t.datetime "transferred_at"
    t.string "status", default: "pending_review", null: false
    t.bigint "reviewed_by"
    t.datetime "reviewed_at"
    t.text "rejection_reason"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["payment_id"], name: "ix_proofs_payment"
    t.index ["status", "created_at"], name: "ix_proofs_review_queue"
    t.check_constraint "status IN ('pending_review', 'approved', 'rejected')", name: "chk_payment_proofs_status"
    t.check_constraint "transfer_amount > 0", name: "payment_proofs_transfer_amount_check"
  end

  create_table "payments", force: :cascade do |t|
    t.bigint "order_id", null: false
    t.string "provider", null: false
    t.string "method"
    t.string "kind", default: "full", null: false
    t.bigint "amount", null: false
    t.string "currency", limit: 3, default: "IDR", null: false
    t.string "status", default: "pending", null: false
    t.string "provider_payment_id", limit: 100
    t.text "checkout_url"
    t.datetime "expires_at"
    t.datetime "paid_at"
    t.text "failure_reason"
    t.bigint "verified_by"
    t.datetime "verified_at"
    t.json "raw_response"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["order_id", "status"], name: "ix_payments_order"
    t.index ["provider", "provider_payment_id"], name: "uq_payment_provider_ref", unique: true
    t.index ["status", "expires_at"], name: "ix_payments_status_expiry"
    t.check_constraint "amount > 0", name: "payments_amount_check"
    t.check_constraint "kind IN ('full', 'deposit', 'balance')", name: "chk_payments_kind"
    t.check_constraint "method IN ('qris', 'virtual_account', 'ewallet', 'card', 'bank_transfer', 'cash', 'other')", name: "chk_payments_method"
    t.check_constraint "provider IN ('xendit', 'midtrans', 'manual')", name: "chk_payments_provider"
    t.check_constraint "status IN ('pending', 'awaiting_verification', 'succeeded', 'failed', 'expired', 'cancelled')", name: "chk_payments_status"
  end

  create_table "preorder_batches", force: :cascade do |t|
    t.string "name", limit: 120, null: false
    t.string "name_en", limit: 120
    t.string "slug", limit: 140, null: false
    t.text "description"
    t.text "description_en"
    t.string "status", default: "draft", null: false
    t.datetime "opens_at", null: false
    t.datetime "closes_at", null: false
    t.integer "payment_window_minutes"
    t.bigint "min_order_amount"
    t.bigint "created_by"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.datetime "deleted_at"
    t.index ["slug"], name: "preorder_batches_slug_key", unique: true
    t.index ["status", "opens_at", "closes_at"], name: "ix_batches_open"
    t.check_constraint "closes_at > opens_at", name: "chk_batch_window"
    t.check_constraint "min_order_amount >= 0", name: "preorder_batches_min_order_amount_check"
    t.check_constraint "payment_window_minutes > 0", name: "preorder_batches_payment_window_minutes_check"
    t.check_constraint "status IN ('draft', 'scheduled', 'open', 'closed', 'in_production', 'fulfilling', 'archived', 'cancelled')", name: "chk_preorder_batches_status"
  end

  create_table "product_variants", force: :cascade do |t|
    t.bigint "product_id", null: false
    t.string "name", limit: 80, default: "Standard", null: false
    t.string "name_en", limit: 80
    t.string "sku", limit: 40
    t.bigint "price", null: false
    t.integer "units_per_item", default: 1, null: false
    t.boolean "is_default", default: true, null: false
    t.boolean "is_active", default: true, null: false
    t.integer "sort_order", default: 0, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.datetime "deleted_at"
    t.index ["product_id"], name: "ix_product_variants_product"
    t.index ["sku"], name: "product_variants_sku_key", unique: true
    t.check_constraint "price >= 0", name: "product_variants_price_check"
    t.check_constraint "units_per_item > 0", name: "product_variants_units_per_item_check"
  end

  create_table "products", force: :cascade do |t|
    t.bigint "category_id"
    t.string "name", limit: 120, null: false
    t.string "name_en", limit: 120
    t.string "slug", limit: 140, null: false
    t.text "description"
    t.text "description_en"
    t.text "ingredients"
    t.json "allergens", default: [], null: false
    t.boolean "is_seasonal", default: false, null: false
    t.string "status", default: "draft", null: false
    t.integer "sort_order", default: 0, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.datetime "deleted_at"
    t.index ["category_id"], name: "ix_products_category"
    t.index ["slug"], name: "products_slug_key", unique: true
    t.index ["status", "is_seasonal"], name: "ix_products_status_seasonal"
    t.check_constraint "status IN ('draft', 'active', 'archived')", name: "chk_products_status"
  end

  create_table "promo_codes", force: :cascade do |t|
    t.string "code", limit: 32, null: false
    t.text "description"
    t.string "discount_type", null: false
    t.integer "discount_value", null: false
    t.bigint "max_discount_amount"
    t.bigint "min_subtotal_amount", default: 0, null: false
    t.datetime "starts_at"
    t.datetime "ends_at"
    t.integer "usage_limit_total"
    t.integer "usage_limit_per_customer"
    t.integer "times_used", default: 0, null: false
    t.bigint "batch_id"
    t.boolean "is_active", default: true, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.datetime "deleted_at"
    t.index ["code"], name: "promo_codes_code_key", unique: true
    t.check_constraint "code = upper(code)", name: "chk_promo_upper"
    t.check_constraint "discount_type IN ('percent', 'fixed_amount')", name: "chk_promo_codes_discount_type"
    t.check_constraint "discount_value > 0 AND (discount_type <> 'percent' OR discount_value <= 100)", name: "chk_promo_value"
    t.check_constraint "ends_at IS NULL OR starts_at IS NULL OR ends_at > starts_at", name: "chk_promo_window"
    t.check_constraint "times_used >= 0", name: "promo_codes_times_used_check"
    t.check_constraint "usage_limit_per_customer > 0", name: "promo_codes_usage_limit_per_customer_check"
    t.check_constraint "usage_limit_total > 0", name: "promo_codes_usage_limit_total_check"
    t.check_constraint "usage_limit_total IS NULL OR times_used <= usage_limit_total", name: "chk_promo_limit"
  end

  create_table "promo_redemptions", force: :cascade do |t|
    t.bigint "promo_code_id", null: false
    t.bigint "order_id", null: false
    t.bigint "customer_id", null: false
    t.bigint "discount_amount", null: false
    t.datetime "voided_at"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["order_id"], name: "promo_redemptions_order_id_key", unique: true
    t.index ["promo_code_id", "customer_id"], name: "ix_redemptions_code_customer"
    t.check_constraint "discount_amount > 0", name: "promo_redemptions_discount_amount_check"
  end

  create_table "refunds", force: :cascade do |t|
    t.bigint "order_id", null: false
    t.bigint "payment_id"
    t.bigint "amount", null: false
    t.string "method", null: false
    t.string "status", default: "pending", null: false
    t.text "reason", null: false
    t.text "destination_details"
    t.string "provider_refund_id", limit: 100
    t.bigint "processed_by"
    t.datetime "processed_at"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["order_id"], name: "ix_refunds_order"
    t.check_constraint "amount > 0", name: "refunds_amount_check"
    t.check_constraint "method IN ('bank_transfer', 'gateway', 'cash', 'other')", name: "chk_refunds_method"
    t.check_constraint "status IN ('pending', 'completed', 'failed')", name: "chk_refunds_status"
  end

  create_table "reviews", force: :cascade do |t|
    t.bigint "order_id", null: false
    t.bigint "product_id", null: false
    t.bigint "customer_id", null: false
    t.integer "rating", limit: 2, null: false
    t.text "comment"
    t.string "status", default: "pending", null: false
    t.text "admin_reply"
    t.datetime "published_at"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["order_id", "product_id"], name: "uq_review_order_product", unique: true
    t.index ["product_id", "status"], name: "ix_reviews_product"
    t.check_constraint "rating >= 1 AND rating <= 5", name: "reviews_rating_check"
    t.check_constraint "status IN ('pending', 'approved', 'hidden')", name: "chk_reviews_status"
  end

  create_table "sessions", force: :cascade do |t|
    t.bigint "admin_user_id", null: false
    t.string "ip_address"
    t.text "user_agent"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["admin_user_id"], name: "ix_sessions_admin_user"
  end

  create_table "settings", primary_key: "key", id: { type: :string, limit: 80 }, force: :cascade do |t|
    t.json "value", null: false
    t.text "description"
    t.bigint "updated_by"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
  end

  create_table "waitlist_entries", force: :cascade do |t|
    t.bigint "batch_id", null: false
    t.bigint "fulfillment_date_id"
    t.bigint "product_variant_id"
    t.bigint "customer_id"
    t.string "name", limit: 120, null: false
    t.string "phone", limit: 20
    t.string "email", limit: 254
    t.integer "quantity_wanted", default: 1, null: false
    t.string "status", default: "waiting", null: false
    t.datetime "notified_at"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["batch_id", "status", "created_at"], name: "ix_wl_batch_status"
    t.check_constraint "phone IS NOT NULL OR email IS NOT NULL", name: "chk_wl_contact"
    t.check_constraint "quantity_wanted > 0", name: "waitlist_entries_quantity_wanted_check"
    t.check_constraint "status IN ('waiting', 'notified', 'converted', 'cancelled')", name: "chk_waitlist_entries_status"
  end

  add_foreign_key "active_storage_attachments", "active_storage_blobs", column: "blob_id"
  add_foreign_key "active_storage_variant_records", "active_storage_blobs", column: "blob_id"
  add_foreign_key "addresses", "customers"
  add_foreign_key "addresses", "delivery_zones"
  add_foreign_key "audit_logs", "admin_users"
  add_foreign_key "batch_products", "preorder_batches", column: "batch_id", on_delete: :cascade
  add_foreign_key "batch_products", "product_variants"
  add_foreign_key "cart_items", "batch_products"
  add_foreign_key "cart_items", "carts", on_delete: :cascade
  add_foreign_key "carts", "customers"
  add_foreign_key "carts", "orders", column: "converted_order_id"
  add_foreign_key "carts", "preorder_batches", column: "batch_id"
  add_foreign_key "fulfillment_dates", "preorder_batches", column: "batch_id", on_delete: :cascade
  add_foreign_key "fulfillment_slots", "fulfillment_dates", on_delete: :cascade
  add_foreign_key "notifications", "customers"
  add_foreign_key "notifications", "orders"
  add_foreign_key "order_items", "batch_products"
  add_foreign_key "order_items", "orders", on_delete: :restrict
  add_foreign_key "order_items", "product_variants"
  add_foreign_key "order_items", "products"
  add_foreign_key "order_status_history", "admin_users", column: "actor_admin_id"
  add_foreign_key "order_status_history", "orders", on_delete: :restrict
  add_foreign_key "orders", "addresses"
  add_foreign_key "orders", "customers"
  add_foreign_key "orders", "delivery_zones"
  add_foreign_key "orders", "fulfillment_dates"
  add_foreign_key "orders", "fulfillment_slots"
  add_foreign_key "orders", "preorder_batches", column: "batch_id"
  add_foreign_key "payment_events", "payments"
  add_foreign_key "payment_proofs", "admin_users", column: "reviewed_by"
  add_foreign_key "payment_proofs", "payments"
  add_foreign_key "payments", "admin_users", column: "verified_by"
  add_foreign_key "payments", "orders"
  add_foreign_key "preorder_batches", "admin_users", column: "created_by"
  add_foreign_key "product_variants", "products", on_delete: :restrict
  add_foreign_key "products", "categories"
  add_foreign_key "promo_codes", "preorder_batches", column: "batch_id"
  add_foreign_key "promo_redemptions", "customers"
  add_foreign_key "promo_redemptions", "orders"
  add_foreign_key "promo_redemptions", "promo_codes"
  add_foreign_key "refunds", "admin_users", column: "processed_by"
  add_foreign_key "refunds", "orders"
  add_foreign_key "refunds", "payments"
  add_foreign_key "reviews", "customers"
  add_foreign_key "reviews", "orders"
  add_foreign_key "reviews", "products"
  add_foreign_key "sessions", "admin_users"
  add_foreign_key "settings", "admin_users", column: "updated_by"
  add_foreign_key "waitlist_entries", "customers"
  add_foreign_key "waitlist_entries", "fulfillment_dates"
  add_foreign_key "waitlist_entries", "preorder_batches", column: "batch_id"
  add_foreign_key "waitlist_entries", "product_variants"
end
