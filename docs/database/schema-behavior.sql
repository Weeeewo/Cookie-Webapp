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
