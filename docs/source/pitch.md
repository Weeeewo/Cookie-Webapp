# Pre-Order Web App (for Home-Based Small Businesses)

> Extracted on 2026-12-10 from `C:\Users\jason\Downloads\Pre Order Webapp Problems and Pitch  (2).docx` (the file name has two spaces before "(2)"). The original is copied to `docs/source/pitch.docx`.
> The text is unchanged. Headings, bold and bullets are converted to Markdown. The document has **no tables**. Its **3 images** are saved in `docs/source/images/`. Each one is described below where it appears in the document.

---

## The problem

For the customer: Sarah loves her neighbor's homemade cookies, but ordering means texting the owner directly — "Hi, do you have chocolate chip this week? Can I get a dozen for Saturday?" — then waiting for a reply, confirming payment over Venmo, and hoping it doesn't get lost in a pile of other DMs. She has no idea what's actually available until she asks, and no record of what she ordered or when to pick it up.

For the home business owner: Priya bakes cookies out of her kitchen and runs the whole business through Instagram DMs and texts. Orders come in at all hours, scattered across three different apps. She's manually tracking who ordered what, who's paid, how many of each flavor she needs to bake, and when each order is due — usually on a sticky note or a messy spreadsheet she updates at midnight. She's lost orders, double-booked her baking capacity, and forgotten who still owes her money. She loves baking; she hates being her own order-management system.

Both sides are stuck with a process that doesn't scale past a handful of regular customers.

## The appetite

1.5 weeks, 2 developers

## The solution

A simple web app where the owner posts what's available (flavors, quantities, pickup dates) and customers pre-order and pay directly through it — giving the owner one clean dashboard of every order, what's owed, and what needs to be baked by when, instead of chasing it across texts and DMs.

## The rabbit holes (what could go wrong)

- Owners might want a full e-commerce storefront with inventory SKUs, variants, and shipping — that's a much bigger build than a home baker needs.
- Customers could order more than the owner can realistically bake in a given window, overwhelming her capacity.
- Payment collection could get complicated (partial payments, refunds, deposits) if not scoped tightly.

## The fix

- (1) Keep the menu dead simple: item name, price, photo, and available pickup dates.
- (2) Owner sets a max order cap per pickup date (e.g., "12 dozen max for Saturday"). Once hit, that date disappears from customer options automatically — no overbooking, no manual tracking of capacity.
- (3) Full payment upfront only, via a standard processor (e.g., Stripe). No partial payments, no deposits, no refund automation in v1 — refunds handled manually by the owner if needed.

## The no-gos

- Multi-business marketplace (v1 is single-owner, her own branded page)
- Delivery/shipping logistics — pickup only
- Inventory/ingredient tracking, recipe costing, or accounting features

## Sketches

![Sketches: Home, /menu, /seasonal, /order](images/image1.png)

**Image 1: page sketches (desktop, primary).** Four frames, each with the brand "Julie's Baked Goods" and a top navigation bar: **Home · Menu · Seasonal · Order**.
- **Home**: a short headline, a block of intro text, and a large photo of a cookie.
- **/menu**: one line of intro text, then a grid of 4 product cards. Each card has a photo, a short description and a small add-to-cart icon.
- **/seasonal**: the same layout as /menu, with 4 seasonal product cards and add-to-cart icons.
- **/order**: the cart. A list of 3 items, each with a thumbnail, a name, a quantity stepper (− 1 +) and a line price ($…). A summary box on the right shows **Total $…** and a **Check Out** button.

## Breadboard

![Breadboard: Admin POV](images/image2.png)

**Image 2: "Cookie Preorder Webapp Admin POV — Screens and transitions".**
- The main view links to the **Menu page** and the **Seasonals Page**.
- **Menu Page**: *Edit Menu*.
- **Seasonals Menu**: *Edit upcoming seasonal flavours*, *Edit Current Seasonals menu*, *Edit all existing seasonals flavour Menu*.

![Breadboard: Consumer POV](images/image3.png)

**Image 3: "Cookie Preorder Webapp Consumer POV — Screens and transitions".**
- The main view links to the **Menu page**, the **Seasonals Page** and the **Carts page**.
- **Menu Page**: *add to cart button*, *View cart pop up option* (goes to the Cart Page).
- **Seasonals Menu**: *Show upcoming seasonal flavours*, *Current Seasonals menu + add to cart*, *popup button for all existing seasonals flavour*.
- **Cart Page**: *Edit Cart (amount)*, *Delete Cart Menu*, *Checkout button* (goes to the Check out page).
- **Check out page**: *Complete Checkout*.
