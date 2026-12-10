# Open questions

Ranked by how much the answer changes the build. Each question lists the **assumption currently used** in the docs. Answering "yes, keep the assumption" is fine.

## Answer first (these block the MVP)

| # | Question | Why it matters | Current assumption |
|---|---|---|---|
| Q1 | **Country, currency and gateway.** Is the shop in Indonesia, selling in IDR? Xendit or Midtrans? Have you started their merchant sign-up? | The pitch says Stripe/Venmo/$, but Stripe doesn't onboard Indonesian merchants. Gateway approval (KYC) can take longer than the whole 1.5-week build. | Indonesia, IDR, Xendit **or** Midtrans hosted checkout (QRIS, VA, e-wallet). Sign-up starts on day 1. |
| Q2 | **The pitch versus this brief.** The pitch excludes delivery, deposits, variants and refund automation from v1. Do you agree they stay out of the MVP (P1/P2)? | Adding any of them to the MVP breaks the 1.5-week appetite. | Pitch wins: they're P1 or P2, but the database is ready for them. |
| Q3 | **Brand name and domain.** "Julie's Baked Goods" (sketch), "Priya" (story) or "Ezra" (folder)? | Needed for the site, emails and the gateway merchant name. | Placeholder "Julie's Baked Goods". |
| Q4 | **What does the cap count?** Pieces (144 = 12 dozen), boxes, or orders? | It defines how capacity and "sold out" work. | Pieces. Each item states how many pieces it uses (a box of 12 = 12). |
| Q5 | **Payment window.** How long can an unpaid order hold a spot? | Too long blocks real buyers. Too short frustrates slow payers. | 30 min for the gateway. 24 h for manual transfer (P1). |
| Q6 | **Pickup details.** One pickup address? Pickup times or windows? How long do you hold an order after pickup day (no-show policy)? | Shown on every confirmation, and decides whether slots (P1) are needed early. | One address in settings, whole-day pickup, orders held 2 days after the pickup date, then the owner decides. |
| Q7 | **Ordering cutoff.** How long before a pickup day must ordering close? Same for every day? | Drives the batch close time and per-date cutoffs. | Batch closes 2 days before the first pickup date. No per-date cutoff in the MVP. |
| Q8 | **Cancellation and refund policy** for paid orders. Until when can customers cancel, and do they get a full refund? | Needed in the FAQ, at checkout, and for FR-064/066. | Full refund up to 48 h before pickup. After that, at the owner's discretion. |

## Answer before P1

| # | Question | Current assumption |
|---|---|---|
| Q9 | Is manual bank transfer needed at launch (fees, customers without QRIS)? Which bank accounts? | P1. Gateway only at launch. |
| Q10 | Do you sell sizes or boxes of the same flavour (6 vs 12)? | P1 variants. MVP: one price per item. |
| Q11 | Should "seasonal" be a fixed season (e.g. Lebaran, Christmas) or just a flag on items? | A flag on items, grouped by the batch they're offered in. |
| Q12 | Are messages to customers needed on WhatsApp (not only email)? Budget for the official WhatsApp Business API (per-message fees)? | MVP: email plus click-to-chat links. P1: official API through an approved provider. |
| Q13 | Will anyone else use the admin (family helper, staff)? | Owner only in MVP. Staff role in P1. |
| Q14 | Does an English version matter at launch? | Indonesian at launch. English in P1. |
| Q15 | Do you want the owner to keep entering orders that arrive by DM during the transition? | Yes, P1 (FR-039). |
| Q16 | What reports do you actually use today (spreadsheet columns)? | Orders, items sold, revenue, refunds per batch, plus CSV. |
| Q17 | Should paid orders be confirmed automatically, or do you want to accept each one? | Auto-confirm on. |

## Later (P2 and beyond)

| # | Question | Current assumption |
|---|---|---|
| Q18 | Delivery: which areas, own courier or ride-hailing apps (GoSend/GrabExpress), flat fee per zone or by distance? | Flat fee per postal-code zone, owner or own courier. |
| Q19 | Deposits (DP) for big orders such as hampers? What percentage, and when is the balance due? | Not in v1 (pitch no-go). |
| Q20 | Promo codes and reviews: needed, or is Instagram enough? | P2. |
| Q21 | Customer accounts, or are the tracking link and email enough? | Tracking link plus email. Accounts in P2. |
| Q22 | Legal: do you have a business registration (NIB) for the gateway? Do you need tax (PPN) shown? | NIB available. No tax line. |
| Q23 | Food labelling (PIRT number) or halal certification to show on the site? | A field in settings, shown in the footer if set. |

## Decisions log
Record answers here with the date. Then update the PRD and the `schema.dbml` notes if anything changes.

| Date | Question | Decision |
|---|---|---|
| 2026-12-10 | Q1 | IDR. **Bank transfer only for now**, no gateway. Manual transfer with proof upload (FR-054) moves from P1 to **P0**. The gateway (FR-050/051/052) moves to later. |
| 2026-12-10 | Q3 | Brand name: **J's Sweets**. |
| 2026-12-10 | Q4–Q8 | Deferred by the owner. Build with the current assumptions and keep them easy to change in settings. |
