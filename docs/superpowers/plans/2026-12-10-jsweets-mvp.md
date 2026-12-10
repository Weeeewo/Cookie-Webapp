# J's Sweets MVP Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Ship the P0 pre-order shop for J's Sweets. Customers order cookies for a pickup day and pay by bank transfer with a receipt upload. The owner verifies payments, sees what to bake, and hands orders over, with no pickup day ever overbooked.

**Architecture:** One Rails 8.1 app on PostgreSQL. The database schema comes from `docs/database/schema.sql`, loaded by one migration, and is kept as `db/structure.sql`. Capacity is protected by the existing PL/pgSQL functions (`reserve_order_quota`, `mark_order_quota_sold`, `release_order_quota`, `expire_unpaid_orders`), which models call. Server-rendered Indonesian pages use Turbo and Stimulus. Uploads use Active Storage. Expiry and batch open/close run lazily on requests (no cron needed in development).

**Tech Stack:** Ruby 3.3, Rails 8.1.4, PostgreSQL 16 (local server on 127.0.0.1:5432), Propshaft, importmap, Turbo, Stimulus, tailwindcss-rails 4, bcrypt (Rails authentication generator), Active Storage (Disk), Action Mailer, dotenv-rails, minitest with fixtures, Capybara/Selenium system tests in Chrome.

**Spec:** `docs/prd/PRD.md` (P0 rows), changed by the decisions in `docs/prd/open-questions.md` → Decisions log. Supporting docs: `docs/database/design-decisions.md`, `docs/database/data-dictionary.md`, `docs/flowcharts/*.mmd`.

**Owner decisions that override the PRD:** bank transfer with receipt upload is the **only** payment method in the MVP (FR-054 becomes P0; FR-050/051/052 are deferred). No delivery, no deposits, one price per item, manual refunds. Brand is **J's Sweets**. Q4–Q8 use the assumptions listed in open-questions.md.

## Global Constraints

- Follow the conventions of the owner's other Rails apps (`heion_hr`, `crosspost_studio`): Rails `~> 8.1.4`, `pg`, `propshaft`, `importmap-rails`, `turbo-rails`, `stimulus-rails`, `tailwindcss-rails`, `bcrypt`, `dotenv-rails`, `tzinfo-data` (windows), `rubocop-rails-omakase`, `brakeman`. Test with minitest and fixtures (the Rails default; heion_hr uses it).
- `config/database.yml` (development and test): `host: 127.0.0.1`, `username: <%= ENV.fetch("POSTGRES_USER", "postgres") %>`, `password: <%= ENV.fetch("POSTGRES_PASSWORD", "postgres") %>` (same fallback as crosspost_studio), databases `jsweets_development` / `jsweets_test`. Override it in the git-ignored `.env` only if the local password is not `postgres`.
- Use `config.active_record.schema_format = :sql`. Generators default to UUID primary keys (`g.orm :active_record, primary_key_type: :uuid`).
- `config.time_zone = "Jakarta"`, `config.i18n.default_locale = :id`, `available_locales = [:id]`. All customer and admin copy lives in `config/locales/id.yml`, in Indonesian.
- Money is integer rupiah everywhere. Display it with `number_to_currency(amount, unit: "Rp ", delimiter: ".", precision: 0, format: "%u%n")` → `Rp 120.000`.
- Use the status, role and table names exactly as in `docs/database/schema.dbml`. Rails enums map to the PG enum strings (`enum :status, %w[...].index_with(&:itself)`).
- Only one batch may be `open` at a time. *shortcut: one open batch; if the owner runs overlapping batches, group the menu by batch.*
- Every product has exactly one active variant named `Standard`, created and updated with the product. No variant UI.
- Payment: `provider = manual`, `method = bank_transfer`. Payment window `settings.payment_window_hours` (default 24). Receipts must be JPEG/PNG/WebP/PDF and ≤ 5 MB, with the type detected from the file's bytes (Active Storage/Marcel), not from its name.
- Prices are always recomputed on the server from `batch_products.price_override` or `product_variants.price`.
- Mobile-first: usable at 360 px width, tap targets ≥ 44 px, labelled form fields, image alt text.
- No new gems beyond this list without a stated reason.

## Review Focus

1. **Double-tapped "Place order"** on a slow connection → exactly one order. The second submit lands on the same order. *Test in Task 5.*
2. **Owner changes a price or pauses an item after the customer added it** → the order uses the current price, and a paused item blocks checkout with a message. *Test in Task 5.*
3. **The batch closes or the day fills while the customer is on the checkout page** → no order is created, a clear Indonesian message is shown, and the cart is kept. *Test in Task 5.*
4. **A disguised or oversized receipt** (an `.exe` renamed `.jpg`, or a 6 MB photo) → rejected with a message, and the order stays `pending_payment`. *Test in Task 6.*
5. **The owner approves a receipt after the order auto-expired** (race) → the order is reinstated if the day still has room. Otherwise the approval is refused with "Hari penuh, perlu refund" and the payment is kept for a refund. *Test in Task 7.*

---

## File structure

```
docs/database/schema.dbml          (modify: Rails auth + Active Storage changes, Task 1)
db/sql/initial_schema.sql          (copy of regenerated docs/database/schema.sql)
db/migrate/*_load_initial_schema.rb, *_create_active_storage_tables.active_storage.rb
app/models/        one model per table used by P0, plus current.rb, setting.rb
app/models/checkout.rb             place order (form object + transaction)
app/models/housekeeping.rb         expire unpaid orders + batch open/close sync
app/models/shop.rb                 read queries for the public pages
app/models/phone_number.rb         normalise +62 numbers
app/mailers/order_mailer.rb, owner_mailer.rb
app/controllers/   home, menu, seasonal, cart_items, carts, checkouts, orders (tracking), payment_proofs
app/controllers/admin/  base, sessions, dashboard, orders, order_transitions, payment_proofs, refunds,
                        products, seasonal, batches, fulfillment_dates, batch_products, production_lists,
                        packing_lists, settings
app/helpers/application_helper.rb  rupiah, whatsapp_link, product_photo
app/javascript/controllers/        cart_stepper, dialog (Stimulus)
config/locales/id.yml
test/models, test/controllers, test/integration, test/system, test/fixtures
```

---

### Task 1: Rails app skeleton, schema adjustments, database

**Files:**
- Modify: `docs/database/schema.dbml`, then regenerate `docs/database/schema.sql`, `erd*.mmd`, `data-dictionary.md` (commands in `docs/README.md`)
- Create: Rails app in the project root (keeping `docs/`), `.env.example`, `db/sql/initial_schema.sql`, `db/migrate/20261210000001_load_initial_schema.rb`
- Test: `test/models/schema_test.rb`

**Interfaces:**
- Produces: all tables from schema.dbml, `db/structure.sql`, SQL functions and views, `ApplicationRecord` with UUID keys.

- [ ] **Step 1: Update `schema.dbml` for Rails conventions** (data-dictionary and design-decisions note these as "Rails adaptation"):
  - `admin_users`: rename `password_hash` → `password_digest` (bcrypt via `has_secure_password`). Drop `failed_login_count` and `locked_until` (Rails `rate_limit` replaces them).
  - Add table `sessions` (Rails auth generator): `id uuid pk`, `admin_user_id uuid not null → admin_users.id`, `ip_address varchar`, `user_agent text`, timestamps, index on `admin_user_id`. Put it in the `admin` group.
  - Drop table `product_images`. Products use Active Storage `has_one_attached :photo`.
  - `payment_proofs`: drop `storage_key`, `mime_type`, `file_size_bytes` (Active Storage blob holds them).
  - Regenerate `schema.sql`, the ERDs and the dictionary. Rerun `docs/database/tests/schema-selfcheck.mjs`. Expected: `all checks passed`.
- [ ] **Step 2: Generate the app.** `rails new . -d postgresql -c tailwind --skip-action-mailbox --skip-action-text --skip-jbuilder --skip-git`, then `git init`. Add `dotenv-rails` to the Gemfile, set up `database.yml` per Global Constraints, add `.env` to `.gitignore`, and create `.env.example` with `POSTGRES_USER=postgres` and `POSTGRES_PASSWORD=`. If Step 4 fails to connect, ask the owner to set `POSTGRES_PASSWORD` in `.env`.
- [ ] **Step 3: Configure `config/application.rb`:** `schema_format = :sql`, `time_zone = "Jakarta"`, `i18n.default_locale = :id`, UUID generator default. Create `config/locales/id.yml` with `rails-i18n`-style base keys for dates, numbers and errors (hand-written; only the keys used).
- [ ] **Step 4: Load the schema.** Copy `docs/database/schema.sql` to `db/sql/initial_schema.sql`. The migration's `up` runs `execute File.read(Rails.root.join("db/sql/initial_schema.sql"))`, and `down` raises `ActiveRecord::IrreversibleMigration`. Then `bin/rails active_storage:install` (UUID keys), `bin/rails db:create db:migrate`. Expected: `db/structure.sql` contains `reserve_order_quota` and `v_packing_list`.
- [ ] **Step 5: Write `test/models/schema_test.rb`:**
  - `test "core tables and functions exist"`: `assert ActiveRecord::Base.connection.table_exists?(:orders)` and `assert_equal 1, select_value("select count(*) from pg_proc where proname = 'reserve_order_quota'")`.
  - `test "quota drift view is empty"`: `assert_equal 0, select_value("select count(*) from v_quota_drift")`.
- [ ] **Step 6: Run** `bin/rails test test/models/schema_test.rb`. Expected: 2 runs, 0 failures.
- [ ] **Step 7: Commit** `chore: rails 8.1 skeleton with postgres schema from docs`.

### Task 2: Models, quota and housekeeping

**Files:**
- Create: `app/models/{admin_user,customer,product,product_variant,preorder_batch,fulfillment_date,batch_product,cart,cart_item,order,order_item,order_status_history,payment,payment_proof,refund,notification,audit_log,setting,housekeeping}.rb`
- Test: `test/models/order_quota_test.rb`, `test/models/housekeeping_test.rb`, fixtures for one open batch

**Interfaces:**
- Produces:
  - `Order#reserve_quota!`, `Order#mark_quota_sold!`, `Order#release_quota!`. Each calls the SQL function of the same name. A PG `RAISE` maps to `Order::SoldOut` (message `"DATE_SOLD_OUT"` or `"ITEM_SOLD_OUT:<id>"`); anything else re-raises.
  - `Order#units` → Integer (sum of quantity × units_per_item). `Order#amount_owed` → `total_amount - amount_paid`.
  - `FulfillmentDate#remaining_units` → Integer. `FulfillmentDate.orderable_for(batch, units:)` → dates where `is_active`, before cutoff (`order_cutoff_at || batch.closes_at`), and `remaining_units >= units`, ordered by `fulfill_date`.
  - `PreorderBatch.current_open` → the single open batch or nil. `PreorderBatch.upcoming` → scheduled batches ordered by `opens_at`.
  - `Housekeeping.run(now: Time.current)` → `{expired: Integer, opened: Integer, closed: Integer}`. It calls `expire_unpaid_orders(now)`, then `scheduled → open` where `opens_at <= now`, and `open → closed` where `closes_at <= now`.
  - `OrderStatusHistory` sets `self.table_name = "order_status_history"`. `Setting` uses `self.primary_key = "key"`.
- Consumes: Task 1 schema.

- [ ] **Step 1: Write failing tests.** Port the scenarios from `docs/database/tests/schema-selfcheck.mjs` to `order_quota_test.rb`, using a fixture date with capacity 144 and a "Box of 12" variant priced 120000:
  - `test "reserves units and lowers remaining"`: 10 boxes → `date.reload.remaining_units == 24`.
  - `test "raises SoldOut and leaves nothing behind when the day is full"`: `assert_raises(Order::SoldOut) { order_for(3).reserve_quota! }` inside `transaction`, then `remaining_units == 24`.
  - `test "mark_quota_sold! is idempotent"`, `test "release_quota! returns sold units once"`.
  - In `housekeeping_test.rb`: `test "expires unpaid orders past payment_due_at"` (`expired: 1`, order `cancelled`, `cancel_reason == "payment_timeout"`, units released), `test "keeps orders with a receipt awaiting verification"`, `test "opens scheduled and closes ended batches"`.
- [ ] **Step 2: Run** `bin/rails test test/models`. Expected: FAIL (uninitialized constant Order).
- [ ] **Step 3: Write the models**, with associations from schema.dbml, enums, and the interfaces above. Order validations: `customer_name` present, phone or email present.
- [ ] **Step 4: Run** `bin/rails test test/models`. Expected: all pass.
- [ ] **Step 5: Commit** `feat: models with quota reservation and housekeeping`.

### Task 3: Settings, phone numbers, shared helpers

**Files:**
- Create: `app/models/phone_number.rb`, `db/seeds/settings.rb` (loaded by `db/seeds.rb`)
- Modify: `app/models/setting.rb`, `app/helpers/application_helper.rb`
- Test: `test/models/phone_number_test.rb`, `test/models/setting_test.rb`, `test/helpers/application_helper_test.rb`

**Interfaces:**
- Produces:
  - `PhoneNumber.normalize(String) → String | nil`. Indonesian mobiles only: accepts `08…`, `628…`, `+628…`, with spaces, dashes or dots. Returns `+628…` (10–13 digits after `+62`), or nil.
  - `Setting.get(key) → value` (JSON-decoded), falling back to `Setting::DEFAULTS[key]`. `Setting.set(key, value, admin:)`. `DEFAULTS`: `store_name "J's Sweets"`, `store_whatsapp nil`, `instagram_url nil`, `pickup_location ""`, `pickup_instructions ""`, `bank_accounts []` (each `{bank, account_number, account_name}`), `payment_window_hours 24`, `auto_confirm_paid_orders true`, `no_show_hold_days 2`.
  - Helpers: `rupiah(Integer) → "Rp 120.000"`, `whatsapp_link(phone, text) → "https://wa.me/6281…?text=…"` (digits only, URL-encoded text, nil when phone is blank), `product_photo(product, size:)` (variant when `config.x.image_variants` is true, otherwise the original blob; placeholder when there's no photo).
- [ ] **Step 1: Write failing tests:**
  - `normalize("0812-3456-7890") == "+6281234567890"`, `normalize("+62 812 3456 7890") == "+6281234567890"`, `normalize("6281234567890") == "+6281234567890"`, `normalize("021-555-1234")` is nil, `normalize("08123")` is nil.
  - `rupiah(120000) == "Rp 120.000"`, `rupiah(0) == "Rp 0"`.
  - `whatsapp_link("+6281234567890", "Halo #PO-001001") == "https://wa.me/6281234567890?text=Halo+%23PO-001001"`.
  - `Setting.get("payment_window_hours") == 24` with no row, and `== 12` after `Setting.set(...)`.
- [ ] **Step 2: Run, and see them fail. Step 3: Implement. Step 4: Run, and see them pass.** Set `config.x.image_variants = true` in production.rb only.
- [ ] **Step 5: Commit** `feat: settings, phone normalisation, money and whatsapp helpers`.

### Task 4: Public catalog and cart (Home, Menu, Seasonal, Cart)

**Files:**
- Create: `app/models/shop.rb`, `app/controllers/{home,menu,seasonal,carts,cart_items}_controller.rb`, views, `app/views/layouts/application.html.erb` (brand header with Home · Menu · Seasonal · Order and a cart badge, as in the pitch sketch), `app/javascript/controllers/{cart_stepper,dialog}_controller.js`
- Modify: `app/models/cart.rb`, `config/routes.rb`
- Test: `test/models/shop_test.rb`, `test/models/cart_test.rb`, `test/integration/shop_pages_test.rb`

**Interfaces:**
- Consumes: `PreorderBatch.current_open`, `.upcoming`, `FulfillmentDate#remaining_units`, `Housekeeping.run`.
- Produces:
  - `Shop.new(now:)` with `#open_batch`, `#menu_items(seasonal: false|true)` (batch_products of the open batch joined to active products; each item exposes `price`, `sold_out?`; `sold_out?` is true when `!is_available`, the quota is used up, or no orderable date has room for one unit), `#upcoming_seasonal` (seasonal products in scheduled batches, with the batch's `opens_at`), `#all_seasonal` (seasonal products with status active or archived).
  - `Cart.for_token(token) → Cart` (creates one with `expires_at = 7.days.from_now` and `batch = current_open`). `Cart#add(batch_product, qty = 1)`, `#set_quantity(cart_item, qty)` (0 removes it), `#lines` → `[{item, unit_price, quantity, line_total}]` priced from current data, `#total`, `#units`, `#problems` → array of Indonesian messages (batch closed, item paused or sold out).
  - Cookie `cart_token` (signed, httponly, 7 days). `ApplicationController#current_cart`. Every public controller runs `before_action { Housekeeping.run }`.
  - Routes: `root "home#show"`, `get "menu"`, `get "seasonal"`, `resource :cart, only: :show, path: "order"`, `resources :cart_items, only: [:create, :update, :destroy]`.
- [ ] **Step 1: Write failing tests:**
  - shop_test: `test "menu hides other batches and draft products"`, `test "item is sold out when its day is full"`, `test "upcoming seasonal lists items of scheduled batches with opens_at"`.
  - cart_test: `test "adding twice increases quantity"`, `test "quantity 0 removes the line"`, `test "lines use the current price"` (change `price_override` after adding, and the line shows the new price), `test "problems lists a paused item and a closed batch"`.
  - shop_pages_test: `get menu_path` shows the product name and `Rp 120.000`. With no open batch, Home shows the next batch's opening date (FR-105). Posting `cart_items_path` then `get cart_path` shows the item and total.
- [ ] **Step 2: Run** `bin/rails test test/models/shop_test.rb test/models/cart_test.rb test/integration/shop_pages_test.rb`, and see it fail.
- [ ] **Step 3: Implement the models, controllers and views.** The Seasonal page has three sections: Current (with add to cart), Upcoming ("Dibuka <date>", no add button), and a "Semua rasa musiman" button that opens a `<dialog>` (Stimulus `dialog`). After an item is added, a Turbo Stream updates the cart badge and shows "Ditambahkan · Lihat keranjang".
- [ ] **Step 4: Run** the tests, and see them pass.
- [ ] **Step 5: Commit** `feat: public menu, seasonal page and cart`.

### Task 5: Checkout (place order)

**Files:**
- Create: `app/models/checkout.rb`, `app/controllers/checkouts_controller.rb`, `app/views/checkouts/new.html.erb`
- Test: `test/models/checkout_test.rb`, `test/integration/checkout_flow_test.rb`

**Interfaces:**
- Consumes: `Cart#lines/#units/#problems`, `FulfillmentDate.orderable_for`, `Order#reserve_quota!`, `PhoneNumber.normalize`, `Setting.get`.
- Produces:
  - `Checkout.new(cart:, params:)` (ActiveModel) with attributes `name, phone, email, fulfillment_date_id, customer_note`. `#place → Order | false`, with `errors` in Indonesian. `#place` does, in one transaction: return `cart.converted_order` if the cart is already `converted` (idempotent); validate (problems, at least one of phone/email, date in `orderable_for(units:)`); find the customer by normalised phone, then lower-cased email, or create one; create the order (`public_token: SecureRandom.hex(32)`, snapshots, `payment_due_at = now + payment_window_hours`, `locale "id"`) and its items from `cart.lines`; `order.reserve_quota!`; create a `Payment` (`provider: manual, method: bank_transfer, amount: total, status: pending, expires_at: payment_due_at`); write `OrderStatusHistory` (nil → pending_payment, actor customer); mark the cart converted; `Notification.enqueue(order, :order_placed)` (Task 8 defines it; stub it until then); `order.reload` to pick up `order_number`. `Order::SoldOut` → `errors.add(:base, "Hari itu baru saja penuh. Pilih hari lain.")` and returns false (the cart is kept).
  - Routes: `resource :checkout, only: [:new, :create]`. Success redirects to `order_path(order.public_token)`.
  - `rate_limit to: 10, within: 1.minute, only: :create` on the controller.
- [ ] **Step 1: Write failing tests** in checkout_test:
  - `test "creates a pending order with server prices and a payment row"`: total 240000, `payment.status == "pending"`, `payment_due_at ≈ now + 24h`, `order_number =~ /\APO-\d{6}\z/`.
  - `test "second place on the same cart returns the same order"` (Review Focus 1): both calls return the same id, and `Order.count` rises by 1.
  - `test "uses price changed after adding to cart"` (Review Focus 2a).
  - `test "paused item blocks checkout"` (Review Focus 2b): returns false, and the error mentions the item name.
  - `test "full day gives friendly error and keeps cart"` (Review Focus 3): fill the date first; returns false; `cart.reload.status == "active"`; no order created.
  - `test "batch closed during checkout"` (Review Focus 3): set `closes_at` to the past; returns false with "Pemesanan untuk batch ini sudah ditutup."
  - `test "matches an existing customer by phone"`: `Customer.count` unchanged, and the order's `customer_name` is the new name.
  - `test "requires phone or email"`.
  - checkout_flow_test: posting the form redirects to `/orders/<token>`, and the page shows the order number.
- [ ] **Step 2: Run, and see it fail. Step 3: Implement.** The form shows only orderable dates for the cart's units. Full days are listed disabled with "Penuh". A privacy line explains why phone and email are needed.
- [ ] **Step 4: Run** `bin/rails test test/models/checkout_test.rb test/integration/checkout_flow_test.rb`, and see it pass.
- [ ] **Step 5: Commit** `feat: checkout reserves capacity and creates a bank-transfer payment`.

### Task 6: Order tracking page and receipt upload

**Files:**
- Create: `app/controllers/orders_controller.rb` (show by token), `app/controllers/payment_proofs_controller.rb`, views
- Modify: `app/models/payment_proof.rb`, `app/models/payment.rb`
- Test: `test/models/payment_proof_test.rb`, `test/integration/order_tracking_test.rb`, `test/fixtures/files/{receipt.jpg,receipt.pdf,fake.jpg,big.jpg}` (generate `big.jpg` at 6 MB in the test with a valid JPEG header plus padding)

**Interfaces:**
- Produces:
  - `PaymentProof` with `has_one_attached :file`. It validates `content_type ∈ %w[image/jpeg image/png image/webp application/pdf]` (Marcel identifies it from bytes) and `byte_size <= 5.megabytes`, with Indonesian messages.
  - `Payment#submit_proof!(file:, sender_bank:, sender_account_name:, transfer_amount:) → PaymentProof`. It is allowed only while the order is `pending_payment` and `now < payment_due_at`, or when the latest proof was rejected and the deadline has not passed. It sets the payment to `awaiting_verification` and enqueues `:proof_uploaded_owner`.
  - Routes: `resources :orders, only: :show, param: :token`, nested `resource :payment_proof, only: :create`. An unknown token renders a 404 page with the shop's WhatsApp link.
  - The tracking page shows: status in Indonesian, items, total, amount owed, pickup date and place, the bank accounts from settings with the exact amount and the deadline (`"Bayar sebelum Sen, 14 Des 10.30 WIB"`), the upload form or the proof's status, the status history, and a "Chat via WhatsApp" link with the order number. It shows no phone or email.
- [ ] **Step 1: Write failing tests:**
  - `test "accepts a jpeg receipt and sets payment awaiting_verification"`.
  - `test "rejects a renamed exe"` (Review Focus 4): `fake.jpg` holds `"MZ"` bytes → invalid, payment still `pending`.
  - `test "rejects a 6 MB file"` (Review Focus 4).
  - `test "refuses upload after the deadline"`.
  - tracking test: the page shows the order number, `Rp 240.000`, the bank account number, and not the customer's phone. An unknown token gives 404.
- [ ] **Step 2: Run, and see it fail. Step 3: Implement. Step 4: Run, and see it pass.**
- [ ] **Step 5: Commit** `feat: order tracking page with bank transfer receipt upload`.

### Task 7: Order lifecycle: transitions, receipt approval, cancel, refund

**Files:**
- Create: `app/models/order_transition.rb`
- Modify: `app/models/order.rb`, `payment_proof.rb`, `refund.rb`
- Test: `test/models/order_transition_test.rb`, `test/models/payment_proof_review_test.rb`, `test/models/refund_test.rb`

**Interfaces:**
- Produces:
  - `OrderTransition::ALLOWED`, copied from `docs/flowcharts/05-order-status-state-machine.mmd` minus `out_for_delivery` (P2): `pending_payment → [paid, cancelled]`, `paid → [confirmed, cancelled]`, `confirmed → [in_production, cancelled]`, `in_production → [ready, cancelled]`, `ready → [completed, cancelled]`, `cancelled → [paid, refunded]`, `completed → [refunded]`.
  - `Order#transition_to!(to, actor:, admin: nil, note: nil)`. It raises `Order::InvalidTransition` (message `"tidak bisa dari <from> ke <to>"`), sets the matching timestamp (`paid_at`, `confirmed_at`, `ready_at`, `completed_at`, `cancelled_at`), writes `OrderStatusHistory` and an `AuditLog` (when an admin acts), releases quota on `cancelled`, and enqueues the notification for `paid/cancelled/ready/refunded`.
  - `Order#cancel!(reason:, admin: nil, actor:)`: requires a reason when the status is `in_production` or later.
  - `PaymentProof#approve!(admin)`: in one transaction, sets proof `approved`, payment `succeeded`, `paid_at`, `verified_by`, and `order.amount_paid = total`. If the order is `pending_payment`, it runs `mark_quota_sold!` then `transition_to!(:paid)`. If the order is `cancelled` with `cancel_reason == "payment_timeout"`, it runs `reserve_quota!` + `mark_quota_sold!` + `transition_to!(:paid, note: "Pembayaran terlambat diterima")`, and on `SoldOut` raises `PaymentProof::LateAndFull` ("Hari penuh, perlu refund") after recording the payment as succeeded so the refund can be logged. Then, if `auto_confirm_paid_orders`, `transition_to!(:confirmed, actor: :system)`.
  - `PaymentProof#reject!(admin, reason:)`: sets proof `rejected` and payment back to `pending`, and enqueues `:proof_rejected`.
  - `Refund.record!(order:, amount:, method:, reason:, reference:, admin:)`: creates a `completed` refund, raises if `amount_refunded + amount > amount_paid`, and when it becomes equal runs `order.transition_to!(:refunded)`.
- [ ] **Step 1: Write failing tests:**
  - `test "completed to paid is refused"`, `test "cancel releases units"`, `test "history row per change"`.
  - `test "approve marks paid then confirmed and sells units"`.
  - `test "approve after timeout reinstates when room"` and `test "approve after timeout and day full raises LateAndFull and keeps payment"` (Review Focus 5).
  - `test "reject puts payment back to pending"`.
  - `test "full refund moves cancelled order to refunded"`, `test "refund over amount paid is refused"`, `test "partial refund keeps status"`.
- [ ] **Step 2: Run, and see it fail. Step 3: Implement. Step 4: Run, and see it pass.**
- [ ] **Step 5: Commit** `feat: order state machine, receipt approval and manual refunds`.

### Task 8: Email notifications

**Files:**
- Create: `app/mailers/order_mailer.rb`, `app/mailers/owner_mailer.rb`, views in Indonesian (HTML and text)
- Modify: `app/models/notification.rb`, `config/environments/development.rb` (`delivery_method :file`, location `tmp/mails`), `production.rb` (SMTP from `SMTP_*` env vars)
- Test: `test/models/notification_test.rb`, `test/mailers/order_mailer_test.rb`

**Interfaces:**
- Produces:
  - `Notification.enqueue(order, template)`, where template ∈ `order_placed, payment_received, proof_rejected, order_cancelled, order_ready, order_refunded, proof_uploaded_owner`. It creates a row with `channel email`, `dedupe_key "#{order.id}:#{template}:email"` (rescues the unique violation, so no double send), and the recipient (`order.customer_email`, or the owner's admin email for `*_owner`). With no recipient it sets status `skipped`. Otherwise it delivers through `deliver_later` after commit, and the job marks it `sent` or `failed` with `error_message`.
  - `order_placed` contains the order number, items, total, bank accounts, the deadline and the tracking link. `order_ready` contains the pickup place, date and instructions.
- [ ] **Step 1: Write failing tests:** enqueue twice → 1 row. No email → `skipped`. `order_placed` mail has subject `"Pesanan PO-001001 – J's Sweets"`, and its body includes the bank account number and the tracking URL.
- [ ] **Step 2: Run, and see it fail. Step 3: Implement**, replacing the Task 5 stub. **Step 4: Run, and see it pass.**
- [ ] **Step 5: Commit** `feat: email notifications with dedupe`.

### Task 9: Admin authentication and roles

**Files:**
- Create: via `bin/rails generate authentication`, then adapt: model `AdminUser` (table `admin_users`, column `email`), `Session` (`admin_user_id`), `Current.admin_user`, `Admin::SessionsController`, `app/controllers/admin/base_controller.rb`, `lib/tasks/admin.rake`
- Test: `test/controllers/admin/sessions_controller_test.rb`, `test/integration/admin_access_test.rb`

**Interfaces:**
- Produces:
  - `Admin::BaseController`, which all admin controllers inherit. It requires authentication, requires `admin_user.is_active`, runs `Housekeeping.run`, uses layout `admin`, and provides `require_owner!` (for settings, refunds, price/menu/batch edits). Staff may use orders, receipts, production and packing.
  - Login at `/admin/login` with `rate_limit to: 5, within: 15.minutes` and a generic error "Email atau kata sandi salah". Sessions are stored in the DB with a permanent signed cookie (Rails generator default).
  - `bin/rails "admin:create[email,Full Name,owner]"`, which reads the password from `ADMIN_PASSWORD`.
  - The generator's password-reset mailer and routes are removed (the owner resets staff passwords; *shortcut: no self-service reset*).
- [ ] **Step 1: Write failing tests:** correct login → redirect to `/admin`. Wrong password → same generic message. An inactive admin can't log in. Staff `get admin_settings_path` → 403. Logged-out `get admin_orders_path` → redirect to login.
- [ ] **Step 2: Run, and see it fail. Step 3: Implement. Step 4: Run, and see it pass.**
- [ ] **Step 5: Commit** `feat: admin login with roles`.

### Task 10: Admin orders, dashboard, production and packing lists

**Files:**
- Create: `app/controllers/admin/{dashboard,orders,order_transitions,payment_proofs,refunds,production_lists,packing_lists}_controller.rb`, views, `app/views/layouts/admin.html.erb` (mobile-first bottom nav: Beranda, Pesanan, Produksi, Packing, Menu), `print.css` rules
- Test: `test/integration/admin_orders_test.rb`

**Interfaces:**
- Consumes: Task 7 model methods, the views `v_production_list` and `v_packing_list` (read with `select_all`), `whatsapp_link`.
- Produces:
  - Dashboard (FR-080): open batch, a card per date (`sold/capacity`, remaining), "Bukti transfer perlu dicek: N" linking to orders filtered `?filter=to_verify`, total owed (sum of `amount_owed` over non-cancelled, non-refunded orders), and today's pickups.
  - Orders index (FR-081): filters `batch_id`, `fulfillment_date_id`, `status`, `filter=to_verify|unpaid`, plus search on `q` (order number, name, phone), newest first, 50 per page using plain `limit`/`offset`.
  - Order show: items, totals, payments with the receipt image or PDF link (served through `rails_blob_path` inside the authenticated admin page; proof blobs are never linked from public pages), Approve, Reject (reason), allowed transition buttons, Cancel (reason), Record refund (owner), admin note, WhatsApp link to the customer, and history.
  - Production list (FR-082): `?batch_id&date`, grouped rows from `v_production_list` (`qty_to_bake`, `units_to_bake`, `qty_awaiting_payment`), "Diperbarui <time>", Print.
  - Packing list (FR-083): `?date`, rows from `v_packing_list` with amount owed in red when above 0, checkboxes, and bulk "Tandai siap" / "Sudah diambil" through `transition_to!`. Orders that can't move are skipped and listed in the flash.
- [ ] **Step 1: Write failing tests:** a staff user sees the dashboard owed total `Rp 240.000`. Approving a proof from the order page changes the status text to "Dikonfirmasi". The packing bulk-ready moves 2 orders and reports 1 skipped. The production list shows `12` to bake for the fixture date. Record refund as staff → 403.
- [ ] **Step 2: Run, and see it fail. Step 3: Implement. Step 4: Run, and see it pass.**
- [ ] **Step 5: Commit** `feat: admin dashboard, orders, production and packing lists`.

### Task 11: Admin menu, seasonal, batches, settings

**Files:**
- Create: `app/controllers/admin/{products,seasonal,batches,fulfillment_dates,batch_products,settings}_controller.rb`, views
- Modify: `app/models/product.rb` (`has_one_attached :photo`, `price` accessor writing the Standard variant), `preorder_batch.rb`
- Test: `test/models/preorder_batch_test.rb`, `test/integration/admin_catalog_test.rb`

**Interfaces:**
- Produces:
  - Product form (FR-001/006/084): name, price, photo (JPEG/PNG/WebP ≤ 5 MB), description, allergens (checkboxes: gluten, susu, telur, kacang, kedelai, plus free text), seasonal flag, status. A product with order items can't be destroyed, only archived.
  - Seasonal page (pitch breadboard): tabs Upcoming / Current / Semua rasa musiman, with "Tambahkan ke batch" on past flavours.
  - Batch page: fields, dates (add, edit capacity, remove if no orders; capacity below sold shows the CHECK error as "Sudah terjual N, kapasitas tidak boleh kurang"), menu items (add product, optional price override and quota, toggle available).
  - `PreorderBatch#publish!` raises `PreorderBatch::NotReady` without ≥ 1 active date, ≥ 1 available item and a pickup location in settings. Lifecycle buttons: Publish → scheduled, Buka sekarang (refused while another batch is open), Tutup, Mulai produksi (all `confirmed` orders → `in_production`), Mulai pengambilan (fulfilling), Arsipkan (only when every order is completed, cancelled or refunded), Batalkan batch (cancels all orders with reason "Batch dibatalkan"; paid ones then show "Refund owed").
  - Settings form (owner only): every `Setting::DEFAULTS` key, with bank accounts as up to 3 rows.
- [ ] **Step 1: Write failing tests:** publish without a date raises NotReady. Opening while another batch is open is refused. Start production moves only confirmed orders. Archive is refused while an order is `ready`. Deleting a product with orders archives it instead. Saving the product price updates its Standard variant.
- [ ] **Step 2: Run, and see it fail. Step 3: Implement. Step 4: Run, and see it pass.**
- [ ] **Step 5: Commit** `feat: admin menu, seasonal, batches and settings`.

### Task 12: Seed data, end-to-end test, run instructions

**Files:**
- Create: `db/seeds/demo.rb` (dev only: owner `owner@jsweets.test` with password from `ADMIN_PASSWORD`; 4 cookies, 2 of them seasonal; open batch "Minggu Ini" with Sat capacity 144 and Sun capacity 96; one scheduled seasonal batch; settings with a demo bank account), `test/system/order_to_pickup_test.rb`, `README.md`
- Modify: `test/application_system_test_case.rb` (`driven_by :selenium, using: :headless_chrome, screen_size: [390, 844]`), `docs/prd/PRD.md` (payment rows reflect the Q1 decision), `docs/README.md` (link the app README)

- [ ] **Step 1: Write the system test** `test "customer orders, uploads receipt, owner approves and hands over"`: visit Menu → add Chocolate Chip → Order → Checkout (Sarah, 0812…, Sabtu) → sees the order number and bank account → attaches `receipt.jpg` → "Menunggu verifikasi". Admin logs in → opens the order → Setujui → packing list → Tandai siap → Sudah diambil. The customer's tracking page shows "Selesai".
- [ ] **Step 2: Run** `bin/rails test:system`, and see it fail until the seeds and fixtures line up. Fix only test data or wiring. A product bug goes back to its task.
- [ ] **Step 3: Run the full suite:** `bin/rails test && bin/rails test:system && bin/brakeman -q && bin/rubocop`. Expected: 0 failures, no brakeman warnings, rubocop clean.
- [ ] **Step 4: Write the README:** prerequisites, `.env`, `bin/setup`, `bin/dev`, creating the owner, the demo seed, running tests, and the production notes (Dockerfile with libvips, `SMTP_*`, a cron or Solid Queue recurring job calling `Housekeeping.run` every minute, daily `pg_dump`).
- [ ] **Step 5: Commit** `test: end-to-end order flow; docs: run instructions`.
