# Pitch summary

Source: [pitch.md](pitch.md), extracted from `pitch.docx`. Quotes are the pitch's own wording.

## 1. Problems described

**Customer ("Sarah")**
- P-C1. Ordering is done by direct message: *"texting the owner directly … then waiting for a reply"*.
- P-C2. She can't see what's available: *"She has no idea what's actually available until she asks"*.
- P-C3. Payment happens outside the order: *"confirming payment over Venmo"*.
- P-C4. Orders get lost: *"hoping it doesn't get lost in a pile of other DMs"*.
- P-C5. She has no record: *"no record of what she ordered or when to pick it up"*.

**Owner ("Priya")**
- P-O1. Orders are scattered: *"Orders come in at all hours, scattered across three different apps"*.
- P-O2. Tracking is manual: *"who ordered what, who's paid, how many of each flavor she needs to bake, and when each order is due — usually on a sticky note or a messy spreadsheet"*.
- P-O3. Orders get lost: *"She's lost orders"*.
- P-O4. She overbooks: *"double-booked her baking capacity"*.
- P-O5. She loses track of unpaid orders: *"forgotten who still owes her money"*.
- P-O6. Admin work takes over: *"she hates being her own order-management system"*.

**Both:** *"a process that doesn't scale past a handful of regular customers."*

## 2. Proposed solution

> *"A simple web app where the owner posts what's available (flavors, quantities, pickup dates) and customers pre-order and pay directly through it — giving the owner one clean dashboard of every order, what's owed, and what needs to be baked by when."*

The pitch also fixes these limits:
1. **Simple menu:** *"item name, price, photo, and available pickup dates."*
2. **A cap per pickup date:** *"12 dozen max for Saturday"*. Once the cap is reached, *"that date disappears from customer options automatically."*
3. **Full payment upfront** through a standard processor (*"e.g., Stripe"*). No partial payments, no deposits, and no automated refunds in v1. Refunds are *"handled manually by the owner."*

**No-gos for v1:** a multi-business marketplace (v1 is *"single-owner, her own branded page"*), delivery or shipping (*"pickup only"*), and inventory, ingredient, recipe-costing or accounting features.

**Appetite:** *"1.5 weeks, 2 developers"*.

## 3. Target customers

- **Primary (the buyer of the software):** a single home-based baker or small maker who sells their own products (*"Home-Based Small Businesses"*).
- **Secondary (the end user):** that baker's local customers, such as neighbors and regulars, who pick up in person.

## 4. Features mentioned (including the sketches and breadboards)

| # | Feature | Where it comes from |
|---|---|---|
| F1 | Owner posts available items: flavors, quantities, pickup dates | Solution |
| F2 | Menu item = name, price, photo, available pickup dates | Fix (1) |
| F3 | Cap per pickup date; the date is hidden automatically when full | Fix (2) |
| F4 | Customer pre-orders and pays online, full amount upfront | Solution, Fix (3) |
| F5 | Owner dashboard: every order, what's owed, what to bake by when | Solution |
| F6 | Manual refunds by the owner | Fix (3) |
| F7 | Single-owner branded page (sketch: "Julie's Baked Goods") | No-gos, sketch |
| F8 | Public pages: Home, Menu, Seasonal, Order (cart) | Sketch |
| F9 | Menu page: product cards with add to cart, and a "view cart" pop-up | Consumer breadboard |
| F10 | Seasonal page: upcoming seasonal flavours, current seasonal menu with add to cart, and a pop-up of all past seasonal flavours | Consumer breadboard |
| F11 | Cart: edit amount, delete item, total, checkout button | Sketch, consumer breadboard |
| F12 | Checkout page: complete checkout | Consumer breadboard |
| F13 | Admin: edit menu | Admin breadboard |
| F14 | Admin: edit upcoming seasonal flavours, edit the current seasonal menu, edit all past seasonal flavours | Admin breadboard |
| F15 | Customer gets a record of the order and the pickup time | Problem P-C5 (implied) |

## 5. Unclear or missing

1. **Country and currency.** The pitch uses US examples (Venmo, Stripe, "$"). The build brief says Indonesia (IDR, QRIS, Midtrans/Xendit). Stripe is not offered to merchants registered in Indonesia, so the docs assume an Indonesian gateway (Xendit or Midtrans) fills the "standard processor" role. *Please confirm.*
2. **Brand name.** The sketch says "Julie's Baked Goods", the story says "Priya", and the project folder says "Ezra". Which name is the real brand?
3. **The pitch and the build brief disagree.** The pitch rules out **delivery**, **deposits**, **variants/SKUs** and **refund automation** for v1. The build brief asks for all of them. **Decision used here: the pitch sets the MVP (P0).** Brief items that go against a pitch no-go are labeled *Suggested addition* and placed in P1 or P2. The database still models them, so adding them later needs no schema rewrite.
4. **Unit for the cap.** The pitch counts the cap in "dozen" but sells "items". The docs assume the cap counts **pieces**, with each product defining how many pieces one unit uses (a box of 12 = 12).
5. **How "seasonal" works.** It's unclear whether seasonal items are a separate kind of product or ordinary items offered in a seasonal pre-order period. The docs treat it as a flag on the product (`is_seasonal`), shown in "upcoming", "current" or "past" depending on which pre-order batch offers it.
6. **Pickup details.** The pitch mentions pickup *dates* only. Pickup *time windows* and the pickup *address* are not covered.
7. **Order cutoff.** The pitch doesn't say how long before a pickup date ordering closes.
8. **Notifications.** None are mentioned. P-C5 implies at least an order confirmation.
9. **Customer accounts.** Not mentioned. The docs assume guest checkout in the MVP.
10. **Unpaid checkouts.** The pitch doesn't say what happens to a spot when a customer starts checkout but doesn't pay. The docs assume it's held for a short time and then released.
11. **Staff.** The pitch is single-owner. Staff access isn't mentioned.
12. **Scope versus appetite.** The full build brief is much bigger than "1.5 weeks, 2 developers". The release plan keeps P0 within that appetite.
