# Database design decisions

> The app runs on SQLite. This page and the files around it describe the original PostgreSQL design; [D18](#d18-sqlite-instead-of-postgresql) lists what changed.

Files in this folder, and how they're produced:

| File | What it is | How it's made |
|---|---|---|
| `schema.dbml` | **Source of truth** for tables, columns, enums, constraints and indexes | Edited by hand |
| `schema-behavior.sql` | Triggers, quota functions and views (things DBML can't express) | Edited by hand |
| `schema.sql` | Full PostgreSQL DDL: generated DDL plus the behavior file | `(npx @dbml/cli dbml2sql schema.dbml --postgres; cat schema-behavior.sql) > schema.sql` |
| `erd.mmd`, `erd-mvp.mmd` | Mermaid ERDs: all 28 tables, and the 19 MVP tables | `node tools/dbml-to-mermaid.mjs` |
| `data-dictionary.md` | Every table and column, plus business rules | `node tools/dbml-to-dictionary.mjs` |
| `tests/schema-selfcheck.mjs` | Loads `schema.sql` into a real Postgres (PGlite) and tests overselling, expiry and idempotency | `node tests/schema-selfcheck.mjs` |

Because everything except the behavior file is generated, the DBML, SQL, ERD and dictionary can't drift apart. Change `schema.dbml`, then rerun the three commands.

---

## D1. When the pitch and the build brief disagree, the pitch wins for v1

The pitch rules out **delivery**, **deposits/partial payments**, **variants/SKUs** and **refund automation** for v1. The build brief asks for all of them. The schema **models** them so they can be switched on later without a migration, but the PRD keeps them out of the MVP. Each table's note says which phase first uses it (MVP / P1 / P2).

## D2. Primary keys: UUID (`gen_random_uuid()`)

- **Not guessable.** IDs show up in URLs and API calls. A sequential bigint would let anyone count orders or try `/orders/124`.
- **Can be created before insert.** The app can create an order ID and an idempotency key before the database call, which helps with retries.
- **No new extension.** `gen_random_uuid()` is built into PostgreSQL 13 and later.
- **Speed.** bigint is smaller and faster, but at a home bakery's volume (hundreds of orders per batch) the difference can't be measured. On PostgreSQL 18 or later, switch the default to `uuidv7()` for better index locality. It's a drop-in change.
- **Separate human-readable references.** `orders.order_number` (`PO-001001`) is for conversations ("my order number is…"). `orders.public_token` (64 hex characters) is for the tracking link.
- **One exception.** `settings` uses its `key` as the primary key, because it's a lookup table.

## D3. Money is `bigint` whole rupiah, with a currency column

IDR is never quoted in cents, so one unit = Rp 1. bigint avoids float rounding and can't overflow. `orders.currency` and `payments.currency` default to `IDR`, so a second currency later doesn't need a schema change. CHECK constraints keep `total = subtotal - discount + delivery_fee` and `line_total = unit_price × quantity` true inside the database.

## D4. Snapshots on orders

`order_items` copies `product_name`, `variant_name`, `unit_price` and `units_per_item`. `orders` copies the customer's name, phone and email, plus the delivery address (as JSONB, P2). Renaming a cookie or changing its price never rewrites past orders or receipts. The self-check tests this.

## D5. Every product has at least one variant

Prices live on `product_variants`. In the MVP, every product gets one `Standard` variant and the admin screen shows only "price" (the pitch's "dead simple" menu). Boxes of 6 or 12 (P1) become extra variants with no schema change. `units_per_item` (box of 12 = 12) links what customers buy to what the owner bakes.

## D6. Capacity model: the pitch's cap per date first, per-item quota second

- **Daily cap (MVP, from the pitch).** `fulfillment_dates.capacity_units`, counted in pieces ("12 dozen max for Saturday" = 144). Every item on an order uses `quantity × units_per_item` of it.
- **Item quota (P1).** `batch_products.quota_qty`, counted in sellable items (e.g. "only 30 jars of Nastar"). Leave it empty to rely on the daily cap alone.
- *shortcut: the quota is per variant, so a "box of 6" and a "box of 12" of the same flavour can't share one quota. If that's ever needed, add a product-level pool to batch_products.* The shared daily cap already covers the pitch's real problem, overbooking a baking day.

## D7. Preventing overselling: reserved vs sold counters

```
remaining = capacity_units − reserved_units − sold_units
```

| Event | Function (in `schema.sql`) | Effect |
|---|---|---|
| Place order (same transaction as inserting the order and items) | `reserve_order_quota(order_id)` | `reserved += units` **only if** remaining ≥ units, otherwise raises `DATE_SOLD_OUT` / `ITEM_SOLD_OUT` and everything rolls back |
| Payment succeeded | `mark_order_quota_sold(order_id)` | `reserved -= units`, `sold += units` |
| Cancel, or payment timeout | `release_order_quota(order_id)` | Gives back whatever it held (reserved or sold) |
| Every minute | `expire_unpaid_orders()` | Cancels `pending_payment` orders past `payment_due_at` (unless a transfer proof is under review) and releases their hold |

Why it's safe:
1. **It's atomic.** The check and the increment are one conditional `UPDATE … WHERE remaining >= n`. The row lock it takes makes concurrent checkouts for the same date wait in line. Two customers can't both take the last 12 pieces.
2. **It's idempotent.** `orders.quota_state` (`none → reserved → sold → released`) makes repeated calls do nothing, so a retried webhook or a double-clicked cancel can't double-count.
3. **There's a last guard.** CHECK `reserved + sold <= capacity` means even buggy code can't oversell, and the owner can't lower capacity below what's already sold.
4. **The cart holds nothing.** Stock is held only between Place order and payment (or expiry), so abandoned carts don't block a date.
5. **Locks are taken in one order.** Order row, then date row, then batch_product rows by ID. That prevents deadlocks.
6. **Drift shows up.** The `v_quota_drift` view lists any date whose counters disagree with its orders. It should always be empty, so check it in a daily health check.

Why counters instead of computing remaining with `SUM()` on every request: the menu page reads remaining for every date on every visit, and a counter is one indexed row. A `SUM` would also need a lock taken on every checkout anyway.

Default payment windows (in settings): 30 minutes for the gateway, 24 hours for manual transfer (P1).

## D8. Order status, payment status and money are kept separate

- `orders.status` (9 values) is the lifecycle shown to everyone: `pending_payment, paid, confirmed, in_production, ready, out_for_delivery, completed, cancelled, refunded`. "Picked up" and "delivered" are both `completed`. `out_for_delivery` is used only with delivery (P2).
- `payments.status` tracks each payment attempt. An order can have several attempts (a failed QRIS, then a VA).
- **What's owed** (pitch: *"forgotten who still owes her money"*) = `total_amount − amount_paid`. It's shown on the packing list and the dashboard.
- **Deposits** (P2) reuse this setup: `payments.kind = deposit/balance`. The order moves to `paid` once the required deposit has arrived, and the balance stays visible as money owed.
- **Webhooks** land in `payment_events` first. The unique `(provider, provider_event_id)` makes retries harmless.
- **Late payment** (paid after the timeout cancelled the order): try `reserve_order_quota` again. If there's room, reinstate the order as `paid`. If not, the owner refunds. See flowchart 04.

## D9. Soft delete only where history matters

`deleted_at` is on categories, products, product_variants, preorder_batches, customers, addresses, delivery_zones, promo_codes and admin_users. **Orders are never deleted.** They're cancelled, because they're financial records. Unique columns (slug, email, phone) stay unique across soft-deleted rows, so a deleted slug can't be reused by mistake. This avoids partial indexes, which DBML can't express. When someone asks to have their data deleted, the customer row is anonymised (name replaced, phone and email set to null) rather than removed, so order totals stay correct.

## D10. Roles are an enum, not a table

`admin_users.role` ∈ `owner, staff, courier`. A one-owner business doesn't need custom roles. The permission matrix is in the PRD (FR-090) and flowchart 12. If custom roles are ever needed, add a `roles` table and point `admin_users.role_id` at it.

## D11. Settings as key/value JSON

Shop-wide values the owner can edit without a developer. Expected keys:

`store_name`, `store_whatsapp`, `pickup_location`, `timezone` (`Asia/Jakarta`), `payment_window_minutes_gateway` (30), `payment_window_minutes_manual` (1440), `auto_confirm_paid_orders` (true), `cancellation_deadline_hours`, `bank_accounts` (P1), `delivery_enabled` (false), and the content pages `faq`, `about`, `how_to_order`, `contact`, `social_links` as `{ "id": "...", "en": "..." }`.

Pages are stored here instead of in a CMS table. That's enough for 4 pages.

## D12. Two languages: `<col>` plus `<col>_en`

Indonesian is the default (`name`) and English is optional (`name_en`, which falls back to `name`). With exactly two fixed languages, paired columns are simpler to query and edit than a translations table. `orders.locale` and `customers.preferred_locale` pick the language for messages.

## D13. Notifications use an outbox

The event and its `notifications` row are written in the same transaction. A worker sends queued rows with retry and backoff, and `dedupe_key` blocks double sends. In the MVP, email is sent automatically. WhatsApp is a click-to-chat `wa.me` link the owner or customer taps, so there are no WhatsApp API costs or policy risk. A WhatsApp API provider is P1 and only uses opted-in numbers (`customers.whatsapp_opt_in`).

## D14. Times

Every instant is `timestamptz`, stored in UTC and shown in `Asia/Jakarta` (WIB). Pickup days are plain `date`, and slot times are `time` (local shop time).

## D15. Not modeled, on purpose

- **Ingredient inventory, recipe costing, accounting:** pitch no-go.
- **Multiple shops:** pitch no-go (*"v1 is single-owner"*). Adding a `shop_id` later would be a large migration. That's accepted.
- **Customer login sessions:** handled by the auth provider or library. Customer accounts are P2, through an email magic link.
- **Analytics events:** a third-party analytics script, not database tables.

## D16. Indexes for the busy queries

| Query | Index |
|---|---|
| Open batches: `WHERE status='open' AND now() BETWEEN opens_at AND closes_at` | `ix_batches_open (status, opens_at, closes_at)` |
| Orderable dates for a batch | `uq_fd_batch_date (batch_id, fulfill_date)` |
| Admin order list by status, newest first | `ix_orders_status_created (status, created_at)` |
| Production and packing list per batch / date | `ix_orders_batch_status`, `ix_orders_date_status`, then `uq_order_item (order_id, …)` |
| Customer order history | `ix_orders_customer_history (customer_id, created_at)` |
| Expiry job | `ix_orders_expiry (status, payment_due_at)` |
| Proof review queue (P1) | `ix_proofs_review_queue (status, created_at)` |
| Notification worker | `ix_notifications_queue (status, send_after)` |

Foreign keys used in joins have their own index (PostgreSQL doesn't add one automatically).

## D17. Rails adaptation (MVP build)
The app is Ruby on Rails 8.1, so four things follow Rails conventions:
- `admin_users.password_hash` became `password_digest` (bcrypt via `has_secure_password`). `failed_login_count` and `locked_until` are gone because login throttling uses Rails `rate_limit`.
- A `sessions` table holds admin logins (from the Rails authentication generator).
- `product_images` is gone. Each product has one photo, stored as an Active Storage attachment.
- `payment_proofs` lost `storage_key`, `mime_type` and `file_size_bytes`. The receipt is an Active Storage attachment, and its blob records the key, content type and size. The app checks the type (from the file's bytes) and the 5 MB limit.

## D18. SQLite instead of PostgreSQL
The app moved to SQLite in December 2026, so there's no database server to run. `db/schema.rb` is now the live schema. All 28 tables, their indexes, foreign keys and CHECK constraints are the same, with these differences:

| PostgreSQL design | In the app |
|---|---|
| UUID primary keys (D2) | Integer keys. Customer links use `orders.public_token`, and pages that show an order's ID need an admin login |
| Enum types | Text columns with a CHECK on the allowed values |
| `jsonb`, `text[]`, `inet` | `json`, `json`, text |
| `timestamptz` | `datetime`, stored in UTC |
| `reserve_order_quota`, `mark_order_quota_sold`, `release_order_quota` | `Order#reserve_quota!`, `#mark_quota_sold!`, `#release_quota!` |
| `expire_unpaid_orders` | `Housekeeping.run`. It doesn't give back promo code uses yet; add that when promo codes are built |
| Order number sequence, tracking token trigger | `Order` callbacks |
| `v_production_list`, `v_packing_list` | `Admin::Board` |
| `v_fulfillment_date_availability`, `v_quota_drift` | Dropped: the app never used them |
| Row locks (`FOR UPDATE`) | `BEGIN IMMEDIATE` transactions: one writer at a time, others wait up to 5 seconds |

SQLite doesn't enforce `varchar(n)` lengths, so a length limit that matters needs a model validation.
