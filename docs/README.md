# Documentation index: pre-order web app

Product, data and flow specs for a single-owner pre-order shop (home bakery). **The pitch is the source of truth.** Anything not in the pitch is labeled `Brief` (asked for in the build brief) or `Suggested addition` (proposed; accept or remove it).

## Start here
1. [source/pitch-summary.md](source/pitch-summary.md): problems, solution, features, and what's unclear
2. [prd/PRD.md](prd/PRD.md): requirements, scope by release, NFRs, risks
3. [prd/open-questions.md](prd/open-questions.md): answer Q1–Q8 before building
4. [../README.md](../README.md): the Rails app, with setup, running it, tests and go-live notes

## Source
| File | Contents |
|---|---|
| [source/pitch.docx](source/pitch.docx) | The original pitch document |
| [source/pitch.md](source/pitch.md) | Extracted text, with the 3 images described |
| [source/images/](source/images/) | Sketches (image1) and Admin / Consumer breadboards (image2, image3) |
| [source/pitch-summary.md](source/pitch-summary.md) | Problems, solution, target customers, features, gaps |

## Product (PRD)
| File | Contents |
|---|---|
| [prd/PRD.md](prd/PRD.md) | Vision, problems, goals, non-goals, metrics, personas, FR-001…FR-113, NFR-001…NFR-011, release plan, risks, glossary |
| [prd/requirements-matrix.md](prd/requirements-matrix.md) | Requirement → source → pitch problem → story → flow → tables |
| [prd/user-stories.md](prd/user-stories.md) | US-001…US-202 with Given/When/Then |
| [prd/open-questions.md](prd/open-questions.md) | Ranked questions with the assumption currently used, plus a decisions log |

## Database
The app runs on **SQLite**, and `db/schema.rb` is the live schema. The files below are the original PostgreSQL design: tables, columns and business rules still apply, and [D18](database/design-decisions.md#d18-sqlite-instead-of-postgresql) lists what changed.

| File | Contents |
|---|---|
| [database/schema.dbml](database/schema.dbml) | Original design (dbdiagram.io compatible): 28 tables, 22 enums, 9 table groups |
| [database/schema.sql](database/schema.sql) | PostgreSQL DDL generated from the DBML, plus triggers, quota functions and views |
| [database/schema-behavior.sql](database/schema-behavior.sql) | Hand-written part of schema.sql: triggers, `reserve_order_quota` / `mark_order_quota_sold` / `release_order_quota` / `expire_unpaid_orders`, views |
| [database/erd.mmd](database/erd.mmd) · [database/erd-mvp.mmd](database/erd-mvp.mmd) | Mermaid ERDs (generated): all tables, MVP tables |
| [database/data-dictionary.md](database/data-dictionary.md) | Every table and column, constraints, enums, business rules BR-01…BR-18 (generated) |
| [database/design-decisions.md](database/design-decisions.md) | Modeling choices D1–D18: keys, money, snapshots, capacity and overselling, statuses, soft delete |
| [database/tests/schema-selfcheck.mjs](database/tests/schema-selfcheck.mjs) | Runs schema.sql in PGlite and checks overselling, expiry and idempotency |
| [database/tools/](database/tools/) | Generators for the ERDs and the data dictionary |

## Flowcharts
[flowcharts/README.md](flowcharts/README.md) indexes 14 Mermaid diagrams: architecture, customer journey, checkout and reservation, payment, order state machine, batch lifecycle, fulfillment, admin handling, notifications, refunds, promo codes, admin login and roles, menu and seasonal admin (from the pitch), and the site map (from the pitch).

## Shared names (use these exact words everywhere)
- **Order status:** `pending_payment, paid, confirmed, in_production, ready, out_for_delivery, completed, cancelled, refunded`
- **Batch status:** `draft, scheduled, open, closed, in_production, fulfilling, archived, cancelled`
- **Quota state:** `none, reserved, sold, released`
- **Roles:** `owner, staff, courier`
- **Core entities:** batch = `preorder_batches`, pickup date = `fulfillment_dates`, batch menu item = `batch_products`

## Regenerate and verify (after editing schema.dbml)
```sh
cd docs/database
(npx -p @dbml/cli dbml2sql schema.dbml --postgres; cat schema-behavior.sql) > schema.sql
cd tools && npm i --no-save @dbml/core && node dbml-to-mermaid.mjs && node dbml-to-dictionary.mjs
cd ../tests && npm i --no-save @electric-sql/pglite && node schema-selfcheck.mjs
```
