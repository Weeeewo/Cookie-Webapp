# Flowcharts

Mermaid diagrams, one per file. They render on GitHub, in VS Code (Markdown Preview Mermaid), and at https://mermaid.live. Every diagram passes `mmdc` (mermaid-cli 11) and has 25 nodes or fewer. Status, table and role names match `../database/schema.dbml`.

| # | File | Shows | Unhappy paths covered | Phase |
|---|---|---|---|---|
| 01 | [01-system-architecture.mmd](01-system-architecture.mmd) | Customer site, admin, API, scheduler, PostgreSQL, file storage, payment gateway, email, WhatsApp, analytics | n/a | P0 (WhatsApp API P1) |
| 02 | [02-customer-journey.mmd](02-customer-journey.mmd) | Browse, cart, checkout, pay, confirmation, tracking | No open batch, item sold out, all dates full, invalid form, reservation fails, payment timeout | P0 |
| 03 | [03-checkout-quota-reservation.mmd](03-checkout-quota-reservation.mmd) | Server pricing, transaction, reserve, expire, release | Ordering closed, date sold out, item sold out, gateway error, timeout | P0 |
| 04 | [04-payment-flow.mmd](04-payment-flow.mmd) | Gateway webhook processing, manual transfer with proof and owner verification | Bad signature, duplicate event, amount mismatch, expired/failed, late payment, proof rejected, upload too late | P0 / P1 |
| 05 | [05-order-status-state-machine.mmd](05-order-status-state-machine.mmd) | All 9 `order_status` values and allowed transitions | Cancel at each stage, no-show, failed delivery, late payment, refund | P0 |
| 06 | [06-batch-lifecycle.mmd](06-batch-lifecycle.mmd) | draft → scheduled → open → closed → in_production → fulfilling → archived | Incomplete setup, unpaid orders at close, batch cancelled | P0 |
| 07 | [07-fulfillment-flow.mmd](07-fulfillment-flow.mmd) | Pickup, slots, delivery zone and fee | Address outside zone (invalid address), below minimum, slot full, no-show, failed delivery | P0 / P1 / P2 |
| 08 | [08-admin-order-handling.mmd](08-admin-order-handling.mmd) | Confirm, production list, packing list, ready, completed, DM orders, proof review | No room for a DM order, proof rejected, change after production, no-show | P0 / P1 |
| 09 | [09-notification-flow.mmd](09-notification-flow.mmd) | Events, outbox, worker, email / WhatsApp | Duplicate, no recipient, not opted in, send failure with retry | P0 / P1 |
| 10 | [10-refund-and-cancellation.mmd](10-refund-and-cancellation.mmd) | Who cancels, quota release, manual or gateway refund | Past policy deadline, gateway refund fails, partial refund | P0 / P2 |
| 11 | [11-promo-code-validation.mmd](11-promo-code-validation.mmd) | Each validation step and the redemption | Not found, expired, wrong batch, below minimum, used up, invalid at checkout | P2 |
| 12 | [12-admin-login-rbac.mmd](12-admin-login-rbac.mmd) | Login, lockout, session, role checks | Wrong password, lockout, disabled account, forbidden action | P0 / P1 |
| 13 | [13-admin-menu-and-seasonal.mmd](13-admin-menu-and-seasonal.mmd) | **From the pitch's Admin POV breadboard.** Edit menu; upcoming, current and all seasonal flavours | Invalid fields or photo, item with orders, remove during an open batch | P0 |
| 14 | [14-site-map.mmd](14-site-map.mmd) | **From the pitch sketches and Consumer POV breadboard.** Public pages and admin pages | n/a | P0 / P1 |

ERDs live with the database docs: [../database/erd.mmd](../database/erd.mmd) (all 28 tables) and [../database/erd-mvp.mmd](../database/erd-mvp.mmd) (19 MVP tables).

To validate them again:
```sh
npm i --no-save @mermaid-js/mermaid-cli
for f in docs/flowcharts/*.mmd docs/database/erd*.mmd; do npx mmdc -i "$f" -o /tmp/out.svg -q || echo "FAIL $f"; done
```
