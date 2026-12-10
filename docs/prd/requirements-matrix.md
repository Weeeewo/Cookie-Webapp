# Requirements matrix

Traces each requirement from the pitch problem it addresses, through its user story and flowchart, to the tables it uses. The full requirement text is in [PRD.md](PRD.md). Flowcharts are in `../flowcharts/`, and table definitions in `../database/data-dictionary.md`.

**Source:** Pitch · Brief · Brief ✗ pitch (the brief asks for something the pitch's no-gos exclude) · Suggested addition.

| ID | Requirement (short) | P | Source | Pitch problem | Stories | Flow | Main tables |
|---|---|---|---|---|---|---|---|
| FR-001 | Item: name, price, photo, description, allergens | P0 | Pitch | P-C2 | US-101 | 13 | products, product_variants, product_images |
| FR-002 | Regular vs seasonal item | P0 | Pitch | P-C2 | US-002, US-102 | 13, 14 | products |
| FR-003 | Price changes apply to future orders only | P0 | Brief | — | US-101 | 13 | order_items |
| FR-004 | Variants (box of 6/12) | P1 | Brief ✗ pitch | — | — | — | product_variants |
| FR-005 | Categories | P1 | Brief | — | — | — | categories |
| FR-006 | Allergens on cards | P0 | Brief | — | US-001 | — | products |
| FR-010 | Create batch with window and menu | P0 | Brief | P-C2 | US-103 | 06 | preorder_batches, batch_products |
| FR-011 | Pickup dates with capacity in pieces | P0 | Pitch | P-O4 | US-103 | 06 | fulfillment_dates |
| FR-012 | Auto open and close | P0 | Brief | P-O6 | US-103 | 06 | preorder_batches |
| FR-013 | Per-date cutoff | P1 | Brief | — | — | 03 | fulfillment_dates |
| FR-014 | Batch status lifecycle | P0 | Brief | — | US-103 | 06 | preorder_batches |
| FR-015 | Duplicate batch | P1 | Suggested addition | P-O6 | — | 06 | preorder_batches |
| FR-016 | "Upcoming" seasonal items | P0 | Pitch | P-C2 | US-002 | 13 | preorder_batches, batch_products |
| FR-020 | Pieces counted per order | P0 | Pitch | P-O4 | US-005 | 03 | order_items, fulfillment_dates |
| FR-021 | Reject over-capacity orders, hide full dates | P0 | Pitch | P-O4 | US-001, US-005 | 03 | fulfillment_dates |
| FR-022 | Hold until paid or expired | P0 | Brief | P-O4 | US-006 | 03 | orders, fulfillment_dates |
| FR-023 | Per-item quota, sold out | P1 | Brief | P-O4 | — | 03 | batch_products |
| FR-024 | "Only N left" hint | P1 | Suggested addition | P-C2 | — | — | fulfillment_dates |
| FR-025 | Waitlist | P2 | Brief | — | US-013 | — | waitlist_entries |
| FR-026 | Edit capacity, never below sold | P0 | Suggested addition | P-O4 | US-103 | 06 | fulfillment_dates |
| FR-030 | Cart: add, change, remove, total | P0 | Pitch | P-C1 | US-003 | 02 | carts, cart_items |
| FR-031 | Cart kept 7 days | P0 | Brief | — | US-003 | 02 | carts |
| FR-032 | Guest checkout | P0 | Brief | P-C1 | US-004 | 02 | customers, orders |
| FR-033 | Choose a date with room | P0 | Pitch | P-O4 | US-001, US-004 | 02, 07 | fulfillment_dates |
| FR-034 | Order note | P0 | Brief | — | US-004 | — | orders |
| FR-035 | Gift message | P1 | Brief | — | — | — | orders |
| FR-036 | Server recalculates prices | P0 | Suggested addition | — | — | 03 | batch_products, product_variants |
| FR-037 | Match customer by phone, then email | P0 | Brief | P-O2 | US-004 | 03 | customers |
| FR-038 | Customer accounts | P2 | Brief | — | — | — | customers |
| FR-039 | Owner enters DM orders | P1 | Suggested addition | P-O1 | US-111 | 08 | orders (`source = admin`) |
| FR-040 | Pickup details everywhere | P0 | Pitch | P-C5 | US-007 | 07 | settings, fulfillment_dates |
| FR-041 | Pickup time slots | P1 | Brief | — | US-010 | 07 | fulfillment_slots |
| FR-042 | Delivery zones and fee | P2 | Brief ✗ pitch | — | US-012 | 07 | delivery_zones, addresses |
| FR-043 | Delivery fee line | P2 | Brief | — | US-012 | 07 | orders |
| FR-044 | Per-date pickup list | P0 | Pitch | P-O2 | US-106 | 08 | v_packing_list |
| FR-045 | No-show handling | P1 | Suggested addition | — | — | 07 | orders |
| FR-050 | Full payment through gateway | P0 | Pitch | P-C3, P-O5 | US-006 | 04 | payments |
| FR-051 | Signed webhook and amount check | P0 | Suggested addition | P-O5 | US-006 | 04 | payments, payment_events |
| FR-052 | Process each event once | P0 | Suggested addition | — | — | 04 | payment_events |
| FR-053 | Auto-cancel unpaid orders | P0 | Brief | P-O5 | US-006 | 03 | orders |
| FR-054 | Manual transfer with proof | P1 | Brief | P-C3 | US-009, US-112 | 04 | payments, payment_proofs |
| FR-055 | Late payment handling | P0 | Suggested addition | P-O5 | US-109 | 04 | orders, refunds |
| FR-056 | Down payment (DP) | P2 | Brief ✗ pitch | — | — | — | payments (`kind`) |
| FR-057 | Amount owed shown | P0 | Pitch | P-O5 | US-104, US-107 | 08 | orders |
| FR-060 | Order number and tracking link | P0 | Pitch | P-C4, P-C5 | US-007 | 02 | orders |
| FR-061 | Allowed transitions plus history | P0 | Brief | P-O3 | US-106 | 05 | order_status_history |
| FR-062 | Auto-confirm paid orders | P0 | Suggested addition | P-O6 | — | 05 | settings |
| FR-063 | Bulk status changes | P0 | Suggested addition | P-O6 | US-106 | 08 | orders |
| FR-064 | Owner cancels with reason | P0 | Brief | — | US-108 | 10 | orders |
| FR-065 | Customer self-cancel while unpaid | P1 | Suggested addition | — | — | 10 | orders |
| FR-066 | Record manual refund | P0 | Pitch | — | US-108 | 10 | refunds |
| FR-067 | Gateway refund API | P2 | Brief ✗ pitch | — | — | 10 | refunds |
| FR-070 | Customer emails | P0 | Brief | P-C4, P-C5 | US-007 | 09 | notifications |
| FR-071 | Owner email per paid order | P0 | Suggested addition | P-O3 | — | 09 | notifications |
| FR-072 | WhatsApp click-to-chat | P0 | Brief | P-C1 | US-008, US-110 | 09 | settings |
| FR-073 | WhatsApp API messages | P1 | Brief | — | — | 09 | notifications |
| FR-074 | Payment and pickup reminders | P1 | Suggested addition | — | — | 09 | notifications |
| FR-075 | No duplicate notifications | P0 | Suggested addition | — | — | 09 | notifications (`dedupe_key`) |
| FR-080 | Dashboard | P0 | Pitch | P-O1, P-O2 | US-104 | 08 | v_fulfillment_date_availability |
| FR-081 | Order list and detail | P0 | Pitch | P-O1, P-O3 | US-104 | 08 | orders |
| FR-082 | Production list | P0 | Pitch | P-O2 | US-105 | 08 | v_production_list |
| FR-083 | Packing list | P0 | Brief | P-O2 | US-106 | 08 | v_packing_list |
| FR-084 | Menu and Seasonals admin pages | P0 | Pitch | — | US-101, US-102 | 13 | products, batch_products |
| FR-085 | Sales reports | P1 | Brief | — | US-113 | — | orders, order_items |
| FR-086 | CSV export | P1 | Brief | — | US-113 | — | all views |
| FR-087 | Customer list | P1 | Brief | — | — | — | customers |
| FR-088 | Shop settings and content | P0 | Suggested addition | — | US-114 | — | settings |
| FR-089 | Audit log | P0 | Brief | — | — | 12 | audit_logs |
| FR-090 | Role-based access | P0/P1/P2 | Brief | — | US-201, US-202 | 12 | admin_users |
| FR-091 | Secure login and lockout | P0 | Suggested addition | — | US-115 | 12 | admin_users |
| FR-092 | Invite and deactivate staff | P1 | Brief | — | US-201 | 12 | admin_users |
| FR-093 | Owner 2FA | P2 | Suggested addition | — | — | 12 | admin_users |
| FR-095 | Promo codes | P2 | Brief | — | US-014 | 11 | promo_codes, promo_redemptions |
| FR-096 | Reviews | P2 | Brief | — | US-015 | — | reviews |
| FR-100 | Home, Menu, Seasonal, Order pages | P0 | Pitch | P-C2 | US-001 | 14 | — |
| FR-101 | Seasonal page, three sections | P0 | Pitch | P-C2 | US-002 | 14 | products, batch_products |
| FR-102 | Checkout, Confirmation, Tracking pages | P0 | Pitch | P-C5 | US-004, US-007 | 02, 14 | orders |
| FR-103 | Product detail | P1 | Brief | — | — | 14 | products |
| FR-104 | How to order, FAQ, About, Contact | P1 | Brief | — | — | 14 | settings |
| FR-105 | "Next batch" message when closed | P0 | Suggested addition | P-C2 | US-001 | 02 | preorder_batches |
| FR-110 | Indonesian (P0), English (P1) | P0/P1 | Brief | — | US-011 | — | `*_en` columns |
| FR-111 | IDR and WIB formatting | P0 | Brief | — | — | — | — |
| FR-112 | SEO basics | P1 | Brief | — | — | — | — |
| FR-113 | Privacy-friendly analytics | P1 | Brief | — | — | 01 | — |

## Pitch problem coverage

| Problem | Solved by |
|---|---|
| P-C1 Has to message to order | FR-030, FR-032, FR-072 |
| P-C2 Doesn't know what's available | FR-001, FR-002, FR-016, FR-021, FR-100, FR-101, FR-105 |
| P-C3 Pays separately | FR-050, FR-054 |
| P-C4 Order lost in DMs | FR-060, FR-070 |
| P-C5 No record of order or pickup | FR-040, FR-060, FR-070, FR-102 |
| P-O1 Orders scattered across apps | FR-080, FR-081, FR-039 |
| P-O2 Manual tracking | FR-082, FR-083, FR-044, FR-037 |
| P-O3 Lost orders | FR-061, FR-071, FR-081 |
| P-O4 Double-booked capacity | FR-011, FR-020, FR-021, FR-022, FR-026 |
| P-O5 Forgets who owes money | FR-050, FR-053, FR-057 |
| P-O6 Being her own order system | FR-012, FR-062, FR-063 |
