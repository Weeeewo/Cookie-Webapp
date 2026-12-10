# Data dictionary

> Generated from `schema.dbml` by `tools/dbml-to-dictionary.mjs`. Do not edit by hand.
> Phase tags (MVP / P1 / P2) say which release first uses a table; see `../prd/PRD.md`.

28 tables, 22 enums, 50 foreign keys.

## Business rules (cross-table)

| ID | Rule | Enforced by |
|---|---|---|
| BR-01 | Money is `bigint` whole rupiah (IDR has no minor unit in practice). Never floats. | Column types |
| BR-02 | `orders.total_amount = subtotal_amount - discount_amount + delivery_fee`; `order_items.line_total = unit_price * quantity`. | CHECK `chk_order_total`, `chk_item_total` |
| BR-03 | Order items copy product name, variant name, price and units_per_item at checkout; later edits never change old orders. | `order_items` snapshot columns |
| BR-04 | Prices are recomputed on the server from `batch_products.price_override` or `product_variants.price`; the browser's price is ignored. | API |
| BR-05 | Remaining on a date = `capacity_units - reserved_units - sold_units`. A date with remaining below the smallest item, past its cutoff, or in a batch that is not `open` is hidden from customers. | `v_fulfillment_date_availability` |
| BR-06 | Units an order uses = sum of `quantity * units_per_item` over its items. | `reserve_order_quota()` |
| BR-07 | Quota changes only through `reserve_order_quota`, `mark_order_quota_sold`, `release_order_quota`. Each is idempotent via `orders.quota_state`. | Functions in schema.sql |
| BR-08 | `reserved + sold` can never exceed capacity/quota, even if application code is wrong. | CHECK `chk_fd_no_oversell`, `chk_bp_no_oversell` |
| BR-09 | Unpaid orders are cancelled when `payment_due_at` passes, unless a transfer proof is awaiting review. Default window: 30 min gateway, 24 h manual transfer (settings). | `expire_unpaid_orders()` every minute |
| BR-10 | Carts never hold stock. Stock is held only from Place order until payment or expiry. | Design |
| BR-11 | Orders are never deleted; they are cancelled. Products, batches, customers are soft-deleted (`deleted_at`). | No DELETE grants on orders (app role) |
| BR-12 | Amount owed = `total_amount - amount_paid`. `amount_refunded <= amount_paid`. | CHECK `chk_order_paid` |
| BR-13 | Every order status change writes one `order_status_history` row; only the transitions in flowcharts/05 are allowed. | API (+ history) |
| BR-14 | Phones are stored E.164 (`+62...`), emails and promo codes upper/lower-cased as noted. Customers are matched by phone first, then email. | API + CHECKs |
| BR-15 | Webhooks are processed once: `payment_events (provider, provider_event_id)` is unique. | Unique index |
| BR-16 | Payment proofs and refund bank details are private: signed URLs, owner/staff only. | Storage policy + RBAC |
| BR-17 | Notifications are queued in the same transaction as the event (outbox) and de-duplicated by `dedupe_key`. | Unique index |
| BR-18 | Bilingual text: `<col>` is Indonesian (default), `<col>_en` is English and falls back to `<col>` when empty. | App |

## Tables by domain

- **catalog**: [categories](#categories), [products](#products), [product_variants](#product_variants), [product_images](#product_images)
- **batches_and_capacity**: [preorder_batches](#preorder_batches), [fulfillment_dates](#fulfillment_dates), [batch_products](#batch_products), [waitlist_entries](#waitlist_entries)
- **customers_group**: [customers](#customers), [addresses](#addresses)
- **fulfillment**: [fulfillment_slots](#fulfillment_slots), [delivery_zones](#delivery_zones)
- **ordering**: [carts](#carts), [cart_items](#cart_items), [orders](#orders), [order_items](#order_items), [order_status_history](#order_status_history)
- **payments_group**: [payments](#payments), [payment_events](#payment_events), [payment_proofs](#payment_proofs), [refunds](#refunds)
- **promotions**: [promo_codes](#promo_codes), [promo_redemptions](#promo_redemptions)
- **engagement**: [reviews](#reviews), [notifications](#notifications)
- **admin**: [admin_users](#admin_users), [audit_logs](#audit_logs), [settings](#settings)

## Domain: catalog

### categories

P1. Optional grouping on the menu (e.g. Cookies, Kue Kering, Hampers).

| Column | Type | Null | Default | Key | Description |
|---|---|---|---|---|---|
| id | uuid | no | `gen_random_uuid()` | PK |  |
| name | varchar(80) | no |  |  | Indonesian (default locale) |
| name_en | varchar(80) | yes |  |  | English; falls back to name |
| slug | varchar(100) | no |  | UNIQUE |  |
| description | text | yes |  |  |  |
| description_en | text | yes |  |  |  |
| sort_order | int | no | 0 |  |  |
| is_active | boolean | no | true |  |  |
| created_at | timestamptz | no | `now()` |  |  |
| updated_at | timestamptz | no | `now()` |  |  |
| deleted_at | timestamptz | yes |  |  |  |

### products

MVP. A flavour / menu item. Price lives on product_variants (every product has >= 1 variant).

| Column | Type | Null | Default | Key | Description |
|---|---|---|---|---|---|
| id | uuid | no | `gen_random_uuid()` | PK |  |
| category_id | uuid | yes |  | FK → categories.id |  |
| name | varchar(120) | no |  |  |  |
| name_en | varchar(120) | yes |  |  |  |
| slug | varchar(140) | no |  | UNIQUE |  |
| description | text | yes |  |  |  |
| description_en | text | yes |  |  |  |
| ingredients | text | yes |  |  |  |
| allergens | text[] | no | `'{}'` |  | e.g. {gluten,dairy,egg,tree_nuts} |
| is_seasonal | boolean | no | false |  | Shown on the Seasonal page instead of Menu |
| status | product_status | no | draft |  |  |
| sort_order | int | no | 0 |  |  |
| created_at | timestamptz | no | `now()` |  |  |
| updated_at | timestamptz | no | `now()` |  |  |
| deleted_at | timestamptz | yes |  |  |  |

- Index `ix_products_status_seasonal`: (status, is_seasonal)
- Index `ix_products_category`: (category_id)

### product_variants

MVP (one default variant per product; admin UI hides variants). P1: several variants (sizes/boxes).

| Column | Type | Null | Default | Key | Description |
|---|---|---|---|---|---|
| id | uuid | no | `gen_random_uuid()` | PK |  |
| product_id | uuid | no |  | FK → products.id |  |
| name | varchar(80) | no | Standard |  | e.g. "Box of 6", "Box of 12", "Jar 500g" |
| name_en | varchar(80) | yes |  |  |  |
| sku | varchar(40) | yes |  | UNIQUE |  |
| price | bigint | no |  |  | IDR, whole rupiah · check: `price >= 0` |
| units_per_item | int | no | 1 |  | Production units (pieces) one item uses; box of 12 = 12. Drives the per-date cap. · check: `units_per_item > 0` |
| is_default | boolean | no | true |  |  |
| is_active | boolean | no | true |  |  |
| sort_order | int | no | 0 |  |  |
| created_at | timestamptz | no | `now()` |  |  |
| updated_at | timestamptz | no | `now()` |  |  |
| deleted_at | timestamptz | yes |  |  |  |

- Index `ix_product_variants_product`: (product_id)

### product_images

MVP. The pitch asks for a photo per item.

| Column | Type | Null | Default | Key | Description |
|---|---|---|---|---|---|
| id | uuid | no | `gen_random_uuid()` | PK |  |
| product_id | uuid | no |  | FK → products.id |  |
| storage_key | text | no |  |  | Object key in file storage |
| url | text | no |  |  | Public CDN URL |
| alt_text | varchar(200) | yes |  |  |  |
| alt_text_en | varchar(200) | yes |  |  |  |
| width | int | yes |  |  |  |
| height | int | yes |  |  |  |
| is_primary | boolean | no | false |  |  |
| sort_order | int | no | 0 |  |  |
| created_at | timestamptz | no | `now()` |  |  |
| updated_at | timestamptz | no | `now()` |  |  |

- Index `ix_product_images_product`: (product_id, sort_order)

## Domain: batches_and_capacity

### preorder_batches

MVP. A pre-order period with its own menu (batch_products) and pickup dates (fulfillment_dates).

| Column | Type | Null | Default | Key | Description |
|---|---|---|---|---|---|
| id | uuid | no | `gen_random_uuid()` | PK |  |
| name | varchar(120) | no |  |  | e.g. "Week 51", "Lebaran 2027" |
| name_en | varchar(120) | yes |  |  |  |
| slug | varchar(140) | no |  | UNIQUE |  |
| description | text | yes |  |  |  |
| description_en | text | yes |  |  |  |
| status | batch_status | no | draft |  |  |
| opens_at | timestamptz | no |  |  | Ordering opens |
| closes_at | timestamptz | no |  |  | Ordering closes (default cutoff for all its dates) |
| payment_window_minutes | int | yes |  |  | Overrides settings.payment_window_minutes · check: `payment_window_minutes > 0` |
| min_order_amount | bigint | yes |  |  | check: `min_order_amount >= 0` |
| created_by | uuid | yes |  | FK → admin_users.id |  |
| created_at | timestamptz | no | `now()` |  |  |
| updated_at | timestamptz | no | `now()` |  |  |
| deleted_at | timestamptz | yes |  |  |  |

- Check `chk_batch_window`: `closes_at > opens_at`
- Index `ix_batches_open`: (status, opens_at, closes_at)

### fulfillment_dates

MVP. The pitch cap per pickup date. remaining = capacity_units - reserved_units - sold_units. Hidden from customers when remaining < smallest item.

| Column | Type | Null | Default | Key | Description |
|---|---|---|---|---|---|
| id | uuid | no | `gen_random_uuid()` | PK |  |
| batch_id | uuid | no |  | FK → preorder_batches.id |  |
| fulfill_date | date | no |  |  | Pickup (or delivery) day |
| capacity_units | int | no |  |  | Max production units for this day ("12 dozen max for Saturday" = 144) · check: `capacity_units > 0` |
| reserved_units | int | no | 0 |  | Held by unpaid orders (pending_payment) |
| sold_units | int | no | 0 |  | Taken by paid orders |
| order_cutoff_at | timestamptz | yes |  |  | Last moment to order for this day; null = batch closes_at |
| pickup_note | text | yes |  |  | Overrides settings.pickup_location for this day |
| is_active | boolean | no | true |  |  |
| created_at | timestamptz | no | `now()` |  |  |
| updated_at | timestamptz | no | `now()` |  |  |

- Check `chk_fd_nonneg`: `reserved_units >= 0 AND sold_units >= 0`
- Check `chk_fd_no_oversell`: `reserved_units + sold_units <= capacity_units`
- Unique index `uq_fd_batch_date`: (batch_id, fulfill_date)
- Index `ix_fd_date`: (fulfill_date)

### batch_products

MVP. The per-batch menu: which variants are offered, at what price, with optional quota.

| Column | Type | Null | Default | Key | Description |
|---|---|---|---|---|---|
| id | uuid | no | `gen_random_uuid()` | PK |  |
| batch_id | uuid | no |  | FK → preorder_batches.id |  |
| product_variant_id | uuid | no |  | FK → product_variants.id |  |
| price_override | bigint | yes |  |  | null = product_variants.price · check: `price_override >= 0` |
| quota_qty | int | yes |  |  | P1. Max items of this variant in this batch; null = only the per-date cap applies · check: `quota_qty > 0` |
| reserved_qty | int | no | 0 |  |  |
| sold_qty | int | no | 0 |  |  |
| is_available | boolean | no | true |  | Owner can pull an item without deleting it |
| sort_order | int | no | 0 |  |  |
| created_at | timestamptz | no | `now()` |  |  |
| updated_at | timestamptz | no | `now()` |  |  |

- Check `chk_bp_nonneg`: `reserved_qty >= 0 AND sold_qty >= 0`
- Check `chk_bp_no_oversell`: `quota_qty IS NULL OR reserved_qty + sold_qty <= quota_qty`
- Unique index `uq_bp_batch_variant`: (batch_id, product_variant_id)
- Index `ix_bp_variant`: (product_variant_id)

### waitlist_entries

P2. "Notify me" when a sold-out date/item frees up or the next batch opens.

| Column | Type | Null | Default | Key | Description |
|---|---|---|---|---|---|
| id | uuid | no | `gen_random_uuid()` | PK |  |
| batch_id | uuid | no |  | FK → preorder_batches.id |  |
| fulfillment_date_id | uuid | yes |  | FK → fulfillment_dates.id |  |
| product_variant_id | uuid | yes |  | FK → product_variants.id |  |
| customer_id | uuid | yes |  | FK → customers.id |  |
| name | varchar(120) | no |  |  |  |
| phone | varchar(20) | yes |  |  |  |
| email | varchar(254) | yes |  |  |  |
| quantity_wanted | int | no | 1 |  | check: `quantity_wanted > 0` |
| status | waitlist_status | no | waiting |  |  |
| notified_at | timestamptz | yes |  |  |  |
| created_at | timestamptz | no | `now()` |  |  |
| updated_at | timestamptz | no | `now()` |  |  |

- Check `chk_wl_contact`: `phone IS NOT NULL OR email IS NOT NULL`
- Index `ix_wl_batch_status`: (batch_id, status, created_at)

## Domain: customers_group

### customers

MVP. Created/matched at checkout by phone, then email (guest checkout). Accounts are P2.

| Column | Type | Null | Default | Key | Description |
|---|---|---|---|---|---|
| id | uuid | no | `gen_random_uuid()` | PK |  |
| full_name | varchar(120) | no |  |  |  |
| email | varchar(254) | yes |  | UNIQUE | Stored lower-case |
| phone | varchar(20) | yes |  | UNIQUE | E.164, e.g. +6281234567890 (WhatsApp number) |
| preferred_locale | locale_code | no | id |  |  |
| whatsapp_opt_in | boolean | no | false |  | Consent for transactional WhatsApp messages |
| marketing_opt_in | boolean | no | false |  |  |
| email_verified_at | timestamptz | yes |  |  | P2: set when the customer logs in by magic link |
| admin_note | text | yes |  |  | Owner-only notes (e.g. "regular, likes extra choc") |
| created_at | timestamptz | no | `now()` |  |  |
| updated_at | timestamptz | no | `now()` |  |  |
| deleted_at | timestamptz | yes |  |  | Soft delete; personal data is also anonymised on deletion requests |

- Check `chk_customer_contact`: `email IS NOT NULL OR phone IS NOT NULL`
- Check `chk_customer_email_lower`: `email IS NULL OR email = lower(email)`

### addresses

P2 (delivery is a pitch no-go for v1).

| Column | Type | Null | Default | Key | Description |
|---|---|---|---|---|---|
| id | uuid | no | `gen_random_uuid()` | PK |  |
| customer_id | uuid | no |  | FK → customers.id |  |
| label | varchar(40) | yes |  |  | e.g. Rumah, Kantor |
| recipient_name | varchar(120) | no |  |  |  |
| recipient_phone | varchar(20) | no |  |  |  |
| street_line | text | no |  |  |  |
| district | varchar(80) | yes |  |  | Kecamatan |
| city | varchar(80) | no |  |  |  |
| province | varchar(80) | yes |  |  |  |
| postal_code | varchar(10) | yes |  |  |  |
| latitude | numeric(9,6) | yes |  |  |  |
| longitude | numeric(9,6) | yes |  |  |  |
| delivery_zone_id | uuid | yes |  | FK → delivery_zones.id | Resolved zone; null = outside all zones |
| notes | text | yes |  |  | Landmarks, gate code |
| is_default | boolean | no | false |  |  |
| created_at | timestamptz | no | `now()` |  |  |
| updated_at | timestamptz | no | `now()` |  |  |
| deleted_at | timestamptz | yes |  |  |  |

- Index `ix_addresses_customer`: (customer_id)

## Domain: fulfillment

### fulfillment_slots

P1. Time windows for pickup (and P2 delivery) on a fulfillment date. (Called delivery_slots in the brief.)

| Column | Type | Null | Default | Key | Description |
|---|---|---|---|---|---|
| id | uuid | no | `gen_random_uuid()` | PK |  |
| fulfillment_date_id | uuid | no |  | FK → fulfillment_dates.id |  |
| method | fulfillment_method | no | pickup |  |  |
| starts_at | time | no |  |  |  |
| ends_at | time | no |  |  |  |
| max_orders | int | yes |  |  | null = no per-slot limit · check: `max_orders > 0` |
| is_active | boolean | no | true |  |  |
| sort_order | int | no | 0 |  |  |
| created_at | timestamptz | no | `now()` |  |  |
| updated_at | timestamptz | no | `now()` |  |  |

- Check `chk_slot_times`: `ends_at > starts_at`
- Unique index `uq_slot`: (fulfillment_date_id, method, starts_at)

### delivery_zones

P2. Flat fee per zone; matched by postal code.

| Column | Type | Null | Default | Key | Description |
|---|---|---|---|---|---|
| id | uuid | no | `gen_random_uuid()` | PK |  |
| name | varchar(80) | no |  |  |  |
| description | text | yes |  |  |  |
| postal_codes | text[] | no | `'{}'` |  | Postal codes covered by this zone |
| fee | bigint | no |  |  | Flat delivery fee in IDR · check: `fee >= 0` |
| min_order_amount | bigint | no | 0 |  | check: `min_order_amount >= 0` |
| is_active | boolean | no | true |  |  |
| sort_order | int | no | 0 |  |  |
| created_at | timestamptz | no | `now()` |  |  |
| updated_at | timestamptz | no | `now()` |  |  |
| deleted_at | timestamptz | yes |  |  |  |

## Domain: ordering

### carts

MVP. A cart holds NO stock; quota is reserved only when the order is placed.

| Column | Type | Null | Default | Key | Description |
|---|---|---|---|---|---|
| id | uuid | no | `gen_random_uuid()` | PK |  |
| session_token | varchar(64) | no |  | UNIQUE | Random value in an HttpOnly cookie |
| customer_id | uuid | yes |  | FK → customers.id |  |
| batch_id | uuid | yes |  | FK → preorder_batches.id | A cart belongs to one batch |
| status | cart_status | no | active |  |  |
| converted_order_id | uuid | yes |  | FK → orders.id |  |
| expires_at | timestamptz | no |  |  |  |
| created_at | timestamptz | no | `now()` |  |  |
| updated_at | timestamptz | no | `now()` |  |  |

- Index `ix_carts_cleanup`: (status, expires_at)

### cart_items



| Column | Type | Null | Default | Key | Description |
|---|---|---|---|---|---|
| id | uuid | no | `gen_random_uuid()` | PK |  |
| cart_id | uuid | no |  | FK → carts.id |  |
| batch_product_id | uuid | no |  | FK → batch_products.id |  |
| quantity | int | no |  |  | check: `quantity > 0` |
| created_at | timestamptz | no | `now()` |  |  |
| updated_at | timestamptz | no | `now()` |  |  |

- Unique index `uq_cart_item`: (cart_id, batch_product_id)

### orders

MVP. Never hard-deleted; cancelled instead. amount owed = total_amount - amount_paid.

| Column | Type | Null | Default | Key | Description |
|---|---|---|---|---|---|
| id | uuid | no | `gen_random_uuid()` | PK |  |
| order_number | varchar(20) | no |  | UNIQUE | Human-friendly, e.g. PO-000123 (set by trigger) |
| public_token | varchar(64) | no |  | UNIQUE | Secret for the order-tracking link; never sequential |
| customer_id | uuid | no |  | FK → customers.id |  |
| batch_id | uuid | no |  | FK → preorder_batches.id |  |
| fulfillment_date_id | uuid | no |  | FK → fulfillment_dates.id |  |
| fulfillment_slot_id | uuid | yes |  | FK → fulfillment_slots.id |  |
| fulfillment_method | fulfillment_method | no | pickup |  |  |
| status | order_status | no | pending_payment |  |  |
| quota_state | quota_state | no | none |  | Makes reserve/confirm/release idempotent |
| source | order_source | no | web |  |  |
| locale | locale_code | no | id |  | Language for notifications |
| customer_name | varchar(120) | no |  |  | Snapshot at checkout |
| customer_phone | varchar(20) | yes |  |  | Snapshot at checkout (E.164) |
| customer_email | varchar(254) | yes |  |  | Snapshot at checkout |
| address_id | uuid | yes |  | FK → addresses.id | P2 |
| delivery_zone_id | uuid | yes |  | FK → delivery_zones.id | P2 |
| delivery_address | jsonb | yes |  |  | P2. Snapshot of the address used |
| currency | char(3) | no | IDR |  |  |
| subtotal_amount | bigint | no |  |  |  |
| discount_amount | bigint | no | 0 |  |  |
| delivery_fee | bigint | no | 0 |  |  |
| total_amount | bigint | no |  |  |  |
| amount_paid | bigint | no | 0 |  | Sum of succeeded payments |
| amount_refunded | bigint | no | 0 |  | Sum of completed refunds |
| customer_note | text | yes |  |  |  |
| gift_message | text | yes |  |  | P1 |
| admin_note | text | yes |  |  |  |
| payment_due_at | timestamptz | yes |  |  | Reservation expiry; unpaid orders past this are auto-cancelled |
| paid_at | timestamptz | yes |  |  |  |
| confirmed_at | timestamptz | yes |  |  |  |
| ready_at | timestamptz | yes |  |  |  |
| completed_at | timestamptz | yes |  |  |  |
| cancelled_at | timestamptz | yes |  |  |  |
| cancel_reason | text | yes |  |  |  |
| created_at | timestamptz | no | `now()` |  |  |
| updated_at | timestamptz | no | `now()` |  |  |

- Check `chk_order_amounts_nonneg`: `subtotal_amount >= 0 AND discount_amount >= 0 AND delivery_fee >= 0`
- Check `chk_order_total`: `total_amount = subtotal_amount - discount_amount + delivery_fee`
- Check `chk_order_total_nonneg`: `total_amount >= 0`
- Check `chk_order_paid`: `amount_paid >= 0 AND amount_refunded >= 0 AND amount_refunded <= amount_paid`
- Check `chk_order_contact`: `customer_phone IS NOT NULL OR customer_email IS NOT NULL`
- Check `chk_order_delivery_address`: `fulfillment_method = 'pickup' OR delivery_address IS NOT NULL`
- Index `ix_orders_status_created`: (status, created_at)
- Index `ix_orders_batch_status`: (batch_id, status)
- Index `ix_orders_date_status`: (fulfillment_date_id, status)
- Index `ix_orders_customer_history`: (customer_id, created_at)
- Index `ix_orders_expiry`: (status, payment_due_at)

### order_items

MVP. Name and price are copied so later menu edits never change old orders.

| Column | Type | Null | Default | Key | Description |
|---|---|---|---|---|---|
| id | uuid | no | `gen_random_uuid()` | PK |  |
| order_id | uuid | no |  | FK → orders.id |  |
| batch_product_id | uuid | no |  | FK → batch_products.id |  |
| product_id | uuid | no |  | FK → products.id |  |
| product_variant_id | uuid | no |  | FK → product_variants.id |  |
| product_name | varchar(120) | no |  |  | Snapshot |
| variant_name | varchar(80) | no |  |  | Snapshot |
| unit_price | bigint | no |  |  | Snapshot of the effective price · check: `unit_price >= 0` |
| quantity | int | no |  |  | check: `quantity > 0` |
| units_per_item | int | no |  |  | Snapshot; quantity * units_per_item = units held on the date · check: `units_per_item > 0` |
| line_total | bigint | no |  |  |  |
| created_at | timestamptz | no | `now()` |  |  |
| updated_at | timestamptz | no | `now()` |  |  |

- Check `chk_item_total`: `line_total = unit_price * quantity`
- Unique index `uq_order_item`: (order_id, batch_product_id)
- Index `ix_order_items_variant`: (product_variant_id)

### order_status_history

MVP. Append-only. One row per status change.

| Column | Type | Null | Default | Key | Description |
|---|---|---|---|---|---|
| id | uuid | no | `gen_random_uuid()` | PK |  |
| order_id | uuid | no |  | FK → orders.id |  |
| from_status | order_status | yes |  |  | null for the first row |
| to_status | order_status | no |  |  |  |
| actor_type | actor_type | no |  |  |  |
| actor_admin_id | uuid | yes |  | FK → admin_users.id |  |
| note | text | yes |  |  |  |
| created_at | timestamptz | no | `now()` |  |  |
| updated_at | timestamptz | no | `now()` |  |  |

- Index `ix_osh_order`: (order_id, created_at)

## Domain: payments_group

### payments

MVP (gateway). P1: manual bank transfer. An order can have several attempts; at most one succeeds per kind.

| Column | Type | Null | Default | Key | Description |
|---|---|---|---|---|---|
| id | uuid | no | `gen_random_uuid()` | PK |  |
| order_id | uuid | no |  | FK → orders.id |  |
| provider | payment_provider | no |  |  |  |
| method | payment_method | yes |  |  | Known once the customer pays |
| kind | payment_kind | no | full |  |  |
| amount | bigint | no |  |  | check: `amount > 0` |
| currency | char(3) | no | IDR |  |  |
| status | payment_status | no | pending |  |  |
| provider_payment_id | varchar(100) | yes |  |  | Gateway invoice / transaction id |
| checkout_url | text | yes |  |  | Hosted payment page URL |
| expires_at | timestamptz | yes |  |  |  |
| paid_at | timestamptz | yes |  |  |  |
| failure_reason | text | yes |  |  |  |
| verified_by | uuid | yes |  | FK → admin_users.id | Manual transfers: who approved |
| verified_at | timestamptz | yes |  |  |  |
| raw_response | jsonb | yes |  |  | Last gateway response (no card data is ever stored) |
| created_at | timestamptz | no | `now()` |  |  |
| updated_at | timestamptz | no | `now()` |  |  |

- Unique index `uq_payment_provider_ref`: (provider, provider_payment_id)
- Index `ix_payments_order`: (order_id, status)
- Index `ix_payments_status_expiry`: (status, expires_at)

### payment_events

MVP. Suggested addition: raw webhook log; the unique key makes retried webhooks harmless.

| Column | Type | Null | Default | Key | Description |
|---|---|---|---|---|---|
| id | uuid | no | `gen_random_uuid()` | PK |  |
| provider | payment_provider | no |  |  |  |
| provider_event_id | varchar(120) | no |  |  | Webhook id from the gateway |
| event_type | varchar(80) | no |  |  |  |
| payment_id | uuid | yes |  | FK → payments.id |  |
| signature_valid | boolean | no |  |  |  |
| payload | jsonb | no |  |  |  |
| processed_at | timestamptz | yes |  |  |  |
| processing_error | text | yes |  |  |  |
| created_at | timestamptz | no | `now()` |  |  |
| updated_at | timestamptz | no | `now()` |  |  |

- Unique index `uq_payment_event`: (provider, provider_event_id)
- Index `ix_payment_events_payment`: (payment_id)

### payment_proofs

P1. Transfer receipt uploaded by the customer for manual bank transfer.

| Column | Type | Null | Default | Key | Description |
|---|---|---|---|---|---|
| id | uuid | no | `gen_random_uuid()` | PK |  |
| payment_id | uuid | no |  | FK → payments.id |  |
| storage_key | text | no |  |  | Private bucket; served via short-lived signed URL |
| mime_type | varchar(50) | no |  |  |  |
| file_size_bytes | int | no |  |  | check: `file_size_bytes > 0 AND file_size_bytes <= 5242880` |
| sender_bank | varchar(60) | yes |  |  |  |
| sender_account_name | varchar(120) | yes |  |  |  |
| transfer_amount | bigint | yes |  |  | check: `transfer_amount > 0` |
| transferred_at | timestamptz | yes |  |  |  |
| status | proof_status | no | pending_review |  |  |
| reviewed_by | uuid | yes |  | FK → admin_users.id |  |
| reviewed_at | timestamptz | yes |  |  |  |
| rejection_reason | text | yes |  |  |  |
| created_at | timestamptz | no | `now()` |  |  |
| updated_at | timestamptz | no | `now()` |  |  |

- Index `ix_proofs_review_queue`: (status, created_at)
- Index `ix_proofs_payment`: (payment_id)

### refunds

MVP as a manual record (pitch: "refunds handled manually by the owner"). P2: gateway refund API.

| Column | Type | Null | Default | Key | Description |
|---|---|---|---|---|---|
| id | uuid | no | `gen_random_uuid()` | PK |  |
| order_id | uuid | no |  | FK → orders.id |  |
| payment_id | uuid | yes |  | FK → payments.id |  |
| amount | bigint | no |  |  | check: `amount > 0` |
| method | refund_method | no |  |  |  |
| status | refund_status | no | pending |  |  |
| reason | text | no |  |  |  |
| destination_details | text | yes |  |  | Where the money went (bank + account), owner-only |
| provider_refund_id | varchar(100) | yes |  |  |  |
| processed_by | uuid | yes |  | FK → admin_users.id |  |
| processed_at | timestamptz | yes |  |  |  |
| created_at | timestamptz | no | `now()` |  |  |
| updated_at | timestamptz | no | `now()` |  |  |

- Index `ix_refunds_order`: (order_id)

## Domain: promotions

### promo_codes

P2. Suggested addition.

| Column | Type | Null | Default | Key | Description |
|---|---|---|---|---|---|
| id | uuid | no | `gen_random_uuid()` | PK |  |
| code | varchar(32) | no |  | UNIQUE | Stored upper-case |
| description | text | yes |  |  |  |
| discount_type | discount_type | no |  |  |  |
| discount_value | int | no |  |  | percent: 1-100; fixed_amount: IDR |
| max_discount_amount | bigint | yes |  |  | Cap for percent discounts |
| min_subtotal_amount | bigint | no | 0 |  |  |
| starts_at | timestamptz | yes |  |  |  |
| ends_at | timestamptz | yes |  |  |  |
| usage_limit_total | int | yes |  |  | check: `usage_limit_total > 0` |
| usage_limit_per_customer | int | yes |  |  | check: `usage_limit_per_customer > 0` |
| times_used | int | no | 0 |  | check: `times_used >= 0` |
| batch_id | uuid | yes |  | FK → preorder_batches.id | null = any batch |
| is_active | boolean | no | true |  |  |
| created_at | timestamptz | no | `now()` |  |  |
| updated_at | timestamptz | no | `now()` |  |  |
| deleted_at | timestamptz | yes |  |  |  |

- Check `chk_promo_upper`: `code = upper(code)`
- Check `chk_promo_value`: `discount_value > 0 AND (discount_type <> 'percent' OR discount_value <= 100)`
- Check `chk_promo_window`: `ends_at IS NULL OR starts_at IS NULL OR ends_at > starts_at`
- Check `chk_promo_limit`: `usage_limit_total IS NULL OR times_used <= usage_limit_total`

### promo_redemptions

P2.

| Column | Type | Null | Default | Key | Description |
|---|---|---|---|---|---|
| id | uuid | no | `gen_random_uuid()` | PK |  |
| promo_code_id | uuid | no |  | FK → promo_codes.id |  |
| order_id | uuid | no |  | UNIQUE, FK → orders.id | One code per order |
| customer_id | uuid | no |  | FK → customers.id |  |
| discount_amount | bigint | no |  |  | check: `discount_amount > 0` |
| voided_at | timestamptz | yes |  |  | Set when the order is cancelled; frees the usage |
| created_at | timestamptz | no | `now()` |  |  |
| updated_at | timestamptz | no | `now()` |  |  |

- Index `ix_redemptions_code_customer`: (promo_code_id, customer_id)

## Domain: engagement

### reviews

P2. Only for completed orders; owner approves before publishing.

| Column | Type | Null | Default | Key | Description |
|---|---|---|---|---|---|
| id | uuid | no | `gen_random_uuid()` | PK |  |
| order_id | uuid | no |  | FK → orders.id |  |
| product_id | uuid | no |  | FK → products.id |  |
| customer_id | uuid | no |  | FK → customers.id |  |
| rating | smallint | no |  |  | check: `rating BETWEEN 1 AND 5` |
| comment | text | yes |  |  |  |
| status | review_status | no | pending |  |  |
| admin_reply | text | yes |  |  |  |
| published_at | timestamptz | yes |  |  |  |
| created_at | timestamptz | no | `now()` |  |  |
| updated_at | timestamptz | no | `now()` |  |  |

- Unique index `uq_review_order_product`: (order_id, product_id)
- Index `ix_reviews_product`: (product_id, status)

### notifications

MVP (email). P1: WhatsApp API. Outbox: rows are written in the same transaction as the event, then sent by a worker.

| Column | Type | Null | Default | Key | Description |
|---|---|---|---|---|---|
| id | uuid | no | `gen_random_uuid()` | PK |  |
| order_id | uuid | yes |  | FK → orders.id |  |
| customer_id | uuid | yes |  | FK → customers.id |  |
| channel | notification_channel | no |  |  |  |
| template_key | varchar(60) | no |  |  | e.g. order_placed, payment_received, order_ready |
| locale | locale_code | no | id |  |  |
| recipient | varchar(254) | no |  |  | Email address or E.164 phone |
| dedupe_key | varchar(120) | yes |  | UNIQUE | e.g. <order_id>:order_ready:email; stops double sends |
| status | notification_status | no | queued |  |  |
| provider | varchar(40) | yes |  |  |  |
| provider_message_id | varchar(120) | yes |  |  |  |
| payload | jsonb | no | `'{}'` |  |  |
| attempts | int | no | 0 |  |  |
| send_after | timestamptz | no | `now()` |  |  |
| sent_at | timestamptz | yes |  |  |  |
| error_message | text | yes |  |  |  |
| created_at | timestamptz | no | `now()` |  |  |
| updated_at | timestamptz | no | `now()` |  |  |

- Index `ix_notifications_queue`: (status, send_after)
- Index `ix_notifications_order`: (order_id)

## Domain: admin

### admin_users

MVP (the owner). P1: staff. P2: courier.

| Column | Type | Null | Default | Key | Description |
|---|---|---|---|---|---|
| id | uuid | no | `gen_random_uuid()` | PK |  |
| email | varchar(254) | no |  | UNIQUE | Stored lower-case |
| full_name | varchar(120) | no |  |  |  |
| role | admin_role | no | staff |  |  |
| password_hash | text | yes |  |  | argon2id; null if an external auth provider is used |
| is_active | boolean | no | true |  |  |
| failed_login_count | int | no | 0 |  |  |
| locked_until | timestamptz | yes |  |  |  |
| last_login_at | timestamptz | yes |  |  |  |
| created_at | timestamptz | no | `now()` |  |  |
| updated_at | timestamptz | no | `now()` |  |  |
| deleted_at | timestamptz | yes |  |  |  |

- Check `chk_admin_email_lower`: `email = lower(email)`

### audit_logs

MVP. Append-only record of admin and system actions.

| Column | Type | Null | Default | Key | Description |
|---|---|---|---|---|---|
| id | uuid | no | `gen_random_uuid()` | PK |  |
| admin_user_id | uuid | yes |  | FK → admin_users.id |  |
| actor_type | actor_type | no |  |  |  |
| action | varchar(80) | no |  |  | e.g. order.status_changed, payment.verified, product.price_changed |
| entity_type | varchar(60) | no |  |  |  |
| entity_id | uuid | yes |  |  |  |
| before | jsonb | yes |  |  |  |
| after | jsonb | yes |  |  |  |
| ip_address | inet | yes |  |  |  |
| user_agent | text | yes |  |  |  |
| created_at | timestamptz | no | `now()` |  |  |
| updated_at | timestamptz | no | `now()` |  |  |

- Index `ix_audit_entity`: (entity_type, entity_id)
- Index `ix_audit_created`: (created_at)

### settings

MVP. Shop-wide key/value config: store name, pickup location, WhatsApp number, bank accounts, payment window, FAQ/about text.

| Column | Type | Null | Default | Key | Description |
|---|---|---|---|---|---|
| key | varchar(80) | no |  | PK |  |
| value | jsonb | no |  |  |  |
| description | text | yes |  |  |  |
| updated_by | uuid | yes |  | FK → admin_users.id |  |
| created_at | timestamptz | no | `now()` |  |  |
| updated_at | timestamptz | no | `now()` |  |  |

## Enums

- **product_status**: `draft`, `active`, `archived`
- **batch_status**: `draft` (Owner is setting it up; not visible), `scheduled` (Published, opens later; shown as "upcoming"), `open` (Accepting orders), `closed` (No new orders; awaiting production), `in_production`, `fulfilling` (Pickup / delivery days in progress), `archived` (Done; kept for history and reports), `cancelled` (Whole batch called off; orders cancelled + refunded)
- **order_status**: `pending_payment`, `paid`, `confirmed`, `in_production`, `ready`, `out_for_delivery`, `completed` (Picked up or delivered), `cancelled`, `refunded`
- **quota_state**: `none` (Nothing held yet), `reserved` (Held while awaiting payment (counts in reserved_*)), `sold` (Paid; counts in sold_*), `released` (Given back after cancel/expiry)
- **fulfillment_method**: `pickup`, `delivery`
- **order_source**: `web` (Placed by customer on the site), `admin` (Entered by owner, e.g. an order received by WhatsApp/DM)
- **payment_provider**: `xendit`, `midtrans`, `manual` (Bank transfer with proof, or cash)
- **payment_method**: `qris`, `virtual_account`, `ewallet`, `card`, `bank_transfer`, `cash`, `other`
- **payment_kind**: `full`, `deposit` (P2: down payment (DP)), `balance` (P2: remainder after DP)
- **payment_status**: `pending` (Created, waiting for customer), `awaiting_verification` (Manual transfer proof uploaded, owner must check), `succeeded`, `failed`, `expired`, `cancelled`
- **proof_status**: `pending_review`, `approved`, `rejected`
- **refund_method**: `bank_transfer`, `gateway`, `cash`, `other`
- **refund_status**: `pending`, `completed`, `failed`
- **discount_type**: `percent`, `fixed_amount`
- **review_status**: `pending`, `approved`, `hidden`
- **notification_channel**: `email`, `whatsapp`
- **notification_status**: `queued`, `sent`, `delivered`, `failed`, `skipped` (e.g. no recipient, or customer opted out)
- **admin_role**: `owner` (Full access incl. settings, refunds, users), `staff` (Orders, production, packing; no settings/users/refunds), `courier` (P2: own delivery list only)
- **actor_type**: `customer`, `admin`, `system`, `gateway`
- **waitlist_status**: `waiting`, `notified`, `converted`, `cancelled`
- **cart_status**: `active`, `converted`, `abandoned`
- **locale_code**: `id` (Bahasa Indonesia (default)), `en`
