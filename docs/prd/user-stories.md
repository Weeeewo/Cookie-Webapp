# User stories

Format: **As a** persona, **I want** something, **so that** an outcome follows. Acceptance criteria use Given/When/Then. Each story names the requirements ([PRD](PRD.md)) it covers. Priorities match the PRD.

---

## Customer ("Sarah")

### US-001 See what's available now (P0)
As a customer, I want to see this batch's items and which pickup days still have room, so that I don't have to message the owner to ask. (P-C2 · FR-002, FR-021, FR-100)
- **Given** a batch is open, **when** I open the Menu page, **then** I see each item's photo, name, price and allergens, and items marked unavailable show "Sold out" with a disabled button.
- **Given** a batch is open with dates Fri (room left) and Sat (full), **when** I reach checkout, **then** only Fri is offered.
- **Given** no batch is open, **when** I open Home or Menu, **then** I see when the next batch opens and the shop's Instagram/WhatsApp links (FR-105).

### US-002 Browse seasonal flavours (P0)
As a customer, I want to see current, upcoming and past seasonal flavours, so that I know what's special and what's coming. (FR-016, FR-101)
- **Given** a seasonal item is in the open batch, **when** I open Seasonal, **then** it appears under "Current" with Add to cart.
- **Given** a seasonal item is only in a scheduled batch, **when** I open Seasonal, **then** it appears under "Upcoming" with the date ordering opens and no Add to cart.
- **When** I tap "All seasonal flavours", **then** a pop-up lists every seasonal item ever offered.

### US-003 Build a cart (P0)
As a customer, I want to add items, change amounts and remove items, so that I can order exactly what I want. (FR-030, FR-031)
- **Given** I'm on Menu, **when** I tap Add to cart, **then** the cart badge count goes up and "View cart" is shown.
- **Given** an item is in my cart, **when** I tap − until the quantity is 0, **then** it's removed and the total updates.
- **Given** I close the browser, **when** I return within 7 days on the same device, **then** my cart is still there.
- **Given** the batch closed while items were in my cart, **when** I open the cart, **then** I see "This batch has closed" and a link to the next batch, and checkout is disabled.

### US-004 Check out as a guest (P0)
As a customer, I want to order without creating an account, so that ordering takes under 2 minutes. (FR-032, FR-033, FR-034, FR-037)
- **Given** a non-empty cart, **when** I enter name, WhatsApp number, email and a pickup date and tap Place order, **then** an order is created in `pending_payment` and I'm sent to the payment page.
- **Given** I enter `0812-3456-7890`, **when** I submit, **then** it's saved as `+6281234567890`.
- **Given** I leave both phone and email empty, **when** I submit, **then** I see "Enter a WhatsApp number or email" and no order is created.

### US-005 Can't overbook a day (P0)
As a customer, I want to be told immediately if my day just filled up, so that I'm never promised cookies that won't be baked. (P-O4 · FR-020, FR-021, FR-022)
- **Given** Saturday has 24 pieces left and my cart needs 36, **when** I tap Place order, **then** no order is created, I see "Saturday just filled up", and I'm offered the days that still have room.
- **Given** two customers each need the last 24 pieces, **when** both tap Place order at the same moment, **then** exactly one order is created.

### US-006 Pay online (P0)
As a customer, I want to pay with QRIS, a VA or an e-wallet right after ordering, so that I don't have to send transfer screenshots. (P-C3 · FR-050, FR-051)
- **Given** my order is `pending_payment`, **when** I complete payment on the gateway page, **then** within 1 minute my order is `paid` (`confirmed` if auto-confirm is on), and I land on the Confirmation page.
- **Given** I close the gateway page without paying, **when** I reopen my tracking link before the deadline, **then** I can tap "Pay now" again.
- **Given** the 30-minute deadline passes unpaid, **when** the scheduler runs, **then** my order is `cancelled`, its pieces are released, and I get an email saying so.

### US-007 Get a record of my order (P0)
As a customer, I want a confirmation and a tracking link, so that I know what I ordered and when and where to pick it up. (P-C4, P-C5 · FR-040, FR-060, FR-070)
- **Given** my payment succeeded, **then** I receive an email with order number, items, total, pickup date, pickup address and tracking link, in the language I used.
- **Given** I open the tracking link, **then** I see current status, items, pickup details and the status history, but no phone or email.
- **Given** the owner marks my order ready, **then** I receive an "order ready" email and the tracking page shows `ready`.

### US-008 Contact the shop about my order (P0)
As a customer, I want a WhatsApp button that already mentions my order number, so that the owner knows which order I mean. (FR-072)
- **Given** I'm on Confirmation or Tracking, **when** I tap "Chat on WhatsApp", **then** WhatsApp opens to the shop's number with text containing my order number.

### US-009 Pay by bank transfer (P1)
As a customer without QRIS, I want to transfer and upload a receipt. (FR-054)
- **Given** I choose bank transfer, **then** I see the account, the exact amount and the deadline.
- **Given** I upload a 2 MB JPG before the deadline, **then** the payment shows "Waiting for verification" and my order is not auto-cancelled.
- **Given** the owner rejects my proof with a reason, **then** I'm notified and can upload again before the deadline.

### US-010 Choose a pickup time (P1)
As a customer, I want to choose a pickup window, so that I don't wait around. (FR-041)
- **Given** Saturday has slots 10–12 (full) and 13–15, **when** I pick Saturday, **then** only 13–15 is selectable.

### US-011 Read in English (P1)
As an English-speaking customer, I want the site in English. (FR-110)
- **When** I switch to EN, **then** all labels and the item names and descriptions that have English text are shown in English, the rest fall back to Indonesian, and my emails come in English.

### US-012 Get delivery (P2)
As a customer, I want my order delivered. (FR-042, FR-043)
- **Given** delivery is on and my postal code is in zone "Jakarta Selatan" (fee Rp 20.000), **when** I choose delivery, **then** the total includes a Rp 20.000 delivery line.
- **Given** my postal code is in no zone, **then** I see "We don't deliver there yet" and pickup is offered.

### US-013 Join a waitlist (P2)
- **Given** Saturday is full, **when** I tap "Notify me" and leave my WhatsApp number, **then** I'm notified if pieces are released or the next batch opens. (FR-025)

### US-014 Use a promo code (P2)
- **Given** code `LEBARAN10` (10%, max Rp 50.000, min Rp 200.000), **when** I apply it to a Rp 300.000 cart, **then** the discount is Rp 30.000. **When** the cart is Rp 150.000, **then** I see "Spend Rp 50.000 more". (FR-095)

### US-015 Review what I bought (P2)
- **Given** my order is `completed`, **when** I rate an item 5 stars with a comment, **then** it shows on the product once the owner approves it. (FR-096)

---

## Owner ("Priya")

### US-101 Set up the menu (P0)
As the owner, I want to add items with name, price, photo and allergens in under a minute each, so that the menu stays simple. (Pitch Fix 1 · FR-001, FR-006, FR-084)
- **Given** I'm on Admin → Menu, **when** I add "Chocolate Chip", Rp 120.000, a photo, and "gluten, dairy, egg", **then** it's saved as a draft and can be added to a batch.
- **Given** I upload a 9 MB photo, **then** I see "Photo must be under 5 MB" and nothing is saved.
- **Given** "Chocolate Chip" has orders, **when** I try to delete it, **then** I can only archive it, and old orders still show it.

### US-102 Manage seasonal flavours (P0)
As the owner, I want separate controls for upcoming, current and past seasonal flavours, as in my breadboard. (FR-084, FR-016)
- **Given** I'm on Admin → Seasonals, **then** I see three tabs: Upcoming, Current, All seasonal flavours.
- **Given** a past flavour in "All", **when** I tap "Bring back" and pick a batch, **then** it's added to that batch's menu.

### US-103 Open a batch with a cap per day (P0)
As the owner, I want to set pickup days with a maximum, so that I'm never double-booked. (P-O4 · Pitch Fix 2 · FR-010, FR-011, FR-012)
- **Given** I create "Week 51" (opens Mon 08:00, closes Thu 20:00) with Sat capacity 144 and 3 items, **when** I publish, **then** it's `scheduled`, becomes `open` automatically on Mon 08:00, and `closed` on Thu 20:00.
- **Given** a batch with no pickup date, **when** I publish, **then** I see "Add at least one pickup date".
- **Given** Sat has 120 pieces sold, **when** I set its capacity to 100, **then** I see "120 already sold; capacity can't be below 120".

### US-104 See everything at a glance (P0)
As the owner, I want one dashboard showing what's sold, what's owed and what's next. (P-O1, P-O2, P-O5 · FR-080, FR-057)
- **Given** an open batch, **when** I open the dashboard, **then** I see pieces sold and remaining per day, new paid orders since my last visit, today's pickups, and the total owed (Rp).

### US-105 Know what to bake (P0)
As the owner, I want a bake list per day, so that I stop counting on sticky notes. (P-O2 · FR-082)
- **Given** Sat has paid orders of 10 + 2 Chocolate Chip boxes and 1 unpaid box, **when** I open the production list for Sat, **then** I see "Chocolate Chip, Box of 12: 12 to bake (144 pcs), 1 awaiting payment".
- **When** I tap Print, **then** I get a one-page printable layout.

### US-106 Pack and hand over (P0)
As the owner, I want a packing list and quick status buttons. (FR-083, FR-063)
- **Given** the batch is closed, **when** I tap "Start production", **then** all `confirmed` orders become `in_production`.
- **Given** I select 15 orders on the packing list, **when** I tap "Mark ready", **then** all 15 become `ready` and each customer gets an "order ready" email.
- **Given** a customer collects, **when** I tap "Picked up", **then** the order becomes `completed`.

### US-107 Never forget who owes money (P0)
(P-O5 · FR-057)
- **Given** any order with total − paid > 0, **then** it's flagged in red on the order list and packing list, and counted in the dashboard total owed.

### US-108 Cancel and refund (P0)
As the owner, I want to cancel an order and record the refund I sent. (Pitch Fix 3 · FR-064, FR-066)
- **Given** a `paid` order of Rp 240.000, **when** I cancel with reason "Customer request", **then** its pieces are released, and the order shows "Refund owed: Rp 240.000".
- **When** I record a Rp 240.000 bank-transfer refund with reference "BCA 1234", **then** the order becomes `refunded` and the customer is emailed.
- **When** I try to record Rp 300.000, **then** I see "Refund can't exceed amount paid (Rp 240.000)".

### US-109 Handle a late payment (P0)
(FR-055)
- **Given** an order was auto-cancelled at 10:30 and the gateway reports payment at 10:31, **when** the date still has room, **then** the order is reinstated as `paid` with a history note.
- **When** the date has no room, **then** the order stays `cancelled`, is flagged "Paid after cancel: refund needed", and I'm alerted.

### US-110 Contact a customer fast (P0)
(FR-072)
- **Given** an order detail page, **when** I tap WhatsApp, **then** a chat opens with the customer and a prefilled message containing the order number and pickup details.

### US-111 Enter an order from a DM (P1)
(FR-039)
- **Given** a regular messages me, **when** I create an order for them for Saturday, **then** the same capacity check applies, and I get a payment link to paste into WhatsApp.

### US-112 Verify a bank transfer (P1)
(FR-054)
- **Given** a proof is waiting, **when** I open the review queue, **then** I see the image, amount, sender and order total side by side. **When** I approve, **then** the order becomes `paid`.

### US-113 Reports and export (P1)
(FR-085, FR-086)
- **Given** an archived batch, **when** I open Reports, **then** I see orders, revenue, refunds, sell-out rate and repeat customers. **When** I tap Export CSV, **then** the file opens correctly in Excel with Indonesian characters intact.

### US-114 Settings (P0)
(FR-088)
- **When** I change the pickup location, **then** new confirmation emails and the checkout summary show the new address. Existing orders keep the address shown when they were confirmed.

### US-115 Secure login (P0)
(FR-090, FR-091)
- **Given** 5 wrong passwords in a row, **then** the account is locked for 15 minutes and I get an email.
- **Given** I'm logged in, **when** I'm idle for 30 days, **then** I must log in again.

---

## Staff (P1) and courier (P2)

### US-201 Staff packs orders without seeing money settings (P1)
(FR-090, FR-092)
- **Given** I'm logged in as staff, **then** I can view orders, the production list and the packing list, and change statuses to `in_production`, `ready` and `completed`.
- **When** I open Settings or try to record a refund, **then** I get "You don't have access" and the attempt is logged.

### US-202 Courier sees only their deliveries (P2)
- **Given** I'm logged in as courier, **then** I see only today's delivery orders assigned to me, and can mark them `out_for_delivery` and `completed`.
