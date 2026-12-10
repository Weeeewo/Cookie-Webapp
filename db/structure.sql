SET statement_timeout = 0;
SET lock_timeout = 0;
SET idle_in_transaction_session_timeout = 0;
SET client_encoding = 'UTF8';
SET standard_conforming_strings = on;
SELECT pg_catalog.set_config('search_path', '', false);
SET check_function_bodies = false;
SET xmloption = content;
SET client_min_messages = warning;
SET row_security = off;

--
-- Name: actor_type; Type: TYPE; Schema: public; Owner: -
--

CREATE TYPE public.actor_type AS ENUM (
    'customer',
    'admin',
    'system',
    'gateway'
);


--
-- Name: admin_role; Type: TYPE; Schema: public; Owner: -
--

CREATE TYPE public.admin_role AS ENUM (
    'owner',
    'staff',
    'courier'
);


--
-- Name: batch_status; Type: TYPE; Schema: public; Owner: -
--

CREATE TYPE public.batch_status AS ENUM (
    'draft',
    'scheduled',
    'open',
    'closed',
    'in_production',
    'fulfilling',
    'archived',
    'cancelled'
);


--
-- Name: cart_status; Type: TYPE; Schema: public; Owner: -
--

CREATE TYPE public.cart_status AS ENUM (
    'active',
    'converted',
    'abandoned'
);


--
-- Name: discount_type; Type: TYPE; Schema: public; Owner: -
--

CREATE TYPE public.discount_type AS ENUM (
    'percent',
    'fixed_amount'
);


--
-- Name: fulfillment_method; Type: TYPE; Schema: public; Owner: -
--

CREATE TYPE public.fulfillment_method AS ENUM (
    'pickup',
    'delivery'
);


--
-- Name: locale_code; Type: TYPE; Schema: public; Owner: -
--

CREATE TYPE public.locale_code AS ENUM (
    'id',
    'en'
);


--
-- Name: notification_channel; Type: TYPE; Schema: public; Owner: -
--

CREATE TYPE public.notification_channel AS ENUM (
    'email',
    'whatsapp'
);


--
-- Name: notification_status; Type: TYPE; Schema: public; Owner: -
--

CREATE TYPE public.notification_status AS ENUM (
    'queued',
    'sent',
    'delivered',
    'failed',
    'skipped'
);


--
-- Name: order_source; Type: TYPE; Schema: public; Owner: -
--

CREATE TYPE public.order_source AS ENUM (
    'web',
    'admin'
);


--
-- Name: order_status; Type: TYPE; Schema: public; Owner: -
--

CREATE TYPE public.order_status AS ENUM (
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


--
-- Name: payment_kind; Type: TYPE; Schema: public; Owner: -
--

CREATE TYPE public.payment_kind AS ENUM (
    'full',
    'deposit',
    'balance'
);


--
-- Name: payment_method; Type: TYPE; Schema: public; Owner: -
--

CREATE TYPE public.payment_method AS ENUM (
    'qris',
    'virtual_account',
    'ewallet',
    'card',
    'bank_transfer',
    'cash',
    'other'
);


--
-- Name: payment_provider; Type: TYPE; Schema: public; Owner: -
--

CREATE TYPE public.payment_provider AS ENUM (
    'xendit',
    'midtrans',
    'manual'
);


--
-- Name: payment_status; Type: TYPE; Schema: public; Owner: -
--

CREATE TYPE public.payment_status AS ENUM (
    'pending',
    'awaiting_verification',
    'succeeded',
    'failed',
    'expired',
    'cancelled'
);


--
-- Name: product_status; Type: TYPE; Schema: public; Owner: -
--

CREATE TYPE public.product_status AS ENUM (
    'draft',
    'active',
    'archived'
);


--
-- Name: proof_status; Type: TYPE; Schema: public; Owner: -
--

CREATE TYPE public.proof_status AS ENUM (
    'pending_review',
    'approved',
    'rejected'
);


--
-- Name: quota_state; Type: TYPE; Schema: public; Owner: -
--

CREATE TYPE public.quota_state AS ENUM (
    'none',
    'reserved',
    'sold',
    'released'
);


--
-- Name: refund_method; Type: TYPE; Schema: public; Owner: -
--

CREATE TYPE public.refund_method AS ENUM (
    'bank_transfer',
    'gateway',
    'cash',
    'other'
);


--
-- Name: refund_status; Type: TYPE; Schema: public; Owner: -
--

CREATE TYPE public.refund_status AS ENUM (
    'pending',
    'completed',
    'failed'
);


--
-- Name: review_status; Type: TYPE; Schema: public; Owner: -
--

CREATE TYPE public.review_status AS ENUM (
    'pending',
    'approved',
    'hidden'
);


--
-- Name: waitlist_status; Type: TYPE; Schema: public; Owner: -
--

CREATE TYPE public.waitlist_status AS ENUM (
    'waiting',
    'notified',
    'converted',
    'cancelled'
);


--
-- Name: expire_unpaid_orders(timestamp with time zone); Type: FUNCTION; Schema: public; Owner: -
--

CREATE FUNCTION public.expire_unpaid_orders(p_now timestamp with time zone DEFAULT now()) RETURNS integer
    LANGUAGE plpgsql
    AS $$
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


--
-- Name: mark_order_quota_sold(uuid); Type: FUNCTION; Schema: public; Owner: -
--

CREATE FUNCTION public.mark_order_quota_sold(p_order_id uuid) RETURNS void
    LANGUAGE plpgsql
    AS $$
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


--
-- Name: release_order_quota(uuid); Type: FUNCTION; Schema: public; Owner: -
--

CREATE FUNCTION public.release_order_quota(p_order_id uuid) RETURNS void
    LANGUAGE plpgsql
    AS $$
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


--
-- Name: reserve_order_quota(uuid); Type: FUNCTION; Schema: public; Owner: -
--

CREATE FUNCTION public.reserve_order_quota(p_order_id uuid) RETURNS void
    LANGUAGE plpgsql
    AS $$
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


--
-- Name: set_order_identifiers(); Type: FUNCTION; Schema: public; Owner: -
--

CREATE FUNCTION public.set_order_identifiers() RETURNS trigger
    LANGUAGE plpgsql
    AS $$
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


--
-- Name: set_updated_at(); Type: FUNCTION; Schema: public; Owner: -
--

CREATE FUNCTION public.set_updated_at() RETURNS trigger
    LANGUAGE plpgsql
    AS $$
BEGIN
  NEW.updated_at := now();
  RETURN NEW;
END $$;


SET default_tablespace = '';

SET default_table_access_method = heap;

--
-- Name: active_storage_attachments; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.active_storage_attachments (
    id uuid DEFAULT gen_random_uuid() NOT NULL,
    name character varying NOT NULL,
    record_type character varying NOT NULL,
    record_id uuid NOT NULL,
    blob_id uuid NOT NULL,
    created_at timestamp(6) without time zone NOT NULL
);


--
-- Name: active_storage_blobs; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.active_storage_blobs (
    id uuid DEFAULT gen_random_uuid() NOT NULL,
    key character varying NOT NULL,
    filename character varying NOT NULL,
    content_type character varying,
    metadata text,
    service_name character varying NOT NULL,
    byte_size bigint NOT NULL,
    checksum character varying,
    created_at timestamp(6) without time zone NOT NULL
);


--
-- Name: active_storage_variant_records; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.active_storage_variant_records (
    id uuid DEFAULT gen_random_uuid() NOT NULL,
    blob_id uuid NOT NULL,
    variation_digest character varying NOT NULL
);


--
-- Name: addresses; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.addresses (
    id uuid DEFAULT gen_random_uuid() NOT NULL,
    customer_id uuid NOT NULL,
    label character varying(40),
    recipient_name character varying(120) NOT NULL,
    recipient_phone character varying(20) NOT NULL,
    street_line text NOT NULL,
    district character varying(80),
    city character varying(80) NOT NULL,
    province character varying(80),
    postal_code character varying(10),
    latitude numeric(9,6),
    longitude numeric(9,6),
    delivery_zone_id uuid,
    notes text,
    is_default boolean DEFAULT false NOT NULL,
    created_at timestamp with time zone DEFAULT now() NOT NULL,
    updated_at timestamp with time zone DEFAULT now() NOT NULL,
    deleted_at timestamp with time zone
);


--
-- Name: TABLE addresses; Type: COMMENT; Schema: public; Owner: -
--

COMMENT ON TABLE public.addresses IS 'P2 (delivery is a pitch no-go for v1).';


--
-- Name: COLUMN addresses.label; Type: COMMENT; Schema: public; Owner: -
--

COMMENT ON COLUMN public.addresses.label IS 'e.g. Rumah, Kantor';


--
-- Name: COLUMN addresses.district; Type: COMMENT; Schema: public; Owner: -
--

COMMENT ON COLUMN public.addresses.district IS 'Kecamatan';


--
-- Name: COLUMN addresses.delivery_zone_id; Type: COMMENT; Schema: public; Owner: -
--

COMMENT ON COLUMN public.addresses.delivery_zone_id IS 'Resolved zone; null = outside all zones';


--
-- Name: COLUMN addresses.notes; Type: COMMENT; Schema: public; Owner: -
--

COMMENT ON COLUMN public.addresses.notes IS 'Landmarks, gate code';


--
-- Name: admin_users; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.admin_users (
    id uuid DEFAULT gen_random_uuid() NOT NULL,
    email character varying(254) NOT NULL,
    full_name character varying(120) NOT NULL,
    role public.admin_role DEFAULT 'staff'::public.admin_role NOT NULL,
    password_digest text,
    is_active boolean DEFAULT true NOT NULL,
    last_login_at timestamp with time zone,
    created_at timestamp with time zone DEFAULT now() NOT NULL,
    updated_at timestamp with time zone DEFAULT now() NOT NULL,
    deleted_at timestamp with time zone,
    CONSTRAINT chk_admin_email_lower CHECK (((email)::text = lower((email)::text)))
);


--
-- Name: TABLE admin_users; Type: COMMENT; Schema: public; Owner: -
--

COMMENT ON TABLE public.admin_users IS 'MVP (the owner). P1: staff. P2: courier. Rails adaptation: login throttling uses Rails rate_limit, not lockout columns.';


--
-- Name: COLUMN admin_users.email; Type: COMMENT; Schema: public; Owner: -
--

COMMENT ON COLUMN public.admin_users.email IS 'Stored lower-case';


--
-- Name: COLUMN admin_users.password_digest; Type: COMMENT; Schema: public; Owner: -
--

COMMENT ON COLUMN public.admin_users.password_digest IS 'Rails adaptation: bcrypt via has_secure_password';


--
-- Name: ar_internal_metadata; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.ar_internal_metadata (
    key character varying NOT NULL,
    value character varying,
    created_at timestamp(6) without time zone NOT NULL,
    updated_at timestamp(6) without time zone NOT NULL
);


--
-- Name: audit_logs; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.audit_logs (
    id uuid DEFAULT gen_random_uuid() NOT NULL,
    admin_user_id uuid,
    actor_type public.actor_type NOT NULL,
    action character varying(80) NOT NULL,
    entity_type character varying(60) NOT NULL,
    entity_id uuid,
    before jsonb,
    after jsonb,
    ip_address inet,
    user_agent text,
    created_at timestamp with time zone DEFAULT now() NOT NULL,
    updated_at timestamp with time zone DEFAULT now() NOT NULL
);


--
-- Name: TABLE audit_logs; Type: COMMENT; Schema: public; Owner: -
--

COMMENT ON TABLE public.audit_logs IS 'MVP. Append-only record of admin and system actions.';


--
-- Name: COLUMN audit_logs.action; Type: COMMENT; Schema: public; Owner: -
--

COMMENT ON COLUMN public.audit_logs.action IS 'e.g. order.status_changed, payment.verified, product.price_changed';


--
-- Name: batch_products; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.batch_products (
    id uuid DEFAULT gen_random_uuid() NOT NULL,
    batch_id uuid NOT NULL,
    product_variant_id uuid NOT NULL,
    price_override bigint,
    quota_qty integer,
    reserved_qty integer DEFAULT 0 NOT NULL,
    sold_qty integer DEFAULT 0 NOT NULL,
    is_available boolean DEFAULT true NOT NULL,
    sort_order integer DEFAULT 0 NOT NULL,
    created_at timestamp with time zone DEFAULT now() NOT NULL,
    updated_at timestamp with time zone DEFAULT now() NOT NULL,
    CONSTRAINT batch_products_price_override_check CHECK ((price_override >= 0)),
    CONSTRAINT batch_products_quota_qty_check CHECK ((quota_qty > 0)),
    CONSTRAINT chk_bp_no_oversell CHECK (((quota_qty IS NULL) OR ((reserved_qty + sold_qty) <= quota_qty))),
    CONSTRAINT chk_bp_nonneg CHECK (((reserved_qty >= 0) AND (sold_qty >= 0)))
);


--
-- Name: TABLE batch_products; Type: COMMENT; Schema: public; Owner: -
--

COMMENT ON TABLE public.batch_products IS 'MVP. The per-batch menu: which variants are offered, at what price, with optional quota.';


--
-- Name: COLUMN batch_products.price_override; Type: COMMENT; Schema: public; Owner: -
--

COMMENT ON COLUMN public.batch_products.price_override IS 'null = product_variants.price';


--
-- Name: COLUMN batch_products.quota_qty; Type: COMMENT; Schema: public; Owner: -
--

COMMENT ON COLUMN public.batch_products.quota_qty IS 'P1. Max items of this variant in this batch; null = only the per-date cap applies';


--
-- Name: COLUMN batch_products.is_available; Type: COMMENT; Schema: public; Owner: -
--

COMMENT ON COLUMN public.batch_products.is_available IS 'Owner can pull an item without deleting it';


--
-- Name: cart_items; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.cart_items (
    id uuid DEFAULT gen_random_uuid() NOT NULL,
    cart_id uuid NOT NULL,
    batch_product_id uuid NOT NULL,
    quantity integer NOT NULL,
    created_at timestamp with time zone DEFAULT now() NOT NULL,
    updated_at timestamp with time zone DEFAULT now() NOT NULL,
    CONSTRAINT cart_items_quantity_check CHECK ((quantity > 0))
);


--
-- Name: carts; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.carts (
    id uuid DEFAULT gen_random_uuid() NOT NULL,
    session_token character varying(64) NOT NULL,
    customer_id uuid,
    batch_id uuid,
    status public.cart_status DEFAULT 'active'::public.cart_status NOT NULL,
    converted_order_id uuid,
    expires_at timestamp with time zone NOT NULL,
    created_at timestamp with time zone DEFAULT now() NOT NULL,
    updated_at timestamp with time zone DEFAULT now() NOT NULL
);


--
-- Name: TABLE carts; Type: COMMENT; Schema: public; Owner: -
--

COMMENT ON TABLE public.carts IS 'MVP. A cart holds NO stock; quota is reserved only when the order is placed.';


--
-- Name: COLUMN carts.session_token; Type: COMMENT; Schema: public; Owner: -
--

COMMENT ON COLUMN public.carts.session_token IS 'Random value in an HttpOnly cookie';


--
-- Name: COLUMN carts.batch_id; Type: COMMENT; Schema: public; Owner: -
--

COMMENT ON COLUMN public.carts.batch_id IS 'A cart belongs to one batch';


--
-- Name: categories; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.categories (
    id uuid DEFAULT gen_random_uuid() NOT NULL,
    name character varying(80) NOT NULL,
    name_en character varying(80),
    slug character varying(100) NOT NULL,
    description text,
    description_en text,
    sort_order integer DEFAULT 0 NOT NULL,
    is_active boolean DEFAULT true NOT NULL,
    created_at timestamp with time zone DEFAULT now() NOT NULL,
    updated_at timestamp with time zone DEFAULT now() NOT NULL,
    deleted_at timestamp with time zone
);


--
-- Name: TABLE categories; Type: COMMENT; Schema: public; Owner: -
--

COMMENT ON TABLE public.categories IS 'P1. Optional grouping on the menu (e.g. Cookies, Kue Kering, Hampers).';


--
-- Name: COLUMN categories.name; Type: COMMENT; Schema: public; Owner: -
--

COMMENT ON COLUMN public.categories.name IS 'Indonesian (default locale)';


--
-- Name: COLUMN categories.name_en; Type: COMMENT; Schema: public; Owner: -
--

COMMENT ON COLUMN public.categories.name_en IS 'English; falls back to name';


--
-- Name: customers; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.customers (
    id uuid DEFAULT gen_random_uuid() NOT NULL,
    full_name character varying(120) NOT NULL,
    email character varying(254),
    phone character varying(20),
    preferred_locale public.locale_code DEFAULT 'id'::public.locale_code NOT NULL,
    whatsapp_opt_in boolean DEFAULT false NOT NULL,
    marketing_opt_in boolean DEFAULT false NOT NULL,
    email_verified_at timestamp with time zone,
    admin_note text,
    created_at timestamp with time zone DEFAULT now() NOT NULL,
    updated_at timestamp with time zone DEFAULT now() NOT NULL,
    deleted_at timestamp with time zone,
    CONSTRAINT chk_customer_contact CHECK (((email IS NOT NULL) OR (phone IS NOT NULL))),
    CONSTRAINT chk_customer_email_lower CHECK (((email IS NULL) OR ((email)::text = lower((email)::text))))
);


--
-- Name: TABLE customers; Type: COMMENT; Schema: public; Owner: -
--

COMMENT ON TABLE public.customers IS 'MVP. Created/matched at checkout by phone, then email (guest checkout). Accounts are P2.';


--
-- Name: COLUMN customers.email; Type: COMMENT; Schema: public; Owner: -
--

COMMENT ON COLUMN public.customers.email IS 'Stored lower-case';


--
-- Name: COLUMN customers.phone; Type: COMMENT; Schema: public; Owner: -
--

COMMENT ON COLUMN public.customers.phone IS 'E.164, e.g. +6281234567890 (WhatsApp number)';


--
-- Name: COLUMN customers.whatsapp_opt_in; Type: COMMENT; Schema: public; Owner: -
--

COMMENT ON COLUMN public.customers.whatsapp_opt_in IS 'Consent for transactional WhatsApp messages';


--
-- Name: COLUMN customers.email_verified_at; Type: COMMENT; Schema: public; Owner: -
--

COMMENT ON COLUMN public.customers.email_verified_at IS 'P2: set when the customer logs in by magic link';


--
-- Name: COLUMN customers.admin_note; Type: COMMENT; Schema: public; Owner: -
--

COMMENT ON COLUMN public.customers.admin_note IS 'Owner-only notes (e.g. "regular, likes extra choc")';


--
-- Name: COLUMN customers.deleted_at; Type: COMMENT; Schema: public; Owner: -
--

COMMENT ON COLUMN public.customers.deleted_at IS 'Soft delete; personal data is also anonymised on deletion requests';


--
-- Name: delivery_zones; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.delivery_zones (
    id uuid DEFAULT gen_random_uuid() NOT NULL,
    name character varying(80) NOT NULL,
    description text,
    postal_codes text[] DEFAULT '{}'::text[] NOT NULL,
    fee bigint NOT NULL,
    min_order_amount bigint DEFAULT 0 NOT NULL,
    is_active boolean DEFAULT true NOT NULL,
    sort_order integer DEFAULT 0 NOT NULL,
    created_at timestamp with time zone DEFAULT now() NOT NULL,
    updated_at timestamp with time zone DEFAULT now() NOT NULL,
    deleted_at timestamp with time zone,
    CONSTRAINT delivery_zones_fee_check CHECK ((fee >= 0)),
    CONSTRAINT delivery_zones_min_order_amount_check CHECK ((min_order_amount >= 0))
);


--
-- Name: TABLE delivery_zones; Type: COMMENT; Schema: public; Owner: -
--

COMMENT ON TABLE public.delivery_zones IS 'P2. Flat fee per zone; matched by postal code.';


--
-- Name: COLUMN delivery_zones.postal_codes; Type: COMMENT; Schema: public; Owner: -
--

COMMENT ON COLUMN public.delivery_zones.postal_codes IS 'Postal codes covered by this zone';


--
-- Name: COLUMN delivery_zones.fee; Type: COMMENT; Schema: public; Owner: -
--

COMMENT ON COLUMN public.delivery_zones.fee IS 'Flat delivery fee in IDR';


--
-- Name: fulfillment_dates; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.fulfillment_dates (
    id uuid DEFAULT gen_random_uuid() NOT NULL,
    batch_id uuid NOT NULL,
    fulfill_date date NOT NULL,
    capacity_units integer NOT NULL,
    reserved_units integer DEFAULT 0 NOT NULL,
    sold_units integer DEFAULT 0 NOT NULL,
    order_cutoff_at timestamp with time zone,
    pickup_note text,
    is_active boolean DEFAULT true NOT NULL,
    created_at timestamp with time zone DEFAULT now() NOT NULL,
    updated_at timestamp with time zone DEFAULT now() NOT NULL,
    CONSTRAINT chk_fd_no_oversell CHECK (((reserved_units + sold_units) <= capacity_units)),
    CONSTRAINT chk_fd_nonneg CHECK (((reserved_units >= 0) AND (sold_units >= 0))),
    CONSTRAINT fulfillment_dates_capacity_units_check CHECK ((capacity_units > 0))
);


--
-- Name: TABLE fulfillment_dates; Type: COMMENT; Schema: public; Owner: -
--

COMMENT ON TABLE public.fulfillment_dates IS 'MVP. The pitch cap per pickup date. remaining = capacity_units - reserved_units - sold_units. Hidden from customers when remaining < smallest item.';


--
-- Name: COLUMN fulfillment_dates.fulfill_date; Type: COMMENT; Schema: public; Owner: -
--

COMMENT ON COLUMN public.fulfillment_dates.fulfill_date IS 'Pickup (or delivery) day';


--
-- Name: COLUMN fulfillment_dates.capacity_units; Type: COMMENT; Schema: public; Owner: -
--

COMMENT ON COLUMN public.fulfillment_dates.capacity_units IS 'Max production units for this day ("12 dozen max for Saturday" = 144)';


--
-- Name: COLUMN fulfillment_dates.reserved_units; Type: COMMENT; Schema: public; Owner: -
--

COMMENT ON COLUMN public.fulfillment_dates.reserved_units IS 'Held by unpaid orders (pending_payment)';


--
-- Name: COLUMN fulfillment_dates.sold_units; Type: COMMENT; Schema: public; Owner: -
--

COMMENT ON COLUMN public.fulfillment_dates.sold_units IS 'Taken by paid orders';


--
-- Name: COLUMN fulfillment_dates.order_cutoff_at; Type: COMMENT; Schema: public; Owner: -
--

COMMENT ON COLUMN public.fulfillment_dates.order_cutoff_at IS 'Last moment to order for this day; null = batch closes_at';


--
-- Name: COLUMN fulfillment_dates.pickup_note; Type: COMMENT; Schema: public; Owner: -
--

COMMENT ON COLUMN public.fulfillment_dates.pickup_note IS 'Overrides settings.pickup_location for this day';


--
-- Name: fulfillment_slots; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.fulfillment_slots (
    id uuid DEFAULT gen_random_uuid() NOT NULL,
    fulfillment_date_id uuid NOT NULL,
    method public.fulfillment_method DEFAULT 'pickup'::public.fulfillment_method NOT NULL,
    starts_at time without time zone NOT NULL,
    ends_at time without time zone NOT NULL,
    max_orders integer,
    is_active boolean DEFAULT true NOT NULL,
    sort_order integer DEFAULT 0 NOT NULL,
    created_at timestamp with time zone DEFAULT now() NOT NULL,
    updated_at timestamp with time zone DEFAULT now() NOT NULL,
    CONSTRAINT chk_slot_times CHECK ((ends_at > starts_at)),
    CONSTRAINT fulfillment_slots_max_orders_check CHECK ((max_orders > 0))
);


--
-- Name: TABLE fulfillment_slots; Type: COMMENT; Schema: public; Owner: -
--

COMMENT ON TABLE public.fulfillment_slots IS 'P1. Time windows for pickup (and P2 delivery) on a fulfillment date. (Called delivery_slots in the brief.)';


--
-- Name: COLUMN fulfillment_slots.max_orders; Type: COMMENT; Schema: public; Owner: -
--

COMMENT ON COLUMN public.fulfillment_slots.max_orders IS 'null = no per-slot limit';


--
-- Name: notifications; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.notifications (
    id uuid DEFAULT gen_random_uuid() NOT NULL,
    order_id uuid,
    customer_id uuid,
    channel public.notification_channel NOT NULL,
    template_key character varying(60) NOT NULL,
    locale public.locale_code DEFAULT 'id'::public.locale_code NOT NULL,
    recipient character varying(254) NOT NULL,
    dedupe_key character varying(120),
    status public.notification_status DEFAULT 'queued'::public.notification_status NOT NULL,
    provider character varying(40),
    provider_message_id character varying(120),
    payload jsonb DEFAULT '{}'::jsonb NOT NULL,
    attempts integer DEFAULT 0 NOT NULL,
    send_after timestamp with time zone DEFAULT now() NOT NULL,
    sent_at timestamp with time zone,
    error_message text,
    created_at timestamp with time zone DEFAULT now() NOT NULL,
    updated_at timestamp with time zone DEFAULT now() NOT NULL
);


--
-- Name: TABLE notifications; Type: COMMENT; Schema: public; Owner: -
--

COMMENT ON TABLE public.notifications IS 'MVP (email). P1: WhatsApp API. Outbox: rows are written in the same transaction as the event, then sent by a worker.';


--
-- Name: COLUMN notifications.template_key; Type: COMMENT; Schema: public; Owner: -
--

COMMENT ON COLUMN public.notifications.template_key IS 'e.g. order_placed, payment_received, order_ready';


--
-- Name: COLUMN notifications.recipient; Type: COMMENT; Schema: public; Owner: -
--

COMMENT ON COLUMN public.notifications.recipient IS 'Email address or E.164 phone';


--
-- Name: COLUMN notifications.dedupe_key; Type: COMMENT; Schema: public; Owner: -
--

COMMENT ON COLUMN public.notifications.dedupe_key IS 'e.g. <order_id>:order_ready:email; stops double sends';


--
-- Name: order_items; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.order_items (
    id uuid DEFAULT gen_random_uuid() NOT NULL,
    order_id uuid NOT NULL,
    batch_product_id uuid NOT NULL,
    product_id uuid NOT NULL,
    product_variant_id uuid NOT NULL,
    product_name character varying(120) NOT NULL,
    variant_name character varying(80) NOT NULL,
    unit_price bigint NOT NULL,
    quantity integer NOT NULL,
    units_per_item integer NOT NULL,
    line_total bigint NOT NULL,
    created_at timestamp with time zone DEFAULT now() NOT NULL,
    updated_at timestamp with time zone DEFAULT now() NOT NULL,
    CONSTRAINT chk_item_total CHECK ((line_total = (unit_price * quantity))),
    CONSTRAINT order_items_quantity_check CHECK ((quantity > 0)),
    CONSTRAINT order_items_unit_price_check CHECK ((unit_price >= 0)),
    CONSTRAINT order_items_units_per_item_check CHECK ((units_per_item > 0))
);


--
-- Name: TABLE order_items; Type: COMMENT; Schema: public; Owner: -
--

COMMENT ON TABLE public.order_items IS 'MVP. Name and price are copied so later menu edits never change old orders.';


--
-- Name: COLUMN order_items.product_name; Type: COMMENT; Schema: public; Owner: -
--

COMMENT ON COLUMN public.order_items.product_name IS 'Snapshot';


--
-- Name: COLUMN order_items.variant_name; Type: COMMENT; Schema: public; Owner: -
--

COMMENT ON COLUMN public.order_items.variant_name IS 'Snapshot';


--
-- Name: COLUMN order_items.unit_price; Type: COMMENT; Schema: public; Owner: -
--

COMMENT ON COLUMN public.order_items.unit_price IS 'Snapshot of the effective price';


--
-- Name: COLUMN order_items.units_per_item; Type: COMMENT; Schema: public; Owner: -
--

COMMENT ON COLUMN public.order_items.units_per_item IS 'Snapshot; quantity * units_per_item = units held on the date';


--
-- Name: order_number_seq; Type: SEQUENCE; Schema: public; Owner: -
--

CREATE SEQUENCE public.order_number_seq
    START WITH 1001
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1;


--
-- Name: order_status_history; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.order_status_history (
    id uuid DEFAULT gen_random_uuid() NOT NULL,
    order_id uuid NOT NULL,
    from_status public.order_status,
    to_status public.order_status NOT NULL,
    actor_type public.actor_type NOT NULL,
    actor_admin_id uuid,
    note text,
    created_at timestamp with time zone DEFAULT now() NOT NULL,
    updated_at timestamp with time zone DEFAULT now() NOT NULL
);


--
-- Name: TABLE order_status_history; Type: COMMENT; Schema: public; Owner: -
--

COMMENT ON TABLE public.order_status_history IS 'MVP. Append-only. One row per status change.';


--
-- Name: COLUMN order_status_history.from_status; Type: COMMENT; Schema: public; Owner: -
--

COMMENT ON COLUMN public.order_status_history.from_status IS 'null for the first row';


--
-- Name: orders; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.orders (
    id uuid DEFAULT gen_random_uuid() NOT NULL,
    order_number character varying(20) NOT NULL,
    public_token character varying(64) NOT NULL,
    customer_id uuid NOT NULL,
    batch_id uuid NOT NULL,
    fulfillment_date_id uuid NOT NULL,
    fulfillment_slot_id uuid,
    fulfillment_method public.fulfillment_method DEFAULT 'pickup'::public.fulfillment_method NOT NULL,
    status public.order_status DEFAULT 'pending_payment'::public.order_status NOT NULL,
    quota_state public.quota_state DEFAULT 'none'::public.quota_state NOT NULL,
    source public.order_source DEFAULT 'web'::public.order_source NOT NULL,
    locale public.locale_code DEFAULT 'id'::public.locale_code NOT NULL,
    customer_name character varying(120) NOT NULL,
    customer_phone character varying(20),
    customer_email character varying(254),
    address_id uuid,
    delivery_zone_id uuid,
    delivery_address jsonb,
    currency character(3) DEFAULT 'IDR'::bpchar NOT NULL,
    subtotal_amount bigint NOT NULL,
    discount_amount bigint DEFAULT 0 NOT NULL,
    delivery_fee bigint DEFAULT 0 NOT NULL,
    total_amount bigint NOT NULL,
    amount_paid bigint DEFAULT 0 NOT NULL,
    amount_refunded bigint DEFAULT 0 NOT NULL,
    customer_note text,
    gift_message text,
    admin_note text,
    payment_due_at timestamp with time zone,
    paid_at timestamp with time zone,
    confirmed_at timestamp with time zone,
    ready_at timestamp with time zone,
    completed_at timestamp with time zone,
    cancelled_at timestamp with time zone,
    cancel_reason text,
    created_at timestamp with time zone DEFAULT now() NOT NULL,
    updated_at timestamp with time zone DEFAULT now() NOT NULL,
    CONSTRAINT chk_order_amounts_nonneg CHECK (((subtotal_amount >= 0) AND (discount_amount >= 0) AND (delivery_fee >= 0))),
    CONSTRAINT chk_order_contact CHECK (((customer_phone IS NOT NULL) OR (customer_email IS NOT NULL))),
    CONSTRAINT chk_order_delivery_address CHECK (((fulfillment_method = 'pickup'::public.fulfillment_method) OR (delivery_address IS NOT NULL))),
    CONSTRAINT chk_order_paid CHECK (((amount_paid >= 0) AND (amount_refunded >= 0) AND (amount_refunded <= amount_paid))),
    CONSTRAINT chk_order_total CHECK ((total_amount = ((subtotal_amount - discount_amount) + delivery_fee))),
    CONSTRAINT chk_order_total_nonneg CHECK ((total_amount >= 0))
);


--
-- Name: TABLE orders; Type: COMMENT; Schema: public; Owner: -
--

COMMENT ON TABLE public.orders IS 'MVP. Never hard-deleted; cancelled instead. amount owed = total_amount - amount_paid.';


--
-- Name: COLUMN orders.order_number; Type: COMMENT; Schema: public; Owner: -
--

COMMENT ON COLUMN public.orders.order_number IS 'Human-friendly, e.g. PO-000123 (set by trigger)';


--
-- Name: COLUMN orders.public_token; Type: COMMENT; Schema: public; Owner: -
--

COMMENT ON COLUMN public.orders.public_token IS 'Secret for the order-tracking link; never sequential';


--
-- Name: COLUMN orders.quota_state; Type: COMMENT; Schema: public; Owner: -
--

COMMENT ON COLUMN public.orders.quota_state IS 'Makes reserve/confirm/release idempotent';


--
-- Name: COLUMN orders.locale; Type: COMMENT; Schema: public; Owner: -
--

COMMENT ON COLUMN public.orders.locale IS 'Language for notifications';


--
-- Name: COLUMN orders.customer_name; Type: COMMENT; Schema: public; Owner: -
--

COMMENT ON COLUMN public.orders.customer_name IS 'Snapshot at checkout';


--
-- Name: COLUMN orders.customer_phone; Type: COMMENT; Schema: public; Owner: -
--

COMMENT ON COLUMN public.orders.customer_phone IS 'Snapshot at checkout (E.164)';


--
-- Name: COLUMN orders.customer_email; Type: COMMENT; Schema: public; Owner: -
--

COMMENT ON COLUMN public.orders.customer_email IS 'Snapshot at checkout';


--
-- Name: COLUMN orders.address_id; Type: COMMENT; Schema: public; Owner: -
--

COMMENT ON COLUMN public.orders.address_id IS 'P2';


--
-- Name: COLUMN orders.delivery_zone_id; Type: COMMENT; Schema: public; Owner: -
--

COMMENT ON COLUMN public.orders.delivery_zone_id IS 'P2';


--
-- Name: COLUMN orders.delivery_address; Type: COMMENT; Schema: public; Owner: -
--

COMMENT ON COLUMN public.orders.delivery_address IS 'P2. Snapshot of the address used';


--
-- Name: COLUMN orders.amount_paid; Type: COMMENT; Schema: public; Owner: -
--

COMMENT ON COLUMN public.orders.amount_paid IS 'Sum of succeeded payments';


--
-- Name: COLUMN orders.amount_refunded; Type: COMMENT; Schema: public; Owner: -
--

COMMENT ON COLUMN public.orders.amount_refunded IS 'Sum of completed refunds';


--
-- Name: COLUMN orders.gift_message; Type: COMMENT; Schema: public; Owner: -
--

COMMENT ON COLUMN public.orders.gift_message IS 'P1';


--
-- Name: COLUMN orders.payment_due_at; Type: COMMENT; Schema: public; Owner: -
--

COMMENT ON COLUMN public.orders.payment_due_at IS 'Reservation expiry; unpaid orders past this are auto-cancelled';


--
-- Name: payment_events; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.payment_events (
    id uuid DEFAULT gen_random_uuid() NOT NULL,
    provider public.payment_provider NOT NULL,
    provider_event_id character varying(120) NOT NULL,
    event_type character varying(80) NOT NULL,
    payment_id uuid,
    signature_valid boolean NOT NULL,
    payload jsonb NOT NULL,
    processed_at timestamp with time zone,
    processing_error text,
    created_at timestamp with time zone DEFAULT now() NOT NULL,
    updated_at timestamp with time zone DEFAULT now() NOT NULL
);


--
-- Name: TABLE payment_events; Type: COMMENT; Schema: public; Owner: -
--

COMMENT ON TABLE public.payment_events IS 'MVP. Suggested addition: raw webhook log; the unique key makes retried webhooks harmless.';


--
-- Name: COLUMN payment_events.provider_event_id; Type: COMMENT; Schema: public; Owner: -
--

COMMENT ON COLUMN public.payment_events.provider_event_id IS 'Webhook id from the gateway';


--
-- Name: payment_proofs; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.payment_proofs (
    id uuid DEFAULT gen_random_uuid() NOT NULL,
    payment_id uuid NOT NULL,
    sender_bank character varying(60),
    sender_account_name character varying(120),
    transfer_amount bigint,
    transferred_at timestamp with time zone,
    status public.proof_status DEFAULT 'pending_review'::public.proof_status NOT NULL,
    reviewed_by uuid,
    reviewed_at timestamp with time zone,
    rejection_reason text,
    created_at timestamp with time zone DEFAULT now() NOT NULL,
    updated_at timestamp with time zone DEFAULT now() NOT NULL,
    CONSTRAINT payment_proofs_transfer_amount_check CHECK ((transfer_amount > 0))
);


--
-- Name: TABLE payment_proofs; Type: COMMENT; Schema: public; Owner: -
--

COMMENT ON TABLE public.payment_proofs IS 'MVP (owner decision Q1). Transfer receipt uploaded by the customer for manual bank transfer. Rails adaptation: the file is an Active Storage attachment (blob holds key, content type, size).';


--
-- Name: payments; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.payments (
    id uuid DEFAULT gen_random_uuid() NOT NULL,
    order_id uuid NOT NULL,
    provider public.payment_provider NOT NULL,
    method public.payment_method,
    kind public.payment_kind DEFAULT 'full'::public.payment_kind NOT NULL,
    amount bigint NOT NULL,
    currency character(3) DEFAULT 'IDR'::bpchar NOT NULL,
    status public.payment_status DEFAULT 'pending'::public.payment_status NOT NULL,
    provider_payment_id character varying(100),
    checkout_url text,
    expires_at timestamp with time zone,
    paid_at timestamp with time zone,
    failure_reason text,
    verified_by uuid,
    verified_at timestamp with time zone,
    raw_response jsonb,
    created_at timestamp with time zone DEFAULT now() NOT NULL,
    updated_at timestamp with time zone DEFAULT now() NOT NULL,
    CONSTRAINT payments_amount_check CHECK ((amount > 0))
);


--
-- Name: TABLE payments; Type: COMMENT; Schema: public; Owner: -
--

COMMENT ON TABLE public.payments IS 'MVP (gateway). P1: manual bank transfer. An order can have several attempts; at most one succeeds per kind.';


--
-- Name: COLUMN payments.method; Type: COMMENT; Schema: public; Owner: -
--

COMMENT ON COLUMN public.payments.method IS 'Known once the customer pays';


--
-- Name: COLUMN payments.provider_payment_id; Type: COMMENT; Schema: public; Owner: -
--

COMMENT ON COLUMN public.payments.provider_payment_id IS 'Gateway invoice / transaction id';


--
-- Name: COLUMN payments.checkout_url; Type: COMMENT; Schema: public; Owner: -
--

COMMENT ON COLUMN public.payments.checkout_url IS 'Hosted payment page URL';


--
-- Name: COLUMN payments.verified_by; Type: COMMENT; Schema: public; Owner: -
--

COMMENT ON COLUMN public.payments.verified_by IS 'Manual transfers: who approved';


--
-- Name: COLUMN payments.raw_response; Type: COMMENT; Schema: public; Owner: -
--

COMMENT ON COLUMN public.payments.raw_response IS 'Last gateway response (no card data is ever stored)';


--
-- Name: preorder_batches; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.preorder_batches (
    id uuid DEFAULT gen_random_uuid() NOT NULL,
    name character varying(120) NOT NULL,
    name_en character varying(120),
    slug character varying(140) NOT NULL,
    description text,
    description_en text,
    status public.batch_status DEFAULT 'draft'::public.batch_status NOT NULL,
    opens_at timestamp with time zone NOT NULL,
    closes_at timestamp with time zone NOT NULL,
    payment_window_minutes integer,
    min_order_amount bigint,
    created_by uuid,
    created_at timestamp with time zone DEFAULT now() NOT NULL,
    updated_at timestamp with time zone DEFAULT now() NOT NULL,
    deleted_at timestamp with time zone,
    CONSTRAINT chk_batch_window CHECK ((closes_at > opens_at)),
    CONSTRAINT preorder_batches_min_order_amount_check CHECK ((min_order_amount >= 0)),
    CONSTRAINT preorder_batches_payment_window_minutes_check CHECK ((payment_window_minutes > 0))
);


--
-- Name: TABLE preorder_batches; Type: COMMENT; Schema: public; Owner: -
--

COMMENT ON TABLE public.preorder_batches IS 'MVP. A pre-order period with its own menu (batch_products) and pickup dates (fulfillment_dates).';


--
-- Name: COLUMN preorder_batches.name; Type: COMMENT; Schema: public; Owner: -
--

COMMENT ON COLUMN public.preorder_batches.name IS 'e.g. "Week 51", "Lebaran 2027"';


--
-- Name: COLUMN preorder_batches.opens_at; Type: COMMENT; Schema: public; Owner: -
--

COMMENT ON COLUMN public.preorder_batches.opens_at IS 'Ordering opens';


--
-- Name: COLUMN preorder_batches.closes_at; Type: COMMENT; Schema: public; Owner: -
--

COMMENT ON COLUMN public.preorder_batches.closes_at IS 'Ordering closes (default cutoff for all its dates)';


--
-- Name: COLUMN preorder_batches.payment_window_minutes; Type: COMMENT; Schema: public; Owner: -
--

COMMENT ON COLUMN public.preorder_batches.payment_window_minutes IS 'Overrides settings.payment_window_minutes';


--
-- Name: product_variants; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.product_variants (
    id uuid DEFAULT gen_random_uuid() NOT NULL,
    product_id uuid NOT NULL,
    name character varying(80) DEFAULT 'Standard'::character varying NOT NULL,
    name_en character varying(80),
    sku character varying(40),
    price bigint NOT NULL,
    units_per_item integer DEFAULT 1 NOT NULL,
    is_default boolean DEFAULT true NOT NULL,
    is_active boolean DEFAULT true NOT NULL,
    sort_order integer DEFAULT 0 NOT NULL,
    created_at timestamp with time zone DEFAULT now() NOT NULL,
    updated_at timestamp with time zone DEFAULT now() NOT NULL,
    deleted_at timestamp with time zone,
    CONSTRAINT product_variants_price_check CHECK ((price >= 0)),
    CONSTRAINT product_variants_units_per_item_check CHECK ((units_per_item > 0))
);


--
-- Name: TABLE product_variants; Type: COMMENT; Schema: public; Owner: -
--

COMMENT ON TABLE public.product_variants IS 'MVP (one default variant per product; admin UI hides variants). P1: several variants (sizes/boxes).';


--
-- Name: COLUMN product_variants.name; Type: COMMENT; Schema: public; Owner: -
--

COMMENT ON COLUMN public.product_variants.name IS 'e.g. "Box of 6", "Box of 12", "Jar 500g"';


--
-- Name: COLUMN product_variants.price; Type: COMMENT; Schema: public; Owner: -
--

COMMENT ON COLUMN public.product_variants.price IS 'IDR, whole rupiah';


--
-- Name: COLUMN product_variants.units_per_item; Type: COMMENT; Schema: public; Owner: -
--

COMMENT ON COLUMN public.product_variants.units_per_item IS 'Production units (pieces) one item uses; box of 12 = 12. Drives the per-date cap.';


--
-- Name: products; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.products (
    id uuid DEFAULT gen_random_uuid() NOT NULL,
    category_id uuid,
    name character varying(120) NOT NULL,
    name_en character varying(120),
    slug character varying(140) NOT NULL,
    description text,
    description_en text,
    ingredients text,
    allergens text[] DEFAULT '{}'::text[] NOT NULL,
    is_seasonal boolean DEFAULT false NOT NULL,
    status public.product_status DEFAULT 'draft'::public.product_status NOT NULL,
    sort_order integer DEFAULT 0 NOT NULL,
    created_at timestamp with time zone DEFAULT now() NOT NULL,
    updated_at timestamp with time zone DEFAULT now() NOT NULL,
    deleted_at timestamp with time zone
);


--
-- Name: TABLE products; Type: COMMENT; Schema: public; Owner: -
--

COMMENT ON TABLE public.products IS 'MVP. A flavour / menu item. Price lives on product_variants (every product has >= 1 variant).';


--
-- Name: COLUMN products.allergens; Type: COMMENT; Schema: public; Owner: -
--

COMMENT ON COLUMN public.products.allergens IS 'e.g. {gluten,dairy,egg,tree_nuts}';


--
-- Name: COLUMN products.is_seasonal; Type: COMMENT; Schema: public; Owner: -
--

COMMENT ON COLUMN public.products.is_seasonal IS 'Shown on the Seasonal page instead of Menu';


--
-- Name: promo_codes; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.promo_codes (
    id uuid DEFAULT gen_random_uuid() NOT NULL,
    code character varying(32) NOT NULL,
    description text,
    discount_type public.discount_type NOT NULL,
    discount_value integer NOT NULL,
    max_discount_amount bigint,
    min_subtotal_amount bigint DEFAULT 0 NOT NULL,
    starts_at timestamp with time zone,
    ends_at timestamp with time zone,
    usage_limit_total integer,
    usage_limit_per_customer integer,
    times_used integer DEFAULT 0 NOT NULL,
    batch_id uuid,
    is_active boolean DEFAULT true NOT NULL,
    created_at timestamp with time zone DEFAULT now() NOT NULL,
    updated_at timestamp with time zone DEFAULT now() NOT NULL,
    deleted_at timestamp with time zone,
    CONSTRAINT chk_promo_limit CHECK (((usage_limit_total IS NULL) OR (times_used <= usage_limit_total))),
    CONSTRAINT chk_promo_upper CHECK (((code)::text = upper((code)::text))),
    CONSTRAINT chk_promo_value CHECK (((discount_value > 0) AND ((discount_type <> 'percent'::public.discount_type) OR (discount_value <= 100)))),
    CONSTRAINT chk_promo_window CHECK (((ends_at IS NULL) OR (starts_at IS NULL) OR (ends_at > starts_at))),
    CONSTRAINT promo_codes_times_used_check CHECK ((times_used >= 0)),
    CONSTRAINT promo_codes_usage_limit_per_customer_check CHECK ((usage_limit_per_customer > 0)),
    CONSTRAINT promo_codes_usage_limit_total_check CHECK ((usage_limit_total > 0))
);


--
-- Name: TABLE promo_codes; Type: COMMENT; Schema: public; Owner: -
--

COMMENT ON TABLE public.promo_codes IS 'P2. Suggested addition.';


--
-- Name: COLUMN promo_codes.code; Type: COMMENT; Schema: public; Owner: -
--

COMMENT ON COLUMN public.promo_codes.code IS 'Stored upper-case';


--
-- Name: COLUMN promo_codes.discount_value; Type: COMMENT; Schema: public; Owner: -
--

COMMENT ON COLUMN public.promo_codes.discount_value IS 'percent: 1-100; fixed_amount: IDR';


--
-- Name: COLUMN promo_codes.max_discount_amount; Type: COMMENT; Schema: public; Owner: -
--

COMMENT ON COLUMN public.promo_codes.max_discount_amount IS 'Cap for percent discounts';


--
-- Name: COLUMN promo_codes.batch_id; Type: COMMENT; Schema: public; Owner: -
--

COMMENT ON COLUMN public.promo_codes.batch_id IS 'null = any batch';


--
-- Name: promo_redemptions; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.promo_redemptions (
    id uuid DEFAULT gen_random_uuid() NOT NULL,
    promo_code_id uuid NOT NULL,
    order_id uuid NOT NULL,
    customer_id uuid NOT NULL,
    discount_amount bigint NOT NULL,
    voided_at timestamp with time zone,
    created_at timestamp with time zone DEFAULT now() NOT NULL,
    updated_at timestamp with time zone DEFAULT now() NOT NULL,
    CONSTRAINT promo_redemptions_discount_amount_check CHECK ((discount_amount > 0))
);


--
-- Name: TABLE promo_redemptions; Type: COMMENT; Schema: public; Owner: -
--

COMMENT ON TABLE public.promo_redemptions IS 'P2.';


--
-- Name: COLUMN promo_redemptions.order_id; Type: COMMENT; Schema: public; Owner: -
--

COMMENT ON COLUMN public.promo_redemptions.order_id IS 'One code per order';


--
-- Name: COLUMN promo_redemptions.voided_at; Type: COMMENT; Schema: public; Owner: -
--

COMMENT ON COLUMN public.promo_redemptions.voided_at IS 'Set when the order is cancelled; frees the usage';


--
-- Name: refunds; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.refunds (
    id uuid DEFAULT gen_random_uuid() NOT NULL,
    order_id uuid NOT NULL,
    payment_id uuid,
    amount bigint NOT NULL,
    method public.refund_method NOT NULL,
    status public.refund_status DEFAULT 'pending'::public.refund_status NOT NULL,
    reason text NOT NULL,
    destination_details text,
    provider_refund_id character varying(100),
    processed_by uuid,
    processed_at timestamp with time zone,
    created_at timestamp with time zone DEFAULT now() NOT NULL,
    updated_at timestamp with time zone DEFAULT now() NOT NULL,
    CONSTRAINT refunds_amount_check CHECK ((amount > 0))
);


--
-- Name: TABLE refunds; Type: COMMENT; Schema: public; Owner: -
--

COMMENT ON TABLE public.refunds IS 'MVP as a manual record (pitch: "refunds handled manually by the owner"). P2: gateway refund API.';


--
-- Name: COLUMN refunds.destination_details; Type: COMMENT; Schema: public; Owner: -
--

COMMENT ON COLUMN public.refunds.destination_details IS 'Where the money went (bank + account), owner-only';


--
-- Name: reviews; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.reviews (
    id uuid DEFAULT gen_random_uuid() NOT NULL,
    order_id uuid NOT NULL,
    product_id uuid NOT NULL,
    customer_id uuid NOT NULL,
    rating smallint NOT NULL,
    comment text,
    status public.review_status DEFAULT 'pending'::public.review_status NOT NULL,
    admin_reply text,
    published_at timestamp with time zone,
    created_at timestamp with time zone DEFAULT now() NOT NULL,
    updated_at timestamp with time zone DEFAULT now() NOT NULL,
    CONSTRAINT reviews_rating_check CHECK (((rating >= 1) AND (rating <= 5)))
);


--
-- Name: TABLE reviews; Type: COMMENT; Schema: public; Owner: -
--

COMMENT ON TABLE public.reviews IS 'P2. Only for completed orders; owner approves before publishing.';


--
-- Name: schema_migrations; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.schema_migrations (
    version character varying NOT NULL
);


--
-- Name: sessions; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.sessions (
    id uuid DEFAULT gen_random_uuid() NOT NULL,
    admin_user_id uuid NOT NULL,
    ip_address character varying,
    user_agent text,
    created_at timestamp with time zone DEFAULT now() NOT NULL,
    updated_at timestamp with time zone DEFAULT now() NOT NULL
);


--
-- Name: TABLE sessions; Type: COMMENT; Schema: public; Owner: -
--

COMMENT ON TABLE public.sessions IS 'MVP. Rails adaptation: admin login sessions from the Rails authentication generator.';


--
-- Name: settings; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.settings (
    key character varying(80) NOT NULL,
    value jsonb NOT NULL,
    description text,
    updated_by uuid,
    created_at timestamp with time zone DEFAULT now() NOT NULL,
    updated_at timestamp with time zone DEFAULT now() NOT NULL
);


--
-- Name: TABLE settings; Type: COMMENT; Schema: public; Owner: -
--

COMMENT ON TABLE public.settings IS 'MVP. Shop-wide key/value config: store name, pickup location, WhatsApp number, bank accounts, payment window, FAQ/about text.';


--
-- Name: v_fulfillment_date_availability; Type: VIEW; Schema: public; Owner: -
--

CREATE VIEW public.v_fulfillment_date_availability AS
 SELECT fd.id AS fulfillment_date_id,
    fd.batch_id,
    fd.fulfill_date,
    fd.capacity_units,
    fd.reserved_units,
    fd.sold_units,
    ((fd.capacity_units - fd.reserved_units) - fd.sold_units) AS remaining_units,
    COALESCE(fd.order_cutoff_at, b.closes_at) AS cutoff_at,
    ((b.status = 'open'::public.batch_status) AND fd.is_active AND (now() >= b.opens_at) AND (now() < COALESCE(fd.order_cutoff_at, b.closes_at)) AND (((fd.capacity_units - fd.reserved_units) - fd.sold_units) > 0)) AS is_orderable
   FROM (public.fulfillment_dates fd
     JOIN public.preorder_batches b ON ((b.id = fd.batch_id)))
  WHERE (b.deleted_at IS NULL);


--
-- Name: v_packing_list; Type: VIEW; Schema: public; Owner: -
--

CREATE VIEW public.v_packing_list AS
SELECT
    NULL::uuid AS order_id,
    NULL::character varying(20) AS order_number,
    NULL::uuid AS batch_id,
    NULL::date AS fulfill_date,
    NULL::time without time zone AS slot_starts_at,
    NULL::public.fulfillment_method AS fulfillment_method,
    NULL::public.order_status AS status,
    NULL::character varying(120) AS customer_name,
    NULL::character varying(20) AS customer_phone,
    NULL::text AS gift_message,
    NULL::text AS customer_note,
    NULL::text AS items,
    NULL::bigint AS amount_owed;


--
-- Name: v_production_list; Type: VIEW; Schema: public; Owner: -
--

CREATE VIEW public.v_production_list AS
 SELECT o.batch_id,
    fd.fulfill_date,
    oi.product_variant_id,
    oi.product_name,
    oi.variant_name,
    sum(oi.quantity) FILTER (WHERE (o.status = ANY (ARRAY['paid'::public.order_status, 'confirmed'::public.order_status, 'in_production'::public.order_status, 'ready'::public.order_status]))) AS qty_to_bake,
    sum((oi.quantity * oi.units_per_item)) FILTER (WHERE (o.status = ANY (ARRAY['paid'::public.order_status, 'confirmed'::public.order_status, 'in_production'::public.order_status, 'ready'::public.order_status]))) AS units_to_bake,
    sum(oi.quantity) FILTER (WHERE (o.status = 'pending_payment'::public.order_status)) AS qty_awaiting_payment
   FROM ((public.orders o
     JOIN public.order_items oi ON ((oi.order_id = o.id)))
     JOIN public.fulfillment_dates fd ON ((fd.id = o.fulfillment_date_id)))
  WHERE (o.status = ANY (ARRAY['pending_payment'::public.order_status, 'paid'::public.order_status, 'confirmed'::public.order_status, 'in_production'::public.order_status, 'ready'::public.order_status]))
  GROUP BY o.batch_id, fd.fulfill_date, oi.product_variant_id, oi.product_name, oi.variant_name;


--
-- Name: v_quota_drift; Type: VIEW; Schema: public; Owner: -
--

CREATE VIEW public.v_quota_drift AS
 SELECT fd.id AS fulfillment_date_id,
    fd.reserved_units,
    COALESCE(x.reserved, (0)::bigint) AS expected_reserved,
    fd.sold_units,
    COALESCE(x.sold, (0)::bigint) AS expected_sold
   FROM (public.fulfillment_dates fd
     LEFT JOIN ( SELECT o.fulfillment_date_id,
            sum((oi.quantity * oi.units_per_item)) FILTER (WHERE (o.quota_state = 'reserved'::public.quota_state)) AS reserved,
            sum((oi.quantity * oi.units_per_item)) FILTER (WHERE (o.quota_state = 'sold'::public.quota_state)) AS sold
           FROM (public.orders o
             JOIN public.order_items oi ON ((oi.order_id = o.id)))
          GROUP BY o.fulfillment_date_id) x ON ((x.fulfillment_date_id = fd.id)))
  WHERE ((fd.reserved_units <> COALESCE(x.reserved, (0)::bigint)) OR (fd.sold_units <> COALESCE(x.sold, (0)::bigint)));


--
-- Name: waitlist_entries; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.waitlist_entries (
    id uuid DEFAULT gen_random_uuid() NOT NULL,
    batch_id uuid NOT NULL,
    fulfillment_date_id uuid,
    product_variant_id uuid,
    customer_id uuid,
    name character varying(120) NOT NULL,
    phone character varying(20),
    email character varying(254),
    quantity_wanted integer DEFAULT 1 NOT NULL,
    status public.waitlist_status DEFAULT 'waiting'::public.waitlist_status NOT NULL,
    notified_at timestamp with time zone,
    created_at timestamp with time zone DEFAULT now() NOT NULL,
    updated_at timestamp with time zone DEFAULT now() NOT NULL,
    CONSTRAINT chk_wl_contact CHECK (((phone IS NOT NULL) OR (email IS NOT NULL))),
    CONSTRAINT waitlist_entries_quantity_wanted_check CHECK ((quantity_wanted > 0))
);


--
-- Name: TABLE waitlist_entries; Type: COMMENT; Schema: public; Owner: -
--

COMMENT ON TABLE public.waitlist_entries IS 'P2. "Notify me" when a sold-out date/item frees up or the next batch opens.';


--
-- Name: active_storage_attachments active_storage_attachments_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.active_storage_attachments
    ADD CONSTRAINT active_storage_attachments_pkey PRIMARY KEY (id);


--
-- Name: active_storage_blobs active_storage_blobs_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.active_storage_blobs
    ADD CONSTRAINT active_storage_blobs_pkey PRIMARY KEY (id);


--
-- Name: active_storage_variant_records active_storage_variant_records_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.active_storage_variant_records
    ADD CONSTRAINT active_storage_variant_records_pkey PRIMARY KEY (id);


--
-- Name: addresses addresses_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.addresses
    ADD CONSTRAINT addresses_pkey PRIMARY KEY (id);


--
-- Name: admin_users admin_users_email_key; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.admin_users
    ADD CONSTRAINT admin_users_email_key UNIQUE (email);


--
-- Name: admin_users admin_users_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.admin_users
    ADD CONSTRAINT admin_users_pkey PRIMARY KEY (id);


--
-- Name: ar_internal_metadata ar_internal_metadata_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.ar_internal_metadata
    ADD CONSTRAINT ar_internal_metadata_pkey PRIMARY KEY (key);


--
-- Name: audit_logs audit_logs_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.audit_logs
    ADD CONSTRAINT audit_logs_pkey PRIMARY KEY (id);


--
-- Name: batch_products batch_products_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.batch_products
    ADD CONSTRAINT batch_products_pkey PRIMARY KEY (id);


--
-- Name: cart_items cart_items_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.cart_items
    ADD CONSTRAINT cart_items_pkey PRIMARY KEY (id);


--
-- Name: carts carts_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.carts
    ADD CONSTRAINT carts_pkey PRIMARY KEY (id);


--
-- Name: carts carts_session_token_key; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.carts
    ADD CONSTRAINT carts_session_token_key UNIQUE (session_token);


--
-- Name: categories categories_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.categories
    ADD CONSTRAINT categories_pkey PRIMARY KEY (id);


--
-- Name: categories categories_slug_key; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.categories
    ADD CONSTRAINT categories_slug_key UNIQUE (slug);


--
-- Name: customers customers_email_key; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.customers
    ADD CONSTRAINT customers_email_key UNIQUE (email);


--
-- Name: customers customers_phone_key; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.customers
    ADD CONSTRAINT customers_phone_key UNIQUE (phone);


--
-- Name: customers customers_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.customers
    ADD CONSTRAINT customers_pkey PRIMARY KEY (id);


--
-- Name: delivery_zones delivery_zones_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.delivery_zones
    ADD CONSTRAINT delivery_zones_pkey PRIMARY KEY (id);


--
-- Name: fulfillment_dates fulfillment_dates_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.fulfillment_dates
    ADD CONSTRAINT fulfillment_dates_pkey PRIMARY KEY (id);


--
-- Name: fulfillment_slots fulfillment_slots_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.fulfillment_slots
    ADD CONSTRAINT fulfillment_slots_pkey PRIMARY KEY (id);


--
-- Name: notifications notifications_dedupe_key_key; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.notifications
    ADD CONSTRAINT notifications_dedupe_key_key UNIQUE (dedupe_key);


--
-- Name: notifications notifications_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.notifications
    ADD CONSTRAINT notifications_pkey PRIMARY KEY (id);


--
-- Name: order_items order_items_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.order_items
    ADD CONSTRAINT order_items_pkey PRIMARY KEY (id);


--
-- Name: order_status_history order_status_history_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.order_status_history
    ADD CONSTRAINT order_status_history_pkey PRIMARY KEY (id);


--
-- Name: orders orders_order_number_key; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.orders
    ADD CONSTRAINT orders_order_number_key UNIQUE (order_number);


--
-- Name: orders orders_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.orders
    ADD CONSTRAINT orders_pkey PRIMARY KEY (id);


--
-- Name: orders orders_public_token_key; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.orders
    ADD CONSTRAINT orders_public_token_key UNIQUE (public_token);


--
-- Name: payment_events payment_events_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.payment_events
    ADD CONSTRAINT payment_events_pkey PRIMARY KEY (id);


--
-- Name: payment_proofs payment_proofs_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.payment_proofs
    ADD CONSTRAINT payment_proofs_pkey PRIMARY KEY (id);


--
-- Name: payments payments_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.payments
    ADD CONSTRAINT payments_pkey PRIMARY KEY (id);


--
-- Name: preorder_batches preorder_batches_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.preorder_batches
    ADD CONSTRAINT preorder_batches_pkey PRIMARY KEY (id);


--
-- Name: preorder_batches preorder_batches_slug_key; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.preorder_batches
    ADD CONSTRAINT preorder_batches_slug_key UNIQUE (slug);


--
-- Name: product_variants product_variants_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.product_variants
    ADD CONSTRAINT product_variants_pkey PRIMARY KEY (id);


--
-- Name: product_variants product_variants_sku_key; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.product_variants
    ADD CONSTRAINT product_variants_sku_key UNIQUE (sku);


--
-- Name: products products_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.products
    ADD CONSTRAINT products_pkey PRIMARY KEY (id);


--
-- Name: products products_slug_key; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.products
    ADD CONSTRAINT products_slug_key UNIQUE (slug);


--
-- Name: promo_codes promo_codes_code_key; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.promo_codes
    ADD CONSTRAINT promo_codes_code_key UNIQUE (code);


--
-- Name: promo_codes promo_codes_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.promo_codes
    ADD CONSTRAINT promo_codes_pkey PRIMARY KEY (id);


--
-- Name: promo_redemptions promo_redemptions_order_id_key; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.promo_redemptions
    ADD CONSTRAINT promo_redemptions_order_id_key UNIQUE (order_id);


--
-- Name: promo_redemptions promo_redemptions_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.promo_redemptions
    ADD CONSTRAINT promo_redemptions_pkey PRIMARY KEY (id);


--
-- Name: refunds refunds_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.refunds
    ADD CONSTRAINT refunds_pkey PRIMARY KEY (id);


--
-- Name: reviews reviews_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.reviews
    ADD CONSTRAINT reviews_pkey PRIMARY KEY (id);


--
-- Name: schema_migrations schema_migrations_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.schema_migrations
    ADD CONSTRAINT schema_migrations_pkey PRIMARY KEY (version);


--
-- Name: sessions sessions_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.sessions
    ADD CONSTRAINT sessions_pkey PRIMARY KEY (id);


--
-- Name: settings settings_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.settings
    ADD CONSTRAINT settings_pkey PRIMARY KEY (key);


--
-- Name: waitlist_entries waitlist_entries_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.waitlist_entries
    ADD CONSTRAINT waitlist_entries_pkey PRIMARY KEY (id);


--
-- Name: index_active_storage_attachments_on_blob_id; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX index_active_storage_attachments_on_blob_id ON public.active_storage_attachments USING btree (blob_id);


--
-- Name: index_active_storage_attachments_uniqueness; Type: INDEX; Schema: public; Owner: -
--

CREATE UNIQUE INDEX index_active_storage_attachments_uniqueness ON public.active_storage_attachments USING btree (record_type, record_id, name, blob_id);


--
-- Name: index_active_storage_blobs_on_key; Type: INDEX; Schema: public; Owner: -
--

CREATE UNIQUE INDEX index_active_storage_blobs_on_key ON public.active_storage_blobs USING btree (key);


--
-- Name: index_active_storage_variant_records_uniqueness; Type: INDEX; Schema: public; Owner: -
--

CREATE UNIQUE INDEX index_active_storage_variant_records_uniqueness ON public.active_storage_variant_records USING btree (blob_id, variation_digest);


--
-- Name: ix_addresses_customer; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX ix_addresses_customer ON public.addresses USING btree (customer_id);


--
-- Name: ix_audit_created; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX ix_audit_created ON public.audit_logs USING btree (created_at);


--
-- Name: ix_audit_entity; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX ix_audit_entity ON public.audit_logs USING btree (entity_type, entity_id);


--
-- Name: ix_batches_open; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX ix_batches_open ON public.preorder_batches USING btree (status, opens_at, closes_at);


--
-- Name: ix_bp_variant; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX ix_bp_variant ON public.batch_products USING btree (product_variant_id);


--
-- Name: ix_carts_cleanup; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX ix_carts_cleanup ON public.carts USING btree (status, expires_at);


--
-- Name: ix_fd_date; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX ix_fd_date ON public.fulfillment_dates USING btree (fulfill_date);


--
-- Name: ix_notifications_order; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX ix_notifications_order ON public.notifications USING btree (order_id);


--
-- Name: ix_notifications_queue; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX ix_notifications_queue ON public.notifications USING btree (status, send_after);


--
-- Name: ix_order_items_variant; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX ix_order_items_variant ON public.order_items USING btree (product_variant_id);


--
-- Name: ix_orders_batch_status; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX ix_orders_batch_status ON public.orders USING btree (batch_id, status);


--
-- Name: ix_orders_customer_history; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX ix_orders_customer_history ON public.orders USING btree (customer_id, created_at);


--
-- Name: ix_orders_date_status; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX ix_orders_date_status ON public.orders USING btree (fulfillment_date_id, status);


--
-- Name: ix_orders_expiry; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX ix_orders_expiry ON public.orders USING btree (status, payment_due_at);


--
-- Name: ix_orders_status_created; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX ix_orders_status_created ON public.orders USING btree (status, created_at);


--
-- Name: ix_osh_order; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX ix_osh_order ON public.order_status_history USING btree (order_id, created_at);


--
-- Name: ix_payment_events_payment; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX ix_payment_events_payment ON public.payment_events USING btree (payment_id);


--
-- Name: ix_payments_order; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX ix_payments_order ON public.payments USING btree (order_id, status);


--
-- Name: ix_payments_status_expiry; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX ix_payments_status_expiry ON public.payments USING btree (status, expires_at);


--
-- Name: ix_product_variants_product; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX ix_product_variants_product ON public.product_variants USING btree (product_id);


--
-- Name: ix_products_category; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX ix_products_category ON public.products USING btree (category_id);


--
-- Name: ix_products_status_seasonal; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX ix_products_status_seasonal ON public.products USING btree (status, is_seasonal);


--
-- Name: ix_proofs_payment; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX ix_proofs_payment ON public.payment_proofs USING btree (payment_id);


--
-- Name: ix_proofs_review_queue; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX ix_proofs_review_queue ON public.payment_proofs USING btree (status, created_at);


--
-- Name: ix_redemptions_code_customer; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX ix_redemptions_code_customer ON public.promo_redemptions USING btree (promo_code_id, customer_id);


--
-- Name: ix_refunds_order; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX ix_refunds_order ON public.refunds USING btree (order_id);


--
-- Name: ix_reviews_product; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX ix_reviews_product ON public.reviews USING btree (product_id, status);


--
-- Name: ix_sessions_admin_user; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX ix_sessions_admin_user ON public.sessions USING btree (admin_user_id);


--
-- Name: ix_wl_batch_status; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX ix_wl_batch_status ON public.waitlist_entries USING btree (batch_id, status, created_at);


--
-- Name: uq_bp_batch_variant; Type: INDEX; Schema: public; Owner: -
--

CREATE UNIQUE INDEX uq_bp_batch_variant ON public.batch_products USING btree (batch_id, product_variant_id);


--
-- Name: uq_cart_item; Type: INDEX; Schema: public; Owner: -
--

CREATE UNIQUE INDEX uq_cart_item ON public.cart_items USING btree (cart_id, batch_product_id);


--
-- Name: uq_fd_batch_date; Type: INDEX; Schema: public; Owner: -
--

CREATE UNIQUE INDEX uq_fd_batch_date ON public.fulfillment_dates USING btree (batch_id, fulfill_date);


--
-- Name: uq_order_item; Type: INDEX; Schema: public; Owner: -
--

CREATE UNIQUE INDEX uq_order_item ON public.order_items USING btree (order_id, batch_product_id);


--
-- Name: uq_payment_event; Type: INDEX; Schema: public; Owner: -
--

CREATE UNIQUE INDEX uq_payment_event ON public.payment_events USING btree (provider, provider_event_id);


--
-- Name: uq_payment_provider_ref; Type: INDEX; Schema: public; Owner: -
--

CREATE UNIQUE INDEX uq_payment_provider_ref ON public.payments USING btree (provider, provider_payment_id);


--
-- Name: uq_review_order_product; Type: INDEX; Schema: public; Owner: -
--

CREATE UNIQUE INDEX uq_review_order_product ON public.reviews USING btree (order_id, product_id);


--
-- Name: uq_slot; Type: INDEX; Schema: public; Owner: -
--

CREATE UNIQUE INDEX uq_slot ON public.fulfillment_slots USING btree (fulfillment_date_id, method, starts_at);


--
-- Name: v_packing_list _RETURN; Type: RULE; Schema: public; Owner: -
--

CREATE OR REPLACE VIEW public.v_packing_list AS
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
    string_agg((((oi.quantity || ' x '::text) || (oi.product_name)::text) ||
        CASE
            WHEN ((oi.variant_name)::text <> 'Standard'::text) THEN ((' ('::text || (oi.variant_name)::text) || ')'::text)
            ELSE ''::text
        END), ', '::text ORDER BY oi.product_name) AS items,
    (o.total_amount - o.amount_paid) AS amount_owed
   FROM (((public.orders o
     JOIN public.order_items oi ON ((oi.order_id = o.id)))
     JOIN public.fulfillment_dates fd ON ((fd.id = o.fulfillment_date_id)))
     LEFT JOIN public.fulfillment_slots fs ON ((fs.id = o.fulfillment_slot_id)))
  WHERE (o.status = ANY (ARRAY['paid'::public.order_status, 'confirmed'::public.order_status, 'in_production'::public.order_status, 'ready'::public.order_status, 'out_for_delivery'::public.order_status]))
  GROUP BY o.id, fd.fulfill_date, fs.starts_at;


--
-- Name: addresses trg_addresses_updated_at; Type: TRIGGER; Schema: public; Owner: -
--

CREATE TRIGGER trg_addresses_updated_at BEFORE UPDATE ON public.addresses FOR EACH ROW EXECUTE FUNCTION public.set_updated_at();


--
-- Name: admin_users trg_admin_users_updated_at; Type: TRIGGER; Schema: public; Owner: -
--

CREATE TRIGGER trg_admin_users_updated_at BEFORE UPDATE ON public.admin_users FOR EACH ROW EXECUTE FUNCTION public.set_updated_at();


--
-- Name: ar_internal_metadata trg_ar_internal_metadata_updated_at; Type: TRIGGER; Schema: public; Owner: -
--

CREATE TRIGGER trg_ar_internal_metadata_updated_at BEFORE UPDATE ON public.ar_internal_metadata FOR EACH ROW EXECUTE FUNCTION public.set_updated_at();


--
-- Name: audit_logs trg_audit_logs_updated_at; Type: TRIGGER; Schema: public; Owner: -
--

CREATE TRIGGER trg_audit_logs_updated_at BEFORE UPDATE ON public.audit_logs FOR EACH ROW EXECUTE FUNCTION public.set_updated_at();


--
-- Name: batch_products trg_batch_products_updated_at; Type: TRIGGER; Schema: public; Owner: -
--

CREATE TRIGGER trg_batch_products_updated_at BEFORE UPDATE ON public.batch_products FOR EACH ROW EXECUTE FUNCTION public.set_updated_at();


--
-- Name: cart_items trg_cart_items_updated_at; Type: TRIGGER; Schema: public; Owner: -
--

CREATE TRIGGER trg_cart_items_updated_at BEFORE UPDATE ON public.cart_items FOR EACH ROW EXECUTE FUNCTION public.set_updated_at();


--
-- Name: carts trg_carts_updated_at; Type: TRIGGER; Schema: public; Owner: -
--

CREATE TRIGGER trg_carts_updated_at BEFORE UPDATE ON public.carts FOR EACH ROW EXECUTE FUNCTION public.set_updated_at();


--
-- Name: categories trg_categories_updated_at; Type: TRIGGER; Schema: public; Owner: -
--

CREATE TRIGGER trg_categories_updated_at BEFORE UPDATE ON public.categories FOR EACH ROW EXECUTE FUNCTION public.set_updated_at();


--
-- Name: customers trg_customers_updated_at; Type: TRIGGER; Schema: public; Owner: -
--

CREATE TRIGGER trg_customers_updated_at BEFORE UPDATE ON public.customers FOR EACH ROW EXECUTE FUNCTION public.set_updated_at();


--
-- Name: delivery_zones trg_delivery_zones_updated_at; Type: TRIGGER; Schema: public; Owner: -
--

CREATE TRIGGER trg_delivery_zones_updated_at BEFORE UPDATE ON public.delivery_zones FOR EACH ROW EXECUTE FUNCTION public.set_updated_at();


--
-- Name: fulfillment_dates trg_fulfillment_dates_updated_at; Type: TRIGGER; Schema: public; Owner: -
--

CREATE TRIGGER trg_fulfillment_dates_updated_at BEFORE UPDATE ON public.fulfillment_dates FOR EACH ROW EXECUTE FUNCTION public.set_updated_at();


--
-- Name: fulfillment_slots trg_fulfillment_slots_updated_at; Type: TRIGGER; Schema: public; Owner: -
--

CREATE TRIGGER trg_fulfillment_slots_updated_at BEFORE UPDATE ON public.fulfillment_slots FOR EACH ROW EXECUTE FUNCTION public.set_updated_at();


--
-- Name: notifications trg_notifications_updated_at; Type: TRIGGER; Schema: public; Owner: -
--

CREATE TRIGGER trg_notifications_updated_at BEFORE UPDATE ON public.notifications FOR EACH ROW EXECUTE FUNCTION public.set_updated_at();


--
-- Name: order_items trg_order_items_updated_at; Type: TRIGGER; Schema: public; Owner: -
--

CREATE TRIGGER trg_order_items_updated_at BEFORE UPDATE ON public.order_items FOR EACH ROW EXECUTE FUNCTION public.set_updated_at();


--
-- Name: order_status_history trg_order_status_history_updated_at; Type: TRIGGER; Schema: public; Owner: -
--

CREATE TRIGGER trg_order_status_history_updated_at BEFORE UPDATE ON public.order_status_history FOR EACH ROW EXECUTE FUNCTION public.set_updated_at();


--
-- Name: orders trg_orders_identifiers; Type: TRIGGER; Schema: public; Owner: -
--

CREATE TRIGGER trg_orders_identifiers BEFORE INSERT ON public.orders FOR EACH ROW EXECUTE FUNCTION public.set_order_identifiers();


--
-- Name: orders trg_orders_updated_at; Type: TRIGGER; Schema: public; Owner: -
--

CREATE TRIGGER trg_orders_updated_at BEFORE UPDATE ON public.orders FOR EACH ROW EXECUTE FUNCTION public.set_updated_at();


--
-- Name: payment_events trg_payment_events_updated_at; Type: TRIGGER; Schema: public; Owner: -
--

CREATE TRIGGER trg_payment_events_updated_at BEFORE UPDATE ON public.payment_events FOR EACH ROW EXECUTE FUNCTION public.set_updated_at();


--
-- Name: payment_proofs trg_payment_proofs_updated_at; Type: TRIGGER; Schema: public; Owner: -
--

CREATE TRIGGER trg_payment_proofs_updated_at BEFORE UPDATE ON public.payment_proofs FOR EACH ROW EXECUTE FUNCTION public.set_updated_at();


--
-- Name: payments trg_payments_updated_at; Type: TRIGGER; Schema: public; Owner: -
--

CREATE TRIGGER trg_payments_updated_at BEFORE UPDATE ON public.payments FOR EACH ROW EXECUTE FUNCTION public.set_updated_at();


--
-- Name: preorder_batches trg_preorder_batches_updated_at; Type: TRIGGER; Schema: public; Owner: -
--

CREATE TRIGGER trg_preorder_batches_updated_at BEFORE UPDATE ON public.preorder_batches FOR EACH ROW EXECUTE FUNCTION public.set_updated_at();


--
-- Name: product_variants trg_product_variants_updated_at; Type: TRIGGER; Schema: public; Owner: -
--

CREATE TRIGGER trg_product_variants_updated_at BEFORE UPDATE ON public.product_variants FOR EACH ROW EXECUTE FUNCTION public.set_updated_at();


--
-- Name: products trg_products_updated_at; Type: TRIGGER; Schema: public; Owner: -
--

CREATE TRIGGER trg_products_updated_at BEFORE UPDATE ON public.products FOR EACH ROW EXECUTE FUNCTION public.set_updated_at();


--
-- Name: promo_codes trg_promo_codes_updated_at; Type: TRIGGER; Schema: public; Owner: -
--

CREATE TRIGGER trg_promo_codes_updated_at BEFORE UPDATE ON public.promo_codes FOR EACH ROW EXECUTE FUNCTION public.set_updated_at();


--
-- Name: promo_redemptions trg_promo_redemptions_updated_at; Type: TRIGGER; Schema: public; Owner: -
--

CREATE TRIGGER trg_promo_redemptions_updated_at BEFORE UPDATE ON public.promo_redemptions FOR EACH ROW EXECUTE FUNCTION public.set_updated_at();


--
-- Name: refunds trg_refunds_updated_at; Type: TRIGGER; Schema: public; Owner: -
--

CREATE TRIGGER trg_refunds_updated_at BEFORE UPDATE ON public.refunds FOR EACH ROW EXECUTE FUNCTION public.set_updated_at();


--
-- Name: reviews trg_reviews_updated_at; Type: TRIGGER; Schema: public; Owner: -
--

CREATE TRIGGER trg_reviews_updated_at BEFORE UPDATE ON public.reviews FOR EACH ROW EXECUTE FUNCTION public.set_updated_at();


--
-- Name: sessions trg_sessions_updated_at; Type: TRIGGER; Schema: public; Owner: -
--

CREATE TRIGGER trg_sessions_updated_at BEFORE UPDATE ON public.sessions FOR EACH ROW EXECUTE FUNCTION public.set_updated_at();


--
-- Name: settings trg_settings_updated_at; Type: TRIGGER; Schema: public; Owner: -
--

CREATE TRIGGER trg_settings_updated_at BEFORE UPDATE ON public.settings FOR EACH ROW EXECUTE FUNCTION public.set_updated_at();


--
-- Name: waitlist_entries trg_waitlist_entries_updated_at; Type: TRIGGER; Schema: public; Owner: -
--

CREATE TRIGGER trg_waitlist_entries_updated_at BEFORE UPDATE ON public.waitlist_entries FOR EACH ROW EXECUTE FUNCTION public.set_updated_at();


--
-- Name: addresses addresses_customer_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.addresses
    ADD CONSTRAINT addresses_customer_id_fkey FOREIGN KEY (customer_id) REFERENCES public.customers(id) DEFERRABLE;


--
-- Name: addresses addresses_delivery_zone_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.addresses
    ADD CONSTRAINT addresses_delivery_zone_id_fkey FOREIGN KEY (delivery_zone_id) REFERENCES public.delivery_zones(id) DEFERRABLE;


--
-- Name: audit_logs audit_logs_admin_user_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.audit_logs
    ADD CONSTRAINT audit_logs_admin_user_id_fkey FOREIGN KEY (admin_user_id) REFERENCES public.admin_users(id) DEFERRABLE;


--
-- Name: batch_products batch_products_batch_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.batch_products
    ADD CONSTRAINT batch_products_batch_id_fkey FOREIGN KEY (batch_id) REFERENCES public.preorder_batches(id) ON DELETE CASCADE DEFERRABLE;


--
-- Name: batch_products batch_products_product_variant_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.batch_products
    ADD CONSTRAINT batch_products_product_variant_id_fkey FOREIGN KEY (product_variant_id) REFERENCES public.product_variants(id) DEFERRABLE;


--
-- Name: cart_items cart_items_batch_product_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.cart_items
    ADD CONSTRAINT cart_items_batch_product_id_fkey FOREIGN KEY (batch_product_id) REFERENCES public.batch_products(id) DEFERRABLE;


--
-- Name: cart_items cart_items_cart_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.cart_items
    ADD CONSTRAINT cart_items_cart_id_fkey FOREIGN KEY (cart_id) REFERENCES public.carts(id) ON DELETE CASCADE DEFERRABLE;


--
-- Name: carts carts_batch_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.carts
    ADD CONSTRAINT carts_batch_id_fkey FOREIGN KEY (batch_id) REFERENCES public.preorder_batches(id) DEFERRABLE;


--
-- Name: carts carts_converted_order_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.carts
    ADD CONSTRAINT carts_converted_order_id_fkey FOREIGN KEY (converted_order_id) REFERENCES public.orders(id) DEFERRABLE;


--
-- Name: carts carts_customer_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.carts
    ADD CONSTRAINT carts_customer_id_fkey FOREIGN KEY (customer_id) REFERENCES public.customers(id) DEFERRABLE;


--
-- Name: active_storage_variant_records fk_rails_993965df05; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.active_storage_variant_records
    ADD CONSTRAINT fk_rails_993965df05 FOREIGN KEY (blob_id) REFERENCES public.active_storage_blobs(id);


--
-- Name: active_storage_attachments fk_rails_c3b3935057; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.active_storage_attachments
    ADD CONSTRAINT fk_rails_c3b3935057 FOREIGN KEY (blob_id) REFERENCES public.active_storage_blobs(id);


--
-- Name: fulfillment_dates fulfillment_dates_batch_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.fulfillment_dates
    ADD CONSTRAINT fulfillment_dates_batch_id_fkey FOREIGN KEY (batch_id) REFERENCES public.preorder_batches(id) ON DELETE CASCADE DEFERRABLE;


--
-- Name: fulfillment_slots fulfillment_slots_fulfillment_date_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.fulfillment_slots
    ADD CONSTRAINT fulfillment_slots_fulfillment_date_id_fkey FOREIGN KEY (fulfillment_date_id) REFERENCES public.fulfillment_dates(id) ON DELETE CASCADE DEFERRABLE;


--
-- Name: notifications notifications_customer_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.notifications
    ADD CONSTRAINT notifications_customer_id_fkey FOREIGN KEY (customer_id) REFERENCES public.customers(id) DEFERRABLE;


--
-- Name: notifications notifications_order_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.notifications
    ADD CONSTRAINT notifications_order_id_fkey FOREIGN KEY (order_id) REFERENCES public.orders(id) DEFERRABLE;


--
-- Name: order_items order_items_batch_product_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.order_items
    ADD CONSTRAINT order_items_batch_product_id_fkey FOREIGN KEY (batch_product_id) REFERENCES public.batch_products(id) DEFERRABLE;


--
-- Name: order_items order_items_order_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.order_items
    ADD CONSTRAINT order_items_order_id_fkey FOREIGN KEY (order_id) REFERENCES public.orders(id) ON DELETE RESTRICT DEFERRABLE;


--
-- Name: order_items order_items_product_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.order_items
    ADD CONSTRAINT order_items_product_id_fkey FOREIGN KEY (product_id) REFERENCES public.products(id) DEFERRABLE;


--
-- Name: order_items order_items_product_variant_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.order_items
    ADD CONSTRAINT order_items_product_variant_id_fkey FOREIGN KEY (product_variant_id) REFERENCES public.product_variants(id) DEFERRABLE;


--
-- Name: order_status_history order_status_history_actor_admin_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.order_status_history
    ADD CONSTRAINT order_status_history_actor_admin_id_fkey FOREIGN KEY (actor_admin_id) REFERENCES public.admin_users(id) DEFERRABLE;


--
-- Name: order_status_history order_status_history_order_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.order_status_history
    ADD CONSTRAINT order_status_history_order_id_fkey FOREIGN KEY (order_id) REFERENCES public.orders(id) ON DELETE RESTRICT DEFERRABLE;


--
-- Name: orders orders_address_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.orders
    ADD CONSTRAINT orders_address_id_fkey FOREIGN KEY (address_id) REFERENCES public.addresses(id) DEFERRABLE;


--
-- Name: orders orders_batch_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.orders
    ADD CONSTRAINT orders_batch_id_fkey FOREIGN KEY (batch_id) REFERENCES public.preorder_batches(id) DEFERRABLE;


--
-- Name: orders orders_customer_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.orders
    ADD CONSTRAINT orders_customer_id_fkey FOREIGN KEY (customer_id) REFERENCES public.customers(id) DEFERRABLE;


--
-- Name: orders orders_delivery_zone_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.orders
    ADD CONSTRAINT orders_delivery_zone_id_fkey FOREIGN KEY (delivery_zone_id) REFERENCES public.delivery_zones(id) DEFERRABLE;


--
-- Name: orders orders_fulfillment_date_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.orders
    ADD CONSTRAINT orders_fulfillment_date_id_fkey FOREIGN KEY (fulfillment_date_id) REFERENCES public.fulfillment_dates(id) DEFERRABLE;


--
-- Name: orders orders_fulfillment_slot_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.orders
    ADD CONSTRAINT orders_fulfillment_slot_id_fkey FOREIGN KEY (fulfillment_slot_id) REFERENCES public.fulfillment_slots(id) DEFERRABLE;


--
-- Name: payment_events payment_events_payment_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.payment_events
    ADD CONSTRAINT payment_events_payment_id_fkey FOREIGN KEY (payment_id) REFERENCES public.payments(id) DEFERRABLE;


--
-- Name: payment_proofs payment_proofs_payment_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.payment_proofs
    ADD CONSTRAINT payment_proofs_payment_id_fkey FOREIGN KEY (payment_id) REFERENCES public.payments(id) DEFERRABLE;


--
-- Name: payment_proofs payment_proofs_reviewed_by_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.payment_proofs
    ADD CONSTRAINT payment_proofs_reviewed_by_fkey FOREIGN KEY (reviewed_by) REFERENCES public.admin_users(id) DEFERRABLE;


--
-- Name: payments payments_order_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.payments
    ADD CONSTRAINT payments_order_id_fkey FOREIGN KEY (order_id) REFERENCES public.orders(id) DEFERRABLE;


--
-- Name: payments payments_verified_by_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.payments
    ADD CONSTRAINT payments_verified_by_fkey FOREIGN KEY (verified_by) REFERENCES public.admin_users(id) DEFERRABLE;


--
-- Name: preorder_batches preorder_batches_created_by_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.preorder_batches
    ADD CONSTRAINT preorder_batches_created_by_fkey FOREIGN KEY (created_by) REFERENCES public.admin_users(id) DEFERRABLE;


--
-- Name: product_variants product_variants_product_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.product_variants
    ADD CONSTRAINT product_variants_product_id_fkey FOREIGN KEY (product_id) REFERENCES public.products(id) ON DELETE RESTRICT DEFERRABLE;


--
-- Name: products products_category_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.products
    ADD CONSTRAINT products_category_id_fkey FOREIGN KEY (category_id) REFERENCES public.categories(id) DEFERRABLE;


--
-- Name: promo_codes promo_codes_batch_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.promo_codes
    ADD CONSTRAINT promo_codes_batch_id_fkey FOREIGN KEY (batch_id) REFERENCES public.preorder_batches(id) DEFERRABLE;


--
-- Name: promo_redemptions promo_redemptions_customer_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.promo_redemptions
    ADD CONSTRAINT promo_redemptions_customer_id_fkey FOREIGN KEY (customer_id) REFERENCES public.customers(id) DEFERRABLE;


--
-- Name: promo_redemptions promo_redemptions_order_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.promo_redemptions
    ADD CONSTRAINT promo_redemptions_order_id_fkey FOREIGN KEY (order_id) REFERENCES public.orders(id) DEFERRABLE;


--
-- Name: promo_redemptions promo_redemptions_promo_code_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.promo_redemptions
    ADD CONSTRAINT promo_redemptions_promo_code_id_fkey FOREIGN KEY (promo_code_id) REFERENCES public.promo_codes(id) DEFERRABLE;


--
-- Name: refunds refunds_order_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.refunds
    ADD CONSTRAINT refunds_order_id_fkey FOREIGN KEY (order_id) REFERENCES public.orders(id) DEFERRABLE;


--
-- Name: refunds refunds_payment_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.refunds
    ADD CONSTRAINT refunds_payment_id_fkey FOREIGN KEY (payment_id) REFERENCES public.payments(id) DEFERRABLE;


--
-- Name: refunds refunds_processed_by_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.refunds
    ADD CONSTRAINT refunds_processed_by_fkey FOREIGN KEY (processed_by) REFERENCES public.admin_users(id) DEFERRABLE;


--
-- Name: reviews reviews_customer_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.reviews
    ADD CONSTRAINT reviews_customer_id_fkey FOREIGN KEY (customer_id) REFERENCES public.customers(id) DEFERRABLE;


--
-- Name: reviews reviews_order_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.reviews
    ADD CONSTRAINT reviews_order_id_fkey FOREIGN KEY (order_id) REFERENCES public.orders(id) DEFERRABLE;


--
-- Name: reviews reviews_product_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.reviews
    ADD CONSTRAINT reviews_product_id_fkey FOREIGN KEY (product_id) REFERENCES public.products(id) DEFERRABLE;


--
-- Name: sessions sessions_admin_user_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.sessions
    ADD CONSTRAINT sessions_admin_user_id_fkey FOREIGN KEY (admin_user_id) REFERENCES public.admin_users(id) DEFERRABLE;


--
-- Name: settings settings_updated_by_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.settings
    ADD CONSTRAINT settings_updated_by_fkey FOREIGN KEY (updated_by) REFERENCES public.admin_users(id) DEFERRABLE;


--
-- Name: waitlist_entries waitlist_entries_batch_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.waitlist_entries
    ADD CONSTRAINT waitlist_entries_batch_id_fkey FOREIGN KEY (batch_id) REFERENCES public.preorder_batches(id) DEFERRABLE;


--
-- Name: waitlist_entries waitlist_entries_customer_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.waitlist_entries
    ADD CONSTRAINT waitlist_entries_customer_id_fkey FOREIGN KEY (customer_id) REFERENCES public.customers(id) DEFERRABLE;


--
-- Name: waitlist_entries waitlist_entries_fulfillment_date_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.waitlist_entries
    ADD CONSTRAINT waitlist_entries_fulfillment_date_id_fkey FOREIGN KEY (fulfillment_date_id) REFERENCES public.fulfillment_dates(id) DEFERRABLE;


--
-- Name: waitlist_entries waitlist_entries_product_variant_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.waitlist_entries
    ADD CONSTRAINT waitlist_entries_product_variant_id_fkey FOREIGN KEY (product_variant_id) REFERENCES public.product_variants(id) DEFERRABLE;


--
-- PostgreSQL database dump complete
--

SET search_path TO "$user", public;

INSERT INTO "schema_migrations" (version) VALUES
('20261210052220'),
('20261210000001');

