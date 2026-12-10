# PRD: Pre-order web app for a home bakery

| | |
|---|---|
| Status | Draft v1, 2026-12-10 |
| Source of truth | [Pitch](../source/pitch.md) · [Pitch summary](../source/pitch-summary.md) |
| Related | [Requirements matrix](requirements-matrix.md) · [User stories](user-stories.md) · [Open questions](open-questions.md) · [Database](../database/design-decisions.md) · [Flowcharts](../flowcharts/README.md) |

**How to read the labels**
- **Source.** `Pitch` = in the pitch document. `Brief` = in the build brief that asked for this PRD. `Suggested addition` = added by the PRD author; accept or remove it.
- **Brief ✗ pitch.** The build brief asks for something the pitch's no-gos exclude from v1. These are kept out of the MVP and given P1 or P2.
- **Priority.** `P0` = MVP (fits the pitch's appetite of *"1.5 weeks, 2 developers"*). `P1` = next release. `P2` = later.

---

## 1. Overview

### 1.1 Vision
A home baker posts what's available this week and customers pre-order and pay in one place. The owner sees **every order, what's owed, and what to bake by when** on one screen, *"instead of chasing it across texts and DMs."* (Pitch)

### 1.2 Problem statement (from the pitch)
| ID | Who | Problem |
|---|---|---|
| P-C1 | Customer | Has to message the owner and wait for a reply to order. |
| P-C2 | Customer | *"No idea what's actually available until she asks."* |
| P-C3 | Customer | Payment happens separately (*"confirming payment over Venmo"*). |
| P-C4 | Customer | Orders get *"lost in a pile of other DMs."* |
| P-C5 | Customer | *"No record of what she ordered or when to pick it up."* |
| P-O1 | Owner | Orders are *"scattered across three different apps,"* at all hours. |
| P-O2 | Owner | Tracks who ordered what, who paid, how much to bake and due dates by hand, *"on a sticky note or a messy spreadsheet."* |
| P-O3 | Owner | *"She's lost orders."* |
| P-O4 | Owner | *"Double-booked her baking capacity."* |
| P-O5 | Owner | *"Forgotten who still owes her money."* |
| P-O6 | Owner | *"She hates being her own order-management system."* |

### 1.3 Target customers
- **The owner:** a single home-based baker or maker selling their own products under their own brand (Pitch: *"single-owner, her own branded page"*). Assumed to sell in Indonesia, in IDR (Brief).
- **End customers:** the owner's local regulars and neighbors, mostly on phones, arriving from an Instagram or WhatsApp link. They pick up in person (Pitch: *"pickup only"*).

### 1.4 Goals
1. **G1.** Every order is placed and paid in the app, not in chat (P-C1, P-C3, P-O1).
2. **G2.** Customers can always see what's available and when (P-C2).
3. **G3.** A pickup day can never be overbooked (P-O4).
4. **G4.** The owner can see what to bake per day and who owes money without any manual tracking (P-O2, P-O5).
5. **G5.** Every customer gets a durable record of their order and pickup time (P-C4, P-C5, P-O3).

### 1.5 Non-goals for v1 (pitch no-gos, kept)
- A marketplace with several shops.
- Delivery or shipping logistics. *Delivery is designed as P2 because the brief asks for it.*
- Inventory, ingredient tracking, recipe costing, accounting.
- Partial payments or deposits, and automated refunds. *Deposits and gateway refunds are designed as P2 because the brief asks for them.*
- A full storefront with SKUs and variants. *The schema supports variants. The MVP admin screen shows one price per item.*

### 1.6 Success metrics
| Metric | Definition | Target (after 4 batches) | Source |
|---|---|---|---|
| Orders per batch | Paid orders in a batch | Baseline at batch 1, then +20% | Brief |
| Sell-out rate | `sold_units / capacity_units` across a batch's dates at close | ≥ 85% | Brief |
| Repeat customers | Share of a batch's customers with an earlier paid order | ≥ 40% | Brief |
| Fewer chat orders | Share of orders placed by customers in the app (`source = web`) | ≥ 80% (the rest entered by the owner, `source = admin`) | Brief |
| Overbooked days | Days where `sold_units > capacity_units` | **0** (enforced by the database) | Pitch (P-O4) |
| Unpaid at pickup | Orders handed over with `total − paid > 0` | **0** | Pitch (P-O5) |
| Unpaid order expiry rate | `pending_payment` orders that time out | < 15% (higher means checkout or payment friction) | Suggested addition |
| Owner admin time per batch | Self-reported hours spent on order admin | −50% compared to before | Suggested addition |

---

## 2. Personas

| Persona | Description | Main needs |
|---|---|---|
| **Customer ("Sarah")** | A regular or neighbor, on a phone, often coming from Instagram. Doesn't want an account. | See what's available and which days still have room. Order in under 2 minutes. Pay with QRIS or an e-wallet. Get a confirmation and a pickup reminder. |
| **Owner / admin ("Priya")** | Bakes alone and runs the shop from a phone between batches. Not technical. | Set up the menu and days quickly. Never overbook. See money owed, a bake list and a packing list. Fix the odd order by hand. |
| **Staff** (P1, optional) | A family member or helper who packs and hands over orders. | Packing list, mark orders ready or completed. No access to money settings. |
| **Courier** (P2, optional) | Delivers orders when delivery is turned on. | Their own delivery list for the day, mark orders delivered. |

---

## 3. Scope by release

| Area | P0 (MVP) | P1 | P2 |
|---|---|---|---|
| Catalog | Item: name, price, photo, description, allergens. Seasonal flag. | Variants (box of 6/12), categories, several photos | n/a |
| Batches | Batch with open/close times and pickup dates with a cap | Per-item quota, duplicate batch, time slots | Waitlist |
| Checkout | Cart, guest checkout, order note | Gift message, owner-entered (DM) orders | Customer accounts (magic link) |
| Payment | Gateway (QRIS, VA, e-wallet), full amount upfront, auto-cancel | Manual bank transfer with proof upload | Deposit (DP), gateway refund API |
| Fulfillment | Pickup on a date at one location | Pickup time slots | Delivery zones, fees, courier |
| Notifications | Email: order placed, paid, cancelled, ready. WhatsApp click-to-chat links | WhatsApp API messages, reminders | Marketing opt-in messages |
| Admin | Orders, status changes, production list, packing list, menu and seasonal editing, batch setup, manual refund record | Reports, CSV export, customer list, staff role, proof review queue | Courier role |
| Site | Home, Menu, Seasonal, Cart, Checkout, Confirmation, Track order. Mobile-first, Indonesian | English, product detail, How to order, FAQ, About, Contact, SEO, analytics | Reviews, promo codes |

---

## 4. Functional requirements

Detailed traceability (problem → requirement → story → flow → tables) is in the [requirements matrix](requirements-matrix.md).

### 4.1 Product catalog
| ID | Requirement | P | Source | Edge cases and error states |
|---|---|---|---|---|
| FR-001 | The system shall let the owner create, edit and archive an item with name, price (IDR), at least one photo, description and allergens. | P0 | Pitch (Fix 1) + Brief (allergens) | Missing name or negative price: field error, not saved. Photo not JPG/PNG/WebP or over 5 MB: rejected with a message. An item that appears on placed orders can only be archived, never deleted. |
| FR-002 | The system shall mark each item as regular or seasonal, and list it on the Menu or Seasonal page to match. | P0 | Pitch (sketch, breadboards) | Seasonal item not in any open or scheduled batch: shown only in "all past seasonal flavours". |
| FR-003 | The system shall record a price change for future orders only. Existing orders keep the name and price they were placed with. | P0 | Brief | Price edited while a customer is checking out: the server recalculates at Place order, and the cart shows the new total before payment. |
| FR-004 | The system shall support several variants per item (e.g. box of 6, box of 12), each with its own price and pieces-per-unit. | P1 | Brief ✗ pitch (rabbit hole: "variants") | A variant with existing orders can only be deactivated. At least one active variant must remain. |
| FR-005 | The system shall let the owner group items into categories and set their display order. | P1 | Brief | Deleting a category with items: the items move to "Uncategorised". |
| FR-006 | The system shall show allergens on every product card and product page. | P0 | Brief | No allergens entered: show "Ask us about allergens" instead of an empty field. |

### 4.2 Pre-order batches and pickup dates
| ID | Requirement | P | Source | Edge cases and error states |
|---|---|---|---|---|
| FR-010 | The system shall let the owner create a pre-order batch with a name, ordering open time, ordering close time, and a menu of items (with an optional per-batch price). | P0 | Brief (pitch: "posts what's available") | Close time not after open time: rejected. Publishing a batch with no date or no item: blocked with a message. |
| FR-011 | The system shall let the owner add one or more pickup dates to a batch, each with a capacity in pieces (e.g. 144 for "12 dozen"). | P0 | Pitch (Fix 2) | Duplicate date in the same batch: rejected. Lowering capacity below what's already sold: rejected, with the sold count shown. |
| FR-012 | The system shall open and close ordering automatically at the batch's open and close times. | P0 | Brief | The owner closes early: no new orders. Pending ones can still be paid until their deadline. |
| FR-013 | The system shall allow a per-date order cutoff that is earlier than the batch close time. | P1 | Brief | Cutoff passes while a customer is on checkout: Place order fails with "ordering for this date has closed". |
| FR-014 | The system shall move a batch through `draft → scheduled → open → closed → in_production → fulfilling → archived`, or to `cancelled`, as in [flow 06](../flowcharts/06-batch-lifecycle.mmd). | P0 | Brief | Cancelling a batch that has paid orders: requires confirmation and creates refund tasks (FR-066). |
| FR-015 | The system shall let the owner duplicate a past batch (menu, dates shifted by N days, capacities). | P1 | Suggested addition | Archived items in the source batch are skipped, with a notice. |
| FR-016 | The system shall show a scheduled batch's seasonal items on the Seasonal page as "Upcoming", with the date ordering opens. | P0 | Pitch (consumer breadboard) | No scheduled batch: the section is hidden. |

### 4.3 Capacity, quota and sold-out handling
| ID | Requirement | P | Source | Edge cases and error states |
|---|---|---|---|---|
| FR-020 | The system shall count each order against its pickup date as the sum of quantity × pieces-per-unit. | P0 | Pitch (Fix 2) | n/a |
| FR-021 | The system shall reject any order that would take a date's reserved + sold pieces above its capacity, and shall hide a date from customers once it's full. | P0 | Pitch (*"that date disappears from customer options automatically"*) | Two customers buy the last spot at the same moment: exactly one succeeds, the other sees "That day just filled up" and the dates that still have room. |
| FR-022 | The system shall hold (reserve) capacity from Place order until payment or until the payment deadline, and release it automatically when the deadline passes. | P0 | Brief | The payment deadline passes while the customer is on the gateway page: the gateway invoice expires at the same moment, so no late charge is possible. A late manual transfer is handled per FR-055. |
| FR-023 | The system shall let the owner set a maximum quantity per item per batch, and show the item as "Sold out" when it's reached. | P1 | Brief | Mixed cart where one item is sold out: the whole order is rejected and the cart marks that item. Nothing is held. |
| FR-024 | The system shall show remaining availability ("Only 2 boxes left for Sat") when a date or item is below 20% remaining. | P1 | Suggested addition | n/a |
| FR-025 | The system shall let a customer join a waitlist for a full date or sold-out item and notify them when space opens or the next batch opens. | P2 | Brief | Space frees up because an order expired: notify the earliest waiting customers first. No hold is given, so whoever orders first gets it. |
| FR-026 | The system shall let the owner raise or lower a date's capacity at any time, but never below the pieces already sold. | P0 | Suggested addition | Covered in FR-011. |

### 4.4 Cart and checkout
| ID | Requirement | P | Source | Edge cases and error states |
|---|---|---|---|---|
| FR-030 | The system shall let a customer add items to a cart, change quantities, remove items and see the running total, from any page via a cart pop-up. | P0 | Pitch (sketch /order, breadboard) | Quantity < 1: item removed. Quantity above what's possible: capped, with a message. |
| FR-031 | The system shall keep the cart for 7 days on the same device without needing an account. | P0 | Brief | The batch closes while items are in the cart: the cart shows "This batch has closed" and a link to the next batch. |
| FR-032 | The system shall allow guest checkout with name, WhatsApp number and email (at least one of phone or email required; both recommended). | P0 | Brief | Invalid Indonesian phone number (normalised to +62): field error. Email typo such as "gmial.com": "did you mean…" hint (P1). |
| FR-033 | The system shall require the customer to choose a pickup date from the dates that still have room. | P0 | Pitch | No date has room: checkout shows "All pickup days are full" and offers the waitlist (P2) or the Instagram link. |
| FR-034 | The system shall accept an optional order note (max 500 characters). | P0 | Brief | Over the limit: counter turns red and the text is cut off. |
| FR-035 | The system shall accept an optional gift message (max 200 characters), printed on the packing list. | P1 | Brief | n/a |
| FR-036 | The system shall recalculate all prices, discounts and totals on the server when the order is placed. | P0 | Suggested addition (security) | Tampered price in the request: ignored. The server total is the one charged. |
| FR-037 | The system shall match the customer to an existing customer record by phone, then email, without exposing that customer's other orders. | P0 | Brief | Same phone, different name: keep the existing record, store the new name on the order only. |
| FR-038 | The system shall let customers create an account (email magic link) to see their order history. | P2 | Brief | n/a |
| FR-039 | The system shall let the owner enter an order on a customer's behalf (e.g. from a DM), subject to the same capacity checks, and send the customer a payment link. | P1 | Suggested addition (supports the "fewer chat orders" metric) | No room: the owner sees the same sold-out error. |

### 4.5 Fulfillment
| ID | Requirement | P | Source | Edge cases and error states |
|---|---|---|---|---|
| FR-040 | The system shall show the pickup address, date and pickup instructions on the checkout summary, confirmation page, emails and tracking page. | P0 | Pitch (P-C5) | No pickup location in settings: publishing a batch is blocked. |
| FR-041 | The system shall let the owner define pickup time slots per date, optionally with a maximum number of orders per slot, and require customers to pick one. | P1 | Brief | Slot full: hidden. All slots full while the date still has room: the date is shown as full. |
| FR-042 | The system shall support delivery as a second method, with delivery zones matched by postal code, a flat fee per zone, and a minimum order per zone. | P2 | Brief ✗ pitch ("pickup only") | Postal code outside every zone: "We don't deliver there yet", pickup offered instead. Below the zone minimum: amount still needed shown. |
| FR-043 | The system shall add the delivery fee to the order total and show it as its own line. | P2 | Brief | n/a |
| FR-044 | The system shall give the owner a per-date list of pickups (and deliveries, P2) with slot, contact and amount owed. | P0 | Pitch | n/a |
| FR-045 | The system shall let the owner record a no-show and choose to hold the order, or cancel it under the shop's no-show policy. | P1 | Suggested addition | Policy not set: hold by default. |

### 4.6 Payment
| ID | Requirement | P | Source | Edge cases and error states |
|---|---|---|---|---|
| FR-050 | The system shall collect the full order total upfront through a payment gateway (Xendit or Midtrans) supporting QRIS, virtual accounts and e-wallets, on the gateway's hosted page. | Deferred (owner decision Q1: bank transfer only in the MVP) | Pitch (Fix 3) + Brief (Indonesian methods) | Gateway down when creating the invoice: the order is held until its deadline and the page offers "Try paying again". |
| FR-051 | The system shall mark an order paid only after a gateway webhook whose signature is valid and whose amount equals the order total. | Deferred (owner decision Q1: bank transfer only in the MVP) | Suggested addition (fraud) | Invalid signature: logged and ignored. Amount mismatch: order not marked paid, flagged for the owner. |
| FR-052 | The system shall process each gateway event at most once. | Deferred (owner decision Q1: bank transfer only in the MVP) | Suggested addition | Duplicate webhook: acknowledged, no change. |
| FR-053 | The system shall cancel unpaid orders automatically at their payment deadline (default 24 h for bank transfer, `payment_window_hours`) and release their capacity. | P0 | Brief | Customer pays at the last second: whichever is recorded first wins (FR-055 covers a late payment). |
| FR-054 | The system shall support manual bank transfer: show the shop's bank account, the exact amount and the deadline (default 24 h), accept a proof upload (image or PDF, max 5 MB), and let the owner approve or reject it. | P0 (owner decision Q1) | Brief | Proof uploaded: auto-cancel pauses until the owner decides. Proof rejected: the customer can upload again before the deadline. Wrong file type or size: rejected on upload. |
| FR-055 | The system shall handle a payment that arrives after its order was auto-cancelled: reinstate the order if the date still has room, otherwise flag it for a manual refund. | P0 | Suggested addition | See [flow 04](../flowcharts/04-payment-flow.mmd). |
| FR-056 | The system shall support a down payment (DP) with the remaining balance due before pickup. | P2 | Brief ✗ pitch ("no deposits") | Balance unpaid at pickup: shown in red on the packing list. |
| FR-057 | The system shall show "amount owed" (total − paid) for every order and as a total on the dashboard. | P0 | Pitch (P-O5) | n/a |

### 4.7 Order lifecycle
Statuses: `pending_payment`, `paid`, `confirmed`, `in_production`, `ready`, `out_for_delivery` (P2), `completed`, `cancelled`, `refunded`. Allowed transitions are in [flow 05](../flowcharts/05-order-status-state-machine.mmd).

| ID | Requirement | P | Source | Edge cases and error states |
|---|---|---|---|---|
| FR-060 | The system shall give every order a human-readable number (e.g. `PO-001042`) and a secret tracking link. | P0 | Pitch (P-C5) | Tracking link guessed or shared: it shows only that order's status, items, date and first name. No phone or email. |
| FR-061 | The system shall allow only the transitions in flow 05, and record each one (from, to, who, when, note). | P0 | Brief | Invalid transition (e.g. `completed → paid`): rejected with "not allowed from <status>". |
| FR-062 | The system shall confirm paid orders automatically unless the owner turns on manual confirmation. | P0 | Suggested addition | n/a |
| FR-063 | The system shall let the owner move all confirmed orders of a batch to `in_production` in one action, and mark many orders `ready` or `completed` at once. | P0 | Suggested addition (owner time) | Selection includes orders in another status: those are skipped and listed. |
| FR-064 | The system shall let the owner cancel an order with a reason at any non-final status, releasing its capacity. Cancelling `in_production` or later needs a second confirmation. | P0 | Brief | n/a |
| FR-065 | The system shall let a customer cancel their own order from the tracking page while it's `pending_payment`. | P1 | Suggested addition | n/a |
| FR-066 | The system shall let the owner record a refund (amount, method, reference, reason). The order becomes `refunded` when refunds equal the amount paid. | P0 | Pitch (*"refunds handled manually by the owner"*) | Refund above the amount paid: rejected. Partial refund: the order keeps its status and the refund is listed. |
| FR-067 | The system shall issue refunds through the gateway API where the payment method supports it. | P2 | Brief ✗ pitch ("no refund automation") | Gateway refund fails: falls back to a manual refund task. |

### 4.8 Notifications
| ID | Requirement | P | Source | Edge cases and error states |
|---|---|---|---|---|
| FR-070 | The system shall email the customer when an order is placed (with payment link and deadline), paid, cancelled, ready for pickup, and refunded, in the order's language. | P0 | Brief (pitch P-C5 needs a record) | No email given: skipped and logged. Send fails: retried up to 5 times, then flagged on the order. |
| FR-071 | The system shall email the owner on each new paid order, and on each uploaded proof (P1). | P0 | Suggested addition | n/a |
| FR-072 | The system shall show WhatsApp click-to-chat buttons with prefilled text: for the customer to contact the shop about an order, and for the owner to message the customer from the order page. | P0 | Brief | Customer has no phone: the owner's button is hidden. |
| FR-073 | The system shall send WhatsApp template messages through an API provider for the same events as FR-070, only to customers who opted in. | P1 | Brief | Opt-out: skipped. Template not approved: falls back to email. |
| FR-074 | The system shall send a payment reminder 15 minutes before an unpaid order's deadline, and a pickup reminder the day before pickup. | P1 | Suggested addition | Order already paid or cancelled: reminder skipped. |
| FR-075 | The system shall never send the same notification twice for the same order event and channel. | P0 | Suggested addition | n/a |

### 4.9 Admin dashboard
| ID | Requirement | P | Source | Edge cases and error states |
|---|---|---|---|---|
| FR-080 | The system shall show a dashboard with: the open batch, remaining pieces per date, today's pickups, new paid orders, total money owed and proofs waiting for review (P1). | P0 | Pitch (*"one clean dashboard"*) | No batch open: shows the next scheduled batch and a "Create batch" button. |
| FR-081 | The system shall list orders with filters (batch, date, status, unpaid) and search (order number, name, phone), plus an order detail page with items, payments, history and notes. | P0 | Pitch | n/a |
| FR-082 | The system shall produce a production list per batch and date: total quantity and pieces per item, split into paid and awaiting payment. It shall be printable. | P0 | Pitch (*"how many of each flavor she needs to bake"*) | Orders cancelled after printing: the list shows the "last updated" time. |
| FR-083 | The system shall produce a packing list per date: one line per order with items, notes, gift message, slot and amount owed. It shall be printable. | P0 | Brief | n/a |
| FR-084 | The system shall provide Menu and Seasonals admin pages matching the pitch breadboard: edit menu; edit upcoming seasonal flavours; edit the current seasonal menu; edit all past seasonal flavours. | P0 | Pitch (admin breadboard) | Removing an item from an open batch that has orders: only "pause" (no new orders) is allowed. |
| FR-085 | The system shall show sales reports per batch and per month: orders, items sold, revenue, refunds, sell-out rate, repeat customers. | P1 | Brief | n/a |
| FR-086 | The system shall export orders, the production list, the packing list and customers to CSV. | P1 | Brief | Excel and Indonesian characters: UTF-8 with BOM. |
| FR-087 | The system shall list customers with order count, last order and total spent, and allow owner-only notes. | P1 | Brief | n/a |
| FR-088 | The system shall let the owner edit shop settings: name, pickup location, WhatsApp number, payment windows, bank accounts (P1), and page content (FAQ, About, How to order). | P0 | Suggested addition | Invalid WhatsApp number: rejected. |
| FR-089 | The system shall log every admin change to orders, payments, prices and settings (who, what, before, after, when). | P0 | Brief (audit) | n/a |

### 4.10 Admin access
| ID | Requirement | P | Source | Edge cases and error states |
|---|---|---|---|---|
| FR-090 | The system shall restrict admin pages by role. **owner**: everything. **staff**: orders, status changes, production, packing, proof review. **courier** (P2): their own delivery list. | P0 (owner) / P1 (staff) / P2 (courier) | Brief | Forbidden action: 403, logged. |
| FR-091 | The system shall authenticate admins by email and password (argon2id), lock the account for 15 minutes after 5 failed attempts, and use HttpOnly, Secure cookies. | P0 | Suggested addition (security) | Unknown email: the same error message as a wrong password. |
| FR-092 | The system shall let the owner invite and deactivate staff accounts. | P1 | Brief | The last active owner can't be deactivated. |
| FR-093 | The system shall offer two-factor authentication for the owner. | P2 | Suggested addition | n/a |

### 4.11 Promotions and reviews
| ID | Requirement | P | Source | Edge cases and error states |
|---|---|---|---|---|
| FR-095 | The system shall support promo codes (percent with an optional cap, or a fixed amount), with validity dates, minimum subtotal, total and per-customer usage limits, and an optional batch restriction. | P2 | Brief | All validation errors are in [flow 11](../flowcharts/11-promo-code-validation.mmd). Cancelled orders give their use back. |
| FR-096 | The system shall let customers with a completed order rate (1–5) and review each item, published after owner approval. | P2 | Brief | Review on a cancelled order: not allowed. |

### 4.12 Public site and content
| ID | Requirement | P | Source | Edge cases and error states |
|---|---|---|---|---|
| FR-100 | The system shall provide Home, Menu, Seasonal and Order (cart) pages with navigation as in the pitch sketch, under the shop's own brand name and logo. | P0 | Pitch (sketch) | n/a |
| FR-101 | The Seasonal page shall show upcoming seasonal flavours, the current seasonal menu with add to cart, and a pop-up of all past seasonal flavours. | P0 | Pitch (consumer breadboard) | Nothing seasonal right now: show the past flavours and "Follow us for the next drop". |
| FR-102 | The system shall provide Checkout, Confirmation and Track order pages. | P0 | Pitch | Unknown tracking token: 404 page with the shop's WhatsApp link. |
| FR-103 | The system shall provide a product detail page with all photos, full description, ingredients and allergens. | P1 | Brief | n/a |
| FR-104 | The system shall provide How to order, FAQ, About and Contact pages whose text the owner edits in settings. | P1 | Brief | n/a |
| FR-105 | When no batch is open, the system shall show the next batch's opening date and the shop's Instagram/WhatsApp links on Home and Menu. | P0 | Suggested addition | n/a |

### 4.13 Language, SEO, analytics
| ID | Requirement | P | Source | Edge cases and error states |
|---|---|---|---|---|
| FR-110 | The system shall show all public pages and messages in Indonesian, and offer English through a language switch. | P0 (ID) / P1 (EN) | Brief | Missing English text: falls back to Indonesian. |
| FR-111 | The system shall show prices as `Rp 120.000` and dates in Indonesian format and WIB time. | P0 | Brief | n/a |
| FR-112 | The system shall give each public page a title, description, Open Graph image, sitemap.xml and server-rendered HTML. | P1 | Brief | n/a |
| FR-113 | The system shall record page views and checkout funnel steps (menu → cart → checkout → paid) with privacy-friendly analytics, without third-party advertising cookies. | P1 | Brief | n/a |

---

## 5. Non-functional requirements
| ID | Requirement | P |
|---|---|---|
| NFR-001 | **Mobile performance.** Menu and checkout pages shall reach Largest Contentful Paint < 2.5 s at the 75th percentile on a mid-range Android over 4G. Product images shall be served resized and in WebP/AVIF, with initial JS per public page ≤ 150 KB gzipped. | P0 |
| NFR-002 | **Mobile-first design.** Every customer flow shall be usable at a 360 px width with one thumb. Tap targets ≥ 44 px. | P0 |
| NFR-003 | **Accessibility.** Public pages shall meet WCAG 2.1 AA for contrast, labels, keyboard use and image alt text. | P0 |
| NFR-004 | **Correctness under load.** Capacity checks shall stay correct with 100 checkouts at once (a batch opening announced on Instagram). This is tested with a concurrent load script before launch. | P0 |
| NFR-005 | **Security.** HTTPS only. Server-side validation of every input. CSRF protection on forms. Rate limits on checkout (10/min/IP), login and proof upload. Gateway webhook signatures verified. No card data stored. Secrets in environment variables. | P0 |
| NFR-006 | **Privacy (Indonesia PDP Law, UU 27/2022).** Collect only name, phone, email (and address for P2 delivery). Show a privacy notice at checkout. Opt-in for WhatsApp and marketing. Payment proofs and refund bank details are private (signed URLs, owner/staff only). Personal data can be deleted on request by anonymising it. | P0 |
| NFR-007 | **Backups.** Automated daily database backups kept ≥ 14 days, with point-in-time recovery where the host offers it. A restore is tested before launch and every quarter. File storage is versioned or backed up weekly. | P0 |
| NFR-008 | **Uptime.** ≥ 99.5% monthly for the public site and checkout. An uptime monitor alerts the owner and developer. The payment webhook endpoint is idempotent so gateway retries recover from outages. | P0 |
| NFR-009 | **Observability.** Error tracking on server and client. A daily check that `v_quota_drift` is empty and that no notification is stuck in `failed`. | P0 |
| NFR-010 | **Maintainability.** One codebase and one database. Schema changes only through migrations generated from `schema.dbml`. | P0 |
| NFR-011 | **Cost.** Runs on free or low tiers (under ~Rp 300.000/month excluding gateway fees) at up to ~500 orders/month. | P0 |

---

## 6. Release plan

### MVP (P0): fits "1.5 weeks, 2 developers"
| Days | Developer A (customer side) | Developer B (owner side) |
|---|---|---|
| 1–2 | Project setup, schema migration, Menu / Seasonal / Home pages | Admin login, menu and seasonal editing with photo upload |
| 3–4 | Cart, checkout, quota reservation | Batch and pickup-date setup, settings |
| 5–6 | Gateway invoice, webhook, expiry job | Order list and detail, status changes, manual refund record |
| 7 | Confirmation and tracking pages, emails | Production list, packing list, dashboard |
| 8 | Concurrency test (NFR-004), mobile pass, Indonesian copy | Audit log, WhatsApp links, backups and monitoring |

**MVP cut line:** if time runs short, ship without FR-016 ("Upcoming" seasonal) and the FR-089 audit-log UI (keep the table writes). Everything else in P0 is needed to remove a pitch problem.

### P1: about 2–3 weeks after launch, driven by owner feedback
Manual bank transfer with proof, English, pickup slots, variants, per-item quota, duplicate batch, owner-entered orders, WhatsApp API, reminders, reports and CSV, customer list, staff role, content pages, SEO and analytics.

### P2: later, only if demand is proven
Delivery (zones, fees, courier), deposits, gateway refunds, waitlist, promo codes, reviews, customer accounts, 2FA.

---

## 7. Risks and mitigations
| Risk | Likelihood / impact | Mitigation |
|---|---|---|
| **Overselling** a pickup day (two people buy the last spot) | Medium / High | Atomic conditional update plus database CHECK constraint (`chk_fd_no_oversell`). Holds expire. Concurrency test before launch (NFR-004). Daily drift check (NFR-009). Verified in `database/tests/schema-selfcheck.mjs`. |
| **Payment fraud**: fake "paid" webhook, edited screenshot of a transfer | Medium / High | Only signed webhooks with a matching amount mark orders paid (FR-051). Manual transfers need the owner to see the money in the bank before approving (FR-054). Proofs stored privately. Audit log. |
| **Missed orders**: email not delivered, owner doesn't notice | Medium / High | Every order is in the dashboard regardless of email. Owner email on each paid order. Notification failures visible on the order. Production and packing lists built from the database, not from messages. |
| **Unpaid holds block capacity** (people place orders and never pay) | Medium / Medium | Short gateway window (30 min). Holds auto-expire. Expiry rate tracked as a metric. Checkout rate limit. |
| **WhatsApp policy limits**: unofficial gateways get numbers banned, template approval, per-message cost | High (if unofficial) / High | MVP uses click-to-chat links only. P1 uses the official WhatsApp Business Platform through an approved provider, with opted-in customers and approved templates. Email stays the guaranteed channel. |
| **Gateway onboarding delay** (KYC for a home business) | Medium / High | Start the Xendit or Midtrans application on day 1. P1 manual transfer is the fallback. |
| **Scope creep beyond the appetite** (the brief is much bigger than the pitch) | High / Medium | P0 is limited to pitch requirements. Everything else is labeled P1/P2 or Suggested addition. |
| **Owner unavailable mid-batch** (illness, oven breaks) | Low / High | Batch cancellation flow (FR-014), bulk notify, refund list. |
| **Customer data leak** | Low / High | NFR-005 and NFR-006. Tracking links are 244-bit random and show no contact data. |

---

## 8. Glossary
| Term | Meaning |
|---|---|
| Batch (`preorder_batches`) | One pre-order period with its own menu and pickup dates. |
| Pickup date (`fulfillment_dates`) | A day orders are collected, with a capacity in pieces. |
| Capacity / pieces / units | How many pieces the owner can bake for that day. A box of 12 uses 12. |
| Quota (`batch_products.quota_qty`) | An optional limit on how many of one item can be sold in a batch. |
| Reserved / sold | Pieces held by unpaid orders / taken by paid orders. |
| Payment deadline (`payment_due_at`) | When an unpaid order is cancelled and its hold released. |
| Seasonal item | A product with `is_seasonal = true`, shown on the Seasonal page. |
